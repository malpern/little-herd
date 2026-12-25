import Foundation
import Testing

@testable import LittleHerd

/// What Live says about the machines, and what it offers to do.
@Suite("Live in one sentence")
struct LiveNowTests {
    // MARK: - How busy

    @Test
    func aMachineAtTheLineDoesNotChangeItsMindEveryReading() {
        #expect(LiveLoad.reading(percent: 70, pressure: .normal, wasBusy: false) == .room)
        #expect(LiveLoad.reading(percent: 76, pressure: .normal, wasBusy: false) == .busy)
        #expect(LiveLoad.reading(percent: 70, pressure: .normal, wasBusy: true) == .busy)
        #expect(LiveLoad.reading(percent: 55, pressure: .normal, wasBusy: true) == .room)
        #expect(LiveLoad.reading(percent: 5, pressure: .critical, wasBusy: false) == .shortOfMemory)
        #expect(LiveLoad.reading(percent: nil, pressure: nil, wasBusy: true) == .unknown)
    }

    @Test
    func quietIsSaidOnlyWhenEveryMachineHasAnswered() {
        #expect(now(.quiet, .quiet, .quiet).headline == "Everything is quiet")
        #expect(now(.quiet, .room, .quiet).headline == "Every machine has room")
        let unread = now(.quiet, .unknown, .quiet)
        #expect(unread.headline == "Can’t tell how Mini is doing")
        #expect(unread.explanation == "Air and Linux are quiet.")
        #expect(now(.unknown, .unknown, .unknown).headline == "Can’t reach the machines")
    }

    @Test
    func trouble() {
        #expect(now(.busy, .shortOfMemory, .quiet).headline == "Air is busy and Mini is short of memory")
        #expect(now(.quiet, .busy, .unknown).headline == "Mini is busy")
    }

    // MARK: - Why

    @Test
    func theCauseIsNamedWithWhatItIsDoing() throws {
        let build = session("Fix the parser", id: "claude:a")
        let machine = machine(.busy, uses: [
            use(.claude, pid: 1, cpu: 400, session: "a", busiest: "swift-frontend"),
            use(.app, pid: 2, cpu: 50, name: "Dia"),
        ], sessions: [build])
        #expect(machine.causes.map(\.title) == ["Fix the parser"])
        #expect(LiveNow(machines: [machine]).explanation == "“Fix the parser” is building Swift.")
    }

    /// Naming the largest of many crumbs would send a person after the wrong thing.
    @Test
    func nothingIsBlamedWhenNothingStandsOut() {
        let machine = machine(.busy, uses: (1 ... 12).map { use(.app, pid: $0, cpu: 70, name: "App \($0)") })
        #expect(machine.causes.isEmpty)
        #expect(LiveNow(machines: [machine]).explanation == "It’s many small things at once. Nothing stands out.")
    }

    /// CI at a sixth of a full machine is the largest thing there, and not why.
    @Test(arguments: [(160.0, "Dia is using the most, at 16%."), (600.0, "Dia is the main reason.")])
    func theLargestIsCalledTheReasonOnlyWhenItIs(cpu: Double, sentence: String) {
        let machine = machine(.busy, uses: [use(.app, pid: 1, cpu: cpu, name: "Dia")])
        #expect(LiveNow(machines: [machine]).explanation == sentence)
    }

    @Test
    func withTwoInTroubleTheReasonSaysWhoseItIs() {
        let mini = machine(.busy, uses: [use(.app, pid: 1, cpu: 600, name: "Dia")])
        let linux = LiveNow.Machine(host: .linux, percent: 95, load: .busy, isOffline: false, usage: nil)
        #expect(LiveNow(machines: [mini, linux]).explanation == "On Mini, Dia is the main reason.")
    }

    @Test
    func aMachineWithRoomHasNoCause() {
        #expect(machine(.room, uses: [use(.app, pid: 1, cpu: 400, name: "Dia")]).causes.isEmpty)
    }

    // MARK: - Watching it choose

    @Test
    func aChoiceSaysWhyTheOthersWerePassedOver() throws {
        let choice = try #require(LiveChoice(advice(target: "air", reasons: ["mini": ["high normalized load", "low CPU idle"]])))
        #expect(choice.pick == .air)
        #expect(choice.order.last == .air)
        #expect(choice.verdicts[.mini] == .init(isPick: false, reason: "Already busy"))
        #expect(choice.verdicts[.linux] == .init(isPick: false, reason: "Can’t build for the Mac"))
        #expect(choice.answer == "Air suits KeyPath’s next full check")
        #expect(choice.consequence.hasSuffix("Nothing has moved."))
    }

    /// The helper installed today sends no reasons with a pick.
    @Test
    func aChoiceWithoutReasonsClaimsNone() throws {
        let choice = try #require(LiveChoice(advice(target: "air")))
        #expect(choice.verdicts[.mini]?.reason == "Not chosen")
    }

    @Test
    func aWaitMovesNothing() throws {
        let choice = try #require(LiveChoice(advice(target: "wait", reasons: ["air": ["memory pressure"], "mini": ["timeout"]])))
        #expect(choice.pick == nil)
        #expect(choice.order.count == 3)
        #expect(choice.verdicts.values.allSatisfy { !$0.isPick })
        #expect(choice.verdicts[.mini]?.reason == "Too busy to answer")
    }

    @Test
    func onlyFreshNewsIsShownAndTheSameAnswerIsNotNews() throws {
        let events = [try advice(id: "new", at: 995, target: "air"), try advice(id: "old", at: 500, target: "mini")]
        let first = try #require(LiveChoice.next(in: events, now: 1000, shown: [:]))
        #expect(first.id == "new")
        #expect(LiveChoice.next(in: events, now: 1000, shown: [first.repeats: 900]) == nil)
        #expect(LiveChoice.next(in: events, now: 1000, shown: [first.repeats: 100]) != nil)
        #expect(LiveChoice.next(in: [events[1]], now: 1000, shown: [:]) == nil)
    }

    @Test
    func aCheckThatWasAskedForIsNotAdvice() throws {
        #expect(LiveChoice(try advice(target: "air", job: "request")) == nil)
        #expect(LiveChoice(try advice(target: "air", choice: "build")) == nil)
    }

    // MARK: - Where it could go

    @Test
    func aMoveIsOfferedWithItsReason() {
        let row = row(busiest: "rustc")
        let options = LiveMoveOption.options(for: row, candidates: [
            .init(host: .air, machine: .init(rawValue: "air"), load: .quiet),
            .init(host: .linux, machine: .init(rawValue: "linux"), load: .busy),
        ], herd: [account("mini", project: true), account("air", project: true), account("linux", project: false)],
           requiresApproval: false)
        #expect(options.map(\.host) == [.air, .linux])
        #expect(options.map(\.fit) == [.ready, .needsSetup])
        #expect(options.map(\.reason) == ["Has room and the project", "Needs a copy of the project first"])
    }

    @Test
    func aSwiftBuildIsNeverOfferedToLinux() throws {
        let options = LiveMoveOption.options(for: row(busiest: "swift-frontend"), candidates: [
            .init(host: .linux, machine: .init(rawValue: "linux"), load: .quiet),
        ], herd: [account("mini", project: true), account("linux", project: true)], requiresApproval: false)
        let linux = try #require(options.first { $0.host == .linux })
        #expect(linux.fit == .no && linux.machine == nil)
        #expect(linux.reason == "Can’t build for the Mac")
    }

    /// One Mac watched through two accounts takes work through the one that can.
    @Test
    func theAccountWithTheProjectSpeaksForItsMac() throws {
        let options = LiveMoveOption.options(for: row(busiest: nil), candidates: [
            .init(host: .air, machine: .init(rawValue: "other"), load: .quiet),
            .init(host: .air, machine: .init(rawValue: "air"), load: .quiet),
        ], herd: [account("mini", project: true), account("other", project: false), account("air", project: true)],
           requiresApproval: false)
        let air = try #require(options.first)
        #expect(air.fit == .ready && air.machine == MachineID(rawValue: "air"))
    }

    @Test
    func aSessionOutsideAProjectSaysSoInsteadOfOfferingMachines() throws {
        let herd = [account("mini", project: true)]
        #expect(LiveMoveOption.refusal(for: session("A", id: "claude:a", folder: "/work/app/sub"), herd: herd) == nil)
        #expect(LiveMoveOption.refusal(for: session("A", id: "claude:a", folder: "/elsewhere"), herd: herd) != nil)
    }

    // MARK: - The sidebar

    @Test(arguments: [
        (".live", ".live"), (".jobs", ".jobs"), (".moves", ".past"), (".impact", ".past"), (".activity", ".past"),
        (".history", ".past"), (".updates", ".setup"), (".fleet", ".setup"), ("keypath", ".setup"),
    ])
    func everyOldPageStillBelongsSomewhere(page: String, section: String) {
        #expect(WorkPlacementView.section(for: page) == section)
    }

    // MARK: - Fixtures

    private func now(_ loads: LiveLoad...) -> LiveNow {
        LiveNow(machines: zip(LiveWorkHost.allCases, loads).map {
            .init(host: $0, percent: nil, load: $1, isOffline: false, usage: nil)
        })
    }

    private func machine(_ load: LiveLoad, uses: [MachineUse], sessions: [MachineAgentSession] = []) -> LiveNow.Machine {
        .init(host: .mini, percent: 90, load: load, isOffline: false, usage: LiveUsage(
            host: .mini, usage: MachineUsage(uses: uses, measuredAt: .now), cores: 10, memoryBytes: 100,
            pressure: .normal, sessions: sessions
        ))
    }

    private func use(
        _ kind: MachineUse.Kind, pid: Int, cpu: Double, name: String = "x", session: String? = nil, busiest: String? = nil
    ) -> MachineUse {
        MachineUse(kind: kind, pid: pid, startedBy: nil, cpuPercent: cpu, bytes: 1, busiest: busiest,
                   busiestPercent: busiest == nil ? 0 : cpu, detail: nil, name: name, sessionID: session, directory: nil)
    }

    private func session(_ title: String, id: String, folder: String = "/work/app") -> MachineAgentSession {
        MachineAgentSession(
            machine: MachineID(rawValue: "mini"),
            session: AgentSession(id: id, provider: .claude, projectName: "app", state: .active, updatedAt: .now,
                                  progress: nil, title: title, workingDirectory: folder, accountOrganization: "org"),
            machineName: "Mini", machineSymbolName: "macmini"
        )
    }

    private func row(busiest: String?) -> LiveUseRow {
        LiveUseRow(host: .mini, use: use(.claude, pid: 1, cpu: 300, session: "a", busiest: busiest),
                   session: session("Work", id: "claude:a"), title: "Work", subtitle: nil, share: 30, cpuShare: 30)
    }

    private func account(_ name: String, project: Bool) -> DestinationAccount {
        DestinationAccount(
            machine: MachineID(rawValue: name), name: name, symbolName: "macmini",
            report: DestinationReport(
                installations: [AgentInstallation(provider: .claude, version: "1", path: "/bin/claude")],
                checkouts: project ? ["me/app": "/work/app"] : [:],
                claudeOrganization: "org"
            ),
            mayHostSessions: true
        )
    }

    private func advice(
        id: String = "a", at: Double = 100, target: String, reasons: [String: [String]]? = nil,
        job: String? = nil, choice: String = "unknown"
    ) throws -> LiveWork.Event {
        var values: [String: Any] = ["id": id, "source": "mini", "provider": "claude", "project": "keypath",
                                     "choice": choice, "at": at, "target": target, "lane": "full"]
        values["waitReasons"] = reasons
        values["job"] = job
        return try JSONDecoder().decode(LiveWork.Event.self, from: JSONSerialization.data(withJSONObject: values))
    }
}
