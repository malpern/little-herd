import Foundation

/// Which agent binary a successor is allowed to be started with.
///
/// **Never the path the destination reported.** `AgentInstallation.path` is
/// parsed out of a shell script's output on the machine being asked, so a
/// machine that is compromised — or merely answering something other than what
/// we think — chooses the binary the source will then execute on it. The app
/// only prints that path today; starting a successor with it would make it an
/// execution primitive handed over by the destination.
///
/// So the reported path is treated as a claim to be checked rather than an
/// instruction to be followed: it is accepted only if it ends in a location we
/// have measured an agent working from, and rejected otherwise.
nonisolated enum SuccessorBinary {
    /// Measured, not guessed. Every one of these was run over plain ssh on a
    /// machine in this herd and answered; `/opt/homebrew/bin/codex` is
    /// deliberately absent because it does **not** — it dies with
    /// `env: node: No such file or directory` under a non-interactive shell,
    /// which is the same PATH lesson the probe already learned.
    static let allowedSuffixes: [AgentTaskProvider: [String]] = [
        // **The third is the Claude desktop app's own copy**, and it is where
        // the mini actually keeps its agent: the herd reported
        // `~/Library/Application Support/Claude/claude-code/<version>/claude.app/
        // Contents/MacOS/claude`, which every transfer to that machine was
        // refused for. Found by moving a real session rather than a fixture —
        // the departure succeeded, the branch was pushed, and the arrival was
        // turned away at the last gate.
        //
        // The version is deliberately not in the suffix: it changes under you,
        // and pinning it would mean this refusing again on the next update. The
        // bundle path is specific enough to be worth the same trust as the
        // other two, and it was measured the same way — run over plain ssh on
        // the mini, and it answered.
        .claude: [
            "/.local/bin/claude",
            "/.claude/local/claude",
            "/claude.app/Contents/MacOS/claude",
            // linux's Claude when it was installed by mise. `latest` is mise's own
            // symlink to the newest version, so the path survives upgrades.
            // Run over plain ssh on linux, 15 November: 2.1.325 answered.
            "/.local/share/mise/installs/claude/latest/claude",
        ],
        .codex: ["/.local/bin/codex"],
    ]

    /// The path to start, or nil if the destination offered something else.
    ///
    /// Absolute paths only: a relative path would be resolved against whatever
    /// directory the successor happens to start in, which is exactly the sort
    /// of thing an attacker gets to choose.
    static func accept(
        _ reportedPath: String,
        for provider: AgentTaskProvider
    ) -> String? {
        guard reportedPath.hasPrefix("/"), !reportedPath.contains("..") else { return nil }
        if provider == .codex && CodexInstallationPaths.applicationBundles.contains(reportedPath) {
            return reportedPath
        }
        // The whole path, not a suffix: `/tmp/usr/bin/claude` is not this.
        if provider == .claude && reportedPath == ClaudeInstallationPaths.linuxPackage {
            return reportedPath
        }
        return allowedSuffixes[provider]?.contains(where: { reportedPath.hasSuffix($0) }) == true
            ? reportedPath : nil
    }
}
