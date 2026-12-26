import Foundation
import Synchronization
import Testing

@testable import LittleHerd

/// What a finished move may and may not take away, run for real against
/// throwaway repositories: the refusals are git's behaviour as much as ours.
@Suite("Move leftovers")
struct MoveLeftoversTests {
    /// A home with one repository, a bare "GitHub", a moved session's worktree
    /// and a `claude` that lists what it is told and records what it removes.
    final class Fixture {
        let home: URL
        let branch = "transfer/wren-abc123"
        var repository: URL { home.appendingPathComponent("local-code/barn") }
        var remote: URL { home.appendingPathComponent("barn.git") }
        var tree: URL { repository.appendingPathComponent(".claude/worktrees/transfer-wren-abc123") }
        var marker: URL { URL(fileURLWithPath: tree.path + ".live") }

        init(state: String? = "stopped") throws {
            home = FileManager.default.temporaryDirectory
                .appendingPathComponent("leftovers-\(UUID().uuidString)").resolvingSymlinksInPath()
            try FileManager.default.createDirectory(at: repository, withIntermediateDirectories: true)
            try git(home, "init", "-q", "--bare", "-b", "main", remote.path)
            try git(repository, "init", "-q", "-b", "main")
            try git(repository, "remote", "add", "origin", remote.path)
            try write("one\n", to: repository.appendingPathComponent("file.txt"))
            try write(".env\nnode_modules/\n/.claude/worktrees/\n", to: repository.appendingPathComponent(".gitignore"))
            try commit(repository, "start")
            try git(repository, "push", "-q", "origin", "main")
            // The empty commit a departure from a clean checkout makes.
            try git(repository, "worktree", "add", "-q", "-b", branch, tree.path)
            try git(tree, "commit", "-q", "--allow-empty", "-m", "Moved")
            try git(tree, "push", "-q", "origin", branch)
            try write("", to: marker)
            let bin = home.appendingPathComponent(".local/share/mise/installs/claude/latest")
            try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
            let claude = bin.appendingPathComponent("claude")
            try write("""
                #!/bin/sh
                if [ "$1" = rm ]; then echo "$2" >> "$HOME/removed"; exit 0; fi
                if [ "$1" = stop ]; then echo "$2" >> "$HOME/stopped"; exit 0; fi
                cat "$HOME/agents.json"
                """, to: claude)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: claude.path)
            try list(state: state)
        }

        deinit { try? FileManager.default.removeItem(at: home) }

        func list(state: String?, status: String? = nil) throws {
            let running = status.map { ",\"pid\":1,\"status\":\"\($0)\"" } ?? ""
            let row = state.map {
                "{\"id\":\"7df25c37\",\"sessionId\":\"s-1\",\"name\":\"Wren\",\"kind\":\"background\",\"cwd\":\"\(tree.path)\",\"state\":\"\($0)\"\(running)}"
            }
            try write("[\(row ?? "")]", to: home.appendingPathComponent("agents.json"))
        }

        /// The session's conversation, last written this many days ago.
        func lastUsed(daysAgo days: Double) throws {
            let folder = home.appendingPathComponent(".claude/projects/-somewhere")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let transcript = folder.appendingPathComponent("s-1.jsonl")
            try write("{}", to: transcript)
            try FileManager.default.setAttributes(
                [.modificationDate: Date.now.addingTimeInterval(-days * 86400)], ofItemAtPath: transcript.path
            )
        }

        func write(_ text: String, to url: URL) throws {
            try text.write(to: url, atomically: true, encoding: .utf8)
        }

        func commit(_ folder: URL, _ message: String) throws {
            try git(folder, "add", "-A")
            try git(folder, "commit", "-q", "-m", message)
        }

        @discardableResult
        func shell(_ arguments: [String], date: String? = nil) throws -> (output: String, status: Int32) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = arguments
            process.environment = [
                "HOME": home.path, "PATH": "/usr/bin:/bin", "GIT_CONFIG_NOSYSTEM": "1",
                "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.com",
                "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.com",
            ]
            if let date { process.environment?["GIT_COMMITTER_DATE"] = date }
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return (String(decoding: data, as: UTF8.self), process.terminationStatus)
        }

        @discardableResult
        func git(_ folder: URL, date: String? = nil, _ arguments: String...) throws -> String {
            let done = try shell(["git", "-C", folder.path] + arguments, date: date)
            try #require(done.status == 0, "git \(arguments)")
            return done.output.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        func look(removing: Bool = true) throws -> MoveLeftover {
            let done = try shell(["/bin/sh", "-c", MoveLeftovers.command(removing: removing)])
            let found = try #require(MoveLeftovers.parse(done.output))
            return try #require(found.first)
        }

        /// Whether every trace is still there, or every trace is gone.
        func everythingStands() throws -> Bool {
            try traces().allSatisfy { $0 }
        }

        func nothingStands() throws -> Bool {
            try !traces().contains(true)
        }

        private func traces() throws -> [Bool] {
            [
                FileManager.default.fileExists(atPath: tree.path),
                FileManager.default.fileExists(atPath: marker.path),
                try !git(repository, "branch", "--list", branch).isEmpty,
                try !git(remote, "branch", "--list", branch).isEmpty,
                !FileManager.default.fileExists(atPath: home.appendingPathComponent("removed").path),
            ]
        }
    }

    @Test
    func aStoppedSessionWithNothingToKeepIsTakenAway() throws {
        let fixture = try Fixture()
        let found = try fixture.look()
        #expect(found.state == .removed, "\(found)")
        #expect(found.title == "Wren")
        #expect(try fixture.nothingStands())
    }

    @Test
    func aDryRunChangesNothing() throws {
        let fixture = try Fixture()
        #expect(try fixture.look(removing: false).state == .removable)
        #expect(try fixture.everythingStands())
    }

    /// Waiting, finished-but-open, working, and one a reboot marked failed:
    /// all of them can still be talked to.
    @Test(arguments: ["blocked", "done", "working", "failed"])
    func aSessionStillThereForSomebodyIsLeftAlone(state: String) throws {
        let fixture = try Fixture(state: state)
        #expect(try fixture.look().state == .live)
        #expect(try fixture.everythingStands())
    }

    /// A week is what Micah chose, and only for a session that has finished.
    @Test(arguments: [
        ("done", nil, 8.0, true), ("done", "idle", 8.0, true), ("done", nil, 6.0, false),
        ("done", "busy", 8.0, false), ("blocked", nil, 30.0, false), ("failed", nil, 30.0, false),
        ("working", "idle", 30.0, false),
    ] as [(String, String?, Double, Bool)])
    func aFinishedSessionGoesAfterAQuietWeek(state: String, status: String?, days: Double, goes: Bool) throws {
        let fixture = try Fixture()
        try fixture.list(state: state, status: status)
        try fixture.lastUsed(daysAgo: days)
        #expect(try fixture.look().state == (goes ? .removed : .live))
        #expect(try goes ? fixture.nothingStands() : fixture.everythingStands())
        let stopped = fixture.home.appendingPathComponent("stopped")
        #expect(FileManager.default.fileExists(atPath: stopped.path) == (goes && status != nil))
    }

    /// Quiet is not merged: its work is still kept, and said.
    @Test
    func aQuietWeekDoesNotExcuseUnmergedWork() throws {
        let fixture = try Fixture(state: "done")
        try fixture.lastUsed(daysAgo: 30)
        try fixture.write("two\n", to: fixture.tree.appendingPathComponent("file.txt"))
        try fixture.commit(fixture.tree, "work")
        #expect(try fixture.look().state == .kept)
        #expect(try fixture.everythingStands())
    }

    @Test
    func aSessionClaudeNoLongerListsIsOver() throws {
        let fixture = try Fixture(state: nil)
        #expect(try fixture.look().state == .removed)
    }

    /// No answer is not "nobody is there".
    @Test
    func anUnreadableListKeepsEverything() throws {
        let fixture = try Fixture()
        try fixture.write("error", to: fixture.home.appendingPathComponent("agents.json"))
        let found = try fixture.look()
        #expect(found.state == .kept)
        #expect(try fixture.everythingStands())
    }

    @Test
    func workNotOnTheMainBranchIsKept() throws {
        let fixture = try Fixture()
        try fixture.write("two\n", to: fixture.tree.appendingPathComponent("file.txt"))
        try fixture.commit(fixture.tree, "work")
        let found = try fixture.look()
        #expect(found.state == .kept)
        #expect(found.reason == "its work is not on main yet")
        #expect(try fixture.everythingStands())
    }

    /// Pushed from somewhere else after the session ended here.
    @Test
    func workOnlyOnGitHubIsKept() throws {
        let fixture = try Fixture()
        let elsewhere = fixture.home.appendingPathComponent("elsewhere")
        try fixture.git(fixture.home, "clone", "-q", "-b", fixture.branch, fixture.remote.path, elsewhere.path)
        try fixture.write("three\n", to: elsewhere.appendingPathComponent("file.txt"))
        try fixture.commit(elsewhere, "more")
        try fixture.git(elsewhere, "push", "-q", "origin", fixture.branch)
        #expect(try fixture.look().state == .kept)
        #expect(try fixture.everythingStands())
    }

    /// GitHub's squash merge leaves no commit of the branch on main.
    @Test
    func aSquashMergeCountsAsMerged() throws {
        let fixture = try Fixture()
        try fixture.write("two\n", to: fixture.tree.appendingPathComponent("file.txt"))
        try fixture.commit(fixture.tree, "work")
        try fixture.git(fixture.repository, "merge", "-q", "--squash", fixture.branch)
        try fixture.commit(fixture.repository, "squashed")
        try fixture.write("other\n", to: fixture.repository.appendingPathComponent("later.txt"))
        try fixture.commit(fixture.repository, "later")
        try fixture.git(fixture.repository, "push", "-q", "origin", "main")
        #expect(try fixture.look().state == .removed)
        #expect(try fixture.nothingStands())
    }

    @Test
    func squashedWorkThatWasRevertedIsKept() throws {
        let fixture = try Fixture()
        try fixture.write("two\n", to: fixture.tree.appendingPathComponent("file.txt"))
        try fixture.commit(fixture.tree, "work")
        try fixture.git(fixture.repository, "merge", "-q", "--squash", fixture.branch)
        try fixture.commit(fixture.repository, "squashed")
        try fixture.git(fixture.repository, "revert", "--no-edit", "HEAD")
        try fixture.git(fixture.repository, "push", "-q", "origin", "main")
        #expect(try fixture.look().state == .kept)
    }

    /// The handover note is Little Herd's own file, not somebody's work. Any
    /// other file beside it is.
    @Test
    func theHandoverNoteAloneIsNotWork() throws {
        let fixture = try Fixture()
        let notes = fixture.tree.appendingPathComponent("Documentation/transfers")
        try FileManager.default.createDirectory(at: notes, withIntermediateDirectories: true)
        try fixture.write("where it got to", to: notes.appendingPathComponent("wren-abc123.md"))
        try fixture.commit(fixture.tree, "note")
        #expect(try fixture.look(removing: false).state == .removable)
        try fixture.write("mine", to: notes.appendingPathComponent("other.md"))
        try fixture.commit(fixture.tree, "mine")
        #expect(try fixture.look(removing: false).state == .kept)
    }

    @Test(arguments: ["new.txt", "file.txt", ".env"])
    func filesThatExistNowhereElseAreKept(name: String) throws {
        let fixture = try Fixture()
        try fixture.write("changed", to: fixture.tree.appendingPathComponent(name))
        #expect(try fixture.look().state == .kept)
        #expect(try fixture.everythingStands())
    }

    @Test
    func aBuildFolderIsNotWork() throws {
        let fixture = try Fixture()
        let modules = fixture.tree.appendingPathComponent("node_modules")
        try FileManager.default.createDirectory(at: modules, withIntermediateDirectories: true)
        try fixture.write("x", to: modules.appendingPathComponent("x.js"))
        #expect(try fixture.look().state == .removed)
    }

    @Test
    func anotherBranchInTheFolderIsKept() throws {
        let fixture = try Fixture()
        try fixture.git(fixture.tree, "switch", "-q", "-c", "mine")
        #expect(try fixture.look().state == .kept)
        #expect(try fixture.everythingStands())
    }

    @Test
    func anUnreachableGitHubKeepsEverything() throws {
        let fixture = try Fixture()
        try fixture.git(fixture.repository, "remote", "set-url", "origin", "/nowhere.git")
        #expect(try fixture.look().state == .kept)
        #expect(try fixture.everythingStands())
    }

    /// A worktree nobody marked is somebody's own, whatever it is called.
    @Test
    func anUnmarkedWorktreeIsNeverLookedAt() throws {
        let fixture = try Fixture()
        try FileManager.default.removeItem(at: fixture.marker)
        let done = try fixture.shell(["/bin/sh", "-c", MoveLeftovers.command(removing: true)])
        #expect(MoveLeftovers.parse(done.output) == [])
        #expect(FileManager.default.fileExists(atPath: fixture.tree.path))
    }

    /// What the machine a session left keeps: a branch, and nothing else.
    @Test
    func theBranchLeftOnTheSourceGoesOnceGitHubsIsGone() throws {
        let fixture = try Fixture(state: nil)
        let old = "2026-01-01T00:00:00Z"
        func departed(_ branch: String, date: String, work: Bool = false) throws {
            if work { try fixture.write(branch, to: fixture.repository.appendingPathComponent("work.txt")) }
            try fixture.git(fixture.repository, "switch", "-q", "-c", branch)
            try fixture.git(fixture.repository, "add", "-A")
            try fixture.git(fixture.repository, date: date, "commit", "-q", "--allow-empty", "-m", "Carry")
            try fixture.git(fixture.repository, "switch", "-q", "main")
        }
        try departed("transfer/finished", date: old)
        try departed("transfer/unmerged", date: old, work: true)
        try departed("transfer/leaving-now", date: ISO8601DateFormatter().string(from: .now))
        try departed("transfer/still-there", date: old)
        try fixture.git(fixture.repository, "push", "-q", "origin", "transfer/still-there")
        try departed("mine", date: old)

        let done = try fixture.shell(["/bin/sh", "-c", MoveLeftovers.command(removing: true)])
        let rows = try #require(MoveLeftovers.parse(done.output))
        #expect(rows.map(\.branch) == [fixture.branch, "transfer/finished"])
        #expect(rows.allSatisfy { $0.state == .removed })
        let left = try fixture.git(fixture.repository, "branch", "--format=%(refname:short)")
        #expect(left.split(separator: "\n").map(String.init)
            == ["main", "mine", "transfer/leaving-now", "transfer/still-there", "transfer/unmerged"])
    }

    /// A round that got half way finishes on the next one.
    @Test
    func aFolderAlreadyGoneStillLosesItsBranch() throws {
        let fixture = try Fixture(state: nil)
        try fixture.git(fixture.repository, "worktree", "remove", fixture.tree.path)
        #expect(try fixture.look().state == .removed)
        #expect(try fixture.git(fixture.remote, "branch", "--list", fixture.branch).isEmpty)
    }

    @Test
    func noAnswerIsNotAnEmptyOne() {
        #expect(MoveLeftovers.parse("ssh: connect timed out") == nil)
        #expect(MoveLeftovers.parse("[]") == [])
    }
}

@MainActor
struct MoveLeftoverKeeperTests {
    private func leftover(_ state: MoveLeftover.State, _ branch: String = "transfer/wren") -> MoveLeftover {
        MoveLeftover(repository: "/r/barn", branch: branch, title: "Wren", state: state, reason: "x")
    }

    @Test
    func keptWorkIsSaidOnceAndARemovalNotAtAll() async throws {
        let name = "leftovers-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var said: [String] = []
        func round(_ found: [MoveLeftover]?) async {
            await MoveLeftoverKeeper(
                machines: { [.local()] },
                look: { _ in found.map { .success($0) } ?? .failure(.init(reason: .noAnswer)) },
                tell: { title, _ in said.append(title) }, defaults: defaults
            ).round()
        }
        await round([leftover(.removed, "transfer/other"), leftover(.live, "transfer/open")])
        #expect(said.isEmpty)
        await round([leftover(.kept)])
        await round([leftover(.kept)])
        // A machine that was asleep has not forgotten.
        await round(nil)
        await round([leftover(.kept)])
        #expect(said.count == 1)
        await round([])
        await round([leftover(.kept)])
        #expect(said.count == 2)
    }

    /// What ssh printed on 26 December 2026, before hanging; the link is made up.
    static let signIn = """
        # Tailscale SSH requires an additional check.
        # To authenticate, visit: https://login.tailscale.com/a/example
        """

    @Test
    func aMachineThatNeedsAPersonIsMentionedOnceAndASleepingOneNever() async throws {
        let name = "leftovers-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let blocked = MoveLeftovers.answer(Self.signIn, succeeded: false)
        let asleep = MoveLeftovers.answer("ssh: connect to host air port 22: Operation timed out", succeeded: false)
        #expect(blocked == .failure(.init(reason: .tailscaleSignIn)))
        #expect(asleep == .failure(.init(reason: .noAnswer)))

        func said(_ answers: [MoveLeftovers.Answer]) async -> Int {
            let queue = Mutex(answers)
            var said = 0
            let keeper = MoveLeftoverKeeper(
                machines: { [.local()] }, look: { _ in queue.withLock { $0.removeFirst() } },
                tell: { _, _ in said += 1 }, defaults: defaults
            )
            for _ in answers { await keeper.round() }
            return said
        }
        #expect(await said([blocked]) == 0)
        #expect(await said([blocked, blocked, blocked]) == 1)
        #expect(await said([blocked, .success([]), blocked]) == 0)
        #expect(await said([blocked, blocked, .success([]), blocked, blocked]) == 2)
        #expect(await said([asleep, asleep, asleep]) == 0)
    }

    @Test
    func theCommandRefusesUntilToldToRemove() {
        let answers = [(MachineConfiguration.local(), MoveLeftovers.Answer.success([leftover(.removable)]))]
        #expect(HerdCommand.tidy(answers, removing: false, json: false).code == 2)
        #expect(HerdCommand.tidy([(.local(), .success([leftover(.removed)]))], removing: true, json: false).code == 0)
        let silent = MoveLeftovers.answer(Self.signIn, succeeded: false)
        for json in [false, true] {
            #expect(HerdCommand.tidy([(.local(), silent)], removing: false, json: json).output.contains("sign in again"))
        }
    }
}
