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
        #expect(agent.bytes == 200 * 1_048_576 + 1_073_741_824 + 1000 * 1024)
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

    @Test
    func oneConversationInTwoWindowsIsOneRow() throws {
        let row = session("Fix the parser", id: "claude:abc")
        let usage = try #require(live([use(.claude, 140, pid: 1, session: "abc"), use(.claude, 140, pid: 2, session: "abc")], sessions: [row]))
        #expect(usage.shown.map(\.title) == ["Fix the parser"])
        #expect(usage.shown.first?.share == 28)
        #expect(usage.quiet.isEmpty)
    }

    @Test
    func theListRanksByCPUUntilTheMachineIsShortOfMemory() throws {
        let uses = [use(.app, 10, name: "Dia", bytes: 40), use(.ci, 400, pid: 3, bytes: 5), use(.rest, 90, name: "Small processes", bytes: 5)]
        let calm = try #require(live(uses))
        #expect(calm.basis == .cpu)
        #expect(calm.shown.map(\.title) == ["CI job"])
        #expect(calm.others.count == 2)
        #expect(calm.total == 50)
        let tight = try #require(live(uses, pressure: .warning))
        #expect(tight.basis == .memory)
        #expect(tight.shown.map(\.title) == ["Dia", "CI job"])
    }

    @Test
    func aWorkingAgentThatCostsNothingIsCountedAndAnUnmeasuredMachineIsNotIdle() throws {
        let usage = try #require(live([use(.claude, 1, pid: 1, session: "abc")], sessions: [session("Thinking", id: "claude:abc")]))
        #expect(usage.shown.isEmpty)
        #expect(usage.quiet.map(\.session.title) == ["Thinking"])
        #expect(LiveUsage(host: .mini, usage: nil, cores: 10, memoryBytes: 100, pressure: nil, sessions: []) == nil)
        #expect(MachineUseOutputParser.parse("cpu=1\n", at: .now) == nil)
    }

    @Test
    func aMachineIsCalledTheLabOnlyWhenItCanOnlyBeTheLab() throws {
        let guest = try JSONDecoder().decode(LabSnapshot.Guest.self, from: Data(
            #"{"id":"g","provider":"tart","state":"ready","tenant":"keypath","countsTowardCapacity":true,"cleanupFailed":false}"#.utf8))
        #expect(live([use(.vm, 100, pid: 1)], guests: [guest])?.shown.first?.title == "VM Lab")
        #expect(live([use(.vm, 100, pid: 1)])?.shown.first?.title == "Virtual machine")
        #expect(live([use(.vm, 100, pid: 1, detail: "claude")], guests: [guest])?.shown.first?.title == "Claude’s virtual machine")
        #expect(live([use(.vm, 100, pid: 1), use(.vm, 90, pid: 2)], guests: [guest])?.shown.map(\.title) == ["Virtual machine", "Virtual machine"])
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

    private func session(_ title: String, id: String, folder: String? = nil) -> MachineAgentSession {
        MachineAgentSession(
            machine: MachineID(rawValue: "mini"),
            session: AgentSession(id: id, provider: .claude, projectName: "app", state: .active, updatedAt: .now,
                                  progress: nil, title: title, workingDirectory: folder),
            machineName: "Mini", machineSymbolName: "macmini"
        )
    }

    private func live(
        _ uses: [MachineUse], sessions: [MachineAgentSession] = [], pressure: MemoryPressureLevel? = .normal,
        guests: [LabSnapshot.Guest] = []
    ) -> LiveUsage? {
        LiveUsage(host: .mini, usage: MachineUsage(uses: uses, measuredAt: .now), cores: 10, memoryBytes: 100,
                  pressure: pressure, sessions: sessions, guests: guests)
    }
}
