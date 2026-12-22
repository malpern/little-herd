import Foundation
import Testing

@testable import LittleHerd

@Suite("Transfer strip")
struct TransferStripTests {
    private func finished(
        _ result: SuccessorOutcome.Result,
        remnant: TransferRemnant = .pushedBranch
    ) -> TransferPhase {
        .finished(
            SuccessorOutcome(
                result: result,
                failingStep: nil,
                output: "",
                remnant: remnant
            )
        )
    }

    /// **A running transfer offers to stop; a finished one offers to go away.**
    /// Stopping work on another machine and clearing a row you have read are
    /// different enough that one control must not do both.
    @Test
    func theControlMatchesWhatIsPossible() {
        #expect(TransferPhase.preparing.control == .stop)
        #expect(TransferPhase.running(.agent).control == .stop)
        #expect(finished(.landed).control == .dismiss)
        #expect(finished(.cancelled).control == .dismiss)
    }

    /// A red check is not an error to be cleared away — it is work waiting on
    /// a branch — so it reads as something to look at rather than something
    /// that went wrong.
    @Test
    func aRedCheckAsksToBeRead() {
        #expect(finished(.checkFailed).tint == .wantsReading)
        #expect(finished(.agentFailed).tint == .wantsReading)
        #expect(finished(.couldNotStart).tint == .wantsReading)
        #expect(finished(.landed).tint == .landed)
    }

    /// **Cancelling is not failing.** The person who stopped it already knows,
    /// so it is neither coloured like a problem nor asks for attention.
    @Test
    func cancellingIsNotAFailure() {
        #expect(finished(.cancelled).tint == .quiet)
        #expect(!finished(.cancelled).wantsAttention)
        #expect(finished(.checkFailed).wantsAttention)
    }

    /// **The strip's line fits and the detail says what became of the work.**
    /// The two exist separately because the useful half of a one-line summary
    /// is the half that gets truncated in a 324-point window.
    @Test
    func theShortLineFitsAndTheLongOneExplains() {
        let red = finished(.checkFailed)
        #expect(red.summary.count <= 16)
        #expect(red.detail.contains("still on the branch"))
        #expect(TransferPhase.running(.agent).detail.contains("working"))

        // This line used to read `finished(.couldNotStart).detail.contains(
        // "nothing was changed")` and it was the bug rather than the guard:
        // the same sentence was returned whether the departure had made
        // nothing, a local branch, or a pushed one. It is only true of the
        // first, and it is the rarest of the three. See TransferRemnantTests.
        #expect(
            finished(.couldNotStart, remnant: .nothing)
                .detail.contains("nothing was changed")
        )
        #expect(
            !finished(.couldNotStart, remnant: .pushedBranch)
                .detail.contains("nothing was changed")
        )

        // Every summary still has to fit the strip, including the reworded
        // ones — the detail is where the room is.
        for phase in [
            finished(.landed), finished(.checkFailed), finished(.agentFailed),
            finished(.couldNotStart), finished(.cancelled),
        ] {
            #expect(phase.summary.count <= 16, "\(phase.summary) is too long")
        }
    }

    /// Every phase says something a person would recognise, and none of them
    /// says the step's own name.
    @Test
    func everyPhaseHasWordsForIt() {
        let phases: [TransferPhase] = [
            .preparing,
            .running(.worktree), .running(.prompt), .running(.agent),
            .running(.verification), .running(.delivery), .running(.cleanup),
            finished(.landed), finished(.checkFailed), finished(.agentFailed),
            finished(.couldNotStart), finished(.cancelled),
        ]
        for phase in phases {
            #expect(!phase.summary.isEmpty)
            #expect(!phase.summary.contains("("))
        }
    }
}

/// A flag a `@Sendable` closure may set.
nonisolated final class TouchFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func raise() { lock.lock(); value = true; lock.unlock() }
    var isRaised: Bool { lock.lock(); defer { lock.unlock() }; return value }
}

/// The deadline only bounds a broken test. Each assertion observes a stable
/// state that cannot advance until the test releases it.
@MainActor
func awaitCondition(_ ready: () -> Bool) async throws {
    let clock = ContinuousClock()
    let deadline = clock.now + .seconds(30)
    while !ready() && clock.now < deadline {
        try await Task.sleep(for: .milliseconds(10))
    }
    try #require(ready())
}

@MainActor
private final class RehearsalClock {
    private(set) var delay: Duration?
    private var pending: CheckedContinuation<Void, Never>?

    func pause(_ duration: Duration) async {
        delay = duration
        await withCheckedContinuation { pending = $0 }
    }

    func advance() {
        delay = nil
        pending?.resume()
        pending = nil
    }
}

@MainActor
@Suite("Rehearsal")
struct TransferRehearsalTests {
    private let transfer = Transfer(
        origin: MachineID("local"),
        destination: MachineID("mini"),
        branch: "transfer/x",
        title: "Fan layout",
        repository: "/repo"
    )

    /// **A rehearsal must not be able to reach a machine.** The coordinator is
    /// given a runner that fails the test outright if it is ever called, so a
    /// rehearsal that quietly started doing something real would not pass.
    @Test
    func aRehearsalRunsNothing() async throws {
        let touched = TouchFlag()
        let clock = RehearsalClock()
        let coordinator = TransferCoordinator(pause: clock.pause, scheduleDismissal: { _, _ in }) { _ in
            { _ in
                touched.raise()
                return .init(text: "", succeeded: true)
            }
        }
        coordinator.rehearse(transfer)
        defer { coordinator.cancel(transfer); clock.advance() }
        for _ in 0..<6 {
            try await awaitCondition { clock.delay != nil }
            #expect(coordinator.phase(for: transfer)?.isCancellable == true)
            clock.advance()
        }
        try await awaitCondition { coordinator.phase(for: transfer)?.isCancellable == false }
        #expect(!touched.isRaised)
    }

    /// It still reports phases, or there would be nothing to look at.
    @Test
    func aRehearsalReportsProgress() async throws {
        let clock = RehearsalClock()
        let coordinator = TransferCoordinator(pause: clock.pause, scheduleDismissal: { _, _ in }) { _ in
            { _ in .init(text: "", succeeded: true) }
        }
        coordinator.rehearse(transfer)
        defer { coordinator.cancel(transfer); clock.advance() }
        try await awaitCondition { clock.delay != nil }
        #expect(clock.delay == .milliseconds(1100))
        #expect(coordinator.phase(for: transfer) == .running(.worktree))
        clock.advance()
        try await awaitCondition { clock.delay != nil }
        #expect(clock.delay == .milliseconds(600))
        #expect(coordinator.phase(for: transfer) == .running(.prompt))
    }
}

@MainActor
@Suite("Clearing finished rows")
struct TransferClearingTests {
    private let transfer = Transfer(
        origin: MachineID("local"),
        destination: MachineID("mini"),
        branch: "transfer/y",
        title: "Fan layout",
        repository: "/repo"
    )

    private func coordinator(
        _ succeed: Bool, schedule: @escaping TransferCoordinator.Schedule
    ) -> TransferCoordinator {
        TransferCoordinator(scheduleDismissal: schedule) { _ in
            { step in
                .init(
                    text: "",
                    succeeded: succeed || step.purpose != .verification
                )
            }
        }
    }

    /// **A transfer that worked takes its own row away.** The card already
    /// said so — a tick, a chime, and the card standing on the machine it
    /// moved to — and a line of text repeating it only asks to be dismissed.
    @Test
    func aSuccessClearsItself() async throws {
        var dismiss: (@MainActor () -> Void)?
        let one = coordinator(true) { delay, action in
            #expect(delay == .milliseconds(1600))
            dismiss = action
        }
        one.begin(transfer, steps: [])
        try await awaitCondition { one.phase(for: transfer)?.isCancellable == false }
        let clear = try #require(dismiss)
        clear()
        #expect(one.phase(for: transfer) == nil)
    }

    /// **A failure stays.** The card coming home says it did not work; only
    /// the row says why, and that difference decides what you do next.
    @Test
    func aFailureWaitsToBeRead() async throws {
        let one = coordinator(false) { _, _ in
            Issue.record("A failed check scheduled automatic dismissal")
        }
        one.begin(
            transfer,
            steps: [
                .init(purpose: .verification, command: "x", isFatal: true)
            ]
        )
        try await awaitCondition { one.phase(for: transfer)?.isCancellable == false }
        guard case .finished(let outcome) = one.phase(for: transfer) else {
            Issue.record("Missing failed transfer")
            return
        }
        #expect(outcome.result == .checkFailed)
        #expect(one.needingAttention == [transfer])
    }
}

@Suite("How far along")
struct TransferProgressTests {
    /// **The bar is weighted by time, not by step count.** Six equal segments
    /// would sit at a third for the whole of the agent's work — often most of
    /// the transfer — and then run through the last four in a moment. A bar
    /// that stands still for half an hour looks stuck exactly when the thing
    /// is working hardest.
    @Test
    func theAgentOwnsMostOfTheWidth() {
        let beforeAgent = TransferPhase.running(.prompt).progress
        let agent = TransferPhase.running(.agent).progress
        let check = TransferPhase.running(.verification).progress
        // Between them, the two long steps are most of the bar.
        #expect(check - beforeAgent > 0.6)
        // And the bookkeeping either side is a sliver.
        #expect(beforeAgent < 0.2)
        #expect(agent > beforeAgent)
    }

    /// It never goes backwards, whatever order the phases are asked about.
    @Test
    func itOnlyEverMovesForward() {
        let order: [TransferPhase] = [
            .preparing,
            .running(.worktree), .running(.prompt), .running(.agent),
            .running(.verification), .running(.delivery), .running(.cleanup),
            .finished(.init(result: .landed, failingStep: nil, output: "")),
        ]
        for (earlier, later) in zip(order, order.dropFirst()) {
            #expect(later.progress > earlier.progress)
        }
    }

    /// Nothing sits at nought, so a bar that has just appeared still shows
    /// that something is under way.
    @Test
    func itNeverStartsEmpty() {
        #expect(TransferPhase.preparing.progress > 0)
        #expect(
            TransferPhase.finished(
                .init(result: .landed, failingStep: nil, output: "")
            ).progress == 1
        )
    }
}
