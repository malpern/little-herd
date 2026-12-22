import Foundation
import Testing

@testable import LittleHerd

@Suite("Phone work activity")
struct WorkActivityTests {
    @Test
    func aLinkedCheckRetainsItsSuggestionAndMovesOnlyOnConfirmedExecution() throws {
        let awaiting = try check(#", "target":"mini", "host":"mini", "job":"job", "state":"running", "executed":false, "route":"Keeping the Air free for editing.""#)
        let running = try check(#", "target":"mini", "host":"mini", "job":"job", "state":"running", "executed":true"#)
        let done = try check(#", "target":"mini", "host":"mini", "job":"job", "state":"passed", "executed":true, "verifiedCount":6"#)
        #expect(awaiting.status == .preparing)
        #expect(awaiting.machine == .air)
        #expect(awaiting.reason == "Keeping the Air free for editing.")
        #expect(running.machine == .mini)
        #expect(running.suggested == .mini)
        #expect(running.justStartedRemotely(after: awaiting))
        #expect(!running.justStartedRemotely(after: nil))
        #expect(!running.justStartedRemotely(after: running))
        #expect(!done.justStartedRemotely(after: awaiting))
        #expect(done.verifiedCount == 6)
    }

    @Test
    func aReceiptKeepsTheResultWithoutPromotingATimingMatchToAStart() throws {
        let item = try check(#", "target":"mini", "observation":"corroborated", "builds":[{"id":"first","host":"mini","operation":"swift-test","outcome":"failed","at":1800},{"id":"last","host":"mini","operation":"swift-test","outcome":"passed","at":1900}]"#)
        #expect(item.started == nil)
        #expect(item.observed == .mini)
        #expect(item.status == .passed)
        #expect(item.earlierFailure)
        #expect(item.attempts.map(\.passed) == [true, false])
        #expect(item.evidence == "Build receipt matched by timing")
    }

    @Test
    func thePhoneFeedLeavesPrivateAndUnrelatedFieldsOut() throws {
        let item = try check(#", "target":"wait", "branch":"private-branch", "revision":"private-revision", "workingDirectory":"/Users/test/private""#)
        let encoded = try HerdWire.encoder().encode(item)
        let json = String(decoding: encoded, as: UTF8.self)
        #expect(item.waitSuggested)
        #expect(!json.contains("private"))
        let feed = try decode(#"{"at":8000,"missing":["checks"],"events":[{"id":"old","source":"air","provider":"codex","project":"keypath","choice":"followed","at":1000,"target":"mini"},{"id":"general","source":"air","provider":"codex","project":"capacity","choice":"unknown","at":8000,"target":"mini"}]}"#)
        #expect(feed.checks.isEmpty)
        #expect(feed.unavailable == ["checks"])
    }

    private func check(_ fields: String) throws -> WorkActivitySnapshot.Check {
        let feed = try decode(#"{"at":2000,"missing":[],"events":[{"id":"check","source":"air","provider":"codex","project":"keypath","choice":"followed","at":1950,"checkTitle":"Profile tests""# + fields + "}]}")
        return try #require(feed.checks.first)
    }

    private func decode(_ json: String) throws -> WorkActivitySnapshot {
        WorkActivitySnapshot(feed: try JSONDecoder().decode(LiveWork.self, from: Data(json.utf8)))
    }
}
