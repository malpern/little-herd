import Foundation

/// What a moved session leaves on the machine it moved to, and when it may go.
///
/// A live move leaves a worktree, a `transfer/…` branch there and on GitHub,
/// and a row in `claude agents`, all on purpose: the session owns them. Nothing
/// took them away once it was over, so every move added three. See roadmap
/// item 14.
///
/// **It removes only what Little Herd made and nobody would miss**, and each
/// half of that is a check rather than a hope:
/// - *Made by us*: found by the `.live` marker `SuccessorRun` leaves beside the
///   worktree, never by looking for worktrees that resemble ours.
/// - *Over*: Claude lists the session as stopped, or no longer lists it, or it
///   finished its last turn and nobody has touched it for a week (Micah, 26
///   December: people rarely stop a session, so finished ones would pile up).
///   One waiting for a person is never over, and one that "failed" may only
///   have met a reboot, which Claude restarts on the next message.
/// - *Nothing lost*: the worktree is clean, and merging the branch into the
///   default branch would change nothing. That question, rather than "is each
///   commit on main", is what recognises a squash merge, and it is why the
///   empty commit a clean departure makes does not count as work.
///
/// The machine a session *left* keeps a branch too, from gathering up its work.
/// That one goes by the same question once GitHub's copy is gone, and says
/// nothing while it waits: a branch there is not somebody's unfinished session.
///
/// Anything it cannot establish keeps everything. Every deletion names the
/// commit that was checked, so work pushed in between makes git refuse.
nonisolated struct MoveLeftover: Equatable, Codable, Sendable {
    enum State: String, Codable, Sendable {
        /// The session is still there for somebody. Not litter.
        case live
        /// Over, and holding something the default branch does not.
        case kept
        /// Over and safe to take away; only a dry run answers this.
        case removable
        case removed
    }

    let repository: String
    let branch: String
    let title: String
    let state: State
    /// Why it was kept, as the end of "Kept because …".
    let reason: String

    var projectName: String { (repository as NSString).lastPathComponent }

    var sentence: String {
        switch state {
        case .live: "\(title) is still open in \(projectName)."
        case .kept: "\(title) has ended. Kept \(branch) in \(projectName) because \(reason)."
        case .removable: "\(title) has ended and its work is on the main branch. \(branch) can go."
        case .removed: "\(title) had ended and its work is on the main branch. Removed \(branch)."
        }
    }
}

nonisolated enum MoveLeftovers {
    /// Room for a fetch and a push per leftover. A machine with none answers
    /// from one directory listing.
    static let timeout: TimeInterval = 180

    /// How long a finished session is left in case somebody comes back to it.
    static let quietDays = 7

    static func command(removing: Bool) -> String {
        "python3 -c \(RemoteShell.quoted(script)) \(removing ? "remove" : "report")"
    }

    /// Nil when that is not an answer, which is not the same as having
    /// nothing left behind.
    static func parse(_ output: String) -> [MoveLeftover]? {
        guard let line = output.split(separator: "\n").last(where: { $0.hasPrefix("[") }) else {
            return nil
        }
        return try? JSONDecoder().decode([MoveLeftover].self, from: Data(line.utf8))
    }

    /// Directories a build puts back. Any other ignored file in the worktree,
    /// such as an `.env` or a database, exists nowhere else and keeps it.
    private static let rebuildable = [
        "node_modules", ".build", "build", "dist", "DerivedData", ".next", ".turbo",
        ".venv", "venv", "__pycache__", ".pytest_cache", "target", ".DS_Store",
    ]

    private static let script = """
        import glob, json, os, subprocess, sys, time
        removing = sys.argv[1] == "remove"
        rebuildable = {\(rebuildable.map { "\"\($0)\"" }.joined(separator: ", "))}
        \(ClaudeInstallationPaths.pythonLookup)
        class Keep(Exception):
            pass
        env = dict(os.environ, GIT_TERMINAL_PROMPT="0", GIT_SSH_COMMAND="ssh -o BatchMode=yes")
        def run(*args, timeout=60):
            try:
                return subprocess.run(args, capture_output=True, text=True, timeout=timeout, env=env)
            except Exception:
                return None
        def git(repo, *args, why=None):
            done = run("git", "-C", repo, *args)
            if done is None or done.returncode != 0:
                if why:
                    raise Keep(why)
                return None
            return done.stdout.strip()
        def sessions():
            done = run(claude, "agents", "--json", "--all", timeout=20) if claude else None
            try:
                return json.loads(done.stdout)
            except Exception:
                return None
        def within(path, folder):
            path, folder = os.path.realpath(path or "/"), os.path.realpath(folder)
            return path == folder or path.startswith(folder + os.sep)
        def adds_nothing(repo, main, tip, note):
            if git(repo, "merge-base", "--is-ancestor", tip, main) is not None:
                return True
            merged = git(repo, "merge-tree", "--write-tree", main, tip)
            if not merged:
                return False
            changed = git(repo, "diff", "--name-only", main, merged.split()[0])
            return changed is not None and set(changed.split("\\n")) <= {"", note}
        def origin(repo, branch):
            refs = git(repo, "ls-remote", "--symref", "origin", "HEAD", "refs/heads/" + branch, why="GitHub could not be reached")
            default = remote = None
            for line in refs.split("\\n"):
                left, _, name = line.partition("\\t")
                if left.startswith("ref: refs/heads/"):
                    default = left[len("ref: refs/heads/"):]
                elif name == "refs/heads/" + branch:
                    remote = left
            if not default or default == branch:
                raise Keep("the main branch could not be found")
            git(repo, "fetch", "-q", "--no-tags", "origin", default, why="GitHub could not be reached")
            return default, git(repo, "rev-parse", "FETCH_HEAD", why="the main branch could not be found"), remote
        def note_for(branch):
            return "Documentation/transfers/" + branch[len("transfer/"):] + ".md"
        def left_behind(repo):
            refs = git(repo, "for-each-ref", "refs/heads/transfer/", "--format=%(objectname) %(committerdate:unix) %(refname:short) %(worktreepath)")
            for line in (refs or "").split("\\n"):
                tip, _, rest = line.partition(" ")
                when, _, rest = rest.partition(" ")
                branch, _, tree = rest.partition(" ")
                marker = os.path.join(repo, ".claude", "worktrees", branch.replace("/", "-") + ".live")
                # A day, because a departure makes the branch before it pushes.
                if not branch or tree or os.path.exists(marker) or time.time() - int(when) < 86400:
                    continue
                try:
                    _, main, remote = origin(repo, branch)
                    if remote or not adds_nothing(repo, main, tip, note_for(branch)):
                        continue
                    if removing:
                        git(repo, "update-ref", "-d", "refs/heads/" + branch, tip, why="it changed")
                except Keep:
                    continue
                yield {"repository": repo, "branch": branch, "title": branch[len("transfer/"):],
                       "state": "removed" if removing else "removable", "reason": ""}
        def quiet(session):
            # Its transcript, because every message is written there. No
            # transcript is no evidence, so it counts as in use.
            files = glob.glob(os.path.join(home, ".claude", "projects", "*", (session.get("sessionId") or "?") + ".jsonl"))
            try:
                return bool(files) and time.time() - max(os.path.getmtime(f) for f in files) > \(quietDays) * 86400
            except OSError:
                return False
        def over(session):
            if session.get("state") == "stopped":
                return not session.get("pid")
            return session.get("state") == "done" and session.get("status") in (None, "idle") and quiet(session)
        def look(marker):
            tree = marker[:-len(".live")]
            slug = os.path.basename(tree)
            repo = os.path.dirname(os.path.dirname(os.path.dirname(tree)))
            row = {"repository": repo, "branch": slug.replace("transfer-", "transfer/", 1),
                   "title": slug.replace("transfer-", "", 1), "state": "kept", "reason": ""}
            try:
                listed = sessions()
                if listed is None:
                    raise Keep("Claude’s list of sessions could not be read")
                here = [s for s in listed if within(s.get("cwd"), tree)]
                if here and here[-1].get("name"):
                    row["title"] = here[-1]["name"]
                if not all(over(s) for s in here):
                    row["state"] = "live"
                    return row
                branch = row["branch"]
                standing = os.path.isdir(tree)
                if standing:
                    if git(tree, "symbolic-ref", "--short", "HEAD") != branch:
                        raise Keep("its folder is on a different branch")
                    if git(tree, "status", "--porcelain", "--untracked-files=all", why="its folder could not be read"):
                        raise Keep("it has changes that were never committed")
                    ignored = git(tree, "ls-files", "-o", "-i", "--exclude-standard", "--directory", why="its folder could not be read")
                    if any(not set(p.strip('"').rstrip("/").split("/")) & rebuildable for p in ignored.split("\\n") if p):
                        raise Keep("its folder has files git ignores, which exist nowhere else")
                default, main, remote = origin(repo, branch)
                if remote:
                    git(repo, "fetch", "-q", "--no-tags", "origin", branch, why="GitHub could not be reached")
                local = git(repo, "rev-parse", "--verify", "-q", "refs/heads/" + branch)
                for tip in {t for t in (local, remote) if t}:
                    if not adds_nothing(repo, main, tip, note_for(branch)):
                        raise Keep("its work is not on " + default + " yet")
                if not removing:
                    row["state"] = "removable"
                    return row
                for s in here:
                    # A finished session can still have an idle process.
                    if s.get("pid"):
                        run(claude, "stop", s["id"])
                    done = run(claude, "rm", s["id"])
                    if done is None or done.returncode != 0:
                        raise Keep("Claude would not remove the session")
                if os.path.isdir(tree):
                    git(repo, "worktree", "remove", tree, why="git would not remove its folder")
                git(repo, "worktree", "prune")
                if local:
                    git(repo, "update-ref", "-d", "refs/heads/" + branch, local, why="its branch changed while it was being removed")
                if remote:
                    git(repo, "push", "-q", "--force-with-lease=refs/heads/" + branch + ":" + remote,
                        "origin", ":refs/heads/" + branch, why="its branch on GitHub could not be removed")
                os.remove(marker)
                row["state"] = "removed"
            except Keep as keep:
                row["reason"] = str(keep)
            return row
        repositories = []
        for root in ("local-code", "code", "src", "Developer"):
            repositories += [os.path.dirname(g) for g in sorted(glob.glob(os.path.join(home, root, "*", ".git"))) if os.path.isdir(g)]
        rows = []
        for repo in repositories:
            rows += [look(m) for m in sorted(glob.glob(os.path.join(repo, ".claude", "worktrees", "transfer-*.live")))]
            rows += left_behind(repo)
        print(json.dumps(rows))
        """
}

nonisolated extension MoveLeftovers {
    /// Machines a move can land on. A NAS cannot hold a session, and a relayed
    /// machine is never logged in to.
    static func canHold(_ machine: MachineConfiguration) -> Bool {
        machine.connection == .local || machine.connection == .ssh
    }

    typealias Answer = Result<[MoveLeftover], Silence>

    /// Why a machine said nothing useful.
    struct Silence: Error, Equatable {
        let reason: RemoteUnavailability
    }

    static func answer(_ output: String, succeeded: Bool) -> Answer {
        if succeeded, let found = parse(output) { return .success(found) }
        return .failure(Silence(reason: .classify(standardError: output)))
    }

    static func look(on machine: MachineConfiguration, removing: Bool) async -> Answer {
        let command = command(removing: removing)
        let result = machine.connection == .local
            ? await SuccessorLocal.runReportingStatus(command: command, timeout: timeout)
            : await SSHCommandRunner.runReportingStatus(
                host: machine.sshDestination, command: command,
                identityFile: machine.identityFile, timeout: timeout
            )
        return answer(result.output, succeeded: result.succeeded)
    }
}

/// Looks after what moved sessions leave behind, for as long as the app runs.
///
/// A removal is not announced: nothing was lost and there is nothing to do.
/// Work that was kept is said once, because that branch is waiting for a person
/// and nothing else will mention it.
@MainActor
final class MoveLeftoverKeeper {
    static let toldKey = "moveLeftoversTold"

    private let machines: @MainActor () -> [MachineConfiguration]
    private let look: @Sendable (MachineConfiguration) async -> MoveLeftovers.Answer
    private let tell: @MainActor (_ title: String, _ body: String) -> Void
    private let defaults: UserDefaults
    private var task: Task<Void, Never>?
    private var failures: [String: Int] = [:]

    init(
        machines: @escaping @MainActor () -> [MachineConfiguration],
        look: @escaping @Sendable (MachineConfiguration) async -> MoveLeftovers.Answer = {
            await MoveLeftovers.look(on: $0, removing: true)
        },
        tell: @escaping @MainActor (String, String) -> Void,
        defaults: UserDefaults = .standard
    ) {
        self.machines = machines
        self.look = look
        self.tell = tell
        self.defaults = defaults
    }

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                // The wait comes first: a session that has just been asked to
                // restart after a reboot deserves the chance.
                try? await Task.sleep(for: .seconds(60 * 60))
                if Task.isCancelled { return }
                await self?.round()
            }
        }
    }

    func round() async {
        for machine in machines() where MoveLeftovers.canHold(machine) {
            let found: [MoveLeftover]
            switch await look(machine) {
            case let .success(answer):
                found = answer
                failures[machine.id.rawValue] = nil
            case let .failure(silence):
                report(silence, from: machine)
                continue
            }
            // Per machine, so one that is asleep keeps what it was told. A
            // branch that stops being kept is forgotten, and is news again if
            // it ever comes back.
            var told = defaults.dictionary(forKey: Self.toldKey) as? [String: [String]] ?? [:]
            let before = Set(told[machine.id.rawValue] ?? [])
            let kept = found.filter { $0.state == .kept }
            for leftover in kept where !before.contains(leftover.branch) {
                tell("\(leftover.title) ended on \(machine.shortName)", leftover.sentence)
            }
            told[machine.id.rawValue] = kept.map(\.branch)
            defaults.set(told, forKey: Self.toldKey)
        }
    }

    /// Said once, and only when it happens two hours running. A machine that is
    /// asleep or away is ordinary, and is never mentioned.
    private func report(_ silence: MoveLeftovers.Silence, from machine: MachineConfiguration) {
        guard silence.reason != .noAnswer, silence.reason != .nameNotFound else { return }
        failures[machine.id.rawValue, default: 0] += 1
        guard failures[machine.id.rawValue] == 2 else { return }
        tell(
            "Can’t tidy up on \(machine.shortName)",
            String(localized: silence.reason.detail(host: machine.sshDestination))
        )
    }
}

nonisolated extension HerdCommand {
    /// `little-herd tidy`: the same look the app takes every hour, asked for.
    static func tidy(
        _ arguments: [String],
        configurations: [MachineConfiguration],
        json: Bool
    ) -> (output: String, code: Int32) {
        let removing = arguments.contains("--yes")
        let answers = Handoff<[(MachineConfiguration, MoveLeftovers.Answer)]>()
        let semaphore = DispatchSemaphore(value: 0)
        Task.detached {
            var gathered: [(MachineConfiguration, MoveLeftovers.Answer)] = []
            for machine in configurations where MoveLeftovers.canHold(machine) {
                gathered.append((machine, await MoveLeftovers.look(on: machine, removing: removing)))
            }
            answers.value = gathered
            semaphore.signal()
        }
        semaphore.wait()
        return tidy(answers.value ?? [], removing: removing, json: json)
    }

    static func tidy(
        _ answers: [(MachineConfiguration, MoveLeftovers.Answer)],
        removing: Bool,
        json: Bool
    ) -> (output: String, code: Int32) {
        let waiting = answers.contains { (try? $0.1.get())?.contains { $0.state == .removable } == true }
        // 2 is "nothing changed, and --yes would": the contract `move` has.
        let code: Int32 = waiting && !removing ? 2 : 0
        if json {
            return (jsonArray(answers.flatMap { machine, answer -> [[String: String]] in
                switch answer {
                case let .success(found):
                    found.map { [
                        "machine": machine.name, "repository": $0.repository, "branch": $0.branch,
                        "title": $0.title, "state": $0.state.rawValue, "reason": $0.reason,
                    ] }
                case let .failure(silence):
                    [["machine": machine.name, "state": "unreachable", "reason": why(silence, machine)]]
                }
            }), code)
        }
        var lines = answers.flatMap { machine, answer -> [String] in
            switch answer {
            case let .success(found) where found.isEmpty: ["\(machine.name): nothing left behind"]
            case let .success(found): found.map { "\(machine.name): \($0.sentence)" }
            case let .failure(silence): ["\(machine.name): \(why(silence, machine))"]
            }
        }
        if code == 2 { lines.append("Nothing was removed. Add --yes to remove what can go.") }
        return (lines.joined(separator: "\n"), code)
    }

    private static func why(_ silence: MoveLeftovers.Silence, _ machine: MachineConfiguration) -> String {
        String(localized: silence.reason.detail(host: machine.sshDestination))
    }
}
