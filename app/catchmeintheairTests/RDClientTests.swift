import XCTest

final class RDDecodingTests: XCTestCase {
    func testDeviceCodeDecodes() throws {
        let code = try RDJSON.decoder().decode(RDDeviceCode.self, from: Fixture.data("device_code"))
        XCTAssertEqual(code.userCode, "FIXT1234")
        XCTAssertEqual(code.interval, 5)
        XCTAssertEqual(code.expiresIn, 900)
        XCTAssertEqual(code.verificationUrl, "https://real-debrid.com/device")
        XCTAssertFalse(code.deviceCode.isEmpty)
    }

    func testCredentialsDecode() throws {
        let creds = try RDJSON.decoder().decode(RDClientCredentials.self, from: Fixture.data("credentials"))
        XCTAssertEqual(creds.clientId, "FIXTURECLIENTID")
        XCTAssertEqual(creds.clientSecret, "fixture-client-secret")
    }

    func testTokenDecodes() throws {
        let token = try RDJSON.decoder().decode(RDToken.self, from: Fixture.data("token"))
        XCTAssertEqual(token.accessToken, "fixture-access-token-1")
        XCTAssertEqual(token.refreshToken, "fixture-refresh-token-1")
        XCTAssertEqual(token.expiresIn, 3600)
        XCTAssertEqual(token.tokenType, "Bearer")
    }

    func testDownloadsDecode() throws {
        let items = try RDJSON.decoder().decode([RDDownload].self, from: Fixture.data("downloads_page1"))
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].filename, "Fixture Film One (2024) 2160p DV HDR10.mkv")
        XCTAssertEqual(items[0].filesize, 53_687_091_200)
        XCTAssertEqual(items[0].download, "https://fixture.download.real-debrid.com/d/FIXTUREID0001/Fixture.Film.One.mkv")
        XCTAssertEqual(items[0].mimeType, "video/x-matroska")
        XCTAssertEqual(items[0].generated, RDJSON.parseDate("2026-11-12T16:51:35Z"))
    }

    func testDownloadWithoutFractionAndExtraFieldDecodes() throws {
        let items = try RDJSON.decoder().decode([RDDownload].self, from: Fixture.data("downloads_page2"))
        XCTAssertEqual(items.count, 1)
        XCTAssertNil(items[0].streamable)
        XCTAssertNotNil(items[0].generated)
    }

    func testErrorBodyDecodes() throws {
        let body = try RDJSON.decoder().decode(RDErrorBody.self, from: Fixture.data("error_bad_token"))
        XCTAssertEqual(body.errorCode, 8)
    }

    func testFormBodyEncodesGrantType() {
        let body = String(decoding: RDClient.formBody(["grant_type": RDClient.deviceGrantType, "code": "a b"]), as: UTF8.self)
        XCTAssertEqual(body, "code=a%20b&grant_type=http%3A%2F%2Foauth.net%2Fgrant_type%2Fdevice%2F1.0")
    }
}

final class RDSignInTests: XCTestCase {
    func testDeviceCodeRequestUsesPublicClientAndNewCredentials() async throws {
        MockURLProtocol.reset([try Fixture.ok("device_code")])
        let client = makeClient(store: MemoryCredentialStore(), clock: TestClock())
        _ = try await client.deviceCode()
        let url = try XCTUnwrap(MockURLProtocol.requests.first?.url)
        XCTAssertEqual(url.path, "/oauth/v2/device/code")
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertTrue(items.contains(URLQueryItem(name: "client_id", value: "X245A4XAIBGVM")))
        XCTAssertTrue(items.contains(URLQueryItem(name: "new_credentials", value: "yes")))
    }

    func testPendingPollReturnsFalseAndStoresNothing() async throws {
        MockURLProtocol.reset([try Fixture.status(403, "error_bad_token")])
        let store = MemoryCredentialStore()
        let client = makeClient(store: store, clock: TestClock())
        let done = try await client.pollSignIn(deviceCode: "DC")
        XCTAssertFalse(done)
        XCTAssertNil(try store.load())
    }

    func testApprovedPollStoresAllFourValues() async throws {
        MockURLProtocol.reset([try Fixture.ok("credentials"), try Fixture.ok("token")])
        let store = MemoryCredentialStore()
        let clock = TestClock()
        let client = makeClient(store: store, clock: clock)
        let done = try await client.pollSignIn(deviceCode: "DC")
        XCTAssertTrue(done)
        let saved = try XCTUnwrap(try store.load())
        XCTAssertEqual(saved.clientId, "FIXTURECLIENTID")
        XCTAssertEqual(saved.clientSecret, "fixture-client-secret")
        XCTAssertEqual(saved.accessToken, "fixture-access-token-1")
        XCTAssertEqual(saved.refreshToken, "fixture-refresh-token-1")
        XCTAssertEqual(saved.expiresAt, clock.now.addingTimeInterval(3600))

        let tokenRequest = MockURLProtocol.requests[1]
        XCTAssertEqual(tokenRequest.method, "POST")
        XCTAssertEqual(tokenRequest.url.path, "/oauth/v2/token")
        XCTAssertTrue(tokenRequest.body.contains("code=DC"))
        XCTAssertTrue(tokenRequest.body.contains("client_id=FIXTURECLIENTID"))
        XCTAssertTrue(tokenRequest.body.contains("grant_type=http%3A%2F%2Foauth.net%2Fgrant_type%2Fdevice%2F1.0"))
    }
}

final class RDTokenRefreshTests: XCTestCase {
    private func stored(expiresIn seconds: Double, clock: TestClock) -> RDCredentials {
        RDCredentials(clientId: "CID", clientSecret: "SECRET", accessToken: "old-access",
                      refreshToken: "old-refresh", expiresAt: clock.now.addingTimeInterval(seconds))
    }

    func testFreshTokenIsUsedWithoutRefresh() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(stored(expiresIn: 3000, clock: clock))
        MockURLProtocol.reset([try Fixture.ok("downloads_page2")])
        let client = makeClient(store: store, clock: clock)
        _ = try await client.downloadsPage(page: 1, limit: 100)
        XCTAssertEqual(MockURLProtocol.requests.count, 1)
        XCTAssertEqual(MockURLProtocol.requests[0].headers["Authorization"], "Bearer old-access")
    }

    func testExpiringTokenRefreshesBeforeTheCall() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(stored(expiresIn: 30, clock: clock))
        MockURLProtocol.reset([try Fixture.ok("token_refreshed"), try Fixture.ok("downloads_page2")])
        let client = makeClient(store: store, clock: clock)
        _ = try await client.downloadsPage(page: 1, limit: 100)

        let reqs = MockURLProtocol.requests
        XCTAssertEqual(reqs.count, 2)
        XCTAssertEqual(reqs[0].url.path, "/oauth/v2/token")
        XCTAssertTrue(reqs[0].body.contains("code=old-refresh"))
        XCTAssertTrue(reqs[0].body.contains("client_id=CID"))
        XCTAssertTrue(reqs[0].body.contains("client_secret=SECRET"))
        XCTAssertEqual(reqs[1].headers["Authorization"], "Bearer fixture-access-token-2")

        let saved = try XCTUnwrap(try store.load())
        XCTAssertEqual(saved.accessToken, "fixture-access-token-2")
        XCTAssertEqual(saved.refreshToken, "fixture-refresh-token-2")
        XCTAssertEqual(saved.clientId, "CID")
    }

    func testUnauthorizedRefreshesOnceAndRetries() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(stored(expiresIn: 3000, clock: clock))
        MockURLProtocol.reset([
            try Fixture.status(401, "error_bad_token"),
            try Fixture.ok("token_refreshed"),
            try Fixture.ok("downloads_page2"),
        ])
        let client = makeClient(store: store, clock: clock)
        let page = try await client.downloadsPage(page: 1, limit: 100)
        XCTAssertEqual(page.items.count, 1)
        XCTAssertEqual(MockURLProtocol.requests.last?.headers["Authorization"], "Bearer fixture-access-token-2")
    }

    func testSecondUnauthorizedSignsOut() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(stored(expiresIn: 3000, clock: clock))
        MockURLProtocol.reset([
            try Fixture.status(401, "error_bad_token"),
            try Fixture.ok("token_refreshed"),
            try Fixture.status(401, "error_bad_token"),
        ])
        let client = makeClient(store: store, clock: clock)
        do {
            _ = try await client.downloadsPage(page: 1, limit: 100)
            XCTFail("expected a throw")
        } catch let error as RDError {
            XCTAssertEqual(error, .signedOut)
        }
        XCTAssertNil(try store.load())
    }

    func testRefusedRefreshClearsTheStoreAndSignsOut() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(stored(expiresIn: 10, clock: clock))
        MockURLProtocol.reset([try Fixture.status(400, "error_bad_token")])
        let client = makeClient(store: store, clock: clock)
        do {
            _ = try await client.downloadsPage(page: 1, limit: 100)
            XCTFail("expected a throw")
        } catch let error as RDError {
            XCTAssertEqual(error, .signedOut)
        }
        XCTAssertNil(try store.load())
        let signedIn = await client.isSignedIn()
        XCTAssertFalse(signedIn)
        XCTAssertEqual(MockURLProtocol.requests.count, 1)
    }

    func testServerErrorOnRefreshKeepsTheCredentials() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(stored(expiresIn: 10, clock: clock))
        MockURLProtocol.reset([try Fixture.status(503)])
        let client = makeClient(store: store, clock: clock)
        do {
            _ = try await client.downloadsPage(page: 1, limit: 100)
            XCTFail("expected a throw")
        } catch let error as RDError {
            XCTAssertEqual(error, .http(status: 503, code: nil))
        }
        XCTAssertNotNil(try store.load())
    }

    func testTwoCallsAtOnceShareOneRefresh() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(stored(expiresIn: 10, clock: clock))
        var token = try Fixture.ok("token_refreshed")
        token.path = "/oauth/v2/token"
        var pageA = try Fixture.ok("downloads_page2")
        pageA.path = "/rest/1.0/downloads"
        var pageB = try Fixture.ok("downloads_page2")
        pageB.path = "/rest/1.0/downloads"
        var spareToken = try Fixture.ok("token_refreshed")
        spareToken.path = "/oauth/v2/token"
        MockURLProtocol.reset([token, pageA, pageB, spareToken])
        let client = makeClient(store: store, clock: clock)

        async let a = client.downloadsPage(page: 1, limit: 100)
        async let b = client.downloadsPage(page: 2, limit: 100)
        let (ra, rb) = try await (a, b)

        XCTAssertEqual(ra.items.count, 1)
        XCTAssertEqual(rb.items.count, 1)
        let tokenCalls = MockURLProtocol.requests.filter { $0.url.path == "/oauth/v2/token" }
        XCTAssertEqual(tokenCalls.count, 1)
        let auth = MockURLProtocol.requests.filter { $0.url.path == "/rest/1.0/downloads" }.map { $0.headers["Authorization"] }
        XCTAssertEqual(auth, ["Bearer fixture-access-token-2", "Bearer fixture-access-token-2"])
    }

    func testNoCredentialsThrowsNotSignedIn() async throws {
        MockURLProtocol.reset([])
        let client = makeClient(store: MemoryCredentialStore(), clock: TestClock())
        do {
            _ = try await client.downloadsPage(page: 1, limit: 100)
            XCTFail("expected a throw")
        } catch let error as RDError {
            XCTAssertEqual(error, .notSignedIn)
        }
        XCTAssertEqual(MockURLProtocol.requests.count, 0)
    }
}

final class RDRateLimitTests: XCTestCase {
    private func signedInStore(_ clock: TestClock) -> MemoryCredentialStore {
        MemoryCredentialStore(RDCredentials(clientId: "CID", clientSecret: "S", accessToken: "A",
                                            refreshToken: "R", expiresAt: clock.now.addingTimeInterval(36_000)))
    }

    func test429WaitsRetryAfterThenSucceeds() async throws {
        let clock = TestClock()
        MockURLProtocol.reset([
            try Fixture.status(429, "error_slow_down", headers: ["Retry-After": "7"]),
            try Fixture.ok("downloads_page2"),
        ])
        let client = makeClient(store: signedInStore(clock), clock: clock)
        let page = try await client.downloadsPage(page: 1, limit: 100)
        XCTAssertEqual(page.items.count, 1)
        XCTAssertEqual(clock.sleeps, [7])
    }

    func test429WithoutRetryAfterBacksOff() async throws {
        let clock = TestClock()
        MockURLProtocol.reset([
            try Fixture.status(429, "error_slow_down"),
            try Fixture.status(429, "error_slow_down"),
            try Fixture.ok("downloads_page2"),
        ])
        let client = makeClient(store: signedInStore(clock), clock: clock)
        _ = try await client.downloadsPage(page: 1, limit: 100)
        XCTAssertEqual(clock.sleeps, [2, 4])
    }

    func test429GivesUpAfterMaxRetries() async throws {
        let clock = TestClock()
        MockURLProtocol.reset(try (0..<5).map { _ in try Fixture.status(429, "error_slow_down") })
        let client = makeClient(store: signedInStore(clock), clock: clock)
        do {
            _ = try await client.downloadsPage(page: 1, limit: 100)
            XCTFail("expected a throw")
        } catch let error as RDError {
            XCTAssertEqual(error, .rateLimited)
        }
        XCTAssertEqual(clock.sleeps, [2, 4, 8, 16])
        XCTAssertEqual(MockURLProtocol.requests.count, 5)
    }

    func testSpacingKeepsUnderTheMinuteLimit() async throws {
        let clock = TestClock()
        MockURLProtocol.reset([try Fixture.ok("downloads_page2"), try Fixture.ok("downloads_page2")])
        let client = makeClient(store: signedInStore(clock), clock: clock, spacing: 0.3)
        _ = try await client.downloadsPage(page: 1, limit: 100)
        _ = try await client.downloadsPage(page: 2, limit: 100)
        XCTAssertEqual(clock.sleeps.count, 1)
        XCTAssertEqual(clock.sleeps[0], 0.3, accuracy: 0.0001)
    }
}

final class RDListToleranceTests: XCTestCase {
    private func signedIn(_ clock: TestClock) -> MemoryCredentialStore {
        MemoryCredentialStore(RDCredentials(clientId: "C", clientSecret: "S", accessToken: "A",
                                            refreshToken: "R", expiresAt: clock.now.addingTimeInterval(36_000)))
    }

    func testBadRowsAreDroppedNotFatal() async throws {
        let clock = TestClock()
        MockURLProtocol.reset([try Fixture.ok("downloads_mixed")])
        let client = makeClient(store: signedIn(clock), clock: clock)
        let page = try await client.downloadsPage(page: 1, limit: 100)
        XCTAssertEqual(page.rawCount, 6)
        XCTAssertEqual(page.items.map(\.id), ["MIXED01", "MIXED05"])
    }

    func testVideoTestUsesMimeTypeThenExtension() {
        func row(_ name: String, _ mime: String?) -> RDDownload {
            RDDownload(id: name, filename: name, mimeType: mime, filesize: 1, link: nil, host: nil,
                       chunks: nil, download: "https://x/\(name)", streamable: nil, generated: nil)
        }
        XCTAssertTrue(row("a.bin", "video/mp4").isVideo)
        XCTAssertTrue(row("a.MKV", nil).isVideo)
        for ext in ["mkv", "mp4", "m4v", "mov", "ts", "m2ts", "avi", "webm"] {
            XCTAssertTrue(row("film.\(ext)", "application/octet-stream").isVideo, ext)
        }
        XCTAssertFalse(row("notes.txt", "text/plain").isVideo)
        XCTAssertFalse(row("archive.zip", nil).isVideo)
    }

    func testPagesArriveOneByOne() async throws {
        let clock = TestClock()
        MockURLProtocol.reset([
            try Fixture.ok("downloads_page1", headers: ["X-Total-Count": "3"]),
            try Fixture.ok("downloads_page2", headers: ["X-Total-Count": "3"]),
        ])
        let client = makeClient(store: signedIn(clock), clock: clock)
        let seen = PageLog()
        let all = try await client.allDownloads(limit: 2) { page in
            await seen.add(page.map(\.id), requestsSoFar: MockURLProtocol.requests.count)
        }
        let log = await seen.entries
        XCTAssertEqual(log.map(\.ids), [["FIXTUREID0001", "FIXTUREID0002"], ["FIXTUREID0003"]])
        // The first page was handed over before the second request went out.
        XCTAssertEqual(log.map(\.requests), [1, 2])
        XCTAssertEqual(all.count, 3)
    }

    func testPagingCountsDroppedRowsSoItDoesNotStopEarly() async throws {
        let clock = TestClock()
        MockURLProtocol.reset([
            try Fixture.ok("downloads_mixed", headers: ["X-Total-Count": "7"]),
            try Fixture.ok("downloads_page2", headers: ["X-Total-Count": "7"]),
        ])
        let client = makeClient(store: signedIn(clock), clock: clock)
        let all = try await client.allDownloads(limit: 6)
        XCTAssertEqual(all.map(\.id), ["MIXED01", "MIXED05", "FIXTUREID0003"])
    }
}

actor PageLog {
    struct Entry { let ids: [String]; let requests: Int }
    private(set) var entries: [Entry] = []
    func add(_ ids: [String], requestsSoFar: Int) { entries.append(Entry(ids: ids, requests: requestsSoFar)) }
}

final class RDPagingTests: XCTestCase {
    func testAllDownloadsWalksPagesUntilShortPage() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(RDCredentials(clientId: "C", clientSecret: "S", accessToken: "A",
                                                        refreshToken: "R", expiresAt: clock.now.addingTimeInterval(36_000)))
        MockURLProtocol.reset([
            try Fixture.ok("downloads_page1", headers: ["X-Total-Count": "3"]),
            try Fixture.ok("downloads_page2", headers: ["X-Total-Count": "3"]),
        ])
        let client = makeClient(store: store, clock: clock)
        let all = try await client.allDownloads(limit: 2)
        XCTAssertEqual(all.map(\.id), ["FIXTUREID0001", "FIXTUREID0002", "FIXTUREID0003"])
        let pages = MockURLProtocol.requests.compactMap {
            URLComponents(url: $0.url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "page" }?.value
        }
        XCTAssertEqual(pages, ["1", "2"])
        XCTAssertEqual(MockURLProtocol.requests[0].url.path, "/rest/1.0/downloads")
    }

    func testAllDownloadsStopsAtTotalCount() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(RDCredentials(clientId: "C", clientSecret: "S", accessToken: "A",
                                                        refreshToken: "R", expiresAt: clock.now.addingTimeInterval(36_000)))
        MockURLProtocol.reset([try Fixture.ok("downloads_page1", headers: ["X-Total-Count": "2"])])
        let client = makeClient(store: store, clock: clock)
        let all = try await client.allDownloads(limit: 2)
        XCTAssertEqual(all.count, 2)
        XCTAssertEqual(MockURLProtocol.requests.count, 1)
    }
}

@MainActor
final class FilesModelTests: XCTestCase {
    func testFailedReloadKeepsRowsAndRaisesTheMark() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(RDCredentials(clientId: "C", clientSecret: "S", accessToken: "A",
                                                        refreshToken: "R", expiresAt: clock.now.addingTimeInterval(36_000)))
        let client = makeClient(store: store, clock: clock)
        let model = FilesModel()

        MockURLProtocol.reset([try Fixture.ok("downloads_page2")])
        let first = await model.reload(client: client)
        XCTAssertTrue(first)
        XCTAssertEqual(model.files.map(\.id), ["FIXTUREID0003"])
        XCTAssertFalse(model.failed)

        MockURLProtocol.reset([try Fixture.status(503)])
        let second = await model.reload(client: client)
        XCTAssertTrue(second)
        XCTAssertEqual(model.files.map(\.id), ["FIXTUREID0003"])
        XCTAssertTrue(model.failed)
    }

    func testSignedOutReloadReportsFalse() async throws {
        let clock = TestClock()
        let store = MemoryCredentialStore(RDCredentials(clientId: "C", clientSecret: "S", accessToken: "A",
                                                        refreshToken: "R", expiresAt: clock.now.addingTimeInterval(10)))
        let client = makeClient(store: store, clock: clock)
        let model = FilesModel()
        MockURLProtocol.reset([try Fixture.status(401, "error_bad_token")])
        let ok = await model.reload(client: client)
        XCTAssertFalse(ok)
        XCTAssertNil(try store.load())
    }

    private func signedIn(_ clock: TestClock) -> MemoryCredentialStore {
        MemoryCredentialStore(RDCredentials(clientId: "C", clientSecret: "S", accessToken: "A",
                                            refreshToken: "R", expiresAt: clock.now.addingTimeInterval(36_000)))
    }

    func testRowSentTwiceShowsOnce() async throws {
        let clock = TestClock()
        let client = makeClient(store: signedIn(clock), clock: clock)
        let model = FilesModel()
        MockURLProtocol.reset([try Fixture.ok("downloads_page2")])
        _ = await model.reload(client: client)
        let row = try XCTUnwrap(model.files.first)
        model.receive([row, row], generation: 1)
        XCTAssertEqual(model.files.map(\.id), ["FIXTUREID0003"])
    }

    func testLoadedOnceTurnsTrueAfterAFailedFirstLoad() async throws {
        let clock = TestClock()
        let client = makeClient(store: signedIn(clock), clock: clock)
        let model = FilesModel()
        XCTAssertFalse(model.loadedOnce)
        MockURLProtocol.reset([try Fixture.status(503)])
        _ = await model.reload(client: client)
        XCTAssertTrue(model.loadedOnce)
        XCTAssertTrue(model.failed)
    }

    func testFooterHidesWhileARetryRunsOverAnEmptyList() async throws {
        let clock = TestClock()
        let client = makeClient(store: signedIn(clock), clock: clock)
        let model = FilesModel()
        MockURLProtocol.reset([try Fixture.status(503)])
        _ = await model.reload(client: client)
        XCTAssertTrue(model.showsFooter)
        model.loading = true
        XCTAssertFalse(model.showsFooter)
    }

    func testFailedRetryKeepsTheLoadThatGotFurther() async throws {
        let clock = TestClock()
        let client = makeClient(store: signedIn(clock), clock: clock)
        let model = FilesModel()
        MockURLProtocol.reset([try Fixture.status(503)])
        _ = await model.reload(client: client)
        // The retry gets one full page of 100 rows, then fails.
        let rows = (0..<100).map { #"{"id":"R\#($0)","filename":"f.mkv","filesize":1,"download":"https://x.invalid/\#($0)"}"# }
        MockURLProtocol.reset([
            .init(status: 200, body: Data("[\(rows.joined(separator: ","))]".utf8), headers: [:]),
            try Fixture.status(503),
        ])
        model.files = [try XCTUnwrap(try RDJSON.decoder().decode([RDDownload].self, from: Fixture.data("downloads_page2")).first)]
        _ = await model.reload(client: client)
        XCTAssertEqual(model.files.count, 100)
        XCTAssertTrue(model.failed)
    }

    func testReloadSwapsTheRowsOnceAtTheEnd() async throws {
        let clock = TestClock()
        let client = makeClient(store: signedIn(clock), clock: clock)
        let model = FilesModel()
        MockURLProtocol.reset([try Fixture.ok("downloads_page2")])
        _ = await model.reload(client: client)
        var shown: [[String]] = []
        let watch = model.$files.dropFirst().sink { shown.append($0.map(\.id)) }
        MockURLProtocol.reset([try Fixture.ok("downloads_page1", headers: ["X-Total-Count": "2"])])
        _ = await model.reload(client: client)
        watch.cancel()
        XCTAssertEqual(shown, [["FIXTUREID0001", "FIXTUREID0002"]])
    }
}
