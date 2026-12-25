import Foundation
import SwiftUI
import Testing

@testable import LittleHerd

@Suite("This Mac being overloaded")
@MainActor
struct MacOverloadTests {
    private static func reading(
        _ load: Double?, _ pressure: MemoryPressureLevel? = .normal, busy: Double? = 100
    ) -> MacLoadReading {
        MacLoadReading(queuedPerCore: load, cpuBusy: busy, memoryPressure: pressure)
    }

    /// Feeds one reading every ten seconds and returns the next moment.
    @discardableResult
    private func feed(
        _ detector: inout OverloadDetector, _ reading: MacLoadReading,
        from start: TimeInterval, for seconds: TimeInterval
    ) -> TimeInterval {
        for offset in stride(from: 0, through: seconds, by: 10) {
            detector.update(reading, uptime: start + offset)
        }
        return start + seconds + 10
    }

    @Test
    func onlyLoadThatLastsCounts() {
        var detector = OverloadDetector()
        var now = feed(&detector, Self.reading(30), from: 0, for: 110)
        #expect(detector.causes.isEmpty)
        // One easier reading starts the wait again.
        detector.update(Self.reading(3.9), uptime: now)
        now = feed(&detector, Self.reading(30), from: now + 10, for: 110)
        #expect(detector.causes.isEmpty)
        detector.update(Self.reading(30), uptime: now)
        #expect(detector.causes == [.processor])
    }

    @Test
    func aFullButNotQueuedMacIsLeftAlone() {
        var detector = OverloadDetector()
        feed(&detector, Self.reading(3.9), from: 0, for: 3600)
        #expect(detector.causes.isEmpty)
    }

    /// The mini on the morning of 24 December: load 491 on fourteen cores, 48% idle.
    @Test
    func aLongQueueOnAHalfIdleMacIsLeftAlone() {
        var detector = OverloadDetector()
        var now = feed(&detector, Self.reading(35, busy: 52), from: 0, for: 3600)
        #expect(detector.causes.isEmpty)
        // Not knowing how busy it is yet is not a reason to say so either.
        now = feed(&detector, Self.reading(35, busy: nil), from: now, for: 600)
        #expect(detector.causes.isEmpty)
        now = feed(&detector, Self.reading(35, busy: 70), from: now, for: 120)
        #expect(detector.causes == [.processor])
        // Less busy but still queued is not over, and half idle is.
        now = feed(&detector, Self.reading(35, busy: 55), from: now, for: 600)
        #expect(detector.causes == [.processor])
        feed(&detector, Self.reading(35, busy: 45), from: now, for: 60)
        #expect(detector.causes.isEmpty)
    }

    @Test
    func anIdleProcessorDoesNotHideAShortageOfMemory() {
        var detector = OverloadDetector()
        feed(&detector, Self.reading(1, .warning, busy: 5), from: 0, for: 120)
        #expect(detector.causes == [.memory])
    }

    @Test
    func busyIsMeasuredOverTheLastMinuteAndSurvivesTheCounterStartingAgain() {
        var window = CPUBusyWindow()
        func add(_ active: UInt64, _ total: UInt64, _ uptime: TimeInterval) -> Double? {
            window.add(.init(active: active, total: total), uptime: uptime)
        }
        #expect(add(0, 0, 0) == nil)
        #expect(add(100, 100, 10) == nil)
        #expect(add(300, 300, 30) == 100)
        #expect(add(300, 600, 60) == 50)
        // The first half minute has gone out of the window.
        #expect(add(300, 900, 90) == 0)
        #expect(add(5, 10, 100) == nil)
        #expect(window.add(nil, uptime: 110) == nil)
        #expect(add(155, 310, 130) == 50)
    }

    @Test
    func recoveryHasToBePlainAndLast() {
        var detector = OverloadDetector()
        var now = feed(&detector, Self.reading(8), from: 0, for: 120)
        #expect(detector.causes == [.processor])
        now = feed(&detector, Self.reading(3), from: now, for: 600)
        #expect(detector.causes == [.processor])
        now = feed(&detector, Self.reading(1), from: now, for: 50)
        #expect(detector.causes == [.processor])
        detector.update(Self.reading(1), uptime: now)
        #expect(detector.causes.isEmpty)
    }

    @Test
    func aMemoryWarningWaitsAndACriticalOneDoesNot() {
        var warned = OverloadDetector()
        let now = feed(&warned, Self.reading(1, .warning), from: 0, for: 110)
        #expect(warned.causes.isEmpty)
        warned.update(Self.reading(1, .warning), uptime: now)
        #expect(warned.causes == [.memory])

        var critical = OverloadDetector()
        critical.update(Self.reading(1, .critical), uptime: 0)
        #expect(critical.causes == [.memory])
    }

    @Test
    func aMissingReadingNeitherRaisesNorClears() {
        var detector = OverloadDetector()
        let now = feed(&detector, Self.reading(8, .warning), from: 0, for: 120)
        feed(&detector, Self.reading(nil, nil, busy: nil), from: now, for: 600)
        #expect(detector.causes == [.processor, .memory])
    }

    @Test
    func oneNotificationPerRoughPatchAndNoneLeftBehind() {
        var sent: [MacOverload?] = []
        let monitor = MacOverloadMonitor(shouldNotify: { _ in true }, notify: { sent.append($0) })
        func run(_ load: Double, from start: TimeInterval, for seconds: TimeInterval) {
            for offset in stride(from: 0, through: seconds, by: 10) {
                monitor.observe(Self.reading(load), uptime: start + offset)
            }
        }
        run(8, from: 0, for: 300)
        #expect(sent.count == 1 && sent[0]?.causes == [.processor])
        run(1, from: 310, for: 90)
        #expect(sent.count == 2 && sent[1] == nil)
        #expect(monitor.overload == nil)
        // Back within half an hour: shown in the menu bar, not announced again.
        run(8, from: 410, for: 200)
        #expect(monitor.overload != nil)
        #expect(sent.count == 2)
        run(1, from: 620, for: 90)
        run(8, from: 2400, for: 200)
        #expect(sent.compactMap(\.self).count == 2)
    }

    @Test
    func aNotificationNobodyAskedForIsNotSent() {
        var sent = 0
        let monitor = MacOverloadMonitor(shouldNotify: { _ in false }, notify: { if $0 != nil { sent += 1 } })
        monitor.observe(Self.reading(1, .critical), uptime: 0)
        #expect(monitor.overload != nil)
        #expect(sent == 0)
    }

    @Test
    func theItemAppearsOnlyWhenItsSettingSaysSo() {
        #expect(MenuBarVisibility(alwaysShown: false, showsOverload: true) == .whenOverloaded)
        #expect(!MenuBarVisibility.whenOverloaded.isInserted(isOverloaded: false))
        #expect(MenuBarVisibility.whenOverloaded.isInserted(isOverloaded: true))
        #expect(MenuBarVisibility.always.isInserted(isOverloaded: false))
        #expect(!MenuBarVisibility.never.isInserted(isOverloaded: true))
        for choice in MenuBarVisibility.allCases {
            #expect(MenuBarVisibility(alwaysShown: choice.alwaysShown, showsOverload: choice.showsOverload) == choice)
        }
    }

    @Test
    func thisMacCanBeRead() {
        let reading = MacLoadReading.current(cpuBusy: nil)
        #expect((CPUBusyWindow.current()?.total ?? 0) > 0)
        #expect(reading.queuedPerCore != nil)
        #expect(reading.memoryPressure != nil)
    }
}
