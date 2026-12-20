import AppKit
import ApplicationServices
import Foundation

/// The Claude desktop app's own list of Code sessions, and archiving a moved
/// session's old copy from it. Roadmap item 14.
///
/// A live move closes the original's process, but a session the desktop app
/// started stays in its sidebar, and typing into it there starts it again on
/// this Mac, so the conversation would carry on in two places. The app offers
/// no outside way to archive (no shortcut, menu item, link or command; its
/// `archive_session` tool is only given to sessions running inside it), so
/// this reads the app's per-session records to know a session is listed, and
/// presses the row's own Archive item through Accessibility when it safely can.
/// Whenever it cannot, the landing message says so instead.
nonisolated enum DesktopAppSessions {
    static let bundleIdentifier = "com.anthropic.claudefordesktop"

    /// One `local_<id>.json` the app writes per session, reduced to what this needs.
    struct Record: Equatable, Sendable {
        let localID: String
        let title: String
        let isArchived: Bool
        /// Every CLI session id the record names. A desktop session can
        /// change its CLI session on resume, so both fields are matched.
        let cliSessions: Set<String>
        let worktreePath: String?
        let originDirectory: String?
    }

    /// What became of the sidebar entry, for the landing message.
    enum Sidebar: Equatable, Sendable {
        case archived(title: String)
        case listed(title: String, why: Why)
    }

    enum Why: Equatable, Sendable {
        case notAllowed, notRunning, notOnThisDesktop, notFound, unsafe, unconfirmed
    }

    static var defaultRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Claude/claude-code-sessions")
    }

    /// The records under `root`, which nests them two directories deep (account, then org).
    static func records(root: URL = defaultRoot) -> [Record] {
        guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else {
            return []
        }
        var found: [Record] = []
        for case let url as URL in walker
        where url.lastPathComponent.hasPrefix("local_") && url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let localID = json["sessionId"] as? String
            else { continue }
            let ids = ["cliSessionId", "lastAssistantCliSessionId"].compactMap { json[$0] as? String }
            found.append(Record(
                localID: localID,
                title: json["title"] as? String ?? "",
                isArchived: json["isArchived"] as? Bool ?? false,
                cliSessions: Set(ids),
                worktreePath: json["worktreePath"] as? String,
                originDirectory: json["originCwd"] as? String
            ))
        }
        return found
    }

    /// The live sidebar entry for a CLI session, if the desktop app lists one.
    static func listing(forCLISession id: String, in records: [Record]) -> Record? {
        records.first { !$0.isArchived && $0.cliSessions.contains(id) }
    }

    /// Whether pressing Archive by title could only ever reach this session and
    /// remove nothing another session needs.
    ///
    /// The row is found by its title, and titles repeat ("Raspberry Pi 5
    /// Sandpiper setup" twice in the sidebar measured on 15 November), so a
    /// shared title is refused. Archiving also removes the session's worktree,
    /// so it must have one of its own: a session in the repository itself, or
    /// in a worktree another listed session also uses, is refused.
    static func isSafeToArchive(_ record: Record, among records: [Record]) -> Bool {
        let others = records.filter { !$0.isArchived && $0.localID != record.localID }
        guard !record.title.isEmpty, !others.contains(where: { $0.title == record.title }) else {
            return false
        }
        guard let worktree = record.worktreePath, !worktree.isEmpty,
              worktree != record.originDirectory
        else { return false }
        return !others.contains { $0.worktreePath == worktree || $0.originDirectory == worktree }
    }

    /// After a live landing from this Mac: archive the old copy if it is in the
    /// sidebar and it is safe, otherwise say it is still there. Nil when the
    /// desktop app does not list the session at all.
    static func tidy(
        cliSession: String,
        root: URL = defaultRoot,
        press: @Sendable (String) async -> Why? = { await pressArchive(title: $0) }
    ) async -> Sidebar? {
        let all = records(root: root)
        guard let record = listing(forCLISession: cliSession, in: all) else { return nil }
        guard isSafeToArchive(record, among: all) else {
            return .listed(title: record.title, why: .unsafe)
        }
        if let why = await press(record.title) {
            return .listed(title: record.title, why: why)
        }
        // The app's own record is the proof, not the click.
        for _ in 0..<20 {
            if !(records(root: root).contains { $0.localID == record.localID && !$0.isArchived }) {
                return .archived(title: record.title)
            }
            try? await Task.sleep(for: .milliseconds(250))
        }
        return .listed(title: record.title, why: .unconfirmed)
    }

    static func sentence(_ sidebar: Sidebar?) -> String {
        switch sidebar {
        case nil:
            return ""
        case .archived(let title):
            return " Its old copy, “\(title)”, was archived in the Claude app."
        case .listed(let title, let why):
            let base = " “\(title)” is still in the Claude app’s sidebar; archive it there so it isn’t continued twice."
            return why == .notAllowed
                ? base + " To have Little Herd do this, allow it under Accessibility in System Settings."
                : base
        }
    }

    // MARK: - Accessibility

    /// Presses Archive in the row's own menu. Nil when the press went through,
    /// which `tidy` then checks against the app's record.
    ///
    /// Only when the window is on this desktop and the app is not hidden:
    /// measured on 15 November, a hidden app exposes none of its web content,
    /// and a window on another Space is not listed at all. It never unhides,
    /// raises or moves the window.
    @MainActor
    static func pressArchive(title: String) async -> Why? {
        guard AXIsProcessTrusted() else { return .notAllowed }
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first
        else { return .notRunning }
        guard !app.isHidden else { return .notOnThisDesktop }

        let element = AXUIElementCreateApplication(app.processIdentifier)
        // Electron builds its accessibility tree only for a client that asks.
        AXUIElementSetAttributeValue(element, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        let windows = (value(element, kAXWindowsAttribute) as? [AXUIElement]) ?? []
        guard !windows.isEmpty else { return .notOnThisDesktop }

        let label = "More options for \(title)"
        guard let button = windows.lazy.compactMap({ first(in: $0, where: { el in
            role(el) == kAXPopUpButtonRole && description(el) == label
        }) }).first
        else { return .notFound }

        AXUIElementPerformAction(button, kAXPressAction as CFString)
        var item: AXUIElement?
        for _ in 0..<10 where item == nil {
            try? await Task.sleep(for: .milliseconds(200))
            item = first(in: element, where: { el in
                role(el) == kAXMenuItemRole && (name(el) == "Archive" || description(el) == "Archive")
            })
        }
        guard let item else {
            dismissMenu(pid: app.processIdentifier)
            return .notFound
        }
        AXUIElementPerformAction(item, kAXPressAction as CFString)
        return nil
    }

    /// Asks macOS to show the Accessibility prompt for Little Herd.
    @MainActor
    static func requestAccess() {
        // The constant's value; the imported global is not concurrency-safe.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    private static func dismissMenu(pid: pid_t) {
        for down in [true, false] {
            CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: down)?.postToPid(pid)
        }
    }

    private static func value(_ element: AXUIElement, _ attribute: String) -> AnyObject? {
        var result: AnyObject?
        AXUIElementCopyAttributeValue(element, attribute as CFString, &result)
        return result
    }

    private static func role(_ element: AXUIElement) -> String? { value(element, kAXRoleAttribute) as? String }
    private static func name(_ element: AXUIElement) -> String? { value(element, kAXTitleAttribute) as? String }
    private static func description(_ element: AXUIElement) -> String? {
        value(element, kAXDescriptionAttribute) as? String
    }

    /// Depth-first, bounded, so a pathological tree costs a fixed amount.
    private static func first(in root: AXUIElement, where match: (AXUIElement) -> Bool) -> AXUIElement? {
        var stack: [(AXUIElement, Int)] = [(root, 0)]
        var visited = 0
        while let (element, depth) = stack.popLast(), visited < 40_000 {
            visited += 1
            if match(element) { return element }
            guard depth < 80 else { continue }
            for child in ((value(element, kAXChildrenAttribute) as? [AXUIElement]) ?? []).reversed() {
                stack.append((child, depth + 1))
            }
        }
        return nil
    }
}
