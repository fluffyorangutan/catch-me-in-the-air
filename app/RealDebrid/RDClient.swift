import Foundation

/// Real-Debrid client: device-code sign-in, token refresh, downloads list.
/// Stays far under the 250 requests a minute limit and waits on HTTP 429.
actor RDClient {
    static let publicClientID = "X245A4XAIBGVM"
    static let deviceGrantType = "http://oauth.net/grant_type/device/1.0"

    let oauthBase: URL
    let restBase: URL
    private let session: URLSession
    private let store: CredentialStore
    private let now: @Sendable () -> Date
    private let sleep: @Sendable (Double) async throws -> Void

    /// Seconds between two requests. 0.3 s caps the client at 200 requests a minute.
    let minimumSpacing: Double
    /// Waits after HTTP 429 before the client gives up.
    let maxRateLimitRetries: Int
    /// Refresh this many seconds before the access token runs out.
    let refreshMargin: Double

    private var lastRequestAt: Date?
    private var refreshTask: Task<RDCredentials, Error>?

    init(
        session: URLSession = .shared,
        store: CredentialStore,
        oauthBase: URL = URL(string: "https://api.real-debrid.com/oauth/v2/")!,
        restBase: URL = URL(string: "https://api.real-debrid.com/rest/1.0/")!,
        minimumSpacing: Double = 0.3,
        maxRateLimitRetries: Int = 4,
        refreshMargin: Double = 60,
        now: @escaping @Sendable () -> Date = { Date() },
        sleep: @escaping @Sendable (Double) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    ) {
        self.session = session
        self.store = store
        self.oauthBase = oauthBase
        self.restBase = restBase
        self.minimumSpacing = minimumSpacing
        self.maxRateLimitRetries = maxRateLimitRetries
        self.refreshMargin = refreshMargin
        self.now = now
        self.sleep = sleep
    }

    // MARK: transport

    /// Sends a request with spacing between calls. On HTTP 429 it waits (Retry-After, else 2, 4, 8, 16 s) and retries.
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var attempt = 0
        while true {
            try await space()
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw RDError.badResponse }
            if http.statusCode != 429 { return (data, http) }
            guard attempt < maxRateLimitRetries else { throw RDError.rateLimited }
            try await sleep(Self.rateLimitWait(attempt: attempt, retryAfter: http.value(forHTTPHeaderField: "Retry-After")))
            attempt += 1
        }
    }

    static func rateLimitWait(attempt: Int, retryAfter: String?) -> Double {
        if let retryAfter, let seconds = Double(retryAfter.trimmingCharacters(in: .whitespaces)), seconds >= 0 {
            return min(seconds, 120)
        }
        return 2 * pow(2, Double(attempt))
    }

    private func space() async throws {
        if let last = lastRequestAt, minimumSpacing > 0 {
            let gap = now().timeIntervalSince(last)
            if gap < minimumSpacing { try await sleep(minimumSpacing - gap) }
        }
        lastRequestAt = now()
    }

    private func check(_ data: Data, _ http: HTTPURLResponse) throws {
        guard (200..<300).contains(http.statusCode) else {
            let body = try? RDJSON.decoder().decode(RDErrorBody.self, from: data)
            throw RDError.http(status: http.statusCode, code: body?.errorCode)
        }
    }

    // MARK: device-code sign-in

    func deviceCode() async throws -> RDDeviceCode {
        var c = URLComponents(url: oauthBase.appendingPathComponent("device/code"), resolvingAgainstBaseURL: false)!
        c.queryItems = [
            URLQueryItem(name: "client_id", value: Self.publicClientID),
            URLQueryItem(name: "new_credentials", value: "yes"),
        ]
        let (data, http) = try await send(URLRequest(url: c.url!))
        try check(data, http)
        return try RDJSON.decoder().decode(RDDeviceCode.self, from: data)
    }

    /// nil while the user has not approved the code yet (the API answers with an error until then).
    func clientCredentials(deviceCode: String) async throws -> RDClientCredentials? {
        var c = URLComponents(url: oauthBase.appendingPathComponent("device/credentials"), resolvingAgainstBaseURL: false)!
        c.queryItems = [
            URLQueryItem(name: "client_id", value: Self.publicClientID),
            URLQueryItem(name: "code", value: deviceCode),
        ]
        let (data, http) = try await send(URLRequest(url: c.url!))
        guard http.statusCode == 200 else {
            if (400..<500).contains(http.statusCode) { return nil }
            throw RDError.http(status: http.statusCode, code: nil)
        }
        let creds = try? RDJSON.decoder().decode(RDClientCredentials.self, from: data)
        return creds
    }

    func token(clientID: String, clientSecret: String, code: String) async throws -> RDToken {
        var request = URLRequest(url: oauthBase.appendingPathComponent("token"))
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formBody([
            "client_id": clientID,
            "client_secret": clientSecret,
            "code": code,
            "grant_type": Self.deviceGrantType,
        ])
        let (data, http) = try await send(request)
        try check(data, http)
        return try RDJSON.decoder().decode(RDToken.self, from: data)
    }

    /// One poll of the sign-in. True when the user approved and the credentials are in the store.
    func pollSignIn(deviceCode: String) async throws -> Bool {
        guard let creds = try await clientCredentials(deviceCode: deviceCode) else { return false }
        let token = try await token(clientID: creds.clientId, clientSecret: creds.clientSecret, code: deviceCode)
        try store.save(RDCredentials(
            clientId: creds.clientId,
            clientSecret: creds.clientSecret,
            accessToken: token.accessToken,
            refreshToken: token.refreshToken,
            expiresAt: now().addingTimeInterval(Double(token.expiresIn))
        ))
        return true
    }

    func isSignedIn() -> Bool {
        ((try? store.load()) ?? nil) != nil
    }

    func signOut() throws {
        try store.clear()
    }

    // MARK: token

    /// The access token, refreshed first when it runs out within `refreshMargin`.
    func validCredentials() async throws -> RDCredentials {
        guard let creds = try store.load() else { throw RDError.notSignedIn }
        if creds.expiresAt.timeIntervalSince(now()) > refreshMargin { return creds }
        return try await refresh()
    }

    /// Refreshes with the old client id and secret and the refresh token as the code.
    /// Concurrent callers share one refresh. A refusal (HTTP 4xx) cannot be cured by a retry:
    /// the Keychain item is cleared and the call throws `.signedOut`.
    func refresh() async throws -> RDCredentials {
        if let running = refreshTask { return try await running.value }
        let task = Task { () throws -> RDCredentials in
            guard let creds = try self.store.load() else { throw RDError.notSignedIn }
            let token: RDToken
            do {
                token = try await self.token(clientID: creds.clientId, clientSecret: creds.clientSecret, code: creds.refreshToken)
            } catch RDError.http(let status, _) where (400..<500).contains(status) {
                try? self.store.clear()
                throw RDError.signedOut
            }
            let updated = RDCredentials(
                clientId: creds.clientId,
                clientSecret: creds.clientSecret,
                accessToken: token.accessToken,
                refreshToken: token.refreshToken,
                expiresAt: self.now().addingTimeInterval(Double(token.expiresIn))
            )
            try self.store.save(updated)
            return updated
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    /// GET on the REST API with the bearer token. A 401 refreshes once and retries.
    func authorizedGET(_ path: String, query: [URLQueryItem] = []) async throws -> (Data, HTTPURLResponse) {
        var creds = try await validCredentials()
        var refreshed = false
        while true {
            var c = URLComponents(url: restBase.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
            if !query.isEmpty { c.queryItems = query }
            var request = URLRequest(url: c.url!)
            request.setValue("Bearer \(creds.accessToken)", forHTTPHeaderField: "Authorization")
            let (data, http) = try await send(request)
            if http.statusCode == 401 {
                if !refreshed {
                    refreshed = true
                    creds = try await refresh()
                    continue
                }
                // A fresh token was refused too. A refresh cannot cure that.
                try? store.clear()
                throw RDError.signedOut
            }
            try check(data, http)
            return (data, http)
        }
    }

    // MARK: downloads

    /// One page. `items` keeps only rows that decode and are video; `rawCount` counts every row the API sent.
    func downloadsPage(page: Int, limit: Int) async throws -> (items: [RDDownload], rawCount: Int, total: Int?) {
        let (data, http) = try await authorizedGET("downloads", query: [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "limit", value: String(limit)),
        ])
        let total = http.value(forHTTPHeaderField: "X-Total-Count").flatMap { Int($0) }
        if http.statusCode == 204 || data.isEmpty { return ([], 0, total) }
        let rows = try RDJSON.decoder().decode([Lossy<RDDownload>].self, from: data)
        let items = rows.compactMap(\.value).filter(\.isVideo)
        return (items, rows.count, total)
    }

    /// Every page of the downloads list, up to `maxPages`. `onPage` gets each page as it arrives.
    @discardableResult
    func allDownloads(
        limit: Int = 100,
        maxPages: Int = 50,
        onPage: @Sendable ([RDDownload]) async -> Void = { _ in }
    ) async throws -> [RDDownload] {
        var all: [RDDownload] = []
        var seen = 0
        for page in 1...maxPages {
            let (items, rawCount, total) = try await downloadsPage(page: page, limit: limit)
            all.append(contentsOf: items)
            seen += rawCount
            await onPage(items)
            if rawCount < limit { break }
            if let total, seen >= total { break }
        }
        return all
    }

    // MARK: helpers

    static func formBody(_ fields: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let pairs = fields.sorted { $0.key < $1.key }.map { key, value in
            "\(key)=\(value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value)"
        }
        return Data(pairs.joined(separator: "&").utf8)
    }
}
