import Foundation
import Testing

@testable import LittleHerd

/// The Claude desktop app's sidebar after a move. Roadmap item 14.
@Suite("Desktop app sessions", .serialized)
struct DesktopAppSessionsTests {
    private let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appending(path: "desktop-sessions-\(UUID().uuidString)/acct/org")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    private func write(
        _ local: String, title: String, cli: String, archived: Bool = false,
        worktree: String? = "/r/.claude/worktrees/w", origin: String = "/r"
    ) throws {
        var json: [String: Any] = [
            "sessionId": local, "title": title, "cliSessionId": cli,
            "isArchived": archived, "originCwd": origin,
        ]
        if let worktree { json["worktreePath"] = worktree }
        try JSONSerialization.data(withJSONObject: json)
            .write(to: root.appending(path: "local_\(local).json"))
    }

    private var top: URL { root.deletingLastPathComponent().deletingLastPathComponent() }

    @Test
    func aMovedSessionIsFoundByItsCLISession() throws {
        try write("a", title: "Hihi", cli: "82fd18e2")
        try write("b", title: "Other", cli: "ffff")
        let found = DesktopAppSessions.listing(forCLISession: "82fd18e2", in: DesktopAppSessions.records(root: top))
        #expect(found?.localID == "a")
        #expect(found?.title == "Hihi")
    }

    @Test
    func anArchivedEntryIsNotListed() throws {
        try write("a", title: "Hihi", cli: "82fd18e2", archived: true)
        #expect(DesktopAppSessions.listing(forCLISession: "82fd18e2", in: DesktopAppSessions.records(root: top)) == nil)
    }

    /// The row is found by title, and titles repeat.
    @Test
    func aSharedTitleIsNeverPressed() throws {
        try write("a", title: "Setup", cli: "1", worktree: "/r/.claude/worktrees/a")
        try write("b", title: "Setup", cli: "2", worktree: "/r/.claude/worktrees/b")
        let all = DesktopAppSessions.records(root: top)
        #expect(!DesktopAppSessions.isSafeToArchive(all.first { $0.localID == "a" }!, among: all))
    }

    /// Archiving removes the worktree, so it must be the session's own.
    @Test
    func aWorktreeAnotherSessionUsesIsNeverRemoved() throws {
        try write("a", title: "tester-tester", cli: "1", worktree: "/m/.claude/worktrees/onboarding")
        try write("b", title: "Onboarding", cli: "2", worktree: "/m/.claude/worktrees/onboarding")
        let all = DesktopAppSessions.records(root: top)
        #expect(!DesktopAppSessions.isSafeToArchive(all.first { $0.localID == "a" }!, among: all))
    }

    @Test
    func aSessionInTheRepositoryItselfIsNeverArchived() throws {
        try write("a", title: "In repo", cli: "1", worktree: nil)
        try write("b", title: "Repo root", cli: "2", worktree: "/r", origin: "/r")
        let all = DesktopAppSessions.records(root: top)
        for record in all { #expect(!DesktopAppSessions.isSafeToArchive(record, among: all)) }
    }

    @Test
    func itsOwnWorktreeAndAUniqueTitleIsSafe() throws {
        try write("a", title: "Hihi", cli: "1")
        try write("b", title: "Other", cli: "2", worktree: "/r/.claude/worktrees/other")
        let all = DesktopAppSessions.records(root: top)
        #expect(DesktopAppSessions.isSafeToArchive(all.first { $0.localID == "a" }!, among: all))
    }

    /// Unsafe means the button is never even looked for.
    @Test
    func unsafeIsReportedWithoutPressing() async throws {
        try write("a", title: "Setup", cli: "1", worktree: "/r/.claude/worktrees/a")
        try write("b", title: "Setup", cli: "2", worktree: "/r/.claude/worktrees/b")
        let result = await DesktopAppSessions.tidy(cliSession: "1", root: top) { _ in
            Issue.record("pressed an unsafe session")
            return nil
        }
        #expect(result == .listed(title: "Setup", why: .unsafe))
    }

    /// The record is the proof: a press the app did not act on is not success.
    @Test
    func aPressIsOnlySuccessOnceTheRecordSaysArchived() async throws {
        try write("a", title: "Hihi", cli: "1")
        let root = self.root
        let archived = await DesktopAppSessions.tidy(cliSession: "1", root: top) { _ in
            try? JSONSerialization.data(withJSONObject: [
                "sessionId": "a", "title": "Hihi", "cliSessionId": "1", "isArchived": true,
                "worktreePath": "/r/.claude/worktrees/w", "originCwd": "/r",
            ]).write(to: root.appending(path: "local_a.json"))
            return nil
        }
        #expect(archived == .archived(title: "Hihi"))
    }

    @Test
    func aRefusedPressLeavesItListed() async throws {
        try write("a", title: "Hihi", cli: "1")
        let result = await DesktopAppSessions.tidy(cliSession: "1", root: top) { _ in .notOnThisDesktop }
        #expect(result == .listed(title: "Hihi", why: .notOnThisDesktop))
        #expect(await DesktopAppSessions.tidy(cliSession: "nobody", root: top) { _ in nil } == nil)
    }

    @Test
    func theLandingSaysWhatHappened() {
        var outcome = SuccessorOutcome(result: .landed, failingStep: nil, output: "")
        outcome.originalRetired = .retired
        outcome.desktopSidebar = .archived(title: "Hihi")
        #expect(outcome.liveLandingSentence.hasSuffix("Its old copy, “Hihi”, was archived in the Claude app."))
        outcome.desktopSidebar = .listed(title: "Hihi", why: .notAllowed)
        #expect(outcome.liveLandingSentence.contains("“Hihi” is still in the Claude app’s sidebar"))
        #expect(outcome.liveLandingSentence.contains("Accessibility"))
        outcome.desktopSidebar = nil
        #expect(!outcome.liveLandingSentence.contains("sidebar"))
    }
}
