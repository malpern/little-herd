import Foundation
import Network
import os

/// The watcher, answering a phone.
///
/// **A listener, not a daemon.** Item 18 already defines a Mac whose job is to
/// notice the herd while nobody is looking; item 6 wanted a phone that could
/// see the herd without sampling it. Those are one job. The watcher is running
/// anyway, has the herd in memory anyway, and lives on the Mac that stays awake
/// anyway — so it serves what it already knows on a port, and advertises the
/// port on the local network so a phone can find it without being told. There
/// is no second process to keep alive and nothing to install.
///
/// **It serves the running model, not a fresh probe.** The command line
/// re-probes on every verb, and that was the right call for a tool meant to
/// work while the app is closed. A phone refreshing every few seconds is the
/// opposite case: a probe per request would `ssh` into every machine each time
/// somebody glanced at their phone, and the app has already sampled the herd
/// ten seconds ago. What the phone gets is what the dashboard would draw.
///
/// **Just enough HTTP.** A request line, headers up to the blank line, and a
/// response with a body. No keep-alive, no chunking, no TLS — one request per
/// connection, closed after the answer. Written by hand because the whole of it
/// is forty lines and the alternative is a dependency for the sake of `GET`.
/// It is not a web server and must not grow into one.
///
/// **The pairing code never crosses the home network.** The listener binds to
/// every interface on purpose: Bonjour finds it at home, and a tailnet address
/// reaches it from outside the house. But this is plain HTTP, so anything
/// carried on Wi-Fi can be read by another device on it. The code Settings
/// shows (`HerdWire.Pairing`) is therefore accepted only over Tailscale, which
/// is encrypted end to end, or from this Mac itself — for `/pair`, and for a
/// read by a phone that has not paired yet. Pairing gives the phone a key
/// that only it and this watcher hold, and every request after that,
/// reads included, is signed with it, so on the home network a paired phone
/// sends nothing another device could reuse. What a listener on the Wi-Fi
/// can still see is the herd itself, as the watcher sends it back.
///
/// `/health` answers anyone, because "is there a watcher here" is not a
/// secret and is how a phone tells a wrong code from a wrong address.
/// The server's own account of itself, for `log show --predicate 'subsystem ==
/// "com.malpern.LittleHerd"'`. Settings shows the same facts, but Settings is
/// on a screen, and a watcher is a Mac nobody is looking at.
nonisolated let herdServerLog = Logger(subsystem: "com.malpern.LittleHerd", category: "herd-server")

@MainActor
final class HerdServer {
    /// Where the snapshot comes from. Called on the main actor, once per
    /// request, because the model it reads is main-actor state.
    typealias SnapshotProvider = @MainActor () -> HerdWire.Snapshot
    typealias LabProvider = @MainActor () async -> LabSnapshot?
    typealias ActivityProvider = @MainActor () async -> WorkActivitySnapshot?

    private(set) var port: UInt16?
    private(set) var isListening = false
    private(set) var lastError: String?
    /// Whether the local network has been told. Separate from listening on
    /// purpose — see `HerdAdvertiser`.
    private(set) var isAdvertised = false
    private(set) var advertisingError: String?
    /// How many requests have been answered since start. Shown in Settings so
    /// a person can see the phone actually reached this Mac, which is the one
    /// thing a green switch cannot say.
    private(set) var requestsAnswered = 0

    private var listener: NWListener?
    private var advertiser: HerdAdvertiser?
    private let queue = DispatchQueue(label: "com.malpern.LittleHerd.herd-server")
    private let provider: SnapshotProvider
    private let watcherName: String
    /// What a request must carry to read the herd. Settable, so a new code
    /// takes effect without restarting the listener.
    var pairingCode: String
    /// What a paired phone may ask of this watcher. Nil keeps it read-only.
    var writes: HerdWrites?
    var labProvider: LabProvider?
    var activityProvider: ActivityProvider?

    init(watcherName: String, pairingCode: String, provider: @escaping SnapshotProvider) {
        self.watcherName = watcherName
        self.pairingCode = pairingCode
        self.provider = provider
    }

    /// Starts listening on `port`, or on the default. `0` asks the system for
    /// any free port, which is how the tests avoid colliding with a running app.
    func start(port requested: UInt16 = HerdWire.defaultPort) {
        guard listener == nil else { return }
        lastError = nil
        do {
            let parameters = NWParameters.tcp
            parameters.allowLocalEndpointReuse = true
            let listener = try NWListener(
                using: parameters,
                on: NWEndpoint.Port(rawValue: requested) ?? .any
            )
            listener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    self?.listenerStateChanged(state, listener: listener)
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor [weak self] in
                    self?.accept(connection)
                }
            }
            self.listener = listener
            listener.start(queue: queue)
        } catch {
            lastError = String(describing: error)
        }
    }

    func stop() {
        advertiser?.stop()
        advertiser = nil
        isAdvertised = false
        listener?.cancel()
        listener = nil
        isListening = false
        port = nil
    }

    private func listenerStateChanged(_ state: NWListener.State, listener: NWListener) {
        switch state {
        case .ready:
            isListening = true
            port = listener.port?.rawValue
            herdServerLog.notice("listening on port \(self.port ?? 0)")
            if let port, advertiser == nil {
                let advertiser = HerdAdvertiser(name: watcherName, port: port)
                advertiser.onChange = { [weak self] published, error in
                    self?.isAdvertised = published
                    self?.advertisingError = error
                }
                self.advertiser = advertiser
                advertiser.start()
            }
        case let .failed(error):
            isListening = false
            lastError = String(describing: error)
            herdServerLog.error("listener failed: \(String(describing: error))")
            listener.cancel()
            if self.listener === listener { self.listener = nil }
        case .cancelled:
            isListening = false
        default:
            break
        }
    }

    private func accept(_ connection: NWConnection) {
        let reader = HerdRequestReader()
        connection.stateUpdateHandler = { state in
            if case .failed = state { connection.cancel() }
        }
        connection.start(queue: queue)
        receive(on: connection, into: reader)
    }

    /// Reads until the headers and any body have arrived, then answers.
    private func receive(on connection: NWConnection, into reader: HerdRequestReader) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) {
            [weak self] data, _, isComplete, error in
            Task { @MainActor [weak self] in
                guard let self else { connection.cancel(); return }
                if let data { reader.append(data) }
                if var request = reader.request {
                    request.isPrivateTransport = HerdTransport.isPrivate(connection.endpoint)
                    request.isLoopback = HerdTransport.isLoopback(connection.endpoint)
                    self.respond(to: request, on: connection)
                } else if error != nil || isComplete || reader.isOversized {
                    connection.cancel()
                } else {
                    self.receive(on: connection, into: reader)
                }
            }
        }
    }

    private func respond(to request: HerdRequest, on connection: NWConnection) {
        requestsAnswered += 1
        Task { [pairingCode, provider, writes, labProvider, activityProvider] in
            let response = await HerdServer.response(
                for: request,
                pairingCode: pairingCode,
                snapshot: provider,
                writes: writes,
                lab: labProvider,
                activity: activityProvider
            )
            connection.send(content: response, completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    /// The answer to a request, as bytes. Static and pure so it can be tested
    /// without a socket.
    static func response(
        for request: HerdRequest,
        pairingCode: String,
        snapshot: SnapshotProvider,
        writes: HerdWrites? = nil,
        lab: LabProvider? = nil,
        activity: ActivityProvider? = nil
    ) async -> Data {
        if request.method == "POST" {
            return await write(request, pairingCode: pairingCode, writes: writes)
        }
        switch (request.method, request.path) {
        case ("GET", "/herd"), ("GET", "/herd.json"):
            let signed = request.headers[HerdWire.Signing.signatureHeader.lowercased()] != nil
            if signed {
                guard let writes else { return text("403 Forbidden", "this watcher has no paired phones\n") }
                if case .refused(let why) = writes.verify(request) {
                    return text("403 Forbidden", why + "\n")
                }
            } else {
                guard Self.acceptsCode(request, pairingCode: pairingCode) else {
                    return http(
                        status: "401 Unauthorized",
                        contentType: "text/plain; charset=utf-8",
                        body: Data("pairing code required; it is in Little Herd's settings on this Mac\n".utf8)
                    )
                }
                guard request.isPrivateTransport else { return Self.overTailscaleOnly }
            }
            let body = (try? HerdWire.encoder().encode(snapshot())) ?? Data()
            return http(status: "200 OK", contentType: "application/json", body: body)
        case ("GET", "/vm-lab"):
            guard let lab else { return text("404 Not Found", "VM Lab is unavailable on this watcher\n") }
            guard let writes, request.headers[HerdWire.Signing.signatureHeader.lowercased()] != nil,
                  case .accepted = writes.verify(request)
            else { return text("403 Forbidden", "paired phone required\n") }
            guard let reading = await lab() else {
                return text("503 Service Unavailable", "VM Lab is unavailable\n")
            }
            return json(reading)
        case ("GET", WorkActivitySnapshot.path):
            guard let activity else { return text("404 Not Found", "Activity is unavailable on this watcher\n") }
            guard let writes, request.headers[HerdWire.Signing.signatureHeader.lowercased()] != nil else {
                return text("403 Forbidden", "paired phone required\n")
            }
            if case .refused(let why) = writes.verify(request) {
                return text("403 Forbidden", why + "\n")
            }
            guard let reading = await activity() else {
                return text("503 Service Unavailable", "Activity is temporarily unavailable\n")
            }
            return json(reading)
        case ("GET", "/"), ("GET", "/health"):
            return http(
                status: "200 OK",
                contentType: "text/plain; charset=utf-8",
                body: Data("little-herd watcher\n".utf8)
            )
        case ("GET", _):
            return http(
                status: "404 Not Found",
                contentType: "text/plain; charset=utf-8",
                body: Data("no such path; try /herd\n".utf8)
            )
        default:
            return http(
                status: "405 Method Not Allowed",
                contentType: "text/plain; charset=utf-8",
                body: Data("reads only\n".utf8)
            )
        }
    }

    /// The three writes. `/pair` is the only one the pairing code alone
    /// admits; everything after it must be signed with the key it produced.
    private static func write(
        _ request: HerdRequest,
        pairingCode: String,
        writes: HerdWrites?
    ) async -> Data {
        guard let writes else {
            return text("405 Method Not Allowed", "reads only\n")
        }
        let decoder = HerdWire.decoder()
        if request.path == "/pair" {
            guard acceptsCode(request, pairingCode: pairingCode) else {
                return text("401 Unauthorized", "pairing code required\n")
            }
            guard request.isPrivateTransport else { return overTailscaleOnly }
            guard let pair = try? decoder.decode(HerdWire.PairRequest.self, from: request.body),
                  let answer = try? writes.pair(pair)
            else { return text("400 Bad Request", "could not pair\n") }
            return json(answer)
        }

        let deviceID: String
        if request.path == "/move", request.isLoopback, acceptsCode(request, pairingCode: pairingCode) {
            // **This Mac's own command line**, so a move started by automation
            // runs in the app and shows in its window and on the phone like any
            // other (Micah, 15 November). Loopback and the pairing code only:
            // anything that can read the code here could already run
            // `little-herd move --yes` itself, so this admits nothing new.
            deviceID = "this Mac's command line"
        } else {
            switch writes.verify(request) {
            case .accepted(let id): deviceID = id
            case .refused(let why): return text("403 Forbidden", why + "\n")
            }
        }

        switch request.path {
        case "/move":
            guard let move = try? decoder.decode(HerdWire.MoveRequest.self, from: request.body) else {
                return text("400 Bad Request", "not a move\n")
            }
            herdServerLog.info("move \(move.session, privacy: .public) \(move.from, privacy: .public)→\(move.to, privacy: .public) dryRun=\(move.dryRun) by \(deviceID, privacy: .public)")
            return json(await writes.move(move))
        case "/push":
            guard let registration = try? decoder.decode(HerdWire.PushRegistration.self, from: request.body),
                  registration.isValid
            else {
                return text("400 Bad Request", "not a registration\n")
            }
            writes.registerPush(registration, deviceID)
            return text("200 OK", "registered\n")
        default:
            return text("404 Not Found", "no such write\n")
        }
    }

    private static func acceptsCode(_ request: HerdRequest, pairingCode: String) -> Bool {
        HerdWire.Pairing.accepts(request.headers[HerdWire.Pairing.headerName.lowercased()], code: pairingCode)
    }

    /// The phone says this in so many words, because the fix is on the phone.
    private static let overTailscaleOnly = text(
        "403 Forbidden",
        "pair over Tailscale: the pairing code is not accepted on the local network\n"
    )

    private static func text(_ status: String, _ body: String) -> Data {
        http(status: status, contentType: "text/plain; charset=utf-8", body: Data(body.utf8))
    }

    private static func json(_ value: some Encodable) -> Data {
        let body = (try? HerdWire.encoder().encode(value)) ?? Data()
        return http(status: "200 OK", contentType: "application/json", body: body)
    }

    private static func http(status: String, contentType: String, body: Data) -> Data {
        var head = "HTTP/1.1 \(status)\r\n"
        head += "Content-Type: \(contentType)\r\n"
        head += "Content-Length: \(body.count)\r\n"
        head += "Cache-Control: no-store\r\n"
        head += "Connection: close\r\n"
        head += "Server: little-herd/\(HerdWire.version)\r\n"
        head += "\r\n"
        return Data(head.utf8) + body
    }
}

/// What a paired phone may ask, as closures so the server stays testable
/// without a model behind it.
@MainActor
struct HerdWrites {
    let pair: (HerdWire.PairRequest) throws -> HerdWire.PairResponse
    let verify: (HerdRequest) -> HerdWriteGate.Verdict
    let move: (HerdWire.MoveRequest) async -> HerdWire.MoveResponse
    let registerPush: (HerdWire.PushRegistration, String) -> Void
}

/// The things about a request worth knowing.
nonisolated struct HerdRequest: Equatable, Sendable {
    let method: String
    /// The path with any query string removed.
    let path: String
    /// Header names lower-cased, values trimmed.
    var headers: [String: String] = [:]
    /// Exactly `Content-Length` bytes, for the writes that carry one.
    var body = Data()
    /// Whether it arrived over Tailscale or from this Mac — the only ways the
    /// pairing code may travel. Set by the server from the connection, never
    /// from anything the request says about itself.
    var isPrivateTransport = false
    /// Whether it came from this Mac itself. Set by the server from the
    /// connection, like `isPrivateTransport`.
    var isLoopback = false

    /// Parses a request from its bytes, or nothing if the headers have not all
    /// arrived yet.
    static func parse(_ data: Data) -> HerdRequest? {
        guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        let head = String(decoding: data[..<headerEnd.lowerBound], as: UTF8.self)
        var lines = head.components(separatedBy: "\r\n")
        guard !lines.isEmpty else { return nil }
        let requestLine = lines.removeFirst()
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else {
            return HerdRequest(method: "", path: "")
        }
        let target = parts[1].split(separator: "?", maxSplits: 1).first.map(String.init) ?? "/"
        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[name] = value
        }
        // Wait for the whole body before answering: a write read half-way
        // would be signed over bytes it never saw.
        let length = headers["content-length"].flatMap(Int.init) ?? 0
        let bodyStart = headerEnd.upperBound
        guard data.count - bodyStart >= length else { return nil }
        let body = data.subdata(in: bodyStart ..< bodyStart + length)
        return HerdRequest(
            method: String(parts[0]).uppercased(),
            path: target,
            headers: headers,
            body: body
        )
    }
}

/// Which connections may carry the pairing code.
///
/// Tailscale addresses are WireGuard end to end: 100.64.0.0/10 and
/// fd7a:115c:a1e0::/48. A device on the Wi-Fi that claims one as its source
/// cannot finish the handshake, because this Mac routes replies to those
/// addresses into the tunnel, not back onto the Wi-Fi.
nonisolated enum HerdTransport {
    static func isPrivate(_ endpoint: NWEndpoint) -> Bool {
        guard case .hostPort(let host, _) = endpoint else { return false }
        switch host {
        case .ipv4(let address):
            return isPrivate(ipv4: Array(address.rawValue))
        case .ipv6(let address):
            let bytes = Array(address.rawValue)
            guard bytes.count == 16 else { return false }
            if address == .loopback { return true }
            if bytes[0..<10].allSatisfy({ $0 == 0 }), bytes[10] == 0xFF, bytes[11] == 0xFF {
                return isPrivate(ipv4: Array(bytes[12...]))
            }
            return bytes[0..<6] == [0xFD, 0x7A, 0x11, 0x5C, 0xA1, 0xE0]
        default:
            return false
        }
    }

    static func isLoopback(_ endpoint: NWEndpoint) -> Bool {
        guard case .hostPort(let host, _) = endpoint else { return false }
        switch host {
        case .ipv4(let address): return address.rawValue.first == 127
        case .ipv6(let address):
            let bytes = Array(address.rawValue)
            if address == .loopback { return true }
            return bytes.count == 16 && bytes[0..<10].allSatisfy { $0 == 0 }
                && bytes[10] == 0xFF && bytes[11] == 0xFF && bytes[12] == 127
        default: return false
        }
    }

    static func isPrivate(ipv4 bytes: [UInt8]) -> Bool {
        guard bytes.count == 4 else { return false }
        return bytes[0] == 127 || (bytes[0] == 100 && (64...127).contains(bytes[1]))
    }
}

/// Accumulates one connection's bytes until a request can be read from them.
@MainActor
final class HerdRequestReader {
    private var buffer = Data()
    private static let limit = 16384

    func append(_ data: Data) { buffer.append(data) }

    var request: HerdRequest? { HerdRequest.parse(buffer) }

    /// Headers that never end are not a request; close rather than buffer
    /// forever.
    var isOversized: Bool { buffer.count > Self.limit }
}

/// Tells the local network where the watcher is.
///
/// **Kept apart from the listener, because the two fail differently.** The
/// first build attached the Bonjour service to the `NWListener`, and when
/// registration was refused — `-65555 NoAuth`, the Local Network privacy gate
/// — the listener failed with it and the port went away. That is the wrong
/// coupling: a phone reaching a watcher by a Tailscale name never needed
/// Bonjour, and a refused announcement should cost only the announcement.
/// Now the port stays up and Settings says the herd was not advertised.
///
/// `NetService` rather than `DNSServiceRegister` because discovery in this
/// app already runs on `NetServiceBrowser`; the two are the same age and the
/// same API family, and a second way of talking to mDNSResponder is one more
/// thing to keep in step.
@MainActor
final class HerdAdvertiser: NSObject, NetServiceDelegate {
    private let service: NetService
    /// Published or not, and why not.
    var onChange: ((Bool, String?) -> Void)?

    init(name: String, port: UInt16) {
        service = NetService(
            domain: "local.",
            type: HerdWire.serviceType + ".",
            name: name,
            port: Int32(port)
        )
        super.init()
        service.setTXTRecord(NetService.data(fromTXTRecord: [
            "v": Data(String(HerdWire.version).utf8),
        ]))
        service.delegate = self
    }

    func start() {
        herdServerLog.notice("announcing \(self.service.name, privacy: .public) on port \(self.service.port)")
        service.publish()
    }

    func stop() {
        service.stop()
        service.delegate = nil
    }

    nonisolated func netServiceDidPublish(_ sender: NetService) {
        herdServerLog.notice("announced \(sender.name, privacy: .public) as \(sender.type, privacy: .public) on port \(sender.port)")
        Task { @MainActor in self.onChange?(true, nil) }
    }

    nonisolated func netService(
        _ sender: NetService,
        didNotPublish errorDict: [String: NSNumber]
    ) {
        let code = errorDict[NetService.errorCode]?.intValue ?? 0
        herdServerLog.error("announcement refused: \(errorDict, privacy: .public)")
        let reason = code == -65555
            ? "macOS refused to announce it on the local network (-65555). "
                + "Allow Little Herd under Privacy & Security › Local Network."
            : "Bonjour error \(code)"
        Task { @MainActor in self.onChange?(false, reason) }
    }
}
