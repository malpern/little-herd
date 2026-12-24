import Darwin
import Foundation
import Observation
import UserNotifications

/// One look at how hard this Mac is being pushed.
nonisolated struct MacLoadReading: Equatable, Sendable {
    /// Work running or waiting for a turn, per core, averaged over the last
    /// minute. CPU percent stops at 100 and cannot tell a full machine from one
    /// with sixty jobs queued on every core; this can.
    let queuedPerCore: Double?
    let memoryPressure: MemoryPressureLevel?

    static func current() -> MacLoadReading {
        var averages = [0.0, 0.0, 0.0]
        let cores = ProcessInfo.processInfo.activeProcessorCount
        let load = getloadavg(&averages, 3) > 0 && cores > 0
            ? averages[0] / Double(cores) : nil
        return MacLoadReading(
            queuedPerCore: load,
            memoryPressure: MetricsSampler.memoryPressureLevel()
        )
    }
}

/// Decides when this Mac is overloaded, as opposed to merely busy.
///
/// The numbers come from replaying four days of one-minute readings from the
/// mini and the Air (20 to 24 December 2026). Four jobs queued per core for two
/// minutes marked 26 stretches on the mini and 28 on the Air. Half the load, or
/// half the wait, caught ordinary builds. The kernel never once said "critical",
/// so waiting for that would be waiting for nothing: a warning that lasts counts.
nonisolated struct OverloadDetector: Sendable {
    enum Cause: CaseIterable, Sendable { case processor, memory }

    static let overloadedPerCore = 4.0
    /// Recovery has to be plain, or the item would blink as load crosses a line.
    static let recoveredPerCore = 2.0
    static let holdBeforeOverload: TimeInterval = 120
    static let holdBeforeRecovery: TimeInterval = 60

    private(set) var causes: Set<Cause> = []
    /// When each cause began heading for the other state without a break.
    private var turning: [Cause: TimeInterval] = [:]

    /// - Parameter uptime: seconds awake, so a lid closed for an hour is not
    ///   mistaken for an hour of overload.
    mutating func update(_ reading: MacLoadReading, uptime: TimeInterval) {
        for cause in Cause.allCases {
            let isActive = causes.contains(cause)
            guard Self.isTurning(cause, isActive: isActive, reading) else {
                turning[cause] = nil
                continue
            }
            let start = turning[cause] ?? uptime
            turning[cause] = start
            let hold = isActive ? Self.holdBeforeRecovery : Self.holdBeforeOverload
            let isUrgent = !isActive && cause == .memory && reading.memoryPressure == .critical
            guard isUrgent || uptime - start >= hold else { continue }
            turning[cause] = nil
            if isActive { causes.remove(cause) } else { causes.insert(cause) }
        }
    }

    /// Whether this reading argues for leaving the present state. A missing
    /// reading argues for nothing.
    private static func isTurning(_ cause: Cause, isActive: Bool, _ reading: MacLoadReading) -> Bool {
        switch cause {
        case .processor:
            guard let load = reading.queuedPerCore else { return false }
            return isActive ? load < recoveredPerCore : load >= overloadedPerCore
        case .memory:
            guard let pressure = reading.memoryPressure else { return false }
            return isActive ? pressure == .normal : pressure != .normal
        }
    }
}

/// What to tell someone about an overloaded Mac.
nonisolated struct MacOverload: Equatable, Sendable {
    let causes: Set<OverloadDetector.Cause>
    let reading: MacLoadReading

    private var isShortOfMemoryOnly: Bool { !causes.contains(.processor) }

    /// The menu bar's one or two words.
    var label: String { isShortOfMemoryOnly ? "Low memory" : "Overloaded" }
    var symbolName: String {
        isShortOfMemoryOnly ? "memorychip.fill" : "exclamationmark.triangle.fill"
    }

    var title: String {
        isShortOfMemoryOnly ? "This Mac is short of memory" : "This Mac is overloaded"
    }

    var detail: String {
        var parts: [String] = []
        if causes.contains(.processor) {
            if let load = reading.queuedPerCore, load >= OverloadDetector.recoveredPerCore {
                parts.append("About \(Int(load.rounded())) jobs are competing for each core.")
            } else {
                parts.append("It is catching up.")
            }
        }
        if causes.contains(.memory) {
            parts.append(
                reading.memoryPressure == .critical
                    ? "Memory pressure is critical." : "Memory pressure is high."
            )
        }
        parts.append("Builds and agents may slow down or time out.")
        return parts.joined(separator: " ")
    }
}

/// Watches this Mac alone, from launch, whether or not a window is open.
///
/// Separate from `MonitorModel` on purpose. That samples the whole herd over
/// SSH and starts processes to do it, which is too much to keep running just to
/// learn that this Mac is struggling, and is the wrong thing to start when it
/// is. This is two kernel calls every ten seconds.
@MainActor
@Observable
final class MacOverloadMonitor {
    private(set) var overload: MacOverload?

    @ObservationIgnored private var detector = OverloadDetector()
    @ObservationIgnored private var lastNotified: TimeInterval?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private let shouldNotify: @MainActor (MacOverload) -> Bool
    @ObservationIgnored private let notify: @MainActor (MacOverload?) -> Void

    /// One long rough patch often clears and returns. The menu bar says so each
    /// time; a banner every time would be the kind people switch off.
    static let quietBetweenNotifications: TimeInterval = 30 * 60

    /// - Parameter notify: shows a notification, or takes it down when nil.
    init(
        shouldNotify: @escaping @MainActor (MacOverload) -> Bool = MacOverloadMonitor.isWanted,
        notify: @escaping @MainActor (MacOverload?) -> Void = MacOverloadMonitor.deliver
    ) {
        self.shouldNotify = shouldNotify
        self.notify = notify
    }

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                self?.observe(Self.reading(), uptime: ProcessInfo.processInfo.systemUptime)
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }

    func observe(_ reading: MacLoadReading, uptime: TimeInterval) {
        detector.update(reading, uptime: uptime)
        let wasOverloaded = overload != nil
        let current = detector.causes.isEmpty
            ? nil : MacOverload(causes: detector.causes, reading: reading)
        if overload != current { overload = current }

        guard let current else {
            if wasOverloaded { notify(nil) }
            return
        }
        guard !wasOverloaded, shouldNotify(current),
              lastNotified.map({ uptime - $0 >= Self.quietBetweenNotifications }) ?? true
        else { return }
        lastNotified = uptime
        notify(current)
    }

    private static func reading() -> MacLoadReading {
        #if DEBUG
            // To watch the red item come and go without overloading a real Mac:
            // defaults write com.malpern.LittleHerd.dev debugQueuedPerCore -float 8
            let load = UserDefaults.standard.double(forKey: "debugQueuedPerCore")
            if load > 0 { return MacLoadReading(queuedPerCore: load, memoryPressure: .normal) }
        #endif
        return .current()
    }

    /// Follows the one notification switch, but not "stay quiet when another Mac
    /// is watching": this is about the Mac in front of you, and nobody else
    /// measures it this way. The exception is critical memory, which the
    /// watcher on this Mac already announces.
    private static func isWanted(_ overload: MacOverload) -> Bool {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: LittleHerdPreferences.alertsEnabledKey) else { return false }
        let alreadyAnnounced = overload.reading.memoryPressure == .critical
            && defaults.bool(forKey: LittleHerdPreferences.watchesHerdKey)
            && !defaults.bool(forKey: LittleHerdPreferences.alertsSuppressedKey)
        return !alreadyAnnounced
    }

    private static let notificationID = "this-mac-overloaded"

    private static func deliver(_ overload: MacOverload?) {
        let center = UNUserNotificationCenter.current()
        guard let overload else {
            // It is over, so it should not sit in Notification Center as if not.
            center.removeDeliveredNotifications(withIdentifiers: [notificationID])
            return
        }
        let content = UNMutableNotificationContent()
        content.title = overload.title
        content.body = overload.detail
        let request = UNNotificationRequest(
            identifier: notificationID, content: content, trigger: nil
        )
        Task {
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true
            else { return }
            try? await center.add(request)
        }
    }
}
