import SwiftUI

nonisolated enum LiveWorkHost: String, CaseIterable, Identifiable, Sendable {
    case air, mini, linux

    var id: Self { self }

    init?(machineName: String) {
        let host = machineName.lowercased().split(separator: ".").first ?? ""
        let words = host.split { !$0.isLetter && !$0.isNumber }
        let compact = words.joined()
        switch compact {
        case "air", "macbookair": self = .air
        case "mini", "macmini": self = .mini
        case "linux": self = .linux
        default:
            guard compact.hasSuffix("macbookair") else { return nil }
            self = .air
        }
    }

    init?(configuration: MachineConfiguration) {
        // A relayed machine's hostname is the host its readings pass through.
        // The Pi says `mini` there, and Live once drew it as the Mini.
        let hostname = configuration.connection == .relay ? nil : configuration.hostname
        guard !configuration.isStorage,
              let host = [hostname, configuration.id.rawValue, configuration.name]
                  .lazy.compactMap({ $0 }).compactMap(Self.init(machineName:)).first,
              (host == .linux) == (configuration.platform == .linux)
        else { return nil }
        self = host
    }

    var name: String { self == .linux ? "Linux" : rawValue.capitalized }

    var avatar: HerdwareAvatar {
        switch self {
        case .air: .chickLaptop
        case .mini: .calfMini
        case .linux: .rabbitNUC
        }
    }
}

extension LiveWork.Event {
    /// Only a linked Herd job can establish a remote start here. Receipts
    /// matched by timing still belong to the recommendation's activity detail.
    var executionHost: LiveWorkHost? {
        guard job != nil, executed == true, let host else { return nil }
        return LiveWorkHost(rawValue: host)
    }

    var boardHost: LiveWorkHost? { executionHost ?? LiveWorkHost(rawValue: source) }

    func belongsOnMachineBoard(at sample: Double?) -> Bool {
        guard job != nil, let state else { return false }
        switch state {
        case "running", "starting", "queued", "reserved", "unknown":
            return true
        case "planned", "blocked", "failed", "refused":
            return sample.map { at >= $0 - 1_200 } ?? false
        default:
            return false
        }
    }

    var workingOnCheck: Bool { state == "running" || state == "starting" }

    func startedRemotely(since previous: Self) -> Bool {
        guard id == previous.id, state == "running",
              let executionHost, let origin = LiveWorkHost(rawValue: source)
        else { return false }
        return executionHost != origin && previous.boardHost == origin
            && previous.executionHost == nil
    }

    var isBoardCheck: Bool {
        job != nil || builds?.isEmpty == false
    }

    var boardCheckStatus: String {
        if let state {
            let status: String
            switch state {
            case "planned":
                status = "Waiting for approval"
            case "blocked":
                status = sourceBlocker == nil ? "On hold" : "Blocked"
            case "running":
                let destination = plannedDestination
                if phase == "verifying" {
                    status = "Verifying"
                } else {
                    status = executionHost != nil ? "Running" : destination.map { "Preparing on \($0)" } ?? "Preparing"
                }
            case "queued", "reserved", "starting":
                let destination = LiveWorkHost(rawValue: host ?? target ?? "")?.name
                let preposition = state == "starting" ? "on" : "for"
                status = destination.map { "\(state.capitalized) \(preposition) \($0)" } ?? state.capitalized
            case "unknown": status = "Start or result unconfirmed"
            default: status = state.capitalized
            }
            return hasBoardFailure && state != "failed" ? "\(status) · earlier failure" : status
        }
        if let builds, builds.count == 1, let result = builds.first {
            let outcome = result.outcome.capitalized
            if result.host != source, let machine = LiveWorkHost(rawValue: result.host) {
                return "\(outcome) on \(machine.name)"
            }
            return outcome
        }
        if let builds, builds.count > 1 {
            let failed = builds.count { $0.outcome == "failed" }
            let passed = builds.count { $0.outcome == "passed" }
            if failed == 0 { return "\(passed) passed" }
            if passed == 0 { return "\(failed) failed" }
            return "\(failed) failed · \(passed) passed"
        }
        if target == "wait" { return "Hold off" }
        if let destination = LiveWorkHost(rawValue: target ?? "") { return "\(destination.name) suggested" }
        return "Check unavailable"
    }
}

/// One check on Live, with one status in plain words.
struct LiveWorkRowModel: Identifiable {
    /// Declared in reading order: what needs a person, then what is moving,
    /// then what is standing by.
    enum Tone: Int { case attention, working, pending }

    let id: String
    /// The request Checks opens for this row.
    let job: String?
    let title, status, symbol, project: String
    let provider: AgentTaskProvider?
    let tone: Tone
    let context: String?

    var needsApproval: Bool { symbol == "hand.raised" }

    init(_ event: LiveWork.Event) {
        id = event.id
        job = event.job
        title = event.boardCheckTitle
        status = event.boardCheckStatus
        project = event.project
        provider = switch event.provider {
        case "claude": .claude
        case "codex": .codex
        default: nil
        }
        switch event.state {
        case "running", "starting":
            tone = .working
            symbol = "hammer"
        case "queued", "reserved":
            tone = .pending
            symbol = "clock"
        case "planned":
            tone = .attention
            symbol = "hand.raised"
        default:
            tone = .attention
            symbol = event.state == "failed" ? "xmark.circle" : "exclamationmark.circle"
        }
        context = event.routingReason ?? event.route
    }

    /// Checks somebody is waiting on. Advice is left out: a suggestion nobody
    /// has accepted is not work. What needs a person comes first, and names
    /// hold the order still inside that.
    static func checks(in events: [LiveWork.Event], sampledAt: Double?) -> [LiveWorkRowModel] {
        events.filter { $0.belongsOnMachineBoard(at: sampledAt) }.map(LiveWorkRowModel.init).sorted {
            if $0.tone != $1.tone { return $0.tone.rawValue < $1.tone.rawValue }
            let order = $0.title.localizedStandardCompare($1.title)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }
}

struct LiveProjectIcon: View {
    let project: String
    let size: CGFloat

    var body: some View {
        let name = project.lowercased().replacingOccurrences(of: " ", with: "-")
        Group {
            if name == "keypath" || name.hasPrefix("keypath-") {
                Image(nsImage: AgentProviderIcons.keyPath).resizable().scaledToFit()
            } else if name == "little-herd" || name.hasPrefix("little-herd-") {
                Image(nsImage: NSApp.applicationIconImage).resizable().scaledToFit()
            } else {
                Image(systemName: "folder").font(.system(size: size * 0.67)).foregroundStyle(.secondary)
            }
        }.frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
