import Foundation
import Observation

/// Owns the transfers in flight, and outlives the drag that started them.
///
/// On the main actor because the interface reads it continuously, and because
/// a transfer's whole job is to be *visible* — a machine quietly doing work
/// you cannot see is the thing this app exists not to be.
@MainActor
@Observable
final class TransferCoordinator {
    /// In flight and recently finished, newest first. Finished ones stay until
    /// they are dismissed: a transfer that ended while the panel was closed
    /// must still be there when it is opened, or a red run is lost silently.
    private(set) var transfers: [Transfer: TransferPhase] = [:]
    private(set) var order: [Transfer] = []

    /// Injected so tests can drive a whole transfer without a second Mac, and
    /// so the executor stays the only thing that knows about ordering.
    private let makeRunner: @MainActor (Transfer) -> SuccessorExecutor.Run
    private var tasks: [Transfer: Task<Void, Never>] = [:]
    /// The commit each transfer departed from, learned while it runs.
    ///
    /// Kept beside the transfer rather than inside it: a `Transfer` is the key
    /// this is all stored under, and a value that changes half way through is
    /// a key that changes half way through.
    private(set) var departures: [Transfer: String] = [:]
    /// What to know about a move that went ahead anyway, such as an account
    /// that could not be checked.
    private(set) var warnings: [Transfer: String] = [:]
    private var rehearsalCount = 0

    /// Finished transfers the strip has let go of, for the phone.
    ///
    /// **The strip and the phone need different things.** A landing clears
    /// itself from the strip after 1.6 seconds, because the card on the
    /// destination already says it worked. The phone reads the herd every five
    /// seconds and has no card, so it almost never saw a landing: its move
    /// sheet went from the progress steps back to "Waiting for the watcher",
    /// and stayed there. Seen on 15 November, on the first phone move after
    /// the sheet learned to follow a move.
    private(set) var ended: [(transfer: Transfer, phase: TransferPhase, at: Date)] = []
    nonisolated static let reportsEndedFor: TimeInterval = 15 * 60

    /// What the phone is told: everything in the strip, then what ended in the
    /// last fifteen minutes, newest first, never one transfer twice.
    func reportable(now: Date = .now) -> [(transfer: Transfer, phase: TransferPhase)] {
        let live = order.compactMap { t in transfers[t].map { (transfer: t, phase: $0) } }
        let recent = ended
            .filter { now.timeIntervalSince($0.at) < Self.reportsEndedFor && transfers[$0.transfer] == nil }
            .map { (transfer: $0.transfer, phase: $0.phase) }
        return live + recent
    }

    private let pause: @MainActor (Duration) async -> Void
    typealias Schedule = @MainActor (Duration, @escaping @MainActor () -> Void) -> Void
    private let scheduleDismissal: Schedule

    init(
        pause: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) },
        scheduleDismissal: @escaping Schedule = { delay, dismiss in
            Task {
                try? await Task.sleep(for: delay)
                dismiss()
            }
        },
        makeRunner: @escaping @MainActor (Transfer) -> SuccessorExecutor.Run
    ) {
        self.pause = pause
        self.scheduleDismissal = scheduleDismissal
        self.makeRunner = makeRunner
    }

    func phase(for transfer: Transfer) -> TransferPhase? { transfers[transfer] }

    func record(departure commit: String, for transfer: Transfer) {
        departures[transfer] = commit
    }

    func warn(_ warning: String, about transfer: Transfer) {
        warnings[transfer] = warning
    }

    /// - Parameter steps: what to run, already decided. The coordinator does
    ///   not build these: `SuccessorLaunch` decides whether there is a plan at
    ///   all and `SuccessorRun` turns it into commands, both of them pure, and
    ///   folding either in here would put the refusals somewhere they cannot
    ///   be tested without a machine.
    /// Marks a transfer as under way before the destination has anything to
    /// do. The source's half — quiescing, writing the brief, pushing — happens
    /// first and takes real time, and a drop that shows nothing until the far
    /// machine starts looks like a drop that did nothing.
    func prepare(_ transfer: Transfer) {
        guard transfers[transfer] == nil else { return }
        transfers[transfer] = .preparing
        order.removeAll { $0 == transfer }
        order.insert(transfer, at: 0)
    }

    /// The card appears already setting the machine up, ahead of the departure.
    /// Registered the same way `prepare` does, so a fix and a plain move share
    /// one card rather than the fix flashing a second one.
    func fixing(_ transfer: Transfer, machine: String) {
        transfers[transfer] = .fixing(machine: machine)
        order.removeAll { $0 == transfer }
        order.insert(transfer, at: 0)
    }

    /// Ends one that never reached the destination.
    func fail(_ transfer: Transfer, _ outcome: SuccessorOutcome) {
        guard transfers[transfer]?.isCancellable == true else { return }
        transfers[transfer] = .finished(outcome)
    }

    /// - Parameter afterLanding: runs once the steps have finished and before
    ///   the result is shown, so a live landing can end the original and say
    ///   so in the same sentence. See `TransferDriver.retireOriginal`.
    func begin(
        _ transfer: Transfer,
        steps: [SuccessorRun.Step],
        afterLanding: (@Sendable (SuccessorOutcome) async -> SuccessorOutcome)? = nil
    ) {
        guard tasks[transfer] == nil else { return }

        prepare(transfer)

        let run = makeRunner(transfer)
        tasks[transfer] = Task { [weak self] in
            let outcome = await SuccessorExecutor.execute(
                steps: steps,
                run: run,
                progress: { purpose in
                    await MainActor.run {
                        // A finished transfer must not be walked backwards by
                        // the cleanup step reporting itself afterwards.
                        guard self?.transfers[transfer]?.isCancellable == true
                        else { return }
                        self?.transfers[transfer] = .running(purpose)
                    }
                }
            )
            let ended = await afterLanding?(outcome) ?? outcome
            self?.transfers[transfer] = .finished(ended)
            self?.tasks[transfer] = nil
            self?.clearIfNothingToSay(transfer)
        }
    }

    /// Walks a transfer through its phases without touching a machine.
    ///
    /// **Nothing here talks to anything.** No runner, no connection, no
    /// commands — a timer and the same phases the real one reports, so the row
    /// can be watched, read and stopped exactly as it would be. See
    /// `DashboardChrome.rehearsesTransfers`.
    ///
    /// Successive rehearsals end differently on purpose: landing, then a red
    /// check, then an agent that gave up. All three are states the interface
    /// has to say something sensible about, and a rehearsal that always
    /// succeeds only ever shows the easy one.
    func rehearse(_ transfer: Transfer) {
        guard tasks[transfer] == nil else { return }
        prepare(transfer)

        let ending = Self.rehearsalEndings[
            rehearsalCount % Self.rehearsalEndings.count
        ]
        rehearsalCount += 1

        tasks[transfer] = Task { [weak self] in
            for (purpose, pause) in Self.rehearsalScript {
                if Task.isCancelled { break }
                // A run that ends early does not reach its later steps.
                if ending != .landed, purpose == .delivery { continue }
                self?.transfers[transfer] = .running(purpose)
                await self?.pause(pause)
            }

            let result: SuccessorOutcome.Result =
                Task.isCancelled ? .cancelled : ending
            self?.transfers[transfer] = .finished(
                SuccessorOutcome(
                    result: result,
                    failingStep: result == .checkFailed ? .verification : nil,
                    output: "Rehearsal — nothing ran."
                )
            )
            self?.tasks[transfer] = nil
            self?.clearIfNothingToSay(transfer)
        }
    }

    private static let rehearsalScript:
        [(SuccessorRun.Step.Purpose, Duration)] = [
            (.worktree, .milliseconds(1100)),
            (.prompt, .milliseconds(600)),
            (.agent, .seconds(5)),
            (.verification, .seconds(4)),
            (.delivery, .milliseconds(900)),
            (.cleanup, .milliseconds(600)),
        ]

    private static let rehearsalEndings: [SuccessorOutcome.Result] = [
        .landed, .checkFailed, .agentFailed,
    ]

    /// Calling one off stops the agent on the other machine too — see
    /// `SSHCommandRunner.runReportingStatus`, where that is measured rather
    /// than assumed. The cleanup steps still run.
    func cancel(_ transfer: Transfer) {
        tasks[transfer]?.cancel()
    }

    /// Takes away a row that has nothing left to tell you.
    ///
    /// **A transfer that worked says so on the card itself** — a tick, a
    /// chime, and the card standing on the machine it moved to — so the strip
    /// repeating it is a line of text asking to be dismissed for no reason.
    /// It goes on its own after a moment.
    ///
    /// A failure stays. The card comes home, which says *that* it did not
    /// work, and the strip is the only place that says *why* — a red check is
    /// a different thing from an agent that gave up, and the difference
    /// decides what you do next. Nobody has to read it, but it should not
    /// disappear before they can.
    private func clearIfNothingToSay(_ transfer: Transfer) {
        guard case .finished(let outcome) = transfers[transfer],
              outcome.result == .landed || outcome.result == .cancelled
        else { return }
        scheduleDismissal(.milliseconds(1600)) { [weak self] in
            self?.dismiss(transfer)
        }
    }

    /// Only once somebody has seen it.
    func dismiss(_ transfer: Transfer, now: Date = .now) {
        guard let phase = transfers[transfer], !phase.isCancellable else { return }
        ended.removeAll { $0.transfer == transfer || now.timeIntervalSince($0.at) >= Self.reportsEndedFor }
        ended.insert((transfer: transfer, phase: phase, at: now), at: 0)
        transfers[transfer] = nil
        warnings[transfer] = nil
        order.removeAll { $0 == transfer }
    }

    /// Anything a person has not looked at yet, for the badge.
    var needingAttention: [Transfer] {
        order.filter { transfers[$0]?.wantsAttention == true }
    }
}
