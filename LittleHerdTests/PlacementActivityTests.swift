import Testing
@testable import LittleHerd

struct PlacementActivityTests {
    @Test(arguments: ["running", "reserved", "queued", "unknown", "passed"])
    func onlyConfirmedExecutionCounts(state: String) {
        #expect(PlacementActivity.buildIsRunning(
            state: state, heartbeat: 990, started: 980, finished: nil, at: 1_000
        ) == (state == "running"))
    }

    @Test func stopsCountingExpiredWaitingAndFinishedWork() {
        #expect(!PlacementActivity.buildIsRunning(
            state: "running", heartbeat: 909, started: 900, finished: nil, at: 1_000
        ))
        #expect(!PlacementActivity.buildIsRunning(
            state: "running", heartbeat: 999, started: nil, finished: nil, at: 1_000
        ))
        #expect(!PlacementActivity.buildIsRunning(
            state: "running", heartbeat: 999, started: 980, finished: 999, at: 1_000
        ))
    }

    @Test(arguments: ["provisioning", "settling", "ready", "provisioning-failed"])
    func labShowsWorkBeforeAReadyGuestIsRunningACheck(state: String) {
        let snapshot = lab(state: state, check: nil)
        #expect(snapshot.isWorking(at: 1_000) == ["provisioning", "settling"].contains(state))
    }

    @Test func labClearsWhenCheckFinishesOrStatusExpires() {
        #expect(lab(state: "ready", check: "running").isWorking(at: 1_000))
        #expect(lab(state: "ready", check: nil, preparing: true).isWorking(at: 1_000))
        #expect(!lab(state: "ready", check: "passed").isWorking(at: 1_000))
        #expect(!lab(state: "ready", check: "running").isWorking(at: 1_031))
    }

    private func lab(state: String, check: String?, preparing: Bool = false) -> LabSnapshot {
        LabSnapshot(
            version: 1, at: 1_000, lanes: [],
            guests: [.init(id: "guest", provider: "parallels", state: state,
                           requestID: nil, macOS: nil, lane: nil, tenant: nil, requester: nil,
                           expiresAt: nil, createdAt: nil, countsTowardCapacity: true, cleanupFailed: false,
                           check: check.map {
                               .init(kind: "keypath-virtual-remap", status: $0, milestone: nil,
                                     confirmedAt: nil, startedAt: nil, typical: nil)
                           }, setup: preparing ? .init(
                               stage: "consent", startedAt: 980,
                               typical: .init(lowSeconds: 30, highSeconds: 60, sampleCount: 0, source: "fixture")
                           ) : nil)],
            waiting: [], admitting: [],
            health: .init(diskFreeGiB: nil, diskReserveGiB: 100, overdue: 0,
                          cleanupFailed: 0, parallelsSession: true)
        )
    }
}
