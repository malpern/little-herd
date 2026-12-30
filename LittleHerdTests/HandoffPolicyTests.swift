import Foundation
import Testing
@testable import LittleHerd

struct HandoffPolicyTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let source = HandoffPolicy.Scope(provider: "claude", account: "one", model: nil)
    let target = HandoffPolicy.Scope(provider: "codex", account: "two", model: nil)
    func sample(_ used: Double, at offset: Double = 0, reset: Double? = nil) -> HandoffPolicy.Sample {
        .init(observed: now.addingTimeInterval(offset), windows: [
            .init(minutes: 300, used: 20, reset: nil),
            .init(minutes: 10080, used: used, reset: reset.map { now.addingTimeInterval($0) })
        ])
    }

    @Test func decline() {
        var policy = HandoffPolicy()
        for (i, stage) in [HandoffPolicy.Stage.normal, .check, .prepare, .stop, .exhausted].enumerated() {
            policy.record(sample([88,90,95,98,100][i], at: Double(i)-5), for: source, now: now)
            #expect(policy.assess(source, now: now)?.stage == stage)
        }
        for offset in [-50.0, 60] {
            policy.record(sample(20, at: offset), for: source, now: now)
        }
        #expect(policy.assess(source, now: now)?.stage == .exhausted)
        #expect(policy.assess(source, now: now.addingTimeInterval(900)) == nil)
        let unknown = HandoffPolicy.Scope(provider: "codex", account: "", model: nil)
        policy.record(sample(99), for: unknown, now: now)
        #expect(policy.assess(unknown, now: now) == nil)
    }

    @Test func choices() {
        var policy = HandoffPolicy()
        func offer(_ id: String, wait: Bool = false) -> Bool {
            policy.offer(id, source: source, destination: target, canWait: wait, now: now)
        }
        policy.record(sample(95, at: -5, reset: 100), for: source, now: now)
        #expect(!offer("a"))
        policy.record(sample(30, at: -5), for: target, now: now)
        #expect(!offer("a", wait: true))
        #expect(offer("a"))
        policy.dismiss("a", source: source, wait: false, now: now)
        #expect(!offer("a"))
        #expect(offer("b"))
        #expect(policy.assess(source, now: now.addingTimeInterval(100)) == nil)
        policy.record(sample(85, at: -3), for: source, now: now)
        policy.record(sample(100, reset: 100), for: source, now: now)
        #expect(offer("a", wait: true))
        policy.record(sample(100), for: target, now: now)
        #expect(!offer("a"))
    }

    @Test func aPauseMustBelongToAWaitingSessionWithoutADecision() throws {
        func parse(_ state: String, _ need: String = "", _ reason: String = "usage") throws -> AgentSession {
            let row = ["agent_session=codex", "eA==", state, "1000", "L3RtcA==", "0", "0", "0", "", "", "", "", "", "", "", "", "", need, "", "", reason]
            return try #require(AgentSessionOutputParser.parse(row.joined(separator: "\t")).first)
        }
        #expect(try parse("waiting").pauseReason == "usage")
        #expect(try parse("active").pauseReason == nil)
        #expect(try parse("waiting", "permission-prompt").pauseReason == nil)
        #expect(try parse("waiting", "", "network").pauseReason == nil)
    }

    @Test func exhaustedClaudeCannotUseDeparture() {
        let session = AgentSession(id: "claude:x", provider: .claude, projectName: "Synthetic",
                                   state: .waiting, updatedAt: now, progress: nil, pauseReason: "usage")
        #expect(TransferEligibility.verdict(for: session, hasRepository: true) == .refused(.cannotBeAsked))
    }

    @Test func applicableModelMustHaveAReading() {
        var policy = HandoffPolicy()
        let model = HandoffPolicy.Scope(provider: source.provider, account: source.account, model: "special")
        policy.record(sample(95, at: -5), for: source, now: now)
        #expect(policy.assess(model, now: now) == nil)
        policy.record(sample(50), for: model, now: now)
        policy.record(sample(20), for: target, now: now)
        policy.dismiss("x", source: model, wait: false, now: now)
        policy.record(sample(70, at: -2), for: source, now: now)
        policy.record(sample(95), for: source, now: now)
        #expect(policy.offer("x", source: model, destination: target, canWait: false, now: now))
    }
}

extension HandoffPolicyTests {
    @Test func onlyNewExplicitLocalBlocksQualify() {
        let id = "codex:" + UUID().uuidString.lowercased()
        func row(_ reason: String? = "usage", _ state: AgentSessionState = .waiting,
                 need: String? = nil, age: Double = 1, helpers: Int = 0) -> AgentSession {
            AgentSession(id: id, provider: .codex, projectName: "fixture", state: state,
                         updatedAt: now.addingTimeInterval(-age), progress: nil,
                         workingDirectory: "/fixture", helpers: helpers, need: need, pauseReason: reason)
        }
        func selected(_ tasks: [AgentSession], retired: [String] = []) -> [BlockedCheckpoint] {
            BlockedCheckpoint.candidates(tasks, retired: retired, now: now)
        }
        #expect(selected([row()]).map(\.session) == [id])
        for invalid in [row(nil), row("usage", .active), row("usage", .completed),
                        row(need: "permission"), row(age: 900), row(age: -1), row(helpers: 1)] {
            #expect(selected([invalid]).isEmpty)
        }
        #expect(selected([row(), row()]).isEmpty)
        #expect(selected([row()], retired: [id]).isEmpty)
    }
}
