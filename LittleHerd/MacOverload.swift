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
    /// Percent of every core in use over the last minute, or nil before there
    /// has been long enough to say.
    let cpuBusy: Double?
    let memoryPressure: MemoryPressureLevel?

    static func current(cpuBusy: Double?) -> MacLoadReading {
        var averages = [0.0, 0.0, 0.0]
        let cores = ProcessInfo.processInfo.activeProcessorCount
        let load = getloadavg(&averages, 3) > 0 && cores > 0
            ? averages[0] / Double(cores) : nil
        return MacLoadReading(
            queuedPerCore: load,
            cpuBusy: cpuBusy,
            memoryPressure: MetricsSampler.memoryPressureLevel()
        )
    }
}

/// How busy the processor was over the last minute, from the kernel's counters.
///
/// A minute because the load it is weighed against is a minute's average. Over
/// ten seconds, one gap between two compiles would start the wait again.
nonisolated struct CPUBusyWindow: Sendable {
    struct Ticks: Equatable, Sendable {
        var active: UInt64
        var total: UInt64
    }

    static let span: TimeInterval = 60
    /// Less than this says more about the moment than about the minute.
    static let shortest: TimeInterval = 30
    private var samples: [(uptime: TimeInterval, ticks: Ticks)] = []

    mutating func add(_ ticks: Ticks?, uptime: TimeInterval) -> Double? {
        guard let ticks else { return nil }
        // The kernel's counters are 32 bits wide and start again at zero.
        if let last = samples.last, ticks.total < last.ticks.total || ticks.active < last.ticks.active {
            samples = []
        }
        samples.append((uptime, ticks))
        // Keeps the newest one that is a whole span old, to measure from.
        while samples.count > 1, uptime - samples[1].uptime >= Self.span { samples.removeFirst() }
        let first = samples[0]
        guard uptime - first.uptime >= Self.shortest, ticks.total > first.ticks.total else { return nil }
        return Double(ticks.active - first.ticks.active) / Double(ticks.total - first.ticks.total) * 100
    }

    static func current() -> Ticks? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride
        )
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let (user, system, idle, nice) = info.cpu_ticks
        let active = UInt64(user) + UInt64(system) + UInt64(nice)
        return Ticks(active: active, total: active + UInt64(idle))
    }
}

/// Decides when this Mac is overloaded, as opposed to merely busy.
///
/// The numbers come from replaying four days of readings, two a minute, from the
/// mini and the Air (20 to 24 December 2026). Half the load, or half the wait,
/// caught ordinary builds. The kernel never once said "critical", so waiting for
/// that would be waiting for nothing: a warning that lasts counts.
///
/// **A queue alone is not an overload.** Load also counts work that starts and
/// ends faster than anyone waits for it, and the mini once read 35 jobs a core
/// with half its processor idle. Asking that the processor be 70% busy as well
/// took the mini from 161 marked minutes to 60, and the Air from 239 to 171. At
/// 80% the mini kept only 27, for little change on the Air.
nonisolated struct OverloadDetector: Sendable {
    enum Cause: CaseIterable, Sendable { case processor, memory }

    static let overloadedPerCore = 4.0
    /// Recovery has to be plain, or the item would blink as load crosses a line.
    static let recoveredPerCore = 2.0
    static let overloadedBusy = 70.0
    /// Either is enough to recover: a short queue, or room to work through it.
    static let recoveredBusy = 50.0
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
            if isActive {
                return reading.queuedPerCore.map { $0 < recoveredPerCore } ?? false
                    || reading.cpuBusy.map { $0 < recoveredBusy } ?? false
            }
            guard let load = reading.queuedPerCore, let busy = reading.cpuBusy else { return false }
            return load >= overloadedPerCore && busy >= overloadedBusy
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
/// is. This is three kernel calls every ten seconds.
@MainActor
@Observable
final class MacOverloadMonitor {
    private(set) var overload: MacOverload?

    @ObservationIgnored private var detector = OverloadDetector()
    @ObservationIgnored private var busyWindow = CPUBusyWindow()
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
                self?.sample(at: ProcessInfo.processInfo.systemUptime)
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

    private func sample(at uptime: TimeInterval) {
        let busy = busyWindow.add(CPUBusyWindow.current(), uptime: uptime)
        observe(Self.reading(cpuBusy: busy), uptime: uptime)
    }

    private static func reading(cpuBusy: Double?) -> MacLoadReading {
        #if DEBUG
            // To watch the red item come and go without overloading a real Mac:
            // defaults write com.malpern.LittleHerd.dev debugQueuedPerCore -float 8
            let load = UserDefaults.standard.double(forKey: "debugQueuedPerCore")
            if load > 0 { return MacLoadReading(queuedPerCore: load, cpuBusy: 100, memoryPressure: .normal) }
        #endif
        return .current(cpuBusy: cpuBusy)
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
