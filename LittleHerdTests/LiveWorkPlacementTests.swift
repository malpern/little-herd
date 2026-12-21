import Foundation
import Testing

@testable import LittleHerd

@Suite("Live check placement")
struct LiveWorkPlacementTests {
    @Test
    func aLinkedCheckMovesWhenItsWorkerBeginsExecution() throws {
        let staged = try event(state: "running", executed: false)
        let running = try event(state: "running", executed: true)

        #expect(staged.boardHost == .air)
        #expect(running.boardHost == .mini)
        #expect(running.startedRemotely(since: staged))
        #expect(!running.startedRemotely(since: running))
    }

    @Test
    func reportsAndHistoricalResultsCannotAnimateAStart() throws {
        let suggestion = try event(state: nil, executed: nil, job: nil)
        let result = try event(state: "passed", executed: true)
        let report = try event(state: "running", executed: true, job: nil)

        #expect(result.boardHost == .mini)
        #expect(!result.startedRemotely(since: suggestion))
        #expect(report.boardHost == .air)
        #expect(!report.startedRemotely(since: suggestion))
    }

    @Test
    func aDifferentCheckAndLocalExecutionDoNotAnimateAcrossMachines() throws {
        let suggestion = try event(state: nil, executed: nil, job: nil)
        let different = try event(id: "another", state: "running", executed: true)
        let local = try event(state: "running", executed: true, host: "air")

        #expect(!different.startedRemotely(since: suggestion))
        #expect(!local.startedRemotely(since: suggestion))
        #expect(local.boardHost == .air)
    }

    @Test
    func aPassedRetryKeepsItsEarlierFailureVisible() throws {
        let event = try event(state: nil, executed: nil, job: nil, builds: ["failed", "passed"])
        #expect(event.hasBoardFailure)
        #expect(event.boardCheckStatus == "1 failed · 1 passed")
        #expect(event.executionEvidence == "Build-slot receipt")

        let linked = try self.event(state: "passed", executed: true, builds: ["failed", "passed"])
        #expect(linked.boardCheckStatus == "Passed · earlier failure")
    }

    @Test
    func timingAndAnAgentReportStayDistinctFromAConfirmedStart() throws {
        let matched = try event(state: nil, executed: nil, job: nil, observation: "corroborated",
                                builds: ["passed"])
        let reported = try event(state: nil, executed: nil, job: nil)
        let started = try event(state: "running", executed: true)

        #expect(matched.actualDestination == nil)
        #expect(matched.executionEvidence == "Build receipt matched by timing")
        #expect(reported.executionEvidence == "Agent reported following · Start unconfirmed")
        #expect(started.actualDestination == "Mini")
        #expect(started.executionEvidence == "Herd worker confirmed the start")
    }

    @Test(arguments: [
        ("Micah’s MacBook Air", LiveWorkHost.air),
        ("micahs-macbook-air", .air),
        ("mini.tailnet.example", .mini),
        ("macMini", .mini),
        ("linux.local", .linux),
    ])
    func machineNamesMatchThePlacementRoles(name: String, role: LiveWorkHost) {
        #expect(LiveWorkHost(machineName: name) == role)
    }

    private func event(
        id: String = "check",
        state: String?,
        executed: Bool?,
        host: String = "mini",
        job: String? = "worker-job",
        observation: String? = nil,
        builds: [String] = []
    ) throws -> LiveWork.Event {
        var values: [String: Any] = [
            "id": id, "source": "air", "target": "mini", "host": host,
            "provider": "codex", "project": "keypath", "choice": "followed",
            "at": 123.0,
        ]
        values["state"] = state
        values["executed"] = executed
        values["job"] = job
        values["observation"] = observation
        if !builds.isEmpty {
            values["builds"] = builds.enumerated().map { index, outcome in
                ["id": "receipt-\(index)", "host": host, "operation": "swift-test", "outcome": outcome, "at": 124.0 + Double(index)] as [String: Any]
            }
        }
        return try JSONDecoder().decode(LiveWork.Event.self, from: JSONSerialization.data(withJSONObject: values))
    }
}
