import Foundation
import Testing
@testable import LittleHerd

/// Runs the embedded shell probes for real.
///
/// These scripts are the app's largest untested surface: a few hundred lines of
/// zsh living in Swift string literals, every `jq` and `sqlite3` call ending in
/// `2>/dev/null`, and the whole result discarded on a non-zero exit. A syntax
/// error or a bad filter shows up as an empty AI view rather than as anything
/// diagnosable, and the Swift parsers cannot catch it because they are fed
/// hand-written fixtures rather than the scripts' real output.
///
/// The agent probe is pointed at a fixture home so the assertions are exact.
struct AgentProbeShellTests {
    @Test
    func probeReadsPlanProgressFromATranscript() async throws {
        let home = try FixtureHome()
        try home.writeClaudeSession(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-abc",
            tasks: [
                ("Review the diff", "Reviewing the diff", "completed"),
                ("Fix the parser", "Fixing the parser", "in_progress"),
                ("Ship it", "Shipping", "pending"),
            ]
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let session = try #require(snapshot.sessions.first { $0.provider == .claude })

        #expect(session.projectName == "Little Herd")
        let progress = try #require(session.progress)
        #expect(progress.completedStepCount == 1)
        #expect(progress.totalStepCount == 3)
        #expect(progress.currentStepIndex == 2)
        #expect(progress.currentStep == "Fixing the parser")
    }


    /// The regression 0.1.40 shipped, and the reason it mattered.
    ///
    /// `end_turn` means the agent finished its turn, not that the session is
    /// over — between your messages it is waiting for the next one. The probe
    /// called that "completed" regardless of age, which was survivable while
    /// the panel had a Finished group to put it in. Once that group went, a
    /// session vanished the moment it answered you, which is the exact moment
    /// somebody looks at the panel.
    @Test
    func aturnThatJustEndedIsWaitingRatherThanFinished() async throws {
        let home = try FixtureHome()
        try home.writeFinishedTurn(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-fresh",
            endedSecondsAgo: 5 * 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let session = try #require(snapshot.sessions.first { $0.provider == .claude })

        #expect(session.state == .waiting)
    }

    /// Agents a conversation starts write transcripts under its id. Five of them
    /// were five rows with one name, for a conversation that was itself listed
    /// as waiting.
    @Test
    func agentsAConversationStartedBelongToItsOneRow() async throws {
        let home = try FixtureHome()
        let project = "/Users/tester/code/little-herd"
        try home.writeFinishedTurn(projectPath: project, sessionID: "session-parent", endedSecondsAgo: 10 * 60)
        let helpers = "\(home.path)/.claude/projects/fixture/session-parent/subagents"
        try FileManager.default.createDirectory(atPath: helpers, withIntermediateDirectories: true)
        for index in 1...3 {
            try #"{"type":"user","cwd":"\#(project)","sessionId":"session-parent","message":{"content":"go"}}"#
                .appending("\n")
                .write(toFile: "\(helpers)/agent-\(index).jsonl", atomically: true, encoding: .utf8)
        }

        let sessions = await AgentTaskProbe.readSnapshot(homeDirectory: home.path).sessions
        #expect(sessions.map(\.id) == ["claude:session-parent"])
        #expect(sessions.first?.helpers == 3)
        #expect(sessions.first?.state == .active)
    }

    /// And it still becomes history eventually, or the waiting group would
    /// only ever grow.
    ///
    /// Eight hours: past the six the recent-turn window allows, and inside the
    /// twelve beyond which the probe stops reporting a transcript at all. That
    /// band is the whole of what "finished" now means — known to the app,
    /// counted as tracked, and deliberately not listed. A first attempt at
    /// this test used thirty hours and got no session back at all, which is
    /// the outer window doing its job and proving nothing about this one.
    /// A finished turn whose process has gone is history, not waiting, once
    /// the probe knows which sessions are running. Seen on 15 November: a
    /// session closed an hour earlier sat beside the live one under the same
    /// name, and the AI tab counted 27 waiting.
    @Test
    func aFinishedSessionWithNoProcessIsNotWaiting() async throws {
        let home = try FixtureHome()
        try home.writeLiveSession(
            projectPath: "/Users/tester/code/other",
            sessionID: "session-running",
            lastWroteSecondsAgo: 30
        )
        try home.writeFinishedTurn(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-closed",
            endedSecondsAgo: 5 * 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let closed = try #require(snapshot.sessions.first { $0.id.hasSuffix("session-closed") })
        #expect(closed.state == .completed)
    }

    /// Claude Code 2.1.325's registry carries no session id, so the running
    /// list comes from `claude agents --json`; a session it lists is still
    /// waiting, and one it does not list is history.
    @Test
    func theRunningListComesFromAgentsWhenTheRegistryHasNoIDs() async throws {
        let home = try FixtureHome()
        try home.writeNewFormatRegistry()
        try home.writeAgentsCommand(listing: ["session-open"])
        try home.writeFinishedTurn(
            projectPath: "/Users/tester/code/a", sessionID: "session-open", endedSecondsAgo: 5 * 60
        )
        try home.writeFinishedTurn(
            projectPath: "/Users/tester/code/b", sessionID: "session-gone", endedSecondsAgo: 5 * 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let open = try #require(snapshot.sessions.first { $0.id.hasSuffix("session-open") })
        let gone = try #require(snapshot.sessions.first { $0.id.hasSuffix("session-gone") })
        #expect(open.state == .waiting)
        #expect(gone.state == .completed)
    }

    /// A tool call waiting for permission looks the same in a transcript as one
    /// that runs. The words are the ones Claude Code 2.1.358 wrote when each
    /// case was tried, on 27 December.
    @Test(arguments: [
        (#""status":"busy""#, AgentSessionState.active, nil),
        (#""waitingFor":"permission prompt","status":"waiting""#, .waiting, "Asks permission: Editing SKILL.md"),
        (#""status":"waiting","waitingFor":"input needed""#, .waiting, "Has a question for you"),
        // Stopped by hand, its transcript ends in the middle of a tool call for good.
        (#""status":"idle""#, .waiting, nil),
    ] as [(String, AgentSessionState, String?)])
    func anAgentsOwnWordBeatsItsTranscript(said: String, state: AgentSessionState, needs: String?) async throws {
        let home = try FixtureHome()
        try home.writeLiveSession(
            projectPath: "/Users/tester/code/a", sessionID: "session-told", lastWroteSecondsAgo: 20 * 60,
            saying: said + #","statusUpdatedAt":1700000001000,"promptedAt":1700000000000"#
        )
        // One file hid that two were never read.
        try #"{"pid":1,"sessionId":"another","status":"idle"}"#.write(
            toFile: "\(home.path)/.claude/sessions/1.json", atomically: true, encoding: .utf8
        )

        let session = try #require(await AgentTaskProbe.readSnapshot(homeDirectory: home.path).sessions.first)
        #expect(session.state == state)
        #expect(session.needPhrase == needs)
        #expect(session.askedAt == Date(timeIntervalSince1970: 1_700_000_000))
        // Half-way through a turn it can't be moved, whoever it waits for.
        let isMovable = TransferEligibility.verdict(for: session, hasRepository: true) == .ready
        #expect(isMovable == (state == .waiting && needs == nil))
    }

    /// An agent that ends its turn while its own command runs goes on by itself,
    /// so it waits for nobody. The records are the ones Claude Code 2.1.355 wrote.
    @Test(arguments: [
        ([.begun(60)], AgentSessionState.active),
        ([.begun(60), .ended], .waiting),
        ([.begun(60), .stopped], .waiting),
        // A server left running has no end.
        ([.begun(45 * 60)], .waiting),
    ] as [([FixtureHome.Job], AgentSessionState)])
    func anAgentWaitingForItsOwnCommandWaitsForNobody(job: [FixtureHome.Job], state: AgentSessionState) async throws {
        let home = try FixtureHome()
        try home.writeLiveSession(
            projectPath: "/Users/tester/code/a", sessionID: "session-job", lastWroteSecondsAgo: 30,
            saying: #""status":"idle","bridgeSessionId":"session_01Ab""#
        )
        try home.add(job, toSession: "session-job")

        let session = try #require(await AgentTaskProbe.readSnapshot(homeDirectory: home.path).sessions.first)
        #expect(session.state == state)
        #expect(session.remoteID == "session_01Ab")
    }

    /// The registry is empty once the last session closes, which is an answer.
    @Test
    func nothingWaitsOnceTheLastSessionHasClosed() async throws {
        let home = try FixtureHome()
        try FileManager.default.createDirectory(
            atPath: "\(home.path)/.claude/sessions", withIntermediateDirectories: true
        )
        try home.writeAgentsCommand(listing: [])
        try home.writeFinishedTurn(
            projectPath: "/Users/tester/code/a", sessionID: "session-gone", endedSecondsAgo: 5 * 60
        )

        let sessions = await AgentTaskProbe.readSnapshot(homeDirectory: home.path).sessions
        #expect(sessions.map(\.state) == [.completed])
    }

    /// Twelve reviews newer than the one real thread, which is how it was found:
    /// they were listed, and the thread was not.
    @Test
    func codexsOwnHelpersAreNotSessions() async throws {
        let home = try FixtureHome()
        var threads = (1...12).map {
            FixtureHome.CodexThread(
                id: "review-\($0)", source: #"{"subagent":{"other":"guardian"}}"#,
                event: "task_complete", secondsAgo: 60
            )
        }
        threads.append(.init(
            id: "spawned", source: #"{"subagent":{"thread_spawn":{"parent_thread_id":"mine"}}}"#,
            event: "task_complete", secondsAgo: 60
        ))
        threads.append(.init(id: "mine", source: "vscode", event: "task_complete", secondsAgo: 10 * 60))
        try home.writeCodexThreads(threads)

        let sessions = await AgentTaskProbe.readSnapshot(homeDirectory: home.path).sessions
        #expect(sessions.map(\.id) == ["codex:mine"])
        #expect(sessions.first?.state == .waiting)
    }

    @Test(arguments: ["task_complete", "turn_aborted"])
    func aCodexTurnIsOnlyWaitingWhileItIsRecent(event: String) async throws {
        let home = try FixtureHome()
        try home.writeCodexThreads([
            .init(id: "recent", source: "vscode", event: event, secondsAgo: 5 * 60),
            .init(id: "this-morning", source: "cli", event: event, secondsAgo: 8 * 60 * 60),
        ])

        let sessions = await AgentTaskProbe.readSnapshot(homeDirectory: home.path).sessions
        #expect(sessions.first { $0.id == "codex:recent" }?.state == .waiting)
        #expect(sessions.first { $0.id == "codex:this-morning" }?.state == .completed)
    }

    @Test
    func aturnThatEndedThisMorningIsFinished() async throws {
        let home = try FixtureHome()
        try home.writeFinishedTurn(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-stale",
            endedSecondsAgo: 8 * 60 * 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let session = try #require(snapshot.sessions.first { $0.provider == .claude })

        #expect(session.state == .completed)
    }


    /// A run that stopped inside a tool call is not holding for a person.
    ///
    /// Measured on this herd: of twenty-eight runs of one scheduled job,
    /// fourteen ended mid-tool, and every one sat in Waiting for twelve hours
    /// claiming to need something nobody could give it.
    @Test
    func arunThatStoppedMidToolIsStalledRatherThanWaiting() async throws {
        let home = try FixtureHome()
        try home.writeStalledSession(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-stalled",
            stoppedSecondsAgo: 3 * 60 * 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let session = try #require(snapshot.sessions.first { $0.provider == .claude })

        #expect(session.state == .stalled)
    }

    /// And it stays out of the panel, which is the whole point of telling it
    /// apart from waiting.
    @Test
    func astalledRunIsNotOfferedAsSomethingToAttendTo() async throws {
        let home = try FixtureHome()
        try home.writeStalledSession(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-stalled",
            stoppedSecondsAgo: 3 * 60 * 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let sessions = snapshot.sessions.map {
            MachineAgentSession(
                machine: MachineID("air"), session: $0,
                machineName: "Air", machineSymbolName: "laptopcomputer"
            )
        }
        let layout = AgentPanelLayout.make(from: sessions, showingFinished: false)

        #expect(layout.waiting.isEmpty)
        #expect(layout.active.isEmpty)
    }

    /// A session started in a home directory has no project, and the account
    /// name is not a substitute — every session under `/Users/clawd` used to
    /// arrive titled "Clawd".
    @Test
    func ahomeDirectoryIsNotAProject() async throws {
        let home = try FixtureHome()
        try home.writeFinishedTurn(
            projectPath: "/Users/clawd",
            sessionID: "session-home",
            endedSecondsAgo: 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let session = try #require(snapshot.sessions.first { $0.provider == .claude })

        #expect(session.projectName == "No project")
        #expect(session.projectName != "Clawd")
    }

    /// A real checkout still gets its name, or the rule above would have eaten
    /// every project on the machine.
    @Test
    func adirectoryinsideAHomeStillNamesItsProject() async throws {
        let home = try FixtureHome()
        try home.writeFinishedTurn(
            projectPath: "/Users/clawd/local-code/little-herd",
            sessionID: "session-real",
            endedSecondsAgo: 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let session = try #require(snapshot.sessions.first { $0.provider == .claude })

        #expect(session.projectName == "Little Herd")
    }


    /// A session running one long tool call writes nothing to its transcript,
    /// so the two-minute mtime window called it stopped at the moment it was
    /// working hardest — and once stopped runs left the panel, that meant a
    /// test suite or a build made its session disappear.
    ///
    /// A process that is running is running. Claude Code registers every live
    /// session with its pid, and a pid can simply be asked whether it exists.
    @Test
    func alongToolCallDoesNotLookLikeAStoppedSession() async throws {
        let home = try FixtureHome()
        try home.writeLiveSession(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-busy",
            lastWroteSecondsAgo: 20 * 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let session = try #require(snapshot.sessions.first { $0.provider == .claude })

        #expect(session.state == .active)
    }

    /// And a transcript with no live process behind it is still stopped, or
    /// the registry would just be a way of never admitting anything ended.
    @Test
    func atranscriptWithNoProcessIsStillStopped() async throws {
        let home = try FixtureHome()
        try home.writeStalledSession(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-dead",
            stoppedSecondsAgo: 20 * 60
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let session = try #require(snapshot.sessions.first { $0.provider == .claude })

        #expect(session.state == .stalled)
    }

    /// The regression that shipped: the probe used to read only the tail of a
    /// transcript, so on a long session the TaskCreate entries fell outside the
    /// window while their updates survived. Every id then pointed past the end
    /// of the list and was discarded — a session seven of eight steps done
    /// reported "0/3".
    @Test
    func probeReadsProgressWhenCreatesAreFarFromTheEnd() async throws {
        let home = try FixtureHome()
        try home.writeClaudeSession(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-long",
            tasks: [
                ("First", "Doing first", "completed"),
                ("Second", "Doing second", "completed"),
                ("Third", "Doing third", "in_progress"),
            ],
            fillerLinesBetweenCreatesAndUpdates: 1_400
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let session = try #require(snapshot.sessions.first { $0.provider == .claude })

        let progress = try #require(session.progress)
        #expect(progress.completedStepCount == 2)
        #expect(progress.totalStepCount == 3)
        #expect(progress.currentStepIndex == 3)
        #expect(progress.currentStep == "Doing third")
    }

    @Test
    func probeReportsNothingForAnEmptyHome() async throws {
        let home = try FixtureHome()

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)

        #expect(snapshot.sessions.isEmpty)
        #expect(snapshot.tasksByProvider.isEmpty)
    }

    /// The same script runs on every remote Mac. If it stops emitting one of
    /// these keys the sampler throws `invalidOutput` and the machine silently
    /// reads as unavailable, so run it here and check the parser's contract.
    /// The local Mac and a remote Mac must answer "how much space is left" the
    /// same way. They used different APIs, and the generous one credited
    /// purgeable space, so the same machine read ~39 GB emptier when it was the
    /// local one.
    /// The bug this test exists for: **an empty checkout root used to abort the
    /// entire probe.**
    ///
    /// The scan globbed `"$root"/*`, and zsh treats a pattern that matches
    /// nothing as a fatal error rather than passing it through as `sh` does. So
    /// one empty `~/code` on a Mac cost every session in the AI panel and every
    /// agent version — and over ssh it cost the machine's whole metrics sample,
    /// because a non-zero exit makes `SSHCommandRunner` throw and the reading
    /// is discarded. The machine read as down because a directory was empty.
    ///
    /// The assertion is that the *rest of the script still runs*, which is why
    /// it looks for a session rather than for a checkout: a checkout scan that
    /// silently found nothing would pass a test that only counted checkouts.
    @Test
    func anEmptyCheckoutRootDoesNotTakeTheProbeWithIt() async throws {
        let home = try FixtureHome()
        try home.makeCheckoutRoot()
        try home.writeClaudeSession(
            projectPath: "/Users/tester/code/little-herd",
            sessionID: "session-empty-root",
            tasks: [("Keep going", "Keeping going", "in_progress")]
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        #expect(
            snapshot.sessions.contains { $0.provider == .claude },
            "an empty checkout root aborted the probe before it read any sessions"
        )
    }

    /// And the scan still finds what it is for, keyed by the origin remote
    /// rather than by the folder — this herd has `keyboard-newswire` checked
    /// out in a directory called `keyboard-wire`.
    @Test
    func theCheckoutScanReportsRepositoriesByTheirRemoteSlug() async throws {
        let home = try FixtureHome()
        try home.writeCheckout(directory: "keyboard-wire", originSlug: "keyboard-newswire")
        try home.writeCheckout(directory: "little-herd", originSlug: "little-herd")
        // A directory that is not a checkout at all sits alongside them.
        try FileManager.default.createDirectory(
            atPath: "\(home.path)/local-code/scratch",
            withIntermediateDirectories: true
        )

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        let checkouts = try #require(snapshot.destination?.checkouts)
        #expect(checkouts["keyboard-newswire"] != nil)
        #expect(checkouts["little-herd"] != nil)
        #expect(checkouts["keyboard-wire"] == nil)
        #expect(checkouts["scratch"] == nil)
    }

    @Test
    func localAndRemoteAgreeOnFreeSpace() async throws {
        let sampler = MetricsSampler()
        let snapshot = await sampler.sample()
        let local = try #require(
            snapshot.storageVolumes.first { $0.mountPath == "/" }
        )

        let df = try #require(
            await LocalProcessRunner.run(
                executablePath: "/bin/df",
                arguments: ["-Pk", "/"]
            )
        )
        let available = try #require(
            df.split(whereSeparator: \.isNewline)
                .dropFirst()
                .first?
                .split(whereSeparator: \.isWhitespace)
                .dropFirst(3)
                .first
                .flatMap { Double($0) }
        ) * 1_024

        // Both read the same volume moments apart, so allow small drift.
        #expect(abs(local.availableBytes - available) < 2_000_000_000)
    }

    @Test
    func macOSMetricsCommandEmitsTheKeysTheParserNeeds() async throws {
        let output = try #require(
            await LocalProcessRunner.run(
                executablePath: "/bin/zsh",
                arguments: [
                    "-c",
                    // One second, so the shell check does not sit through a
                    // full sampling interval.
                    RemoteMetricsSampler.macOSCommand(cpuWindowSeconds: 1),
                ]
            )
        )
        let values = RemoteOutputParser.parse(output)

        let memory = try #require(values["mem"])
        #expect(memory.count == 2)
        #expect(memory[0] > 0)

        let disk = try #require(values["disk"])
        #expect(disk.count == 2)
        #expect(disk[0] > 0)

        #expect(values["network"]?.count == 2)
        #expect(values["cpu_percent"]?.first != nil)
        #expect(!RemoteOutputParser.parseMemoryConsumers(output).isEmpty)

        // The startup volume is read-only on a sealed system, so the read-only
        // filter has to keep it. Dropping "/" would empty the disk view on
        // every Mac, which is the expensive way to get this wrong.
        let volumes = RemoteOutputParser.parseStorageVolumes(output)
        #expect(volumes.contains { $0.mountPath.split(separator: ",").contains("/") })

        // Mounted disk images — leftover installer .dmgs — are read-only and
        // must not be reported as storage.
        let readOnly = try #require(
            await LocalProcessRunner.run(
                executablePath: "/sbin/mount",
                arguments: []
            )
        )
        .split(whereSeparator: \.isNewline)
        .filter { $0.contains("read-only") }
        .compactMap { line -> String? in
            guard let onRange = line.range(of: " on "),
                  let parenRange = line.range(of: " (", range: onRange.upperBound ..< line.endIndex)
            else {
                return nil
            }
            return String(line[onRange.upperBound ..< parenRange.lowerBound])
        }
        .filter { $0.hasPrefix("/Volumes/") }

        for volume in volumes {
            for mountPath in volume.mountPath.components(separatedBy: ", ") {
                #expect(
                    !readOnly.contains(mountPath),
                    "\(mountPath) is read-only and should not be reported as storage"
                )
            }
        }
    }
}

/// A throwaway home directory the probe can be pointed at.
struct FixtureHome {
    let path: String

    init() throws {
        path = NSTemporaryDirectory()
            .appending("little-herd-probe-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            atPath: path,
            withIntermediateDirectories: true
        )
    }

    /// Writes a transcript shaped like the ones Claude Code produces: a line
    /// carrying `cwd` and `sessionId`, a TaskCreate per task, optional filler,
    /// then the TaskUpdate that sets each task's status.

    /// A transcript whose last entry is a finished turn, optionally aged.
    ///
    /// Written through the real shell rather than fed to a parser, because the
    /// classification being tested lives in the probe script and a fixture-fed
    /// parser test would agree with whatever the script did.
    func writeFinishedTurn(
        projectPath: String,
        sessionID: String,
        endedSecondsAgo: TimeInterval
    ) throws {
        let directory = "\(path)/.claude/projects/fixture"
        try FileManager.default.createDirectory(
            atPath: directory,
            withIntermediateDirectories: true
        )
        let lines = [
            #"{"type":"user","cwd":"\#(projectPath)","sessionId":"\#(sessionID)","message":{"role":"user","content":"go"}}"#,
            #"{"type":"assistant","message":{"stop_reason":"end_turn","content":[{"type":"text","text":"done"}]}}"#,
        ]
        let file = "\(directory)/\(sessionID).jsonl"
        try lines.joined(separator: "\n").appending("\n").write(
            toFile: file, atomically: true, encoding: .utf8
        )
        // The probe reads the file's mtime for age, so the fixture sets it.
        try FileManager.default.setAttributes(
            [.modificationDate: Date().addingTimeInterval(-endedSecondsAgo)],
            ofItemAtPath: file
        )
    }


    /// A transcript that stops inside a tool call and never returns — a run
    /// that was killed, crashed, or slept.
    func writeStalledSession(
        projectPath: String,
        sessionID: String,
        stoppedSecondsAgo: TimeInterval
    ) throws {
        let directory = "\(path)/.claude/projects/fixture"
        try FileManager.default.createDirectory(
            atPath: directory,
            withIntermediateDirectories: true
        )
        let lines = [
            #"{"type":"user","cwd":"\#(projectPath)","sessionId":"\#(sessionID)","message":{"role":"user","content":"go"}}"#,
            #"{"type":"assistant","message":{"stop_reason":null,"content":[{"type":"tool_use","name":"Edit","input":{"file_path":"SKILL.md"}}]}}"#,
        ]
        let file = "\(directory)/\(sessionID).jsonl"
        try lines.joined(separator: "\n").appending("\n").write(
            toFile: file, atomically: true, encoding: .utf8
        )
        try FileManager.default.setAttributes(
            [.modificationDate: Date().addingTimeInterval(-stoppedSecondsAgo)],
            ofItemAtPath: file
        )
    }


    /// A registry entry in Claude Code 2.1.325's format: no session id, no pid.
    func writeNewFormatRegistry() throws {
        let registry = "\(path)/.claude/sessions"
        try FileManager.default.createDirectory(atPath: registry, withIntermediateDirectories: true)
        try #"{"peerToken":"x","procStart":"1","pidDomain":"linux:abc"}"#.write(
            toFile: "\(registry)/4242.json", atomically: true, encoding: .utf8
        )
    }

    struct CodexThread {
        let id: String
        let source: String
        let event: String
        let secondsAgo: TimeInterval
    }

    /// Codex's thread table and one transcript each, with the columns the probe reads.
    func writeCodexThreads(_ threads: [CodexThread]) throws {
        let directory = "\(path)/.codex"
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        var sql = "CREATE TABLE threads (id TEXT, cwd TEXT, rollout_path TEXT, source TEXT, "
            + "archived INTEGER DEFAULT 0, recency_at_ms INTEGER, name TEXT);"
        for thread in threads {
            let used = Date().addingTimeInterval(-thread.secondsAgo)
            let rollout = "\(directory)/\(thread.id).jsonl"
            try "{\"type\":\"event_msg\",\"payload\":{\"type\":\"\(thread.event)\"}}\n"
                .write(toFile: rollout, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.modificationDate: used], ofItemAtPath: rollout)
            sql += "INSERT INTO threads VALUES ('\(thread.id)', '/Users/tester/code/a', '\(rollout)', "
                + "'\(thread.source)', 0, \(Int(used.timeIntervalSince1970 * 1000)), '\(thread.id)');"
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = ["\(directory)/state_5.sqlite", sql]
        try process.run()
        process.waitUntilExit()
        try #require(process.terminationStatus == 0)
    }

    /// A stand-in `claude` at the mise path whose `agents --json` lists these sessions.
    func writeAgentsCommand(listing sessionIDs: [String]) throws {
        let directory = "\(path)/.local/share/mise/installs/claude/latest"
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let entries = sessionIDs
            .map { #"{"pid":1,"sessionId":"\#($0)","kind":"interactive"}"# }
            .joined(separator: ",")
        let script = "#!/bin/sh\n[ \"$1\" = agents ] || exit 1\nprintf '%s' '[\(entries)]'\n"
        let file = "\(directory)/claude"
        try script.write(toFile: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file)
    }

    /// A live session: a stale transcript whose process is demonstrably
    /// running, registered the way Claude Code registers one.
    func writeLiveSession(
        projectPath: String,
        sessionID: String,
        lastWroteSecondsAgo: TimeInterval,
        saying said: String? = nil
    ) throws {
        try writeStalledSession(
            projectPath: projectPath,
            sessionID: sessionID,
            stoppedSecondsAgo: lastWroteSecondsAgo
        )
        let registry = "\(path)/.claude/sessions"
        try FileManager.default.createDirectory(
            atPath: registry,
            withIntermediateDirectories: true
        )
        // This test's own process, which is unarguably alive.
        let pid = ProcessInfo.processInfo.processIdentifier
        let record = #"{"pid":\#(pid),"sessionId":"\#(sessionID)","kind":"interactive"\#(said.map { "," + $0 } ?? "")}"#
        try record.write(
            toFile: "\(registry)/\(pid).json",
            atomically: true,
            encoding: .utf8
        )
    }

    enum Job { case begun(TimeInterval), ended, stopped }

    /// What a command run in the background leaves in a transcript.
    func add(_ records: [Job], toSession sessionID: String) throws {
        let lines = records.map { record in
            switch record {
            case .begun(let ago):
                let time = Date(timeIntervalSinceNow: -ago).formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
                return #"{"type":"user","timestamp":"\#(time)","message":{"role":"user","content":[]},"toolUseResult":{"stdout":"","backgroundTaskId":"job1"}}"#
            case .ended:
                return #"{"type":"queue-operation","operation":"enqueue","content":"<task-notification>\n<task-id>job1</task-id>\n</task-notification>"}"#
            case .stopped:
                return #"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"TaskStop","input":{"task_id":"job1"}}]}}"#
            }
        }
        let file = "\(path)/.claude/projects/fixture/\(sessionID).jsonl"
        try (String(contentsOfFile: file, encoding: .utf8) + lines.joined(separator: "\n") + "\n")
            .write(toFile: file, atomically: true, encoding: .utf8)
    }

    func writeClaudeSession(
        projectPath: String,
        sessionID: String,
        tasks: [(subject: String, activeForm: String, status: String)],
        fillerLinesBetweenCreatesAndUpdates: Int = 0
    ) throws {
        let directory = "\(path)/.claude/projects/fixture"
        try FileManager.default.createDirectory(
            atPath: directory,
            withIntermediateDirectories: true
        )

        var lines = [
            #"{"type":"user","cwd":"\#(projectPath)","sessionId":"\#(sessionID)","message":{"role":"user","content":"go"}}"#,
        ]

        for task in tasks {
            lines.append(toolUse(
                name: "TaskCreate",
                input: #"{"subject":"\#(task.subject)","activeForm":"\#(task.activeForm)"}"#
            ))
        }

        for index in 0 ..< fillerLinesBetweenCreatesAndUpdates {
            lines.append(
                #"{"type":"assistant","message":{"stop_reason":null,"content":[{"type":"text","text":"step \#(index)"}]}}"#
            )
        }

        for (offset, task) in tasks.enumerated() where task.status != "pending" {
            lines.append(toolUse(
                name: "TaskUpdate",
                input: #"{"taskId":"\#(offset + 1)","status":"\#(task.status)"}"#
            ))
        }

        try lines.joined(separator: "\n").appending("\n").write(
            toFile: "\(directory)/\(sessionID).jsonl",
            atomically: true,
            encoding: .utf8
        )
    }

    /// An empty checkout root — the one thing that used to take the whole
    /// script down under zsh.
    func makeCheckoutRoot(_ name: String = "local-code") throws {
        try FileManager.default.createDirectory(
            atPath: "\(path)/\(name)",
            withIntermediateDirectories: true
        )
    }

    /// A checkout, identified the way git identifies it: by the origin
    /// remote's slug rather than by the directory it sits in.
    func writeCheckout(
        directory: String,
        originSlug: String,
        root: String = "local-code"
    ) throws {
        let gitDirectory = "\(path)/\(root)/\(directory)/.git"
        try FileManager.default.createDirectory(
            atPath: gitDirectory,
            withIntermediateDirectories: true
        )
        try """
        [core]
        \trepositoryformatversion = 0
        [remote "origin"]
        \turl = git@github.com:malpern/\(originSlug).git
        """.write(
            toFile: "\(gitDirectory)/config",
            atomically: true,
            encoding: .utf8
        )
    }

    private func toolUse(name: String, input: String) -> String {
        #"{"type":"assistant","message":{"stop_reason":null,"content":[{"type":"tool_use","name":"\#(name)","input":\#(input)}]}}"#
    }
}
