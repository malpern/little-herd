import Foundation
import Testing

@testable import LittleHerd

/// The watcher answering a phone.
@Suite("Herd server")
struct HerdServerTests {
    // MARK: - The wire

    /// A snapshot survives the trip through JSON unchanged, dates included.
    /// The phone decodes what the Mac encodes with the same two functions, so
    /// this is the one test that stands in for the phone.
    @Test
    func aSnapshotRoundTripsThroughJSON() throws {
        let snapshot = Self.snapshot()
        let data = try HerdWire.encoder().encode(snapshot)
        let decoded = try HerdWire.decoder().decode(HerdWire.Snapshot.self, from: data)
        #expect(decoded == snapshot)
        #expect(decoded.version == HerdWire.version)
    }

    /// The counts a phone shows at a glance come from the session states,
    /// and waiting is not active: a waiting session is blocked on a person
    /// and costs the machine nothing.
    @Test
    func sessionCountsTellActiveFromWaiting() {
        let machine = Self.snapshot().machines[0]
        #expect(machine.activeSessionCount == 1)
        #expect(machine.waitingSessionCount == 1)
    }

    // MARK: - Just enough HTTP

    @Test
    func aRequestIsReadOnceItsHeadersHaveEnded() {
        let partial = Data("GET /herd HTTP/1.1\r\nHost: x\r\n".utf8)
        #expect(HerdRequest.parse(partial) == nil)

        let whole = partial + Data("\r\n".utf8)
        let request = HerdRequest.parse(whole)
        #expect(request?.method == "GET")
        #expect(request?.path == "/herd")
        #expect(request?.headers == ["host": "x"])
    }

    /// A query string is not part of the path, and a lower-case method is
    /// still the method. Both are what a hand-typed `curl` produces.
    @Test
    func theQueryStringIsDroppedAndTheMethodNormalised() {
        let request = HerdRequest.parse(Data("get /herd?t=1 HTTP/1.1\r\n\r\n".utf8))
        #expect(request == HerdRequest(method: "GET", path: "/herd"))
    }

    /// A code as a person types it — lower case, with the dash, a space —
    /// matches the one the Mac made, and `0`/`O` can never be confused
    /// because neither is in the alphabet.
    @Test
    func aPairingCodeIsForgivingToType() {
        let code = HerdWire.Pairing.generate()
        #expect(code.count == 8)
        #expect(!code.contains(where: { "01OI".contains($0) }))
        let typed = HerdWire.Pairing.display(code).lowercased() + " "
        #expect(HerdWire.Pairing.accepts("Bearer " + typed, code: code))
        #expect(HerdWire.Pairing.accepts(typed, code: code))
        #expect(!HerdWire.Pairing.accepts("Bearer " + String(code.dropLast()), code: code))
        #expect(!HerdWire.Pairing.accepts(nil, code: code))
        // An empty code must not match an empty header: a Mac with no code
        // is a Mac that admits nobody, not everybody.
        #expect(!HerdWire.Pairing.accepts("Bearer ", code: ""))
    }

    @Test
    func headersAreReadCaseInsensitively() {
        let request = HerdRequest.parse(Data(
            "GET /herd HTTP/1.1\r\nHost: x\r\nAUTHORIZATION:  Bearer abcd-efgh \r\n\r\n".utf8
        ))
        #expect(request?.headers["authorization"] == "Bearer abcd-efgh")
    }

    /// Without the code, the herd is not served — and the refusal says where
    /// the code is, because a 401 with no explanation reads as a broken app.
    @Test
    func theHerdNeedsTheCodeAndHealthDoesNot() async {
        let withoutCode = await HerdServer.response(
            for: HerdRequest(method: "GET", path: "/herd"),
            pairingCode: "ABCDEFGH",
            snapshot: { Self.snapshot() }
        )
        let text = String(decoding: withoutCode, as: UTF8.self)
        #expect(text.hasPrefix("HTTP/1.1 401"))
        #expect(text.contains("settings"))

        let wrongCode = await HerdServer.response(
            for: HerdRequest(method: "GET", path: "/herd", headers: ["authorization": "Bearer NOPE"]),
            pairingCode: "ABCDEFGH",
            snapshot: { Self.snapshot() }
        )
        #expect(String(decoding: wrongCode, as: UTF8.self).hasPrefix("HTTP/1.1 401"))

        let health = await HerdServer.response(
            for: HerdRequest(method: "GET", path: "/health"),
            pairingCode: "ABCDEFGH",
            snapshot: { Self.snapshot() }
        )
        #expect(String(decoding: health, as: UTF8.self).hasPrefix("HTTP/1.1 200"))
    }

    @Test
    func theHerdIsServedAsJSONAndEverythingElseIsRefused() async throws {
        let herd = await HerdServer.response(
            for: HerdRequest(method: "GET", path: "/herd", headers: ["authorization": "Bearer abcd-efgh"], isPrivateTransport: true),
            pairingCode: "ABCDEFGH",
            snapshot: { Self.snapshot() }
        )
        let text = String(decoding: herd, as: UTF8.self)
        #expect(text.hasPrefix("HTTP/1.1 200 OK\r\n"))
        #expect(text.contains("Content-Type: application/json"))
        let body = try #require(text.components(separatedBy: "\r\n\r\n").last)
        let decoded = try HerdWire.decoder().decode(
            HerdWire.Snapshot.self,
            from: Data(body.utf8)
        )
        #expect(decoded.machines.map(\.name) == ["Mac mini", "Linux"])

        let missing = await HerdServer.response(
            for: HerdRequest(method: "GET", path: "/anything"),
            pairingCode: "ABCDEFGH",
            snapshot: { Self.snapshot() }
        )
        #expect(String(decoding: missing, as: UTF8.self).hasPrefix("HTTP/1.1 404"))

        // Reads only. There is no write to refuse yet, and this is what keeps
        // it that way until a pairing step exists.
        let write = await HerdServer.response(
            for: HerdRequest(method: "POST", path: "/herd"),
            pairingCode: "ABCDEFGH",
            snapshot: { Self.snapshot() }
        )
        #expect(String(decoding: write, as: UTF8.self).hasPrefix("HTTP/1.1 405"))
    }

    /// The whole path, through a real socket: start on any free port, fetch
    /// with the same client the phone uses, decode. Anything the parser or
    /// the framing gets wrong shows up here as a hang or a decode failure.
    ///
    /// **Advertising is deliberately not asserted.** Under the test host
    /// macOS refuses the Bonjour registration (`-65555 NoAuth`, the Local
    /// Network privacy gate), and the first build of the server let that
    /// refusal take the port down with it — which is exactly what this test
    /// caught. The port must serve whether or not the network was told.
    @Test
    func aRealClientCanFetchTheHerd() async throws {
        let server = await HerdServer(watcherName: "Test Mac", pairingCode: "ABCDEFGH") {
            Self.snapshot()
        }
        await server.start(port: 0)
        let port = try await Self.waitForPort(server)
        let url = try #require(URL(string: "http://127.0.0.1:\(port)/herd"))
        var request = URLRequest(url: url)
        request.setValue("Bearer abcd-efgh", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        let decoded = try HerdWire.decoder().decode(HerdWire.Snapshot.self, from: data)
        // The body is whatever the provider said, byte for byte through the
        // socket; the name given to the server is only what Bonjour announces.
        #expect(decoded == Self.snapshot())
        #expect(await server.requestsAnswered == 1)

        await server.stop()
    }

    @MainActor @Test
    func labReadUsesPairedAccessAndKeepsTheHerdReadIndependent() async throws {
        let sample = LabSnapshot(
            version: 1, at: 123, lanes: [.init(provider: "parallels", limit: 2, occupied: 1)],
            guests: [], waiting: [], admitting: [],
            health: .init(diskFreeGiB: 567, diskReserveGiB: 100, overdue: 0,
                          cleanupFailed: 0, parallelsSession: true)
        )
        var reads = 0
        let lab: HerdServer.LabProvider = { reads += 1; return sample }
        let placeholder = HerdWire.Signing.signatureHeader.lowercased()
        let writes = HerdWrites(
            pair: { _ in throw CocoaError(.featureUnsupported) },
            verify: { request in
                request.headers[placeholder] == "verified fixture" ? .accepted(deviceID: "fixture") : .refused("bad signature")
            },
            move: { _ in fatalError("A lab read must not move anything") },
            registerPush: { _, _ in fatalError("A lab read must not register push") }
        )
        func request(_ path: String, _ signature: String? = nil, method: String = "GET") async -> String {
            var headers = ["authorization": "Bearer ABCDEFGH"]
            headers[placeholder] = signature
            let data = await HerdServer.response(
                for: HerdRequest(method: method, path: path, headers: headers, isPrivateTransport: true),
                pairingCode: "ABCDEFGH", snapshot: Self.snapshot, writes: writes, lab: lab
            )
            return String(decoding: data, as: UTF8.self)
        }

        #expect(await request("/vm-lab").hasPrefix("HTTP/1.1 403"))
        #expect(await request("/vm-lab", "invalid").hasPrefix("HTTP/1.1 403"))
        #expect(await request("/vm-lab", "verified fixture", method: "POST").hasPrefix("HTTP/1.1 404"))
        #expect(await request("/herd", "verified fixture").hasPrefix("HTTP/1.1 200"))
        #expect(reads == 0)

        let response = await request("/vm-lab", "verified fixture")
        #expect(response.hasPrefix("HTTP/1.1 200"))
        let body = try #require(response.components(separatedBy: "\r\n\r\n").last)
        #expect(try HerdWire.decoder().decode(LabSnapshot.self, from: Data(body.utf8)) == sample)
        #expect(reads == 1)
    }

    @Test @MainActor
    func workActivityRequiresAPairedPhoneBeforeReadingTheFeed() async throws {
        var reads = 0
        let sample = WorkActivitySnapshot(version: 1, at: 1234, unavailable: [], checks: [])
        let writes = HerdWrites(
            pair: { _ in throw CocoaError(.fileReadNoPermission) },
            verify: { request in
                request.headers[HerdWire.Signing.signatureHeader.lowercased()] == "verified fixture"
                    ? .accepted(deviceID: "fixture") : .refused("invalid signature")
            },
            move: { _ in fatalError("Reading activity must not move anything") },
            registerPush: { _, _ in }
        )
        func request(_ signature: String?, method: String = "GET", available: Bool = true) async -> String {
            var headers = ["authorization": "Bearer ABCDEFGH"]
            if let signature { headers[HerdWire.Signing.signatureHeader.lowercased()] = signature }
            let provider: HerdServer.ActivityProvider = {
                reads += 1
                return available ? sample : nil
            }
            let data = await HerdServer.response(
                for: HerdRequest(method: method, path: WorkActivitySnapshot.path, headers: headers),
                pairingCode: "ABCDEFGH", snapshot: { Self.snapshot() }, writes: writes, activity: provider
            )
            return String(decoding: data, as: UTF8.self)
        }
        #expect(await request(nil).hasPrefix("HTTP/1.1 403"))
        #expect(await request("forged").hasPrefix("HTTP/1.1 403"))
        #expect(await request("verified fixture", method: "POST").hasPrefix("HTTP/1.1 404"))
        #expect(reads == 0)

        let accepted = await request("verified fixture")
        #expect(accepted.hasPrefix("HTTP/1.1 200"))
        let json = try #require(accepted.components(separatedBy: "\r\n\r\n").last)
        #expect(try HerdWire.decoder().decode(WorkActivitySnapshot.self, from: Data(json.utf8)) == sample)
        #expect(await request("verified fixture", available: false).hasPrefix("HTTP/1.1 503"))
        #expect(reads == 2)
    }

    // MARK: - Fixtures

    @MainActor
    private static func waitForPort(_ server: HerdServer) async throws -> UInt16 {
        for _ in 0..<200 {
            if let port = server.port, server.isListening { return port }
            try await Task.sleep(for: .milliseconds(10))
        }
        throw HerdServerTestError.neverListened(server.lastError ?? "no error reported")
    }

    private enum HerdServerTestError: Error {
        case neverListened(String)
    }

    private static func snapshot() -> HerdWire.Snapshot {
        let now = Date(timeIntervalSince1970: 1_758_900_000)
        return HerdWire.Snapshot(
            watcher: "Micah’s MacBook Air",
            generatedAt: now,
            machines: [
                HerdWire.Machine(
                    id: "macMini",
                    name: "Mac mini",
                    shortName: "Mini",
                    avatar: "calf-mini",
                    platform: "macOS",
                    isStorage: false,
                    isWatcher: false,
                    state: "live",
                    lastUpdated: now,
                    unavailability: nil,
                    cpuPercent: 41.5,
                    sustainedCPUPercent: 38,
                    memoryPressure: "normal",
                    memoryUsedBytes: 12e9,
                    memoryTotalBytes: 24e9,
                    diskUsedPercent: 81,
                    volumes: [
                        HerdWire.Volume(
                            id: "/",
                            name: "Macintosh HD",
                            usedBytes: 810e9,
                            totalBytes: 1000e9,
                            health: nil
                        ),
                    ],
                    sessions: [
                        HerdWire.Session(
                            id: "claude:0d5f1234-aaaa",
                            short: "0d5f1234",
                            provider: "claude",
                            state: "active",
                            title: "Teach the herd to hold its own backups",
                            updatedAt: now,
                            activity: "Editing MonitorModel.swift",
                            workingDirectory: "/Users/clawd/local-code/little-herd",
                            contextTokens: 120_000,
                            model: "claude-opus-5"
                        ),
                        HerdWire.Session(
                            id: "codex:9f00",
                            short: "9f00",
                            provider: "codex",
                            state: "waiting",
                            title: "emailtriage",
                            updatedAt: now,
                            activity: nil,
                            workingDirectory: nil,
                            contextTokens: nil,
                            model: nil
                        ),
                    ]
                ),
                HerdWire.Machine(
                    id: "linux",
                    name: "Linux",
                    shortName: "Linux",
                    avatar: "goat-rack",
                    platform: "linux",
                    isStorage: false,
                    isWatcher: false,
                    state: "offline",
                    lastUpdated: nil,
                    unavailability: "“linux” didn’t answer. Likely asleep or off the network.",
                    cpuPercent: nil,
                    sustainedCPUPercent: nil,
                    memoryPressure: nil,
                    memoryUsedBytes: nil,
                    memoryTotalBytes: nil,
                    diskUsedPercent: nil,
                    volumes: [],
                    sessions: []
                ),
            ]
        )
    }
}
