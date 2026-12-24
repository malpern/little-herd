import Foundation

extension WorkActivitySnapshot {
    nonisolated init(feed: LiveWork) {
        version = Self.currentVersion
        at = feed.at
        unavailable = feed.missing
        let visible = feed.events.compactMap { Self.check($0, at: feed.at) }
        let recent = visible.filter { $0.status.isFinished }.sorted { $0.at > $1.at }
        checks = Array(visible.lazy.filter { !$0.status.isFinished }.prefix(32)) + Array(recent.prefix(8))
    }

    nonisolated private static func check(_ event: LiveWork.Event, at now: Double) -> Check? {
        guard let source = Host(rawValue: event.source), event.at.isFinite,
              event.project != "capacity", event.choice != "detected", event.choice != "handoff"
        else { return nil }
        let attempts = (event.builds ?? []).compactMap { build -> Attempt? in
            guard let host = Host(rawValue: build.host), ["passed", "failed"].contains(build.outcome) else { return nil }
            return Attempt(id: build.id, host: host, at: build.at, passed: build.outcome == "passed")
        }
        guard event.job != nil || !attempts.isEmpty || event.target != nil else { return nil }

        let host = event.host.flatMap(Host.init(rawValue:))
        let started = event.job != nil && event.executed == true ? host : nil
        let status = status(of: event, attempts: attempts, started: started != nil)
        if status.isFinished {
            guard event.at >= now - 86_400 else { return nil }
        } else if status == .suggested || status == .blocked || status == .planned {
            guard event.at >= now - 1_200 else { return nil }
        }
        let receiptHosts = Set(attempts.map(\.host))
        let observed = event.observation == "corroborated" || event.choice == "build"
            ? (receiptHosts.count == 1 ? receiptHosts.first : nil)
            : nil

        return Check(
            id: event.id, at: event.at, source: source, provider: event.provider,
            project: event.title, title: event.boardCheckTitle, status: status,
            suggested: event.target.flatMap(Host.init(rawValue:)), waitSuggested: event.target == "wait",
            planned: event.job != nil && started == nil && !status.isFinished ? host : nil,
            started: started, observed: observed, reason: event.routingReason ?? event.route ?? event.waitSummary,
            evidence: evidence(for: event, started: started, hasReceipts: !attempts.isEmpty),
            verifiedCount: status == .passed ? event.verifiedCount : nil,
            attempts: Array(attempts.suffix(8).reversed()),
            earlierFailure: status != .failed && attempts.contains { !$0.passed }
        )
    }

    nonisolated private static func status(of event: LiveWork.Event, attempts: [Attempt], started: Bool) -> Status {
        switch event.state {
        case "planned": .planned
        case "queued", "reserved": .queued
        case "starting", "preparing": .preparing
        case "running" where event.phase == "verifying" && started: .verifying
        case "running": started ? .running : .preparing
        case "blocked": .blocked
        case "unknown": .unconfirmed
        case "passed": .passed
        case "failed": .failed
        case "cancelled", "canceled", "expired", "refused": .stopped
        case "waiting": .waiting
        default:
            if let last = attempts.last { last.passed ? .passed : .failed }
            else { event.job == nil ? .suggested : .unconfirmed }
        }
    }

    nonisolated private static func evidence(for event: LiveWork.Event, started: Host?, hasReceipts: Bool) -> String? {
        if started != nil { return "Herd worker confirmed the start" }
        switch event.observation {
        case "corroborated": return "Build receipt matched by timing"
        case "mixed": return "Work was observed on more than one Mac"
        case "attempt": return "Command seen. Start unconfirmed."
        case "local": return "Local command observed"
        default: break
        }
        if hasReceipts { return "Build-slot receipt" }
        if event.choice == "followed" { return "Agent reported following. Start unconfirmed." }
        if event.choice == "declined" { return "Agent declined the suggestion" }
        if event.choice == "bypassed" { return "Agent bypassed the suggestion" }
        return nil
    }
}

/// Live uses the same bounded read. The phone shares one refresh across requests
/// and an old sample is never sent as though it just came in.
@MainActor
final class WorkActivitySource {
    private var latest: WorkActivitySnapshot?
    private var attemptedAt: Date?
    private var inFlight: Task<WorkActivitySnapshot?, Never>?

    func snapshot() async -> WorkActivitySnapshot? {
        if let inFlight { return await inFlight.value }
        if let attemptedAt, Date.now.timeIntervalSince(attemptedAt) < 4 { return latest }
        let task = Task.detached(priority: .utility) { () -> WorkActivitySnapshot? in
            guard let bytes = try? WorkReader.read(["live"]),
                  let feed = try? JSONDecoder().decode(LiveWork.self, from: bytes),
                  abs(Date.now.timeIntervalSince1970 - feed.at) < 30 else { return nil }
            return WorkActivitySnapshot(feed: feed)
        }
        inFlight = task
        let reading = await task.value
        latest = reading
        attemptedAt = .now
        inFlight = nil
        return reading
    }
}
