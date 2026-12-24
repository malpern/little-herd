import Foundation
import Testing

@testable import LittleHerd

/// Runs the probe's own awk on a process list written here, so nothing depends
/// on what this Mac happens to be doing.
@Suite("What is using a machine")
struct MachineUseTests {
    private func measure(_ lines: [String]) throws -> [MachineUse] {
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/awk")
        process.arguments = [MachineUseProbe.awk]
        process.standardInput = input
        process.standardOutput = output
        try process.run()
        input.fileHandleForWriting.write(Data(lines.joined(separator: "\n").utf8))
        try input.fileHandleForWriting.close()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
        return MachineUseOutputParser.parse(String(decoding: data, as: UTF8.self), at: .now)?.uses ?? []
    }

    private static let claude = "/Users/me/Library/Application Support/Claude/claude-code-fixed/a/claude.app/Contents/MacOS/claude"

    @Test
    func anAgentIsFoundWhereverItIsInstalledAndPaysForWhatItStarts() throws {
        let uses = try measure([
            "W 2", "T 50 4",
            "B 10 0:01.00", "B 11 0:05.00", "B 12 0:10.00",
            "A 10 1 1000 0:01.00 /Applications/Claude.app/Contents/Helpers/disclaimer \(Self.claude) --x",
            "A 11 10 1000 0:05.20 \(Self.claude) --x",
            "A 12 11 1000 0:11.60 /usr/bin/swift-frontend -c",
            "A 13 12 1000 0:00.20 /usr/bin/ld",
            "N 10 disclaimer", "N 11 claude", "N 12 swift-frontend", "N 13 ld",
            "M 11 200M", "M 12 1G+",
        ])
        let agents = uses.filter { $0.kind == .claude }
        let agent = try #require(agents.first)
        #expect(agents.count == 1)
        #expect(agent.pid == 11)
        // 0.2 s of its own, 1.6 from the compiler, 0.2 from a linker that began
        // after the first reading.
        #expect(abs(agent.cpuPercent - 100) < 0.2)
        #expect(agent.mostly == "swift-frontend")
        let held: Double = [209_715_200, 1_073_741_824, 1_024_000].reduce(0, +)
        #expect(agent.bytes == held)
        #expect(abs(uses.reduce(0) { $0 + $1.cpuPercent } - 200) < 0.5)
    }

    @Test
    func aMachineAnAgentStartedIsItsOwnRowAndSaysWho() throws {
        let uses = try measure([
            "W 2", "B 11 0:05.00", "B 20 0:00.00", "B 30 0:00.00", "B 31 0:00.00",
            "A 11 1 1000 0:05.00 \(Self.claude)",
            "A 20 11 1000 0:01.00 /opt/homebrew/bin/qemu-system-aarch64 -m 4G",
            "A 30 1 1000 0:00.00 /Users/ci/actions-runner/bin/Runner.Worker spawnclient",
            "A 31 30 1000 0:00.50 /usr/bin/swiftc /Users/ci/actions-runner/_work/KeyPath/KeyPath/a.swift",
            "N 11 claude", "N 20 qemu-system-aarch64", "N 30 Runner.Worker", "N 31 swiftc",
        ])
        let vm = try #require(uses.first { $0.kind == .vm })
        #expect(vm.startedBy == 11)
        #expect(vm.cpuPercent == 50)
        #expect(uses.first { $0.kind == .claude }?.cpuPercent == 0)
        let ci = try #require(uses.first { $0.kind == .ci })
        #expect(ci.detail == "KeyPath")
        #expect(ci.cpuPercent == 25)
    }

    @Test
    func helpersCountAsTheirAppAndRowsNeverExceedTheMachine() throws {
        let uses = try measure([
            "W 2", "T 50 2", "B 40 0:00.00", "B 41 0:00.00",
            "A 40 1 1000 0:01.00 /Applications/Dia.app/Contents/MacOS/Dia",
            "A 41 40 1000 0:03.00 /Applications/Dia.app/Contents/Frameworks/Browser Helper.app/Contents/MacOS/Browser Helper",
            "N 40 Dia", "N 41 Browser Helper",
        ])
        #expect(uses.filter { $0.kind == .app }.map(\.name) == ["Dia"])
        #expect(abs(uses.reduce(0) { $0 + $1.cpuPercent } - 100) < 0.2)
    }

    /// The defect: a Mac at 100% whose list came to a third of that.
    @Test
    func theCPUPageAccountsForTheWholeMachine() throws {
        let uses = try measure([
            "W 2", "T 90 4",
            "B 11 0:05.00", "B 12 0:10.00", "B 40 0:00.00", "B 41 0:00.00", "B 42 0:00.00",
            "A 11 1 1000 0:05.20 \(Self.claude)",
            "A 12 11 1000 0:12.00 /usr/bin/swift-frontend -c",
            "A 40 1 1000 0:01.00 /Applications/Dia.app/Contents/MacOS/Dia",
            "A 41 1 1000 0:00.02 /usr/libexec/tiny", "A 42 1 300000 0:00.04 /usr/libexec/large",
            "N 11 claude", "N 12 swift-frontend", "N 40 Dia", "N 41 tiny", "N 42 large",
        ])
        let list = try #require(CPUBreakdown(usage: MachineUsage(uses: uses, measuredAt: .now), cores: 4, sessions: []))
        #expect(abs(list.total - 90) < 0.2)
        #expect(list.rows.map(\.title) == ["Claude Code", "Dia", "Small processes", "System and short-lived processes"])
        // The compiler is charged to the agent that started it.
        #expect(abs(list.rows[0].cores - 1.1) < 0.01)
        #expect(list.rows[0].subtitle == "Mostly swift-frontend")
        #expect(abs(list.rows[3].share - 49) < 0.5)
    }

    /// The Mini said 57% beside the chart and 70% under the list, both right.
    @Test
    func theListAndTheLiveFigureEachSayWhenTheyAreFrom() throws {
        let measured = Date(timeIntervalSince1970: 1_798_149_048)
        let usage = MachineUsage(uses: [use(.app, 420, pid: 1, session: nil), use(.app, 280, pid: 2, session: nil)], measuredAt: measured)
        let list = try #require(CPUBreakdown(usage: usage, cores: 10, sessions: []))
        #expect(list.caption.hasPrefix(70.0.machineShare))
        #expect(list.caption.contains(measured.formatted(.dateTime.hour().minute().second())))
        #expect(CPUBreakdown.now(57.4) == "\(57.0.machineShare) now")
    }

    /// A row called "unknown" at 4% told nobody anything.
    @Test(arguments: [["T 50 4"], []])
    func aProgramGoneBeforeItsNameWasReadIsShortLived(whole: [String]) throws {
        let uses = try measure(["W 2"] + whole + [
            "B 40 0:00.00", "B 50 0:00.00",
            "A 40 1 1000 0:01.00 /Applications/Dia.app/Contents/MacOS/Dia", "A 50 1 1000 0:01.00 grep", "N 40 Dia",
        ])
        #expect(!uses.contains { $0.name == "unknown" })
        #expect(uses.first { $0.kind == .app }?.cpuPercent == 50)
        // 50 it was seen using, and whatever the machine did that nothing did.
        #expect(uses.first { $0.kind == .system }?.cpuPercent == (whole.isEmpty ? 50 : 150))
    }

    @Test
    func aConversationIsNamedOnTheCPUPageAndNoReadingIsNotAnIdleMachine() throws {
        let title = session("Fix the parser", id: "claude:abc").session
        let usage = MachineUsage(uses: [use(.claude, 140, pid: 1, session: "abc"), use(.claude, 60, pid: 2, session: "abc")],
                                 measuredAt: .now)
        let list = try #require(CPUBreakdown(usage: usage, cores: 10, sessions: [title]))
        #expect(list.rows.map(\.title) == ["Fix the parser"])
        #expect(list.rows.first?.share == 20)
        #expect(CPUBreakdown(usage: nil, cores: 10, sessions: []) == nil)
        #expect(CPUBreakdown(usage: usage, cores: nil, sessions: []) == nil)
    }

    @Test
    func oneConversationInTwoWindowsIsOneRow() {
        let usage = live([use(.claude, 140, pid: 1, session: "abc"), use(.claude, 140, pid: 2, session: "abc")],
                         sessions: [session("Fix the parser", id: "claude:abc")])
        #expect(usage.work.map(\.title) == ["Fix the parser"])
        #expect(usage.work.first?.share == 28)
    }

    /// The list is about agents. A busier app does not displace one.
    @Test
    func agentsAreTheListAndTheRestIsBehindTheDisclosure() {
        let usage = live(
            [use(.app, 500, name: "Dia"), use(.ci, 300, pid: 3), use(.claude, 100, pid: 1, session: "abc"),
             use(.rest, 50, name: "Small processes")],
            sessions: [session("Build", id: "claude:abc"), session("Think", id: "claude:def"),
                       session("Asleep", id: "claude:ghi", state: .waiting)]
        )
        #expect(usage.work.map(\.title) == ["Build", "Think"])
        // Working, and nothing could be measured: that is not nought.
        #expect(usage.work.last?.share == nil)
        #expect(usage.others.map(\.title) == ["Dia", "CI job", "Small processes"])
        #expect(usage.total == 95)
    }

    @Test
    func anAgentThatEndedItsTurnStaysWhileItIsUsingTheMachine() {
        let waiting = session("Left a server running", id: "claude:abc", state: .waiting)
        #expect(live([use(.claude, 300, pid: 1, session: "abc")], sessions: [waiting]).work.map(\.title) == ["Left a server running"])
        let idle = live([use(.claude, 1, pid: 1, session: "abc")], sessions: [waiting])
        #expect(idle.work.isEmpty)
        #expect(idle.others.count == 1)
    }

    @Test
    func agentsRankByCPUUntilTheMachineIsShortOfMemory() {
        let uses = [use(.claude, 30, pid: 1, bytes: 40, session: "a"), use(.claude, 400, pid: 2, bytes: 5, session: "b")]
        let sessions = [session("Large", id: "claude:a"), session("Busy", id: "claude:b")]
        #expect(live(uses, sessions: sessions).work.map(\.title) == ["Busy", "Large"])
        let tight = live(uses, sessions: sessions, pressure: .warning)
        #expect(tight.basis == .memory)
        #expect(tight.work.map(\.title) == ["Large", "Busy"])
    }

    /// macOS compresses and swaps, so programs hold more than fits. Shares of
    /// what fits added up to 191% on the Air.
    @Test
    func memorySharesAddUpWhenProgramsHoldMoreThanFits() {
        let usage = live([use(.app, 1, name: "Dia", bytes: 150), use(.claude, 1, pid: 1, bytes: 50, session: "a")],
                         sessions: [session("Build", id: "claude:a")], pressure: .critical)
        #expect(usage.total == 100)
        #expect(usage.work.first?.share == 25)
        #expect(usage.held == 200)
    }

    @Test
    func anUnmeasuredMachineStillListsItsAgents() {
        let usage = LiveUsage(host: .mini, usage: nil, cores: 10, memoryBytes: 100, pressure: nil,
                              sessions: [session("Build", id: "claude:abc")])
        #expect(usage.measuredAt == nil)
        #expect(usage.work.map(\.title) == ["Build"])
        #expect(MachineUseOutputParser.parse("cpu=1\n", at: .now) == nil)
    }

    @Test
    func codexSessionsShareOneRowAndAskForNoFigureOfTheirOwn() {
        let threads = [session("One", id: "codex:1", provider: .codex), session("Two", id: "codex:2", provider: .codex)]
        let usage = live([use(.codex, 200)], sessions: threads)
        #expect(usage.work.map(\.title) == ["Codex"])
        #expect(usage.work.first?.subtitle == "2 sessions · One, Two")
        #expect(usage.work.first?.share == 20)
    }

    /// A lab guest is always listed. It is given a figure only when the one
    /// machine running can be no other.
    @Test
    func anOpenLabGuestIsListedWhetherOrNotItCanBeMeasured() throws {
        let guest = try JSONDecoder().decode(LabSnapshot.Guest.self, from: Data(
            #"{"id":"g","provider":"tart","state":"ready","tenant":"keypath","countsTowardCapacity":true,"cleanupFailed":false}"#.utf8))
        let one = live([use(.vm, 100, pid: 1)], guests: [guest])
        #expect(one.work.map(\.title) == ["VM Lab · KeyPath"])
        #expect(one.work.first?.share == 10)
        #expect(one.others.isEmpty)
        let two = live([use(.vm, 100, pid: 1), use(.vm, 90, pid: 2)], guests: [guest])
        #expect(two.work.first?.share == nil)
        #expect(two.others.count == 2)
        let claude = live([use(.vm, 100, pid: 1, detail: "claude")])
        #expect(claude.work.isEmpty)
        #expect(claude.others.map(\.title) == ["Claude’s virtual machine"])
    }

    /// The kernel cuts a name at sixteen characters, and that is what arrives.
    @Test(arguments: [
        ("mds_stores", "Spotlight indexing"), ("ScreensharingAge", "Screen sharing to another device"),
        ("WindowServer", "Screen drawing"), ("Dia", "Dia"),
    ])
    func aSystemProgramIsNamedForWhatItDoes(program: String, name: String) {
        #expect(live([use(.app, 100, name: program)]).others.first?.title == name)
    }

    @Test
    func aRegisteredProcessIsJoinedToItsSessionEvenInASharedFolder() {
        let process = AgentProcessSample(pid: 7, residentBytes: 10, cpuSeconds: 1, measuredCPUPercent: 30, workingDirectory: "/w")
        let other = AgentProcessSample(pid: 8, residentBytes: 10, cpuSeconds: 1, measuredCPUPercent: 5, workingDirectory: "/w")
        let usage = MachineUsage(uses: [use(.claude, 30, pid: 7, session: "a"), use(.claude, 5, pid: 8, session: "b")], measuredAt: .now)
        let sessions = [session("A", id: "claude:a", folder: "/w").session, session("B", id: "claude:b", folder: "/w").session]
        let joined = AgentResourceJoin.attach(processes: [process, other], usage: usage, to: sessions)
        #expect(joined.map(\.resource?.measuredCPUPercent) == [30, 5])
    }

    // MARK: - Fixtures

    private func use(
        _ kind: MachineUse.Kind, _ cpu: Double, pid: Int? = nil, name: String = "x", bytes: Double = 1,
        detail: String? = nil, session: String? = nil
    ) -> MachineUse {
        MachineUse(kind: kind, pid: pid, startedBy: nil, cpuPercent: cpu, bytes: bytes, busiest: nil,
                   busiestPercent: 0, detail: detail, name: name, sessionID: session, directory: nil)
    }

    private func session(
        _ title: String, id: String, folder: String? = nil, state: AgentSessionState = .active,
        provider: AgentTaskProvider = .claude
    ) -> MachineAgentSession {
        MachineAgentSession(
            machine: MachineID(rawValue: "mini"),
            session: AgentSession(id: id, provider: provider, projectName: "app", state: state, updatedAt: .now,
                                  progress: nil, title: title, workingDirectory: folder),
            machineName: "Mini", machineSymbolName: "macmini"
        )
    }

    private func live(
        _ uses: [MachineUse], sessions: [MachineAgentSession] = [], pressure: MemoryPressureLevel? = .normal,
        guests: [LabSnapshot.Guest] = []
    ) -> LiveUsage {
        LiveUsage(host: .mini, usage: MachineUsage(uses: uses, measuredAt: .now), cores: 10, memoryBytes: 100,
                  pressure: pressure, sessions: sessions, guests: guests)
    }
}
