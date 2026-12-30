import Darwin
import Foundation
import IOKit

nonisolated enum MemoryPressureLevel: Int, Equatable, Sendable {
    case normal = 1
    case warning = 2
    case critical = 4

    init?(systemValue: Int) {
        self.init(rawValue: systemValue)
    }

    static func estimated(availableBytes: Double, totalBytes: Double) -> Self? {
        guard totalBytes > 0 else { return nil }
        let availableFraction = min(max(availableBytes / totalBytes, 0), 1)
        if availableFraction < 0.10 {
            return .critical
        }
        if availableFraction < 0.20 {
            return .warning
        }
        return .normal
    }

    var visualizationPercent: Double {
        switch self {
        case .normal: 30
        case .warning: 70
        case .critical: 100
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .normal: "Normal"
        case .warning: "Warning"
        case .critical: "Critical"
        }
    }
}

/// How much of a machine's swap is in use, and how much it has.
///
/// The total travels with the figure because zero and zero are two different
/// machines. A Mac with swap disabled and a Linux box with no swap partition
/// will both read nothing used — and on the second, the kernel kills a process
/// rather than paging it out, which is worth saying when it is under pressure.
nonisolated struct SwapUsage: Equatable, Sendable {
    let usedBytes: Double
    let totalBytes: Double

    var isConfigured: Bool { totalBytes > 0 }
}

/// Swap written during the window a machine has been watched.
///
/// The absolute figure cannot carry this on its own. macOS never reclaims swap
/// eagerly — pages stay in the swap file long after the pressure that wrote
/// them — so a machine that was hammered last week still reads twelve
/// gigabytes today. Measured here 2026-08-25: `used` did not move by a single
/// decimal across a minute in which the pressure verdict changed twice. What
/// separates "paying for it now" from "paid for it once" is the direction of
/// travel, not the level.
nonisolated struct SwapGrowth: Equatable, Sendable {
    let bytes: Double
    let duration: TimeInterval
}

nonisolated struct MemoryConsumer: Identifiable, Equatable, Sendable {
    let name: String
    let residentBytes: Double
    let growthEvidence: MemoryGrowthEvidence?
    /// Path to the `.app` the process came from, when it came from one. Kept so
    /// the interface can show the real icon instead of a generic glyph; nil for
    /// command-line tools and for anything on a Linux machine.
    let bundlePath: String?

    init(
        name: String,
        residentBytes: Double,
        growthEvidence: MemoryGrowthEvidence? = nil,
        bundlePath: String? = nil
    ) {
        self.name = name
        self.residentBytes = residentBytes
        self.growthEvidence = growthEvidence
        self.bundlePath = bundlePath
    }

    var id: String { name }
}

nonisolated struct MemoryGrowthEvidence: Equatable, Sendable {
    let growthBytes: Double
    let duration: TimeInterval
    let sampleCount: Int
    let risingIntervalCount: Int
    let observedIntervalCount: Int
}

nonisolated struct ProcessMemorySample: Equatable, Sendable {
    let command: String
    let residentBytes: Double
}

nonisolated struct ProcessSample: Equatable, Sendable {
    let cpuPercent: Double
    let residentBytes: Double
    let processID: Int
    let command: String

    var activityLine: String {
        "\(cpuPercent) \(processID) \(command)"
    }

    var memorySample: ProcessMemorySample {
        ProcessMemorySample(command: command, residentBytes: residentBytes)
    }
}

nonisolated enum ProcessSampleParser {
    static func parse(_ output: String) -> [ProcessSample] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            let fields = line.split(maxSplits: 3, whereSeparator: \.isWhitespace)
            guard fields.count == 4,
                  let cpuPercent = Double(fields[0]),
                  let residentKilobytes = Double(fields[1]),
                  let processID = Int(fields[2])
            else {
                return nil
            }

            return ProcessSample(
                cpuPercent: cpuPercent,
                residentBytes: residentKilobytes * 1_024,
                processID: processID,
                command: String(fields[3])
            )
        }
    }
}

nonisolated enum MemoryConsumerAggregator {
    static func consumers(
        from samples: [ProcessMemorySample],
        limit: Int = 3
    ) -> [MemoryConsumer] {
        var totals: [String: Double] = [:]
        var bundlePaths: [String: String] = [:]

        for sample in samples where sample.residentBytes > 0 {
            guard let application = application(for: sample.command) else {
                continue
            }
            totals[application.name, default: 0] += sample.residentBytes
            if let bundlePath = application.bundlePath {
                bundlePaths[application.name] = bundlePath
            }
        }

        return totals
            .map {
                MemoryConsumer(
                    name: $0.key,
                    residentBytes: $0.value,
                    bundlePath: bundlePaths[$0.key]
                )
            }
            .sorted {
                if $0.residentBytes == $1.residentBytes {
                    return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                }
                return $0.residentBytes > $1.residentBytes
            }
            .prefix(max(limit, 0))
            .map { $0 }
    }

    private static func application(
        for command: String
    ) -> (name: String, bundlePath: String?)? {
        if command.contains("/Library/Application Support/Claude/claude-code/") {
            return ("Claude Code", nil)
        }

        // "/Applications/Dia.app/Contents/MacOS/Dia" gives both the name and
        // the bundle the icon can be read from.
        if command.hasPrefix("/"), let appRange = command.range(of: ".app") {
            let bundlePath = String(command[..<appRange.upperBound])
            let name = (bundlePath as NSString)
                .lastPathComponent
                .replacingOccurrences(of: ".app", with: "")
            if !name.isEmpty {
                return (name, bundlePath)
            }
        }

        let components = command.split(separator: "/")
        if let applicationComponent = components.first(where: { $0.hasSuffix(".app") }) {
            let name = applicationComponent.dropLast(".app".count)
            return name.isEmpty ? nil : (String(name), nil)
        }

        let executable = components.last.map(String.init) ?? command
        let fallback: String? = switch executable.lowercased() {
        case "codex": "Codex"
        case "claude": "Claude Code"
        case "chromium": "Chromium"
        case "chrome", "google chrome": "Chrome"
        case "firefox": "Firefox"
        case "node": "Node"
        case "python", "python3": "Python"
        case "java": "Java"
        case "zellij": "Zellij"
        case "ninja": "Ninja"
        case "clang", "clang++", "swift-frontend", "swiftc": "Compiler"
        case "rustc", "cargo": "Rust"
        default: nil
        }
        return fallback.map { ($0, nil) }
    }
}

nonisolated struct MetricReading: Equatable, Sendable {
    let value: Double?
    let auxiliaryValue: Double?
    let capacity: Double?

    init(value: Double?, auxiliaryValue: Double? = nil, capacity: Double? = nil) {
        self.value = value
        self.auxiliaryValue = auxiliaryValue
        self.capacity = capacity
    }
}

nonisolated struct SystemSnapshot: Equatable, Sendable {
    let timestamp: Date
    let readings: [MetricKind: MetricReading]
    let activities: [MachineActivity]
    let agentSessions: [AgentSession]
    let retiredSessions: [String]
    /// What was using the machine when the agent probe last looked. Nil where no
    /// probe runs or it did not answer, which is not an idle machine.
    let usage: MachineUsage?
    let storageVolumes: [StorageVolume]
    let memoryPressure: MemoryPressureLevel?
    let memoryConsumers: [MemoryConsumer]
    /// Nil where nothing asked. A remote Mac is sampled by a shell probe that
    /// does not read swap, and a NAS is not asked at all.
    let swap: SwapUsage?
    /// Physical drives, when the machine can report them. Only a NAS reached
    /// through DSM does today; a Mac reports volumes but not the health of the
    /// hardware underneath them.
    let drives: [SynologyDrive]
    /// Logical cores, so a process's share of one core can be expressed as a
    /// share of the whole machine. Nil where the machine does not say.
    let coreCount: Int?
    /// The Codex account limits this machine last saw, when it has run Codex.
    ///
    /// A per-machine reading of an account-wide fact. The herd shares one
    /// account, so every machine sees the same limits — but only as recently
    /// as it last ran a session, and they do not run Codex equally. The mini
    /// runs `emailtriage` twice a day; this Mac runs Codex when someone opens
    /// it. The freshest copy wins, wherever it was found.
    let codexUsage: AIUsageLimit?
    /// What this account can run and which repositories it has, once the
    /// probe has answered. Nil for a machine Little Herd runs no probe on — a
    /// NAS reached through DSM — and nil is not the same as nothing.
    let destination: DestinationReport?

    init(
        timestamp: Date,
        readings: [MetricKind: MetricReading],
        activities: [MachineActivity] = [],
        agentSessions: [AgentSession] = [],
        retiredSessions: [String] = [],
        usage: MachineUsage? = nil,
        storageVolumes: [StorageVolume] = [],
        memoryPressure: MemoryPressureLevel? = nil,
        memoryConsumers: [MemoryConsumer] = [],
        swap: SwapUsage? = nil,
        drives: [SynologyDrive] = [],
        coreCount: Int? = nil,
        codexUsage: AIUsageLimit? = nil,
        destination: DestinationReport? = nil
    ) {
        self.timestamp = timestamp
        self.readings = readings
        self.activities = activities
        self.usage = usage
        // **This app's own sign-in probe is not one of somebody's sessions.**
        // Asking an agent whether it can sign in creates a conversation, and a
        // conversation is something the herd draws — so the eligibility check
        // was filling the view with cards nobody started: nine of twenty-one
        // live sessions on 6 September, all of them this. Filtered here, in the
        // snapshot every reader shares, because the dashboard and the command
        // line read it by different routes and only one of them would have
        // remembered.
        self.retiredSessions = retiredSessions
        self.agentSessions = agentSessions.filter {
            // Both providers: Claude's probe is known by its pinned id, Codex's only
            // by the sentence it sends, which becomes the thread's title.
            !AgentAuthProbe.isProbe(sessionID: $0.id, title: $0.title)
        }
        self.storageVolumes = storageVolumes
        self.memoryPressure = memoryPressure
        self.memoryConsumers = memoryConsumers
        self.swap = swap
        self.drives = drives
        self.coreCount = coreCount
        self.codexUsage = codexUsage
        self.destination = destination
    }
}

actor MetricsSampler {
    private struct ProcessHighlights: Sendable {
        let activities: [MachineActivity]
        let memoryConsumers: [MemoryConsumer]
        let agentSessions: [AgentSession]
        let retiredSessions: [String]
        let usage: MachineUsage?
        var codexUsage: AIUsageLimit?
        var destination: DestinationReport?
    }

    private struct CPUCounters: Sendable {
        let active: UInt64
        let total: UInt64
    }

    private struct NetworkCounters: Sendable {
        let received: UInt64
        let sent: UInt64
    }

    private var previousCPU: CPUCounters?
    private var previousNetwork: NetworkCounters?
    private var previousNetworkTimestamp: ContinuousClock.Instant?
    private var cachedActivities: [MachineActivity] = []
    private var cachedMemoryConsumers: [MemoryConsumer] = []
    private var previousActivityTimestamp: ContinuousClock.Instant?
    private var cachedAgentTasks: [AgentTaskProvider: AgentTaskSummary] = [:]
    private var tried: [String: (BlockedCheckpoint, Date)] = [:]
    private var saving = false

    private func saveBlockedCheckpoint(_ current: [BlockedCheckpoint], now: Date) {
        guard !saving, ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil,
              Bundle.main.bundleIdentifier == "com.malpern.LittleHerd" else { return }
        tried = tried.filter { $0.value.1 > now }
        guard let candidate = current.first(where: { tried[$0.session]?.0 != $0 }) else { return }
        saving = true
        Task {
            let handled = await Task.detached(priority: .background) { candidate.save() }.value
            tried[candidate.session] = (candidate, now.addingTimeInterval(handled ? 900 : 60))
            saving = false
        }
    }

    private var cachedAgentSessions: [AgentSession] = []
    private var cachedRetired: [String] = []
    private var cachedUsage: MachineUsage?
    private var cachedCodexUsage: AIUsageLimit?
    private var cachedDestination: DestinationReport?
    private var previousAgentTaskTimestamp: ContinuousClock.Instant?
    private let clock = ContinuousClock()

    func prime() {
        previousCPU = readCPUCounters()
        previousNetwork = readNetworkCounters()
        previousNetworkTimestamp = clock.now
    }

    func sample() async -> SystemSnapshot {
        let timestamp = Date()
        let cpu = cpuUtilization()
        let gpu = gpuUtilization()
        let memory = memoryUsage()
        let memoryPressure = Self.memoryPressureLevel()
        let network = networkThroughput()
        let storageVolumes = storageVolumes()
        let disk = storageVolumes.first(where: { $0.mountPath == "/" })
        let processHighlights = await processHighlights()

        return SystemSnapshot(
            timestamp: timestamp,
            readings: [
                .cpu: MetricReading(value: cpu),
                .gpu: MetricReading(value: gpu),
                .memory: MetricReading(
                    value: memoryPressure?.visualizationPercent,
                    auxiliaryValue: memory.map { Double($0.used) },
                    capacity: memory.map { Double($0.total) }
                ),
                .network: MetricReading(
                    value: network.map { $0.receivedPerSecond + $0.sentPerSecond },
                    auxiliaryValue: network?.receivedPerSecond,
                    capacity: network?.sentPerSecond
                ),
                .disk: MetricReading(
                    value: disk?.usedPercent,
                    auxiliaryValue: disk?.availableBytes,
                    capacity: disk?.totalBytes
                ),
            ],
            activities: processHighlights.activities,
            agentSessions: processHighlights.agentSessions,
            retiredSessions: processHighlights.retiredSessions,
            usage: processHighlights.usage,
            storageVolumes: storageVolumes,
            memoryPressure: memoryPressure,
            memoryConsumers: processHighlights.memoryConsumers,
            swap: swapUsage(),
            coreCount: ProcessInfo.processInfo.activeProcessorCount,
            codexUsage: processHighlights.codexUsage,
            destination: processHighlights.destination
        )
    }

    private func processHighlights() async -> ProcessHighlights {
        let now = clock.now
        let cachedHighlights = ProcessHighlights(
            activities: cachedActivities,
            memoryConsumers: cachedMemoryConsumers,
            agentSessions: cachedAgentSessions,
            retiredSessions: cachedRetired,
            usage: cachedUsage,
            codexUsage: cachedCodexUsage,
            destination: cachedDestination
        )

        if let previousActivityTimestamp,
           previousActivityTimestamp.duration(to: now) < .seconds(15)
        {
            return cachedHighlights
        }

        previousActivityTimestamp = now

        guard let output = await LocalProcessRunner.run(
            executablePath: "/bin/ps",
            arguments: ["-Ao", "pcpu=,rss=,pid=,comm="]
        ) else {
            return cachedHighlights
        }

        let shouldRefreshAgentTasks: Bool
        if let previousAgentTaskTimestamp {
            shouldRefreshAgentTasks = previousAgentTaskTimestamp.duration(to: now)
                >= AgentTaskProbe.refreshInterval
        } else {
            shouldRefreshAgentTasks = true
        }

        if shouldRefreshAgentTasks {
            let agentSnapshot = await AgentTaskProbe.readLocalSnapshot()
            cachedAgentTasks = agentSnapshot.tasksByProvider
            cachedAgentSessions = agentSnapshot.sessions
            cachedRetired = agentSnapshot.retiredSessions
            let observed = Date.now
            saveBlockedCheckpoint(BlockedCheckpoint.candidates(cachedAgentSessions,
                retired: cachedRetired, now: observed), now: observed)
            cachedUsage = agentSnapshot.usage
            // Kept even when nil is returned, so a probe that ran while no
            // rollout carried a limit does not erase a reading taken earlier.
            if let usage = agentSnapshot.codexUsage { cachedCodexUsage = usage }
            cachedDestination = agentSnapshot.destination
            previousAgentTaskTimestamp = now
        }

        let samples = ProcessSampleParser.parse(output)
        let activityOutput = samples.map(\.activityLine).joined(separator: "\n")
        var candidateActivities: [MachineActivity] = []
        for activity in MachineActivityParser.highlights(
            from: activityOutput,
            limit: 20,
            minimumCPUPercent: 0
        ) {
            candidateActivities.append(
                await addWorkingDirectoryContext(to: activity)
            )
        }
        cachedActivities = MachineActivityPrioritizer.select(
            from: candidateActivities,
            agentTasks: cachedAgentTasks,
            limit: MachineActivityParser.detailHighlights
        )
        cachedMemoryConsumers = MemoryConsumerAggregator.consumers(
            from: samples.map(\.memorySample)
        )
        return ProcessHighlights(
            activities: cachedActivities,
            memoryConsumers: cachedMemoryConsumers,
            agentSessions: cachedAgentSessions,
            retiredSessions: cachedRetired,
            usage: cachedUsage,
            codexUsage: cachedCodexUsage,
            destination: cachedDestination
        )
    }

    private func addWorkingDirectoryContext(
        to activity: MachineActivity
    ) async -> MachineActivity {
        guard activity.kind == .compiling || activity.kind == .building,
              let processID = activity.processID,
              let workingDirectory = await workingDirectory(
                  forProcessID: processID
              )
        else {
            return activity
        }

        return activity.addingContext(
            MachineActivityContext.projectName(fromWorkingDirectory: workingDirectory)
        )
    }

    private func workingDirectory(forProcessID processID: Int) async -> String? {
        await LocalProcessRunner.run(
            executablePath: "/usr/sbin/lsof",
            arguments: ["-a", "-p", String(processID), "-d", "cwd", "-Fn"]
        )?
            .split(whereSeparator: \.isNewline)
            .first { $0.first == "n" }
            .map { String($0.dropFirst()) }
    }

    private func cpuUtilization() -> Double? {
        guard let current = readCPUCounters() else { return nil }
        defer { previousCPU = current }
        guard let previousCPU,
              current.total >= previousCPU.total,
              current.active >= previousCPU.active
        else {
            return nil
        }

        let totalDelta = current.total - previousCPU.total
        let activeDelta = current.active - previousCPU.active
        guard totalDelta > 0 else { return 0 }
        return min(max(Double(activeDelta) / Double(totalDelta) * 100, 0), 100)
    }

    private func readCPUCounters() -> CPUCounters? {
        var cpuInfo: processor_info_array_t?
        var cpuInfoCount: mach_msg_type_number_t = 0
        var cpuCount: natural_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &cpuInfo,
            &cpuInfoCount
        )

        guard result == KERN_SUCCESS, let cpuInfo else { return nil }
        defer {
            vm_deallocate(
                mach_task_self_,
                vm_address_t(bitPattern: cpuInfo),
                vm_size_t(cpuInfoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            )
        }

        let buffer = UnsafeBufferPointer(start: cpuInfo, count: Int(cpuInfoCount))
        var active: UInt64 = 0
        var total: UInt64 = 0

        for cpu in 0 ..< Int(cpuCount) {
            let offset = cpu * Int(CPU_STATE_MAX)
            let user = UInt64(UInt32(bitPattern: buffer[offset + Int(CPU_STATE_USER)]))
            let system = UInt64(UInt32(bitPattern: buffer[offset + Int(CPU_STATE_SYSTEM)]))
            let nice = UInt64(UInt32(bitPattern: buffer[offset + Int(CPU_STATE_NICE)]))
            let idle = UInt64(UInt32(bitPattern: buffer[offset + Int(CPU_STATE_IDLE)]))

            active += user + system + nice
            total += user + system + nice + idle
        }

        return CPUCounters(active: active, total: total)
    }

    private func gpuUtilization() -> Double? {
        guard let matching = IOServiceMatching("IOAccelerator") else { return nil }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var highestUtilization: Double?
        var service = IOIteratorNext(iterator)

        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }

            guard let rawStatistics = IORegistryEntryCreateCFProperty(
                service,
                "PerformanceStatistics" as CFString,
                kCFAllocatorDefault,
                0
            )?.takeRetainedValue(),
                let statistics = rawStatistics as? [String: Any]
            else {
                continue
            }

            for key in ["Device Utilization %", "Renderer Utilization %"] {
                guard let number = statistics[key] as? NSNumber else { continue }
                highestUtilization = max(highestUtilization ?? 0, number.doubleValue)
            }
        }

        return highestUtilization.map { min(max($0, 0), 100) }
    }

    private func memoryUsage() -> (used: UInt64, total: UInt64)? {
        var statistics = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )

        let result = withUnsafeMutablePointer(to: &statistics) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }

        guard result == KERN_SUCCESS else { return nil }

        var hostPageSize: vm_size_t = 0
        guard host_page_size(mach_host_self(), &hostPageSize) == KERN_SUCCESS else {
            return nil
        }
        let pageSize = UInt64(hostPageSize)
        let total = ProcessInfo.processInfo.physicalMemory
        let free = UInt64(statistics.free_count) * pageSize
        let speculative = UInt64(statistics.speculative_count) * pageSize
        let immediatelyAvailable = min(free + speculative, total)
        let used = total - immediatelyAvailable

        return (used, total)
    }

    nonisolated static func memoryPressureLevel() -> MemoryPressureLevel? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        let result = sysctlbyname(
            "kern.memorystatus_vm_pressure_level",
            &value,
            &size,
            nil,
            0
        )
        guard result == 0 else { return nil }
        return MemoryPressureLevel(systemValue: Int(value))
    }

    /// The same reading `sysctl vm.swapusage` prints, taken as the struct the
    /// kernel actually returns rather than the string the command formats —
    /// so there is no `M`-or-`G` suffix to misread.
    private func swapUsage() -> SwapUsage? {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else {
            return nil
        }
        return SwapUsage(
            usedBytes: Double(usage.xsu_used),
            totalBytes: Double(usage.xsu_total)
        )
    }

    private func networkThroughput() -> (receivedPerSecond: Double, sentPerSecond: Double)? {
        guard let current = readNetworkCounters() else { return nil }
        let now = clock.now
        defer {
            previousNetwork = current
            previousNetworkTimestamp = now
        }

        guard let previousNetwork, let previousNetworkTimestamp else { return nil }
        let elapsed = previousNetworkTimestamp.duration(to: now)
        let seconds = Double(elapsed.components.seconds)
            + Double(elapsed.components.attoseconds) / 1_000_000_000_000_000_000
        guard seconds > 0 else { return nil }

        let receivedDelta = current.received >= previousNetwork.received
            ? current.received - previousNetwork.received
            : 0
        let sentDelta = current.sent >= previousNetwork.sent
            ? current.sent - previousNetwork.sent
            : 0

        return (
            receivedPerSecond: Double(receivedDelta) / seconds,
            sentPerSecond: Double(sentDelta) / seconds
        )
    }

    private func readNetworkCounters() -> NetworkCounters? {
        var addressList: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addressList) == 0, let firstAddress = addressList else {
            return nil
        }
        defer { freeifaddrs(firstAddress) }

        var received: UInt64 = 0
        var sent: UInt64 = 0
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddress

        while let interface = cursor?.pointee {
            defer { cursor = interface.ifa_next }

            let flags = Int32(interface.ifa_flags)
            let isUp = flags & IFF_UP != 0
            let isLoopback = flags & IFF_LOOPBACK != 0
            guard isUp, !isLoopback,
                  interface.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
                  let dataPointer = interface.ifa_data
            else {
                continue
            }

            let name = String(cString: interface.ifa_name)
            guard name.hasPrefix("en") else { continue }

            let data = dataPointer.assumingMemoryBound(to: if_data.self).pointee
            received += UInt64(data.ifi_ibytes)
            sent += UInt64(data.ifi_obytes)
        }

        return NetworkCounters(received: received, sent: sent)
    }

    /// The startup disk only.
    ///
    /// Enumerating every mounted volume can trigger macOS's network-volume
    /// privacy prompt even when network entries are filtered out afterwards, so
    /// routine local sampling stays scoped to `/` and broader discovery stays
    /// gated behind SMBStorageSampler.
    private func storageVolumes() -> [StorageVolume] {
        let root = URL(fileURLWithPath: "/", isDirectory: true)
        // Plain available capacity, not "for important usage".
        //
        // The important-usage figure credits purgeable space — caches and local
        // snapshots macOS would evict under pressure — and on this Mac that is
        // a 39 GB difference. Remote Macs are measured with df, which does not
        // credit it, so using the generous number here made the local machine
        // look emptier than an identical remote one. This is the conservative
        // reading: space you can use right now, and the one diskutil agrees
        // with.
        let keys: Set<URLResourceKey> = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
        ]

        guard let values = try? root.resourceValues(forKeys: keys),
              let totalValue = values.volumeTotalCapacity,
              let availableValue = values.volumeAvailableCapacity,
              totalValue > 0
        else {
            return []
        }

        let total = Double(totalValue)
        let trimmedName = values.volumeName?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return [
            StorageVolume(
                id: root.path,
                name: trimmedName.flatMap { $0.isEmpty ? nil : $0 } ?? "Internal",
                mountPath: root.path,
                availableBytes: min(max(Double(availableValue), 0), total),
                totalBytes: total
            ),
        ]
    }
}
