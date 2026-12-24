import SwiftUI

/// How a machine is doing, in the only distinctions a person acts on.
nonisolated enum LiveLoad: Equatable, Sendable {
    case quiet, room, busy, shortOfMemory, unknown

    var isTrouble: Bool { self == .busy || self == .shortOfMemory }

    /// It takes more to become busy than to stay it, or a machine sitting at the
    /// line would change its mind at every reading.
    static func reading(percent: Double?, pressure: MemoryPressureLevel?, wasBusy: Bool) -> LiveLoad {
        if pressure == .warning || pressure == .critical { return .shortOfMemory }
        guard let percent, percent.isFinite else { return .unknown }
        if percent >= (wasBusy ? 60 : 75) { return .busy }
        return percent < 30 ? .quiet : .room
    }
}

/// What Live says: how busy the machines are, why, and nothing else until asked.
struct LiveNow {
    struct Machine: Identifiable {
        let host: LiveWorkHost
        let percent: Double?
        let load: LiveLoad
        let isOffline: Bool
        let usage: LiveUsage?
        var id: LiveWorkHost { host }

        /// The few things that explain a machine in trouble. Below a tenth of
        /// the machine nothing explains it, and naming the largest anyway would
        /// send a person after the wrong thing.
        var causes: [LiveUseRow] {
            guard load.isTrouble, let usage, usage.measuredAt != nil else { return [] }
            let rows = usage.all.filter {
                $0.use?.kind != .rest && $0.use?.kind != .system && ($0.share ?? 0) >= 10
            }
            return Array(rows.sorted { ($0.share ?? 0) > ($1.share ?? 0) }.prefix(3))
        }

        var phrase: String {
            if isOffline { return "Offline" }
            return switch load {
            case .quiet: "Quiet"
            case .room: "Has room"
            case .busy: "Busy"
            case .shortOfMemory: "Short of memory"
            case .unknown: "No reading yet"
            }
        }
    }

    let machines: [Machine]

    var troubled: [Machine] { machines.filter(\.load.isTrouble) }

    private var known: [Machine] { machines.filter { $0.load != .unknown } }
    private var unread: [Machine] { machines.filter { $0.load == .unknown } }
    private static func names(_ machines: [Machine]) -> String {
        machines.map(\.host.name).formatted(.list(type: .and, width: .standard))
    }

    private func usageShare(of machine: Machine) -> Double { machine.percent ?? machine.usage?.total ?? 0 }

    var headline: String {
        let clauses = troubled.map { "\($0.host.name) is \($0.load == .busy ? "busy" : "short of memory")" }
        if !clauses.isEmpty { return clauses.formatted(.list(type: .and, width: .standard)) }
        if known.isEmpty { return "Can’t reach the machines" }
        // Never vouch for a machine that has not answered.
        if !unread.isEmpty { return "Can’t tell how \(Self.names(unread)) \(unread.count == 1 ? "is" : "are") doing" }
        return known.allSatisfy { $0.load == .quiet } ? "Everything is quiet" : "Every machine has room"
    }

    var explanation: String {
        // With two in trouble, the reason has to say whose it is.
        guard troubled.count > 1, let first = troubled.first, !first.causes.isEmpty else { return reason }
        return "On \(first.host.name), \(reason)"
    }

    private var reason: String {
        if let machine = troubled.first {
            guard let cause = machine.causes.first else {
                return machine.usage?.measuredAt == nil
                    ? "Finding out what’s using it."
                    : "It’s many small things at once. Nothing stands out."
            }
            if machine.load == .shortOfMemory { return "\(cause.named) is holding \(cause.bytes.memorySize)." }
            if let activity = cause.activity { return "\(cause.named) is \(activity)." }
            // The largest of several is not the reason for them all.
            let share = cause.share ?? 0
            return share >= usageShare(of: machine) / 2
                ? "\(cause.named) is the main reason."
                : "\(cause.named) is using the most, at \(share.machineShare)."
        }
        if known.isEmpty { return "None of them has answered." }
        if !unread.isEmpty {
            return known.allSatisfy { $0.load == .quiet }
                ? "\(Self.names(known)) \(known.count == 1 ? "is" : "are") quiet."
                : "\(Self.names(known)) \(known.count == 1 ? "has" : "have") room."
        }
        let working = machines.reduce(0) { $0 + ($1.usage?.work.count { $0.session != nil } ?? 0) }
        return switch working {
        case 0: "No agents are working."
        case 1: "One agent is working, and using very little."
        default: "\(working) agents are working, and using very little."
        }
    }
}

extension LiveUseRow {
    /// A conversation's title is a name somebody chose, so it is quoted.
    var named: String { session == nil ? title : "“\(title)”" }

    /// What the busiest program inside it is for, in words that finish "is…".
    var activity: String? { use?.mostly.flatMap(Self.activity) }

    nonisolated static func activity(of program: String) -> String? {
        let name = program.lowercased()
        if name.hasPrefix("swift") || name.hasPrefix("xcodebuild") || name.hasPrefix("clang")
            || name == "ld" || name == "xcbbuildservice" || name.hasPrefix("swbbuild") { return "building Swift" }
        if name.hasPrefix("xctest") || name.contains("testing") { return "running tests" }
        if name.hasPrefix("rustc") || name.hasPrefix("cargo") { return "building Rust" }
        if name.hasPrefix("python") { return "running a Python script" }
        if name == "node" { return "running JavaScript" }
        if name.hasPrefix("ffmpeg") { return "converting video" }
        if name.hasPrefix("git") { return "working in Git" }
        return nil
    }

    /// The Apple toolchain is what pins work to a Mac.
    var needsMac: Bool { activity == "building Swift" || activity == "running tests" }
}

/// One time Little Herd weighed up where a check should run.
///
/// It does this when an agent starts work in a project it knows, before anybody
/// has asked for a check, and tells the agent. So it is advice, and it is worded
/// as advice: a suggestion is not a move.
struct LiveChoice: Equatable, Identifiable {
    struct Verdict: Equatable { let isPick: Bool; let reason: String }

    let id: String
    let at: Double
    let project: String
    let check: String
    let agent: String
    let source: LiveWorkHost
    let pick: LiveWorkHost?
    let verdicts: [LiveWorkHost: Verdict]

    /// The same question with the same answer.
    var repeats: String { "\(project)|\(check)|\(source.rawValue)|\(pick?.rawValue ?? "wait")" }
    /// Losers first, so the answer arrives last.
    var order: [LiveWorkHost] {
        LiveWorkHost.allCases.filter { $0 != pick } + (pick.map { [$0] } ?? [])
    }

    init?(_ event: LiveWork.Event) {
        guard event.job == nil, let target = event.target, let source = LiveWorkHost(rawValue: event.source),
              !["capacity", "known"].contains(event.project),
              ["unknown", "followed", "declined", "bypassed"].contains(event.choice) else { return nil }
        id = event.id
        at = event.at
        project = event.title
        check = switch event.lane {
        case "focused": "focused check"
        case "portable": "portable check"
        case "simulator": "simulator check"
        default: "full check"
        }
        agent = event.agent
        self.source = source
        let pick = LiveWorkHost(rawValue: target)
        self.pick = pick
        let portable = event.lane == "portable"
        verdicts = Dictionary(uniqueKeysWithValues: LiveWorkHost.allCases.map { host in
            if host == pick { return (host, Verdict(isPick: true, reason: "Ready, with the right tools")) }
            if portable, host != .linux { return (host, Verdict(isPick: false, reason: "This one is for Linux")) }
            if !portable, host == .linux { return (host, Verdict(isPick: false, reason: "Can’t build for the Mac")) }
            let reasons = event.waitReasons?[host.rawValue] ?? []
            return (host, Verdict(isPick: false, reason: Self.plain(reasons) ?? (pick == nil ? "Can’t take it now" : "Not chosen")))
        })
    }

    var headline: String { "Where should \(project)’s next \(check) run?" }

    var answer: String {
        pick.map { "\($0.name) suits \(project)’s next \(check)" } ?? "\(project)’s next \(check) should wait"
    }

    var consequence: String {
        pick == nil ? "Suggested to \(agent) on \(source.name)."
            : "Suggested to \(agent) on \(source.name). Nothing has moved."
    }

    /// The planner's reasons are written for its own log.
    nonisolated static func plain(_ reasons: [String]) -> String? {
        let words: [(String, String)] = [
            ("timeout", "Too busy to answer"), ("unreachable", "Can’t be reached"),
            ("stale or clock skew", "No recent reading"), ("need two recent samples", "No recent reading"),
            ("probe failed", "No recent reading"), ("invalid", "No recent reading"), ("warming up", "No recent reading"),
            ("memory pressure", "Short of memory"), ("recent swap outs", "Short of memory"),
            ("high normalized load", "Already busy"), ("low CPU idle", "Already busy"),
            ("no confirmed free slot", "Build slots are full"), ("two or more CI workers", "Busy with CI"),
            ("VM and CI overlap", "Busy with CI and a VM"), ("disk reserve", "Low on disk space"),
            ("simulator processes present", "A simulator is open"), ("tool inventory", "Tools not checked lately"),
            ("Mac build tools incomplete", "Missing build tools"), ("requires", "Different tool version"),
            ("choose a shared", "Different tool version"), ("missing", "Missing a tool"),
        ]
        return words.first { word in reasons.contains { $0.hasPrefix(word.0) } }?.1 ?? (reasons.isEmpty ? nil : "Not suitable")
    }

    /// The next choice worth showing. The planner answers the same question at
    /// every prompt, and watching it reach the same answer is not news.
    static func next(in events: [LiveWork.Event], now: Double, shown: [String: Double]) -> LiveChoice? {
        events.lazy.compactMap(LiveChoice.init).filter { choice in
            (0 ..< 60).contains(now - choice.at)
                && now - (shown[choice.repeats] ?? -.infinity) > 600
        }.max { $0.at < $1.at }
    }
}

/// Whether another machine could take a session, and what to say about it.
struct LiveMoveOption: Identifiable, Equatable {
    enum Fit: Equatable { case ready, needsSetup, no }

    let host: LiveWorkHost
    let machine: MachineID?
    let fit: Fit
    let reason: String
    var id: LiveWorkHost { host }

    struct Candidate { let host: LiveWorkHost; let machine: MachineID; let load: LiveLoad }

    static func options(
        for row: LiveUseRow, candidates: [Candidate], herd: [DestinationAccount], requiresApproval: Bool
    ) -> [LiveMoveOption] {
        guard let session = row.session else { return [] }
        let activity = MachineAgentActivity(provider: session.session.provider, sessions: [session.session])
        return LiveWorkHost.allCases.filter { $0 != row.host }.map { host in
            if host == .linux, row.needsMac {
                return LiveMoveOption(host: host, machine: nil, fit: .no, reason: "Can’t build for the Mac")
            }
            // One Mac can be watched through two accounts, and only one of them
            // may have the project.
            let options = candidates.filter { $0.host == host }.map { candidate -> LiveMoveOption in
                let eligibility = AgentDropEligibility.eligibility(
                    of: candidate.machine, carrying: activity, from: session.machine,
                    in: herd, requiresApproval: requiresApproval
                )
                let disposition = AgentDropEligibility.disposition(
                    of: candidate.machine, carrying: activity, from: session.machine,
                    in: herd, requiresApproval: requiresApproval
                )
                let fit: Fit = disposition == .ready ? .ready : disposition == .fixable ? .needsSetup : .no
                let said = reason(eligibility, load: candidate.load, provider: session.session.liveProviderName)
                let account = fit == .no ? nil
                    : AccountCrossing.between(session.session, and: candidate.machine, in: herd).shortNote
                return LiveMoveOption(host: host, machine: candidate.machine, fit: fit,
                                      reason: account.map { "\(said) · \($0)" } ?? said)
            }
            return options.first { $0.fit == .ready } ?? options.first { $0.fit == .needsSetup } ?? options.first
                ?? LiveMoveOption(host: host, machine: nil, fit: .no, reason: "Not set up in Little Herd")
        }
    }

    /// Why this session cannot go anywhere at all, whichever machine is asked.
    static func refusal(for session: MachineAgentSession, herd: [DestinationAccount]) -> String? {
        let report = herd.first { $0.machine == session.machine }?.report
        let inProject = session.session.workingDirectory.flatMap { report?.repository(containing: $0) } != nil
        switch TransferEligibility.verdict(for: session.session, hasRepository: inProject) {
        case .refused(let refusal): return TransferEligibility.explanation(for: refusal)
        case .ready, .afterItFinishes:
            return report?.installation(for: session.session.provider) == nil
                ? "\(session.session.liveProviderName) can’t be asked from here to write down where it got to." : nil
        }
    }

    private static func reason(_ eligibility: DestinationEligibility, load: LiveLoad, provider: String) -> String {
        switch eligibility {
        case .eligible:
            switch load {
            case .quiet, .room: "Has room and the project"
            case .busy: "Has the project, but it’s busy"
            case .shortOfMemory: "Has the project, but it’s short of memory"
            case .unknown: "Has the project"
            }
        case .noCheckout: "Needs a copy of the project first"
        case .noAgent: "Needs \(provider) installed"
        case .signedOut: "\(provider) is signed out there"
        case .excluded: "Not allowed to take work"
        case .unknown: "Hasn’t been checked yet"
        }
    }
}
