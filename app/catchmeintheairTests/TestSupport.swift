import Foundation
import XCTest

/// Answers every request from a queue of canned responses and records what was asked.
final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    struct Canned {
        let status: Int
        let body: Data
        let headers: [String: String]
        /// When set, this answer is kept for the first request to this path.
        var path: String? = nil
    }

    struct Recorded {
        let url: URL
        let method: String
        let headers: [String: String]
        let body: String
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var queue: [Canned] = []
    nonisolated(unsafe) private static var recorded: [Recorded] = []

    static func reset(_ responses: [Canned]) {
        lock.lock(); defer { lock.unlock() }
        queue = responses
        recorded = []
    }

    static var requests: [Recorded] {
        lock.lock(); defer { lock.unlock() }
        return recorded
    }

    static var remaining: Int {
        lock.lock(); defer { lock.unlock() }
        return queue.count
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let body = Self.readBody(request)
        Self.lock.lock()
        Self.recorded.append(Recorded(
            url: request.url!,
            method: request.httpMethod ?? "GET",
            headers: request.allHTTPHeaderFields ?? [:],
            body: body
        ))
        let path = request.url!.path
        let index = Self.queue.firstIndex { $0.path == path } ?? Self.queue.firstIndex { $0.path == nil }
        let next = index.map { Self.queue.remove(at: $0) }
        Self.lock.unlock()

        guard let next else {
            client?.urlProtocol(self, didFailWithError: URLError(.resourceUnavailable))
            return
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: next.status, httpVersion: "HTTP/1.1", headerFields: next.headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: next.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func readBody(_ request: URLRequest) -> String {
        if let data = request.httpBody { return String(decoding: data, as: UTF8.self) }
        guard let stream = request.httpBodyStream else { return "" }
        stream.open(); defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let n = stream.read(&buffer, maxLength: buffer.count)
            if n <= 0 { break }
            data.append(buffer, count: n)
        }
        return String(decoding: data, as: UTF8.self)
    }
}

final class MemoryCredentialStore: CredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var value: RDCredentials?
    private(set) var saveCount = 0

    init(_ value: RDCredentials? = nil) { self.value = value }

    func load() throws -> RDCredentials? {
        lock.lock(); defer { lock.unlock() }
        return value
    }

    func save(_ credentials: RDCredentials) throws {
        lock.lock(); defer { lock.unlock() }
        value = credentials
        saveCount += 1
    }

    func clear() throws {
        lock.lock(); defer { lock.unlock() }
        value = nil
    }
}

/// A clock the test moves by hand, and a sleep that records and returns at once.
final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date
    private var slept: [Double] = []

    init(_ start: Date = Date(timeIntervalSince1970: 1_800_000_000)) { current = start }

    var now: Date {
        lock.lock(); defer { lock.unlock() }
        return current
    }

    var sleeps: [Double] {
        lock.lock(); defer { lock.unlock() }
        return slept
    }

    func advance(_ seconds: Double) {
        lock.lock(); defer { lock.unlock() }
        current = current.addingTimeInterval(seconds)
    }

    func sleep(_ seconds: Double) {
        lock.lock(); defer { lock.unlock() }
        slept.append(seconds)
        current = current.addingTimeInterval(seconds)
    }
}

enum Fixture {
    static func data(_ name: String) throws -> Data {
        let bundle = Bundle(for: MockURLProtocol.self)
        let url = try XCTUnwrap(
            bundle.url(forResource: name, withExtension: "json")
                ?? bundle.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"),
            "fixture \(name)")
        return try Data(contentsOf: url)
    }

    static func ok(_ name: String, headers: [String: String] = [:]) throws -> MockURLProtocol.Canned {
        .init(status: 200, body: try data(name), headers: headers.merging(["Content-Type": "application/json"]) { a, _ in a })
    }

    static func status(_ code: Int, _ name: String? = nil, headers: [String: String] = [:]) throws -> MockURLProtocol.Canned {
        .init(status: code, body: try name.map(data) ?? Data(), headers: headers)
    }
}

func makeClient(store: CredentialStore, clock: TestClock, spacing: Double = 0) -> RDClient {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [MockURLProtocol.self]
    return RDClient(
        session: URLSession(configuration: config),
        store: store,
        minimumSpacing: spacing,
        now: { clock.now },
        sleep: { clock.sleep($0) }
    )
}
