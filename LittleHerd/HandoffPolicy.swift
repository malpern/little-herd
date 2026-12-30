import Foundation

/// Private coordinator state. Account is a verified opaque identity, never a
/// plan name, host name or the account currently selected on another machine.
nonisolated struct HandoffPolicy: Codable {
    struct Scope: Codable, Hashable {
        let provider: String
        let account: String
        let model: String?
    }

    struct Window: Codable, Equatable {
        let minutes: Int
        let used: Double
        let reset: Date?
    }

    struct Sample: Codable {
        let observed: Date
        let windows: [Window]
    }

    enum Stage: Equatable {
        case normal, check, prepare, stop, exhausted
    }

    struct Assessment: Equatable {
        let limitingScope: Scope
        let remaining: Double
        let window: Window
        var stage: Stage {
            switch remaining {
            case ...0: .exhausted
            case ...2: .stop
            case ...5: .prepare
            case ...10: .check
            default: .normal
            }
        }
    }

    private struct Choice: Codable {
        let scope: Scope
        let limitingScope: Scope
        let window: Window
        let wait: Bool
    }

    private var samples: [Scope: Sample] = [:]
    private var choices: [String: Choice] = [:]

    mutating func record(_ sample: Sample, for scope: Scope, now: Date) {
        guard !scope.account.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              sample.observed <= now.addingTimeInterval(30),
              now.timeIntervalSince(sample.observed) < 900,
              samples[scope].map({ $0.observed < sample.observed }) ?? true,
              !sample.windows.isEmpty,
              sample.windows.allSatisfy({ $0.minutes > 0 && (0...100).contains($0.used) })
        else { return }
        samples[scope] = sample
        choices = choices.filter { _, choice in
            guard choice.limitingScope == scope else { return true }
            if let reset = choice.window.reset, reset <= now { return false }
            return !sample.windows.contains {
                $0.minutes == choice.window.minutes && $0.used < 90 &&
                    (!choice.wait || choice.window.reset == nil)
            }
        }
    }

    func observation(_ scope: Scope) -> Date? { samples[scope]?.observed }

    func assess(_ scope: Scope, now: Date) -> Assessment? {
        let general = Scope(provider: scope.provider, account: scope.account, model: nil)
        guard let base = samples[general] else { return nil }
        var applicable = [base]
        if scope != general {
            guard let specific = samples[scope] else { return nil }
            applicable.append(specific)
        }
        guard applicable.allSatisfy({ now.timeIntervalSince($0.observed) < 900 &&
            $0.observed <= now.addingTimeInterval(30) }) else { return nil }
        let windows = applicable.flatMap(\.windows)
        // A reset needs a fresh reading. Never turn yesterday's weekly cap
        // into an assertion that the account is usable today.
        guard !windows.contains(where: { ($0.reset ?? .distantFuture) <= now }),
              let limiting = windows.max(by: {
                  ($0.used, $0.reset ?? .distantFuture) < ($1.used, $1.reset ?? .distantFuture)
              }) else { return nil }
        return Assessment(limitingScope: base.windows.contains(limiting) ? general : scope,
                          remaining: 100 - limiting.used, window: limiting)
    }

    mutating func dismiss(_ task: String, source: Scope, wait: Bool, now: Date) {
        guard let current = assess(source, now: now) else { return }
        choices[task] = Choice(scope: source, limitingScope: current.limitingScope, window: current.window, wait: wait)
    }

    func offer(_ task: String, source: Scope, destination: Scope, canWait: Bool, now: Date) -> Bool {
        guard source.provider != destination.provider,
              let current = assess(source, now: now), current.remaining <= 5,
              let other = assess(destination, now: now), other.remaining > 0 else { return false }
        if canWait, current.stage != .exhausted, let reset = current.window.reset,
           reset.timeIntervalSince(now) <= 900 { return false }
        if let choice = choices[task], choice.scope == source,
           (choice.window.reset ?? .distantFuture) > now { return false }
        return true
    }
}

nonisolated extension CodexRolloutUsage.Reading {
    var handoffSample: HandoffPolicy.Sample {
        .init(observed: observedAt, windows: windows.map {
            .init(minutes: $0.windowMinutes, used: $0.usedPercent, reset: $0.resetsAt)
        })
    }
}

/// No account identifier leaves the Mac. The helper uses a private connection
/// to the CLI and sends no prompt, thread request or credential.
nonisolated struct HandoffCapacity: Decodable, Sendable {
    let account: String
    let general: HandoffPolicy.Sample
    let models: [String: HandoffPolicy.Sample]

    static func read() -> Self? {
        guard let tool = Bundle.main.resourceURL?.appending(path: "Placement/herd-handoff"),
              let data = try? WorkReader.read(["handoff", "capacity"], executable: tool) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(Self.self, from: data)
    }

    func apply(to ledger: inout HandoffPolicy, now: Date) -> HandoffPolicy.Scope {
        let base = HandoffPolicy.Scope(provider: "codex", account: account, model: nil)
        ledger.record(general, for: base, now: now)
        for (model, sample) in models {
            ledger.record(sample, for: .init(provider: "codex", account: account, model: model), now: now)
        }
        return base
    }
}

/// Only the local sampler supplies candidates. A limit for a whole account
/// can never establish that a particular task stopped.
nonisolated struct BlockedCheckpoint: Encodable, Sendable, Equatable {
    let session: String
    let directory: String
    let blocked: Int

    static func candidates(_ sessions: [AgentSession], retired: [String], now: Date) -> [Self] {
        let counts = Dictionary(grouping: sessions, by: \.id)
        return sessions.compactMap { task -> Self? in
            guard task.pauseReason == "usage", task.state == .waiting, task.need == nil,
                  task.helpers == 0, !retired.contains(task.id), counts[task.id]?.count == 1,
                  (0..<900).contains(now.timeIntervalSince(task.updatedAt)),
                  !AgentAuthProbe.isProbe(sessionID: task.id, title: task.title),
                  let path = task.workingDirectory, path.hasPrefix("/"),
                  task.id.hasPrefix(task.provider.rawValue + ":"),
                  UUID(uuidString: String(task.id.dropFirst(task.provider.rawValue.count + 1))) != nil
            else { return nil }
            return Self(session: task.id, directory: path,
                        blocked: Int(task.updatedAt.timeIntervalSince1970))
        }.sorted { $0.blocked > $1.blocked }
    }

    func save() -> Bool {
        guard let tool = Bundle.main.resourceURL?.appending(path: "Placement/herd-handoff"),
              let data = try? JSONEncoder().encode(self),
              let reply = try? WorkReader.read(["handoff", "blocked"],
                    input: String(decoding: data, as: UTF8.self), executable: tool, timeout: 30)
        else { return false }
        return (try? JSONDecoder().decode([String: Bool].self, from: reply))?["handled"] == true
    }
}
