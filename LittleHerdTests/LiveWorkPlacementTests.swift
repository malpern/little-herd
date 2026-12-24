import Foundation
import Testing

@testable import LittleHerd

@Suite("Live check placement")
struct LiveWorkPlacementTests {
    @Test
    func aHoldOffRecommendationShowsItsCheckAndReasonWithoutAQueueState() throws {
        let feed = try JSONDecoder().decode(LiveWork.self, from: Data("""
        {"at":100,"missing":[],"machineActivity":{"mini":{"runners":1,"guests":1,"simulators":2,"compilers":1}},
         "events":[{"id":"suggestion","at":99,"source":"mini","provider":"codex","project":"keypath",
         "choice":"unknown","lane":"full","target":"wait","waitReasons":{"air":["memory pressure"],
         "mini":["high normalized load","VM and CI overlap"]}}]}
        """.utf8))
        let recommendation = try #require(feed.events.first)
        #expect(recommendation.boardCheckTitle == "KeyPath macOS check")
        #expect(recommendation.boardCheckStatus == "Hold off")
        #expect(recommendation.waitSummary == "Air memory pressure · Mini CI + VM")
        #expect(recommendation.suggestedDestination == nil)
        #expect(recommendation.state == nil)
        #expect(feed.machineActivity?["mini"]?.labels.prefix(2).elementsEqual(["CI running", "1 VM open"]) == true)
    }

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
    func theMachineBoardShowsCurrentChecksAndLeavesCompletedWorkInActivity() throws {
        let running = try event(state: "running", executed: true)
        let pending = try event(state: "planned", executed: false)
        let passed = try event(state: "passed", executed: true)
        let receipt = try event(state: nil, executed: nil, job: nil, builds: ["passed"])

        #expect(running.belongsOnMachineBoard(at: running.at + 2_000))
        #expect(pending.belongsOnMachineBoard(at: pending.at + 20))
        #expect(!pending.belongsOnMachineBoard(at: pending.at + 2_000))
        #expect(!passed.belongsOnMachineBoard(at: passed.at))
        #expect(!receipt.belongsOnMachineBoard(at: receipt.at))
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

    @Test
    func typedPortableCheckShowsLinuxBeforeAndAfterTheWorkerStarts() throws {
        let fixture = [
            "id": "portable", "source": "air", "host": "linux",
            "provider": "claude", "project": "little-herd", "choice": "check",
            "checkTitle": "Observation CLI tests", "lane": "herd-portable", "job": "worker"
        ]
        func decode(state: String, executed: Bool, count: Int? = nil) throws -> LiveWork.Event {
            var values: [String: Any] = fixture
            values["at"] = 10
            values["state"] = state
            values["executed"] = executed
            values["verifiedCount"] = count
            return try JSONDecoder().decode(LiveWork.Event.self, from: JSONSerialization.data(withJSONObject: values))
        }
        let planned = try decode(state: "planned", executed: false)
        let started = try decode(state: "running", executed: true)
        let passed = try decode(state: "passed", executed: true, count: 7)

        #expect(planned.boardCheckTitle == "Observation CLI tests")
        #expect(planned.boardCheckStatus == "Waiting for approval")
        #expect(planned.plannedDestination == "Linux")
        #expect(planned.boardHost == .air)
        #expect(started.startedRemotely(since: planned))
        #expect(passed.boardHost == .linux)
        #expect(passed.actualDestination == "Linux")
        #expect(passed.verifiedCount == 7)
    }

    @Test
    func keyPathSourceBlockerStaysOnOriginAndExplainsWhyItCannotRun() throws {
        let values: [String: Any] = [
            "id": "blocked-check", "source": "air", "host": "linux",
            "provider": "codex", "project": "keypath", "choice": "check",
            "at": 10, "job": "request", "lane": "portable", "state": "blocked", "executed": false,
            "checkTitle": "Kanata simulator and script checks", "revision": String(repeating: "a", count: 40),
            "sourceBlocker": "dependencies-changed", "routingReason": "KeyPath dependencies changed",
            "remedy": "Review the KeyPath policy."
        ]
        let event = try JSONDecoder().decode(LiveWork.Event.self, from: JSONSerialization.data(withJSONObject: values))
        #expect(event.boardHost == .air)
        #expect(event.actualDestination == nil)
        #expect(event.boardCheckStatus == "Blocked")
        #expect(event.routingReason == "KeyPath dependencies changed")
        #expect(event.revision?.count == 40)
    }

    @Test
    func anApprovedLinuxBranchCheckMovesOnlyWhenTheMiniStartsIt() throws {
        let values: [String: Any] = [
            "id": "linux-request", "source": "linux", "host": "mini", "provider": "claude",
            "project": "keypath", "choice": "check", "at": 10, "job": "request",
            "checkTitle": "Profile tests", "lane": "mac",
            "branch": "pilot/swift", "revision": String(repeating: "a", count: 40)
        ]
        func decode(_ state: String, executed: Bool) throws -> LiveWork.Event {
            var event = values
            event["state"] = state
            event["executed"] = executed
            return try JSONDecoder().decode(LiveWork.Event.self, from: JSONSerialization.data(withJSONObject: event))
        }

        let planned = try decode("planned", executed: false)
        let staging = try decode("running", executed: false)
        let running = try decode("running", executed: true)
        #expect(planned.branch == "pilot/swift")
        #expect(planned.boardHost == .linux)
        #expect(staging.boardHost == .linux)
        #expect(!staging.startedRemotely(since: planned))
        #expect(running.startedRemotely(since: staging))
        #expect(running.boardHost == .mini)
    }

    @Test
    func checksPutWhatNeedsAPersonFirstAndLeaveAdviceOut() throws {
        let planned = try event(id: "planned", state: "planned", executed: false)
        let queued = try event(id: "queued", state: "queued", executed: false)
        let moved = try event(id: "moved", state: "running", executed: true)
        let advice = try event(id: "advice", state: nil, executed: nil, job: nil)

        let rows = LiveWorkRowModel.checks(in: [advice, queued, moved, planned], sampledAt: 123)
        #expect(rows.map(\.id) == ["planned", "moved", "queued"])
        #expect(rows.map(\.status) == ["Waiting for approval", "Running", "Queued for Mini"])
        #expect(rows.map(\.needsApproval) == [true, false, false])
    }

    @Test
    func aRecentFailureStaysOnTheListUntilItIsHistory() throws {
        let failed = try event(state: "failed", executed: true)
        #expect(failed.belongsOnMachineBoard(at: failed.at + 20))
        #expect(!failed.belongsOnMachineBoard(at: failed.at + 2_000))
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

    @Test
    func localMiniUsesItsConfiguredNameWhenHostnameIsLocalhost() {
        let mini = MachineConfiguration.local(computerName: "Mac mini")
        #expect(LiveWorkHost(configuration: mini) == .mini)
    }

    @Test
    func aMachineReadThroughTheMiniIsNotTheMini() throws {
        func configuration(_ connection: String, platform: String) throws -> MachineConfiguration {
            var values = try #require(JSONSerialization.jsonObject(
                with: JSONEncoder().encode(MachineConfiguration.local(computerName: "Pi"))) as? [String: Any])
            values["id"] = "sandpiper"
            values["name"] = "Sandpiper Pi"
            values["hostname"] = "mini"
            values["platform"] = platform
            values["connection"] = connection
            return try JSONDecoder().decode(MachineConfiguration.self, from: JSONSerialization.data(withJSONObject: values))
        }
        #expect(LiveWorkHost(configuration: try configuration("relay", platform: "linux")) == nil)
        #expect(LiveWorkHost(configuration: try configuration("relay", platform: "macOS")) == nil)
        #expect(LiveWorkHost(configuration: try configuration("ssh", platform: "linux")) == nil)
        #expect(LiveWorkHost(configuration: try configuration("ssh", platform: "macOS")) == .mini)
    }

    @Test(arguments: [false, true])
    func labShowsOnlyKnownMilestonesInReadyGuests(suppliesCheck: Bool) throws {
        var guest: [String: Any] = [
            "id": "cbx_0123456789ab", "provider": "parallels", "state": "ready",
            "tenant": "keypath", "countsTowardCapacity": true, "cleanupFailed": false,
        ]
        if suppliesCheck {
            guest["check"] = [
                "kind": "keypath-virtual-remap", "status": "running",
                "milestone": "baseline-verified", "confirmedAt": 42,
            ]
        }
        func decode() throws -> LabSnapshot.Guest {
            try JSONDecoder().decode(LabSnapshot.Guest.self, from: JSONSerialization.data(withJSONObject: guest))
        }
        let ready = try decode()
        if suppliesCheck {
            let check = try #require(ready.reportedCheck)
            #expect(check.phase == .running)
            #expect(check.confirmation == "Baseline verified")
            #expect(check.confirmedAt == 42)
        } else {
            #expect(ready.reportedCheck == nil)
        }
        guest["state"] = "settling"
        #expect(try decode().reportedCheck == nil)
        guest["state"] = "ready"
        guest["check"] = ["kind": "future-check", "status": "running"]
        #expect(try decode().reportedCheck == nil)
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
