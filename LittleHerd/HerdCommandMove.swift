import Foundation

/// `little-herd move <session> --to <machine> [--yes]`.
///
/// **The one verb that changes something, and the reason the CLI was deferred
/// until it was decided rather than arrived at.** Every transfer until now
/// began with a human picking a card up and dropping it on an animal. This
/// removes that by construction: an agent that can call `move` can send its own
/// work to another machine, spend tokens there and push branches with nobody
/// dragging anything.
///
/// The answer is the house rule this herd's other tools already use, copied
/// from `attgw` and `yarm` rather than invented: **reads are automatic, a write
/// prints the change and refuses without `--yes`,** and the exit code carries
/// the contract — `0` applied, `1` error, `2` refused and *nothing changed*.
/// The `2` exists precisely so "I refused" cannot be mistaken for "I did it".
///
/// **It runs the dashboard's own code path**, not a second one. Assembly,
/// sign-in check, departure and arrival all go through `TransferDriver` and
/// `TransferRunners`, which is what makes a transfer started here evidence
/// about a transfer started by a drag. A parallel implementation would have
/// tested itself and nothing else.
extension HerdCommand {
    /// Where the work would go, and what would be true afterwards.
    struct Plan {
        let session: AgentSession
        let origin: MachineConfiguration
        let destination: MachineConfiguration
        let branch: String
        var crossing = AccountCrossing.notChecked
        var allowsAccountChange = false
    }

    /// Resolves a machine the way somebody would type it: its short name, its
    /// full name, or its id, case-insensitively, and a prefix will do.
    ///
    /// Ambiguity is refused rather than guessed at, for the same reason a
    /// session prefix is — picking one of two would eventually move work to
    /// the wrong machine, and that is a mistake nobody would see until later.
    /// A refusal carrying the sentence to print. `String` is not an `Error`,
    /// and the words are the whole payload here.
    struct Unresolved: Error { let message: String }

    static func machine(
        matching wanted: String,
        in configurations: [MachineConfiguration]
    ) -> Result<MachineConfiguration, Unresolved> {
        let needle = wanted.lowercased()
        let exact = configurations.filter {
            $0.id.rawValue.lowercased() == needle
                || $0.shortName.lowercased() == needle
                || $0.name.lowercased() == needle
        }
        let matches = exact.isEmpty
            ? configurations.filter {
                $0.id.rawValue.lowercased().hasPrefix(needle)
                    || $0.shortName.lowercased().hasPrefix(needle)
                    || $0.name.lowercased().hasPrefix(needle)
            }
            : exact

        guard let first = matches.first else {
            let known = configurations.map(\.shortName).joined(separator: ", ")
            return .failure(Unresolved(
                message: "little-herd: no machine matching “\(wanted)”. Known: \(known)"
            ))
        }
        guard matches.count == 1 else {
            let names = matches.map(\.shortName).joined(separator: ", ")
            return .failure(Unresolved(
                message: "little-herd: “\(wanted)” matches \(matches.count) machines: \(names)"
            ))
        }
        return .success(first)
    }

    /// What a refused-because-not-confirmed answer says.
    ///
    /// It prints the change first and in full, because the point of refusing is
    /// that somebody reads it before saying yes. The branch name is on it
    /// deliberately: that is where the work will be, and it is the thing to go
    /// looking for if anything goes wrong later.
    /// Whether this move would carry the session's transcript, which is a
    /// preference the person set and a fact they should see before saying yes.
    static var carriesTranscript: Bool {
        LittleHerdPreferences.carriesTranscript
    }

    /// Whether the carry would go unscrubbed. On unless the scrub was turned on.
    static var carriesUnscrubbed: Bool {
        LittleHerdPreferences.carriesUnscrubbed
    }

    /// **Consent, in the plan.** A transcript is everything the session ever
    /// saw — file contents, command output, whatever was pasted — and the
    /// brief is a summary an agent chose to write. That difference belongs in
    /// front of the person before `--yes`, not in a comment. Blank when the
    /// preference is off or the session cannot be carried, so the plan does
    /// not mention a thing that will not happen.
    static func carryNotice(for plan: Plan) -> String {
        guard carriesTranscript, TranscriptCarry.canCarry(plan.session) else { return "" }
        // Only this Mac's transcripts are carried (`TransferDriver.Carry`), so
        // a session elsewhere arrives with a brief, and the plan says so
        // rather than promising a history it will not send.
        guard willCarry(plan) else {
            return """

                Its history stays on \(plan.origin.shortName): only sessions on this Mac \
                are carried, so the successor starts from a brief the session writes.
                """
        }
        return """

            This will carry the session's TRANSCRIPT to \(plan.destination.shortName) \
            — its whole history — and the successor will resume it rather than start \
            from a brief. \(carriesUnscrubbed
                ? "It will be sent UNSCRUBBED: every byte the session saw, secrets included."
                : "Recognisable secrets are scrubbed first, which is best-effort and not a guarantee.") \
            Turn off the carriesTranscript preference to send a brief instead.
            """
    }

    static func willCarry(_ plan: Plan) -> Bool {
        carriesTranscript && TranscriptCarry.canCarry(plan.session) && plan.origin.connection == .local
    }

    static func plannedChange(_ plan: Plan, remedy: TransferRemedy = .none, json: Bool) -> String {
        if json {
            var row = [
                "applied": "false",
                "exit_reason": "confirmation_required",
                "session": shortIdentifier(plan.session.id),
                "title": plan.session.displayTitle,
                "from": plan.origin.shortName,
                "to": plan.destination.shortName,
                "branch": plan.branch,
                "carries_transcript": willCarry(plan) ? "true" : "false",
            ]
            if let note = plan.crossing.shortNote { row["account"] = note }
            if case .offer(_, let command) = remedy { row["fix_command"] = command }
            return jsonArray([row])
        }
        return """
            little-herd would move this work:

              session      \(shortIdentifier(plan.session.id))  \(plan.session.displayTitle)
              from         \(plan.origin.shortName)
              to           \(plan.destination.shortName)
              branch       \(plan.branch)

            If the destination keeps a live session, the one it leaves is
            closed once that copy is running, unless it is mid-turn. A one-shot
            move leaves it open, so the worst case is work sitting on a branch
            nobody merged.
            \(accountNotice(for: plan))\(carryNotice(for: plan))\(fixNotice(remedy))
            Nothing has been changed. Re-run with \(confirmation(for: plan)) to do it.
            """
    }

    /// Blank when both sides are the same account.
    static func accountNotice(for plan: Plan) -> String {
        guard let said = plan.crossing.explanation(destination: plan.destination.shortName)
        else { return "" }
        return "\n\(said)\n"
    }

    /// Everything it takes to say yes to this one.
    static func confirmation(for plan: Plan) -> String {
        plan.crossing == .crosses ? "--yes --allow-account-change" : "--yes"
    }

    /// What `--fix` would do first, when there is a gap it can close.
    ///
    /// **Named before `--yes`, because it runs a command on another machine.**
    /// A clone or an install is a real change to a destination — heavier than
    /// moving work — so the exact command is shown and nothing happens without
    /// the confirmation, the same contract the move itself keeps.
    static func fixNotice(_ remedy: TransferRemedy) -> String {
        switch remedy {
        case .offer(let summary, let command):
            return """

                First, --fix will run this on the destination:
                  \(summary)
                  \(command)

                """
        case .explain(let text):
            return """

                --fix cannot help here: \(text)

                """
        case .none:
            return ""
        }
    }
}

extension HerdCommand {
    /// Runs the move, printing each step as it starts.
    ///
    /// **Blocking, and safe to be**, for the same reason `sampleBlocking` is:
    /// everything awaited here is `nonisolated` — the driver, the runners, the
    /// executor and the sign-in probe. The deadlock this project already found
    /// came from blocking the main thread on work that hopped *back* to the
    /// main actor to finish, and nothing on this path does.
    static func performMove(
        _ plan: Plan,
        herd: [DestinationAccount],
        json: Bool,
        log: @escaping @Sendable (String) -> Void
    ) -> (output: String, code: Int32) {
        let assembled = TransferAssembly.request(
            session: plan.session,
            from: plan.origin.id,
            to: plan.destination.id,
            in: herd,
            check: TransferAssembly.check,
            allowsAccountChange: plan.allowsAccountChange
        )
        guard case .success(let request) = assembled else {
            guard case .failure(let refusal) = assembled else {
                return ("little-herd: could not assemble the transfer", 1)
            }
            // A refusal is not a failed transfer; it is one that never started,
            // and the words are the app's own rather than a second opinion.
            return ("little-herd: \(reason(refusal))", 1)
        }

        let outcome = Handoff<SuccessorOutcome>()
        let semaphore = DispatchSemaphore(value: 0)
        let destination = plan.destination
        let origin = plan.origin

        Task.detached {
            // The same question the dashboard asks before anything leaves this
            // machine, and for the same measured reason: a destination whose
            // token expired would otherwise push a branch, build a worktree and
            // start an agent before failing on something knowable in one step.
            var authRefusal: String?
            if !request.destinationAgentPath.isEmpty {
                log("checking \(destination.shortName) can sign in")
                log("agent: \(request.destinationAgentPath)")
                let state = await AgentAuthVerifier.verify(
                    install: AgentInstallation(
                        provider: request.provider,
                        // The version is not a question this asks; the path and
                        // the provider are what the probe runs.
                        version: "",
                        path: request.destinationAgentPath
                    ),
                    isLocal: destination.connection == .local,
                    host: destination.sshDestination,
                    identityFile: destination.identityFile
                )
                if case .refused(let why) = state { authRefusal = why }
            }

            // **Wrapped so a failure names the command that failed.** The
            // first live run through this verb reported `departure(.brief, "")`
            // — the right step and nothing else, because `SuccessorLocal`
            // returns exactly an empty string when a process will not start,
            // and an empty string is indistinguishable from a command that ran
            // and said nothing. A tool that runs commands on your machines
            // should be able to tell you which one it was.
            let inner = TransferRunners.departure(for: origin)
            let prepared = await TransferDriver.prepare(
                request,
                authRefusal: authRefusal,
                destinationName: destination.shortName,
                destinationCommand: { command in
                    await TransferRunners.command(for: destination)(command)
                },
                note: log,
                carry: carriesTranscript ? TransferDriver.Carry(
                    localSourceHome: origin.connection == .local ? NSHomeDirectory() : nil,
                    sourceCommand: TransferRunners.command(for: origin),
                    copy: TransferRunners.copy(to: destination),
                    destinationHome: NSHomeDirectory(),
                    scratchRoot: TransferAssembly.scratchRoot,
                    redacts: !carriesUnscrubbed
                ) : nil,
                departure: { step in
                    log("\(step.purpose)")
                    let out = await inner(step)
                    if !out.succeeded {
                        log("failed: \(step.command)")
                        let said = out.text.trimmingCharacters(
                            in: .whitespacesAndNewlines
                        )
                        log(said.isEmpty ? "it said nothing at all" : "said: \(said)")
                    }
                    return out
                }
            )

            switch prepared {
            case .blocked(let blocked):
                outcome.value = blocked
            case .ready(_, let steps):
                let run = TransferRunners.arrival(for: destination)
                var landed = await SuccessorExecutor.execute(
                    steps: steps,
                    run: run,
                    progress: { purpose in log("\(purpose)") }
                )
                landed.originalRetired = await TransferDriver.retireOriginal(
                    after: landed,
                    sessionIdentifier: request.sessionIdentifier,
                    sourceCommand: TransferRunners.command(for: origin)
                )
                if let retired = landed.originalRetired { log("original: \(retired)") }
                if origin.connection == .local,
                   landed.originalRetired == .retired || landed.originalRetired == .gone {
                    landed.desktopSidebar = await DesktopAppSessions.tidy(cliSession: request.sessionIdentifier)
                    if let sidebar = landed.desktopSidebar { log("claude app: \(sidebar)") }
                }
                outcome.value = landed
            }
            semaphore.signal()
        }
        // **Pumped, not blocked, and that is the fix rather than the cap.**
        //
        // This used to be a bare `semaphore.wait()`, and `move` hung at the
        // sign-in probe: main thread parked in `_dispatch_semaphore_wait_slow`,
        // every worker idle, and no `ssh` in the process tree — the inner work
        // never started at all. `AgentAuthVerifier.verify` is not the culprit;
        // called from a test, with nothing blocking anything, it answers in
        // seven seconds against the same machine. Blocking the thread is.
        //
        // This project has the lesson written down once already, from the
        // opposite direction: an earlier CLI "blocked the main thread on a
        // semaphore while awaiting work that hopped back to the main actor to
        // finish — a deadlock". `sampleBlocking` survives it because a probe
        // touches nothing here; a transfer reaches further, and reached far
        // enough to find the same wall.
        //
        // So the thread stays alive and services whatever wants it, and the
        // wait is a poll rather than a park.
        //
        // **Bounded, because an unbounded wait is a hang with no story.**
        // Seen on 6 September: the sign-in probe suspended and never resumed —
        // main thread parked on this semaphore, every worker thread idle, no
        // `ssh` process ever spawned — and the command sat there for
        // twenty-seven minutes saying nothing. The probe's own 90-second
        // watchdog cannot help, because whatever failed happened before it
        // started.
        //
        // The cap is the sum of what the steps are allowed plus room: an agent
        // may have half an hour and a check fifteen minutes. Reaching it means
        // something is wrong with this tool rather than with the transfer, and
        // it says so in those terms rather than inventing a result.
        let deadline = Date().addingTimeInterval(70 * 60)
        var finished = semaphore.wait(timeout: .now()) == .success
        while !finished, Date() < deadline {
            // A short slice: long enough not to spin, short enough that a
            // transfer which finishes early is not left sitting here.
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
            finished = semaphore.wait(timeout: .now()) == .success
        }
        guard finished else {
            return (
                "little-herd: gave up waiting. Nothing here timed out — the "
                    + "transfer stopped reporting, which is a fault in this "
                    + "command rather than an answer about the work. Check "
                    + "whether a branch was pushed before trusting anything.",
                1
            )
        }

        guard let result = outcome.value else {
            return ("little-herd: the transfer reported nothing", 1)
        }

        let phase = TransferPhase.finished(result)
        if json {
            return (
                jsonArray([[
                    "applied": result.result == SuccessorOutcome.Result.landed ? "true" : "false",
                    "result": String(describing: result.result),
                    "branch": request.transfer.branch,
                    "left_a_branch": phase.leftABranch ? "true" : "false",
                    "detail": phase.detail,
                    "output": result.output,
                ]]),
                result.result == SuccessorOutcome.Result.landed ? 0 : 1
            )
        }

        var lines = ["", phase.detail]
        // **And what it actually said.** `detail` is the sentence for the
        // *state* — "It never started, so nothing was changed anywhere" — and
        // the dashboard pairs it with the output in a window. Printing only
        // the sentence made the first live run through this verb report a
        // refusal with no reason attached, which is a tool that knows why and
        // will not say.
        let said = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
        if !said.isEmpty {
            lines.append("")
            lines.append(contentsOf: said.split(separator: "\n").map { "  \($0)" })
        }
        if phase.leftABranch {
            lines.append("")
            lines.append("  branch  \(request.transfer.branch)")
        }
        return (
            lines.joined(separator: "\n"),
            result.result == SuccessorOutcome.Result.landed ? 0 : 1
        )
    }
}

extension HerdCommand {
    /// Parses `move`, finds what it names, and either describes the change or
    /// makes it.
    static func move(
        _ rest: [String],
        configurations: [MachineConfiguration],
        json: Bool
    ) -> (output: String, code: Int32) {
        let arguments = Array(rest.dropFirst())
        guard let wanted = arguments.first(where: { !$0.hasPrefix("-") }) else {
            return (
                "usage: little-herd move <session> --to <machine> [--yes] [--json]",
                1
            )
        }
        guard let toIndex = arguments.firstIndex(of: "--to"),
              arguments.indices.contains(toIndex + 1)
        else {
            return ("little-herd: move needs --to <machine>", 1)
        }
        let confirmed = arguments.contains("--yes")

        let sampled = sampleBlocking(configurations)
        let found = sampled.flatMap { configuration, snapshot in
            (snapshot?.agentSessions ?? [])
                .filter {
                    bareIdentifier($0.id).hasPrefix(wanted) || $0.id.hasPrefix(wanted)
                }
                .map { (configuration, $0) }
        }
        guard let (origin, session) = found.first else {
            return ("little-herd: no session starting “\(wanted)”", 1)
        }
        guard found.count == 1 else {
            let where_ = found.map { "\(shortIdentifier($0.1.id)) on \($0.0.name)" }
            return (
                "little-herd: “\(wanted)” matches \(found.count) sessions: "
                    + where_.joined(separator: ", "),
                1
            )
        }

        let destination: MachineConfiguration
        switch machine(matching: arguments[toIndex + 1], in: configurations) {
        case .failure(let unresolved): return (unresolved.message, 1)
        case .success(let found): destination = found
        }
        guard destination.id != origin.id else {
            return ("little-herd: “\(destination.shortName)” is where it already is", 1)
        }

        let herd = destinationAccounts(from: sampled)
        let plan = Plan(
            session: session,
            origin: origin,
            destination: destination,
            branch: TransferAssembly.branch(for: session),
            crossing: AccountCrossing.between(session, and: destination.id, in: herd),
            allowsAccountChange: arguments.contains("--allow-account-change")
        )

        // **`--fix` offers to close a gap on the destination first.** A
        // machine that lacks the checkout or the agent is not eligible; with
        // `--fix`, the remedy the herd already knows how to name is run on that
        // machine, and only then does the move go ahead. Without `--fix` a gap
        // is still just a refusal, as before.
        let fixing = arguments.contains("--fix")
        let remedy = fixing
            ? destinationRemedy(for: plan, in: herd, sampled: sampled)
            : .none

        // **Refused, and exit 2 rather than 1.** The distinction is the whole
        // reason the code exists: 1 means something went wrong, 2 means it was
        // asked and declined and nothing on any machine was touched. A caller
        // that cannot tell those apart will eventually retry a write that
        // already happened.
        // A crossing without its own flag is answered the same way, before
        // `--fix` changes anything on the other machine.
        guard confirmed, plan.crossing != .crosses || plan.allowsAccountChange else {
            return (plannedChange(plan, remedy: remedy, json: json), 2)
        }
        if let warning = plan.crossing.explanation(destination: destination.shortName) {
            FileHandle.standardError.write(Data(("  " + warning + "\n").utf8))
        }

        // Progress goes to stderr as it happens, so a slow step is visibly a
        // slow step rather than a hang, and stdout stays the answer alone —
        // which is what makes `--json` safe to pipe.
        let log: @Sendable (String) -> Void = { line in
            FileHandle.standardError.write(Data(("  " + line + "\n").utf8))
        }

        var herdForMove = herd
        if fixing {
            switch remedy {
            case .explain(let text):
                // Nothing to run — this gap is the person's to close. Say so
                // and stop, rather than pretend `--fix` can help.
                return ("little-herd: \(text)", 1)
            case .offer(let summary, let command):
                log(summary)
                log(command)
                let ran = runBlocking {
                    await TransferRunners.remedyRunner(for: destination)(command)
                }
                guard ran.succeeded else {
                    let said = ran.output.trimmingCharacters(in: .whitespacesAndNewlines)
                    return (
                        "little-herd: the fix did not complete on "
                            + "\(destination.shortName)"
                            + (said.isEmpty ? "" : " — \(said)")
                            + ". Nothing was moved.",
                        1
                    )
                }
                log("fixed; re-checking \(destination.shortName)")
                // **Re-sample rather than assume.** The clone or install has
                // changed the machine and the snapshot in hand predates it, so
                // the move would refuse on stale facts. A fresh probe both
                // updates them and confirms the fix actually took — a clone
                // that failed quietly still shows no checkout, and the move
                // then refuses cleanly rather than pushing into nothing.
                herdForMove = destinationAccounts(from: sampleBlocking(configurations))
            case .none:
                break  // Already eligible; `--fix` is a no-op and the move runs.
            }
        }

        if !json {
            log("moving \(shortIdentifier(session.id)) from "
                + "\(origin.shortName) to \(destination.shortName)")
        }
        if let handed = moveThroughApp(plan, json: json, log: log) { return handed }
        log("Little Herd isn’t running here (or its watcher is off), so this "
            + "command runs the move itself and the window won’t show it")
        return performMove(plan, herd: herdForMove, json: json, log: log)
    }

    /// The herd as destination accounts, from a sample.
    static func destinationAccounts(
        from sampled: [(MachineConfiguration, SystemSnapshot?)]
    ) -> [DestinationAccount] {
        sampled.map { configuration, snapshot in
            DestinationAccount(
                machine: configuration.id,
                name: configuration.name,
                symbolName: "desktopcomputer",
                report: snapshot?.destination,
                mayHostSessions: configuration.mayHostSessions,
                auth: .unverified,
                isVerifying: false
            )
        }
    }

    /// Runs one async piece of work to completion from a synchronous verb.
    ///
    /// The same shape and the same reason as `sampleBlocking`: a command-line
    /// process has no run loop to await on, and everything reached here is
    /// `nonisolated`, so blocking a utility task on a semaphore cannot deadlock
    /// on the main actor the way an earlier version did.
    static func runBlocking<Value: Sendable>(
        _ work: @escaping @Sendable () async -> Value
    ) -> Value {
        let box = Handoff<Value>()
        let semaphore = DispatchSemaphore(value: 0)
        Task.detached { box.value = await work(); semaphore.signal() }
        semaphore.wait()
        return box.value!
    }

    /// The remedy for the machine a move is aimed at, or `.none` if it can take
    /// the work as it is.
    static func destinationRemedy(
        for plan: Plan,
        in herd: [DestinationAccount],
        sampled: [(MachineConfiguration, SystemSnapshot?)]
    ) -> TransferRemedy {
        let activity = MachineAgentActivity(
            provider: plan.session.provider, sessions: [plan.session]
        )
        let eligibility = AgentDropEligibility.eligibility(
            of: plan.destination.id, carrying: activity, from: plan.origin.id, in: herd
        )
        let slug = AgentDropEligibility.repository(
            of: activity, from: plan.origin.id, in: herd
        )
        let originURL = plan.origin.connection == .local
            ? gitRemoteURL(forDirectory: plan.session.workingDirectory)
            : nil
        return TransferRemedy.remedy(
            for: eligibility, machine: plan.destination.shortName,
            provider: plan.session.provider, originURL: originURL, slug: slug
        )
    }
}

extension HerdCommand {
    /// **The move goes to the running app when there is one**, so the window
    /// and the phone show it like a drag (Micah, 15 November: automation's
    /// moves were invisible, because this process ran them on its own).
    ///
    /// It is the phone's request on loopback, authorised by the pairing code
    /// (see `HerdServer.write`), so the app runs it through `remoteMove` and
    /// `beginTransfer`, exactly as a phone or a drag would. This process then
    /// reads the herd until the move lands or fails, and prints each phase.
    ///
    /// Nil means the app could not take it — not running, or its watcher off —
    /// and the caller runs the move here as before. A refusal is an answer,
    /// not a reason to try again here.
    static func moveThroughApp(
        _ plan: Plan,
        json: Bool,
        log: @escaping @Sendable (String) -> Void
    ) -> (output: String, code: Int32)? {
        let defaults = UserDefaults.standard
        guard let code = defaults.string(forKey: LittleHerdPreferences.herdPairingCodeKey),
              !code.isEmpty
        else { return nil }
        let stored = defaults.integer(forKey: LittleHerdPreferences.herdServerPortKey)
        let port = (1...Int(UInt16.max)).contains(stored) ? stored : Int(HerdWire.defaultPort)
        let base = "http://127.0.0.1:\(port)"
        let authorization = HerdWire.Pairing.headerValue(code)

        let move = HerdWire.MoveRequest(
            session: plan.session.id,
            from: plan.origin.id.rawValue,
            to: plan.destination.id.rawValue,
            dryRun: false,
            allowsAccountChange: plan.allowsAccountChange
        )
        guard let body = try? HerdWire.encoder().encode(move),
              let url = URL(string: "\(base)/move")
        else { return nil }
        var post = URLRequest(url: url, timeoutInterval: 120)
        post.httpMethod = "POST"
        post.setValue(authorization, forHTTPHeaderField: HerdWire.Pairing.headerName)
        post.setValue("application/json", forHTTPHeaderField: "Content-Type")
        post.httpBody = body
        guard let answer = httpBlocking(post), answer.status == 200,
              let response = try? HerdWire.decoder().decode(HerdWire.MoveResponse.self, from: answer.data)
        else { return nil }
        guard response.applied else {
            return ("little-herd: \(response.refusal ?? "the app would not start it")", 1)
        }
        log("handed to Little Herd; follow it in the window")

        guard let herdURL = URL(string: "\(base)/herd") else { return nil }
        var read = URLRequest(url: herdURL, timeoutInterval: 15)
        read.setValue(authorization, forHTTPHeaderField: HerdWire.Pairing.headerName)
        var last: String?
        var seen = false
        let started = Date()
        while Date().timeIntervalSince(started) < 70 * 60 {
            if let answer = httpBlocking(read), answer.status == 200,
               let snapshot = try? HerdWire.decoder().decode(HerdWire.Snapshot.self, from: answer.data),
               let transfer = snapshot.transfers?.first(where: { $0.id == plan.branch }) {
                seen = true
                let said = [transfer.phase, transfer.detail].compactMap { $0 }.joined(separator: ": ")
                if said != last { log(said); last = said }
                if transfer.phase == "landed" || transfer.phase == "failed" {
                    let landed = transfer.phase == "landed"
                    if json {
                        return (
                            jsonArray([[
                                "applied": landed ? "true" : "false",
                                "result": transfer.phase,
                                "branch": plan.branch,
                                "detail": transfer.detail ?? "",
                                "ran_in": "app",
                            ]]),
                            landed ? 0 : 1
                        )
                    }
                    return (
                        ["", transfer.detail ?? transfer.phase, "", "  branch  \(plan.branch)"]
                            .joined(separator: "\n"),
                        landed ? 0 : 1
                    )
                }
            } else if seen {
                // Reported and then gone: the app no longer lists it, which
                // only happens a quarter of an hour after it ended.
                return ("little-herd: the move stopped being reported; check the window", 1)
            }
            RunLoop.current.run(until: Date().addingTimeInterval(2))
        }
        return ("little-herd: gave up waiting for the app to report the move; check the window", 1)
    }

    /// One HTTP exchange, waited for. Nothing here touches the main actor.
    private static func httpBlocking(_ request: URLRequest) -> (status: Int, data: Data)? {
        let box = Handoff<(Int, Data)>()
        let done = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: request) { data, response, _ in
            if let http = response as? HTTPURLResponse { box.value = (http.statusCode, data ?? Data()) }
            done.signal()
        }.resume()
        var finished = done.wait(timeout: .now()) == .success
        let deadline = Date().addingTimeInterval(request.timeoutInterval + 5)
        while !finished, Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
            finished = done.wait(timeout: .now()) == .success
        }
        return box.value.map { (status: $0.0, data: $0.1) }
    }
}
