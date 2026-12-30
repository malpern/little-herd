import Foundation
import OSLog

nonisolated enum AgentTaskProvider: String, Codable, Equatable, Hashable, Sendable {
    case codex
    case claude

    var displayName: LocalizedStringResource {
        switch self {
        case .codex: "Codex"
        case .claude: "Claude"
        }
    }

    var processName: String {
        switch self {
        case .codex: "codex"
        case .claude: "claude"
        }
    }

    /// Apps whose icon stands for this provider, most specific first.
    var bundleIdentifiers: [String] {
        switch self {
        case .codex: ["com.openai.chat", "com.openai.codex"]
        case .claude: ["com.anthropic.claude-code", "com.anthropic.claudefordesktop"]
        }
    }
}

nonisolated enum AgentTaskStatus: String, Equatable, Sendable {
    case active
    case recent
}

nonisolated struct AgentTaskSummary: Equatable, Sendable {
    let provider: AgentTaskProvider
    let projectName: String
    let status: AgentTaskStatus
    let updatedAt: Date?
}

nonisolated enum MachineActivityKind: Equatable, Hashable, Sendable {
    case codex
    case claudeCode
    case compiling
    case building
    case virtualMachine
    case browser
    case terminal
    case indexing
    case desktop
    case other
}

nonisolated struct MachineActivity: Equatable, Sendable {
    let processName: String
    let cpuPercent: Double
    let processID: Int?
    let contextName: String?
    let childProcessName: String?
    /// The container this process runs inside, when it runs inside one at all.
    ///
    /// A qualifier rather than a kind: `node` in a container is still `node`,
    /// and a `clang` in one is still compiling. What the container adds is
    /// *where*, which is exactly what a Docker host's process list was missing.
    let containerName: String?
    let agentTask: AgentTaskSummary?

    init(
        processName: String,
        cpuPercent: Double,
        processID: Int? = nil,
        contextName: String? = nil,
        childProcessName: String? = nil,
        containerName: String? = nil,
        agentTask: AgentTaskSummary? = nil
    ) {
        self.processName = processName
        self.cpuPercent = cpuPercent
        self.processID = processID
        self.contextName = contextName
        self.childProcessName = childProcessName
        self.containerName = containerName
        self.agentTask = agentTask
    }

    var cpuCores: Double {
        max(cpuPercent, 0) / 100
    }

    var kind: MachineActivityKind {
        let normalizedName = processName.lowercased()

        if normalizedName.contains("codex") {
            return .codex
        }
        if normalizedName == "claude" {
            return .claudeCode
        }
        if normalizedName.contains("clang")
            || normalizedName.contains("swift-frontend")
            || normalizedName == "rustc"
        {
            return .compiling
        }
        if normalizedName == "ninja"
            || normalizedName == "xcodebuild"
            || normalizedName == "swiftc"
            || normalizedName == "cargo"
            || normalizedName == "make"
        {
            return .building
        }
        if normalizedName.contains("qemu")
            || normalizedName.contains("virtualmachine")
        {
            return .virtualMachine
        }
        if normalizedName.contains("chromium")
            || normalizedName.contains("chrome")
            || normalizedName.contains("safari")
        {
            return .browser
        }
        if normalizedName == "zellij"
            || normalizedName == "terminal"
            || normalizedName == "iterm2"
        {
            return .terminal
        }
        if normalizedName == "mds" || normalizedName == "mds_stores" {
            return .indexing
        }
        if normalizedName == "windowserver" {
            return .desktop
        }
        return .other
    }

    var shortLabel: LocalizedStringResource {
        guard let containerName else { return baseShortLabel }
        return "\(String(localized: baseShortLabel)) · \(containerName)"
    }

    var tooltip: LocalizedStringResource {
        guard let containerName else { return baseTooltip }
        return "\(String(localized: baseTooltip)) (container \(containerName))"
    }

    private var baseShortLabel: LocalizedStringResource {
        return switch kind {
        case .codex: "Codex"
        case .claudeCode: "Claude Code"
        case .compiling:
            if let contextName {
                "Compiling \(contextName)"
            } else {
                "Compiling software"
            }
        case .building:
            if let contextName {
                "Building \(contextName)"
            } else {
                "Building software"
            }
        case .virtualMachine: "Virtual machine"
        case .browser: "Browser"
        case .terminal:
            if let childProcessLabel {
                "\(terminalProcessLabel) · \(childProcessLabel)"
            } else {
                "\(terminalProcessLabel)"
            }
        case .indexing: "Indexing"
        case .desktop: "Desktop"
        case .other: "\(processName)"
        }
    }

    var symbolName: String {
        switch kind {
        case .codex, .claudeCode: "sparkles"
        case .compiling, .building: "hammer"
        case .virtualMachine: "rectangle.3.group"
        case .browser: "globe"
        case .terminal: "terminal"
        case .indexing: "magnifyingglass"
        case .desktop: "macwindow"
        case .other: "gearshape"
        }
    }

    private var baseTooltip: LocalizedStringResource {
        if let agentTask {
            switch agentTask.status {
            case .active:
                return "\(agentTask.provider.displayName) is working in \(agentTask.projectName) — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
            case .recent:
                return "\(agentTask.provider.displayName) was recently active in \(agentTask.projectName) — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
            }
        }

        return switch kind {
        case .codex:
            "Codex is working — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
        case .claudeCode:
            "Claude Code is working — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
        case .compiling:
            if let contextName {
                "Compiling \(contextName) — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
            } else {
                "Compiling software — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
            }
        case .building:
            if let contextName {
                "Building \(contextName) — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
            } else {
                "Building software — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
            }
        case .virtualMachine:
            "Running a virtual machine — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
        case .browser:
            "Running a browser — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
        case .terminal:
            "\(baseShortLabel) — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
        case .indexing:
            "Indexing files — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
        case .desktop:
            "Displaying the desktop — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
        case .other:
            "\(processName) — \(cpuCores, format: .number.precision(.fractionLength(1 ... 2))) CPU cores"
        }
    }

    func addingContext(_ contextName: String?) -> MachineActivity {
        MachineActivity(
            processName: processName,
            cpuPercent: cpuPercent,
            processID: processID,
            contextName: contextName,
            childProcessName: childProcessName,
            containerName: containerName,
            agentTask: agentTask
        )
    }

    func addingContainerName(_ containerName: String?) -> MachineActivity {
        MachineActivity(
            processName: processName,
            cpuPercent: cpuPercent,
            processID: processID,
            contextName: contextName,
            childProcessName: childProcessName,
            containerName: containerName,
            agentTask: agentTask
        )
    }

    func addingChildProcessName(_ childProcessName: String?) -> MachineActivity {
        MachineActivity(
            processName: processName,
            cpuPercent: cpuPercent,
            processID: processID,
            contextName: contextName,
            childProcessName: childProcessName,
            containerName: containerName,
            agentTask: agentTask
        )
    }

    func addingAgentTask(_ agentTask: AgentTaskSummary?) -> MachineActivity {
        MachineActivity(
            processName: processName,
            cpuPercent: cpuPercent,
            processID: processID,
            contextName: contextName,
            childProcessName: childProcessName,
            containerName: containerName,
            agentTask: agentTask
        )
    }

    private var terminalProcessLabel: LocalizedStringResource {
        switch processName.lowercased() {
        case "zellij": "Zellij"
        case "iterm2": "iTerm"
        default: "Terminal"
        }
    }

    private var childProcessLabel: LocalizedStringResource? {
        guard let childProcessName else { return nil }
        let normalizedName = URL(fileURLWithPath: childProcessName)
            .lastPathComponent
            .lowercased()

        if normalizedName == "ssh" {
            return "SSH session"
        }
        if normalizedName.contains("codex") {
            return "Codex"
        }
        if normalizedName == "claude" {
            return "Claude Code"
        }
        return "\(URL(fileURLWithPath: childProcessName).lastPathComponent)"
    }
}

nonisolated enum MachineActivityParser {
    static let maximumHighlights = 3
    /// The machine page has room for a real list, so the sampler keeps more
    /// than the three the old hover strip could show.
    static let detailHighlights = 8
    static let defaultMinimumCPUPercent = 0.5

    /// Two rows merge only when they are the same kind of work *in the same
    /// place*. Without the container in the key, a `node` in `web` and a `node`
    /// in `api` would consolidate into one row carrying their summed CPU and
    /// whichever container happened to hold the busier process — a number
    /// attributed to a service that did not spend it.
    private enum SummaryKey: Hashable {
        case category(MachineActivityKind, String?)
        case process(String, String?)
    }

    private struct Aggregate {
        var totalCPUPercent: Double
        var representative: MachineActivity
        var representativeCPUPercent: Double
    }

    private static let ignoredProcessNames = [
        "awk",
        "head",
        "ps",
        "sort",
    ]

    /// Orders by CPU, then by name.
    ///
    /// The name is not decoration: these activities come out of a Dictionary,
    /// whose iteration order is unspecified, and Swift's sort is not stable. Two
    /// processes reporting the same percentage would otherwise swap places from
    /// one sample to the next and the row would visibly flicker with nothing
    /// actually changing on the machine.
    static func isOrderedByCPU(
        _ lhs: MachineActivity,
        _ rhs: MachineActivity
    ) -> Bool {
        if lhs.cpuPercent != rhs.cpuPercent {
            return lhs.cpuPercent > rhs.cpuPercent
        }
        return lhs.processName.localizedCaseInsensitiveCompare(rhs.processName)
            == .orderedAscending
    }

    /// - Parameter containerNames: The container each process ID belongs to,
    ///   for the machines that report it. Applied before consolidation, because
    ///   the container decides which rows are allowed to merge.
    static func highlights(
        from processOutput: String,
        containerNames: [Int: String] = [:],
        limit: Int = maximumHighlights,
        minimumCPUPercent: Double = defaultMinimumCPUPercent
    ) -> [MachineActivity] {
        guard limit > 0 else { return [] }

        let activities = processOutput
            .split(whereSeparator: \.isNewline)
            .compactMap { parseLine(String($0)) }
            .map { activity in
                guard let processID = activity.processID,
                      let containerName = containerNames[processID]
                else { return activity }
                return activity.addingContainerName(containerName)
            }
            .filter { !ignoredProcessNames.contains($0.processName.lowercased()) }
            .filter { $0.cpuPercent > 0 }

        var consolidated: [SummaryKey: Aggregate] = [:]
        for activity in activities {
            let key = summaryKey(for: activity)
            if var aggregate = consolidated[key] {
                aggregate.totalCPUPercent += activity.cpuPercent
                if activity.cpuPercent > aggregate.representativeCPUPercent {
                    aggregate.representative = activity
                    aggregate.representativeCPUPercent = activity.cpuPercent
                }
                consolidated[key] = aggregate
            } else {
                consolidated[key] = Aggregate(
                    totalCPUPercent: activity.cpuPercent,
                    representative: activity,
                    representativeCPUPercent: activity.cpuPercent
                )
            }
        }

        return consolidated.values
            .map { aggregate in
                MachineActivity(
                    processName: aggregate.representative.processName,
                    cpuPercent: aggregate.totalCPUPercent,
                    processID: aggregate.representative.processID,
                    containerName: aggregate.representative.containerName
                )
            }
            .filter { $0.cpuPercent >= minimumCPUPercent }
            .sorted(by: isOrderedByCPU)
            .prefix(limit)
            .map(\.self)
    }

    private static func summaryKey(for activity: MachineActivity) -> SummaryKey {
        switch activity.kind {
        case .other:
            .process(activity.processName.lowercased(), activity.containerName)
        default:
            .category(activity.kind, activity.containerName)
        }
    }

    static func parseLine(_ line: String) -> MachineActivity? {
        let fields = line
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(maxSplits: 2, whereSeparator: \.isWhitespace)

        guard fields.count >= 2,
              let cpuPercent = Double(fields[0])
        else {
            return nil
        }

        let processID: Int?
        let rawProcessName: String
        if fields.count == 3, let parsedProcessID = Int(fields[1]) {
            processID = parsedProcessID
            rawProcessName = String(fields[2])
        } else {
            processID = nil
            rawProcessName = fields.dropFirst().map(String.init).joined(separator: " ")
        }

        let processName = URL(fileURLWithPath: rawProcessName).lastPathComponent
        guard !processName.isEmpty else { return nil }

        return MachineActivity(
            processName: processName,
            cpuPercent: cpuPercent,
            processID: processID
        )
    }
}

nonisolated enum MachineActivityPrioritizer {
    static func select(
        from activities: [MachineActivity],
        agentTasks: [AgentTaskProvider: AgentTaskSummary],
        limit: Int = MachineActivityParser.maximumHighlights
    ) -> [MachineActivity] {
        guard limit > 0 else { return [] }

        var decoratedActivities = activities.map { activity in
            guard let provider = activity.kind.agentTaskProvider else {
                return activity
            }
            return activity.addingAgentTask(agentTasks[provider])
        }

        let orderedTasks = agentTasks
            .sorted { $0.key.rawValue < $1.key.rawValue }
            .map(\.value)
        for task in orderedTasks where task.status == .active {
            let alreadyRepresented = decoratedActivities.contains {
                $0.kind.agentTaskProvider == task.provider
            }
            guard !alreadyRepresented else { continue }

            decoratedActivities.append(
                MachineActivity(
                    processName: task.provider.processName,
                    cpuPercent: 0,
                    agentTask: task
                )
            )
        }

        let activeAgentActivities = decoratedActivities
            .filter { $0.agentTask?.status == .active }
            .sorted { lhs, rhs in
                let lhsDate = lhs.agentTask?.updatedAt ?? .distantPast
                let rhsDate = rhs.agentTask?.updatedAt ?? .distantPast
                if lhsDate == rhsDate {
                    return MachineActivityParser.isOrderedByCPU(lhs, rhs)
                }
                return lhsDate > rhsDate
            }

        var selected = Array(activeAgentActivities.prefix(limit))
        let selectedProviders = Set(
            selected.compactMap { $0.kind.agentTaskProvider }
        )
        let remainingCapacity = limit - selected.count
        guard remainingCapacity > 0 else { return selected }

        let heavyActivities = decoratedActivities
            .filter { activity in
                guard activity.cpuPercent
                    >= MachineActivityParser.defaultMinimumCPUPercent
                else {
                    return false
                }
                guard let provider = activity.kind.agentTaskProvider else {
                    return true
                }
                return !selectedProviders.contains(provider)
            }
            .sorted(by: MachineActivityParser.isOrderedByCPU)

        selected.append(contentsOf: heavyActivities.prefix(remainingCapacity))
        return selected
    }
}

nonisolated enum MachineActivityContext {
    /// Names the project a build process is working in, from its working
    /// directory.
    ///
    /// A build directory on its own is a useless label — `out`, `.build` and
    /// `DerivedData` say nothing about what is being built — so each rule walks
    /// back to a name a person would recognise.
    ///
    /// The rules run most-specific first and **the order is load-bearing**:
    /// `~/src/myapp/.build` has to resolve through the Swift-package rule to
    /// "Myapp", not through the source-tree rule to whatever contains `src`.
    /// Each rule has a test, so one that stops earning its keep can be deleted
    /// without having to guess what it was for.
    static func projectName(fromWorkingDirectory path: String) -> String? {
        let components = URL(fileURLWithPath: path)
            .standardizedFileURL
            .pathComponents
            .filter { $0 != "/" }
        guard !components.isEmpty else { return nil }

        if isHomeDirectory(components) { return nil }

        return agentWorktree(components)
            ?? derivedData(components)
            ?? sourceTreeWithBuildOutput(components)
            ?? swiftPackageBuild(components)
            ?? sourceTree(components)
            ?? lastMeaningfulComponent(components)
    }

    /// `…/little-herd/.claude/worktrees/feature` → the repository above it.
    private static func agentWorktree(_ components: [String]) -> String? {
        guard let claudeIndex = components.firstIndex(where: {
            $0.caseInsensitiveCompare(".claude") == .orderedSame
        }), claudeIndex > 0,
        components.indices.contains(claudeIndex + 1),
        components[claudeIndex + 1].caseInsensitiveCompare("worktrees")
            == .orderedSame
        else {
            return nil
        }
        return displayName(for: components[claudeIndex - 1])
    }

    /// `…/DerivedData/LittleHerd-abcdefgh/…` → the target, minus Xcode's hash.
    private static func derivedData(_ components: [String]) -> String? {
        guard let index = components.firstIndex(where: {
            $0.caseInsensitiveCompare("DerivedData") == .orderedSame
        }), components.indices.contains(index + 1) else {
            return nil
        }
        return displayName(
            for: removingDerivedDataHash(from: components[index + 1])
        )
    }

    /// A checkout that builds into a sibling directory, as Chromium and Ninja
    /// trees do: `…/chromium/src/out/Release` → what contains `src`.
    private static func sourceTreeWithBuildOutput(
        _ components: [String]
    ) -> String? {
        guard let index = sourceIndex(in: components), index > 0,
              components[(index + 1)...].contains(where: {
                  let normalized = $0.lowercased()
                  return normalized == "out" || normalized == "build"
              })
        else {
            return nil
        }
        return displayName(for: components[index - 1])
    }

    /// A Swift package: `…/myapp/.build/debug` → "Myapp". This has to be tried
    /// before the general `src` rule, or `~/src/myapp/.build` would be named
    /// after whatever contains `src`.
    private static func swiftPackageBuild(_ components: [String]) -> String? {
        guard let index = components.firstIndex(of: ".build"), index > 0 else {
            return nil
        }
        return displayName(for: components[index - 1])
    }

    /// Any other `src` checkout.
    private static func sourceTree(_ components: [String]) -> String? {
        guard let index = sourceIndex(in: components), index > 0 else {
            return nil
        }
        // Chromium's tree is deep enough that the directory above `src` is
        // often a scratch checkout name rather than the project.
        if components.contains(where: {
            $0.localizedCaseInsensitiveContains("chromium")
        }) {
            return "Chromium"
        }
        return displayName(for: components[index - 1])
    }

    /// Nothing matched: use the deepest component that names something, rather
    /// than a build directory.
    /// A session started in a home directory has no project, and naming it
    /// after the account is worse than saying nothing.
    ///
    /// `lastMeaningfulComponent` would answer "Clawd" for `/Users/clawd`,
    /// which is the account the panel is already scoped to — six sessions on
    /// the mini produced six rows all called Clawd, none of them telling you
    /// anything. Nil here, and the caller says so in its own words.
    private static func isHomeDirectory(_ components: [String]) -> Bool {
        guard components.count == 2 else { return false }
        return ["users", "home"].contains(components[0].lowercased())
    }

    private static func lastMeaningfulComponent(
        _ components: [String]
    ) -> String? {
        let ignored: Set<String> = [
            ".build",
            "bin",
            "build",
            "debug",
            "out",
            "products",
            "release",
            "release+asserts",
        ]
        guard let candidate = components.last(where: {
            !ignored.contains($0.lowercased())
        }) else {
            return nil
        }
        return displayName(for: candidate)
    }

    private static func sourceIndex(in components: [String]) -> Int? {
        components.lastIndex {
            $0.caseInsensitiveCompare("src") == .orderedSame
        }
    }

    private static func removingDerivedDataHash(from name: String) -> String {
        guard let separator = name.lastIndex(of: "-") else { return name }
        let suffix = name[name.index(after: separator)...]
        guard suffix.count >= 8,
              suffix.allSatisfy({ $0.isLetter || $0.isNumber })
        else {
            return name
        }
        return String(name[..<separator])
    }

    private static func displayName(for rawName: String) -> String? {
        var name = rawName
        if name.lowercased().hasSuffix("-work") {
            name.removeLast("-work".count)
        }

        let words = name
            .split(whereSeparator: { $0 == "-" || $0 == "_" })
            .map(String.init)
        guard !words.isEmpty else { return nil }

        return words
            .map { word in
                guard let first = word.first else { return word }
                return first.uppercased() + word.dropFirst()
            }
            .joined(separator: " ")
    }
}

nonisolated enum AgentTaskOutputParser {
    static func parse(_ output: String) -> [AgentTaskProvider: AgentTaskSummary] {
        var summaries: [AgentTaskProvider: AgentTaskSummary] = [:]

        for line in output.split(whereSeparator: \.isNewline) {
            let fields = line.split(
                separator: "\t",
                maxSplits: 3,
                omittingEmptySubsequences: false
            )
            guard fields.count == 4,
                  fields[0].hasPrefix("agent_task="),
                  let provider = AgentTaskProvider(
                      rawValue: String(fields[0].dropFirst("agent_task=".count))
                  ),
                  let status = AgentTaskStatus(rawValue: String(fields[1])),
                  let pathData = Data(base64Encoded: String(fields[3])),
                  let workingDirectory = String(data: pathData, encoding: .utf8),
                  let projectName = MachineActivityContext.projectName(
                      fromWorkingDirectory: workingDirectory
                  )
            else {
                continue
            }

            summaries[provider] = AgentTaskSummary(
                provider: provider,
                projectName: projectName,
                status: status,
                updatedAt: parseDate(String(fields[2]))
            )
        }

        for session in AgentSessionOutputParser.parse(output) {
            let summary = AgentTaskSummary(
                provider: session.provider,
                projectName: session.projectName,
                status: session.state == .active ? .active : .recent,
                updatedAt: session.updatedAt
            )
            guard let existing = summaries[session.provider] else {
                summaries[session.provider] = summary
                continue
            }
            if existing.status != .active && summary.status == .active
                || existing.status == summary.status
                    && (existing.updatedAt ?? .distantPast)
                    < (summary.updatedAt ?? .distantPast)
            {
                summaries[session.provider] = summary
            }
        }

        return summaries
    }

    private static func parseDate(_ value: String) -> Date? {
        guard !value.isEmpty else { return nil }

        if let milliseconds = Double(value), milliseconds > 0 {
            return Date(timeIntervalSince1970: milliseconds / 1_000)
        }

        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [
            .withInternetDateTime,
            .withFractionalSeconds,
        ]
        if let date = fractionalFormatter.date(from: value) {
            return date
        }

        return ISO8601DateFormatter().date(from: value)
    }
}

nonisolated enum AgentTaskProbe {
    static let refreshInterval: Duration = .seconds(30)
    private static let logger = Logger(
        subsystem: "com.malpern.LittleHerd",
        category: "AgentTaskProbe"
    )

    static let shellCommand = #"""
    little_herd_now_ms=$(($(date +%s) * 1000))
    little_herd_active_window_ms=120000

    # The lines of a transcript that match, which is most of what this probe
    # costs. Transcripts run to a hundred megabytes and the grep on a Mac reads
    # them at about 150 MB a second, so one pass over a dozen conversations took
    # ten seconds of a core, every thirty seconds, for each copy of the app.
    # Perl returns the same lines from the same files in a tenth of the time.
    # A machine without it still gets its answer from grep.
    little_herd_lines() {
      if command -v perl >/dev/null 2>&1; then
        LC_ALL=C perl -ne 'BEGIN { $p = shift } print if /$p/o' "$1" "$2" 2>/dev/null
      else
        grep -E "$1" "$2" 2>/dev/null
      fi
    }
    # Sessions that are running *now*, taken from Claude Code's own registry
    # rather than inferred from a file's timestamp.
    #
    # Every live session writes ~/.claude/sessions/<pid>.json carrying its
    # sessionId, and the pid can simply be asked whether it exists. That is a
    # fact where the two-minute mtime window was a guess — and a guess that
    # failed in the one direction that matters: a session running a single long
    # tool call writes nothing to its transcript, so a test suite or a build
    # made a session look stopped at the moment it was working hardest.
    #
    # Enumerated with `find`, never a glob. A glob that matches nothing takes
    # the whole script down under zsh — the fact this repo already carries,
    # and which cost a green suite the moment this loop was written the
    # obvious way: every test that expected any session at all went red,
    # because the probe had stopped before reaching them.
    # Whether this Mac's Bluetooth is on.
    #
    # **The only precondition for Universal Control that can actually be
    # read.** The others — the same Apple Account, Handoff, being within
    # Bluetooth range — are not: the Handoff domain does not exist on either
    # Mac in this herd, and MobileMeAccounts.plist is present on one and absent
    # on the other, so its absence cannot be told from "signed out". A
    # checklist built on those would say "all set" when it is not.
    #
    # `system_profiler` rather than a defaults read, because the plist key for
    # controller power moved and this one answers on both machines. It costs
    # about a tenth of a second and only runs on macOS.
    if [ "$(uname -s)" = "Darwin" ]; then
      little_herd_bt=$(system_profiler SPBluetoothDataType 2>/dev/null \
        | awk '/State:/ {print $2; exit}')
      printf "bluetooth=%s\n" "${little_herd_bt:-unknown}"
    fi

    little_herd_live_ids=""
    little_herd_told=""
    little_herd_remote=""
    little_herd_reg_list=$(find "$HOME/.claude/sessions" -maxdepth 1 -name '*.json' 2>/dev/null)
    # Line by line, not `for … in $list`: zsh, which runs this on every Mac,
    # doesn't split a variable. With two sessions open the loop saw one file
    # with a newline in its name, read neither, and fell through to starting
    # Claude itself below, on every sample.
    while IFS= read -r little_herd_reg; do
      [ -f "$little_herd_reg" ] || continue
      little_herd_reg_pid=$(sed -n 's/.*"pid"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$little_herd_reg" | head -n 1)
      [ -n "$little_herd_reg_pid" ] || continue
      kill -0 "$little_herd_reg_pid" 2>/dev/null || continue
      little_herd_reg_id=$(sed -n 's/.*"sessionId"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$little_herd_reg" | head -n 1)
      [ -n "$little_herd_reg_id" ] || continue
      little_herd_live_ids="$little_herd_live_ids $little_herd_reg_id"
      # Two more fields out of a file already open.
      #
      # `claude agents --json` reports these too, and reads *these files* to do
      # it — so calling it would spawn a binary each probe to be told what a
      # `sed` already has. What they are worth: `kind` separates a session you
      # are talking to from one dispatched by another agent, and `entrypoint`
      # says whether it lives in the desktop app or a terminal. Neither is
      # derivable from a transcript.
      little_herd_reg_kind=$(sed -n 's/.*"kind"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$little_herd_reg" | head -n 1)
      little_herd_reg_entry=$(sed -n 's/.*"entrypoint"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$little_herd_reg" | head -n 1)
      printf "agent_live=%s\t%s\t%s\n" "$little_herd_reg_id" \
        "${little_herd_reg_kind:-unknown}" "${little_herd_reg_entry:-unknown}"
      printf "agent_pid=%s\t%s\n" "$little_herd_reg_pid" "$little_herd_reg_id"
      # What the agent says of itself, which beats anything worked out from its
      # transcript: `busy`, `idle`, or `waiting` with what for. A tool call
      # that waits for permission looks the same in the transcript as one that
      # runs, so an agent stopped at a prompt read as hard at work.
      little_herd_reg_status=$(sed -n 's/.*"status"[[:space:]]*:[[:space:]]*"\([a-z]*\)".*/\1/p' "$little_herd_reg" | head -n 1)
      little_herd_reg_for=$(sed -n 's/.*"waitingFor"[[:space:]]*:[[:space:]]*"\([a-z ]*\)".*/\1/p' "$little_herd_reg" | head -n 1 | tr ' ' '-')
      little_herd_reg_asked=$(sed -n 's/.*"promptedAt"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$little_herd_reg" | head -n 1)
      little_herd_told="$little_herd_told $little_herd_reg_id=$little_herd_reg_status/$little_herd_reg_for/$little_herd_reg_asked"
      little_herd_reg_remote=$(sed -n 's/.*"bridgeSessionId"[[:space:]]*:[[:space:]]*"\([A-Za-z0-9_-]*\)".*/\1/p' "$little_herd_reg" | head -n 1)
      little_herd_remote="$little_herd_remote $little_herd_reg_id=$little_herd_reg_remote"
    done <<EOF
    $little_herd_reg_list
    EOF
    # Whether the list above is an answer. Without one, a finished turn has
    # to be guessed at by its age; with one, a session that is not on the list
    # has no process, and is not waiting for anybody.
    little_herd_liveness=unknown
    [ -n "$little_herd_live_ids" ] && little_herd_liveness=known
    # **Claude Code 2.1.325 stopped writing `sessionId` and `pid` into these
    # files** (seen on linux, 15 November: they carry only `peerToken`,
    # `procStart` and `pidDomain`), so the loop above finds nothing there. Its
    # documented replacement is `claude agents --json`, which lists active
    # sessions, interactive and background, with both fields. It starts the
    # agent, so it is asked only when the cheap read found nothing in a
    # registry that exists. **An empty registry is asked about too**: it is what
    # a machine has once its last session closes, and taking it for "unknown"
    # left closed sessions waiting on somebody for two hours (linux, 26
    # December). The mise install first; `~/.local/bin/claude` only
    # when it is a symlink to a native install, because on linux it is a mise
    # wrapper that rewrites global config each time it runs.
    if [ -z "$little_herd_live_ids" ] && [ -d "$HOME/.claude/sessions" ] \
      && command -v jq >/dev/null 2>&1; then
      for little_herd_claude in "$HOME/.local/share/mise/installs/claude/latest/claude" \
        "\#(ClaudeInstallationPaths.linuxPackage)" "$HOME/.local/bin/claude"; do
        [ -x "$little_herd_claude" ] || continue
        case "$little_herd_claude" in
          */.local/bin/claude) [ -L "$little_herd_claude" ] || continue ;;
        esac
        little_herd_agents=$("$little_herd_claude" agents --json 2>/dev/null) || continue
        little_herd_agent_ids=$(printf '%s' "$little_herd_agents" \
          | jq -r '.[]? | .sessionId // empty' 2>/dev/null) || continue
        little_herd_live_ids="$little_herd_live_ids $(printf '%s' "$little_herd_agent_ids" | tr '\n' ' ')"
        little_herd_told="$little_herd_told $(printf '%s' "$little_herd_agents" | jq -r \
          '.[]? | select(.sessionId) | "\(.sessionId)=\(.status // "")/\((.waitingFor // "") | gsub(" "; "-"))/"' 2>/dev/null | tr '\n' ' ')"
        printf '%s' "$little_herd_agents" | jq -r \
          '.[]? | select(.sessionId) | "agent_live=\(.sessionId)\t\(.kind // "unknown")\tunknown"' 2>/dev/null
        printf '%s' "$little_herd_agents" | jq -r \
          '.[]? | select(.sessionId and .pid) | "agent_pid=\(.pid)\t\(.sessionId)"' 2>/dev/null
        little_herd_liveness=known
        break
      done
    fi
    # How long a finished turn still counts as waiting for a person.
    #
    # "The agent finished its turn" is not "the session is over", and treating
    # them as the same made a session vanish the moment it answered you — the
    # exact moment somebody looks at the panel. Between your messages a session
    # is waiting for your next one, which is what this app has always meant by
    # waiting.
    #
    # Two hours, set by looking rather than by reasoning. Six was tried first
    # and put ten rows in the waiting group, several of them three hours old
    # and two of them the same job twice — a panel that had just been made lean
    # on purpose, refilled. Two hours covers the case this exists for, which is
    # the session you are talking to right now, and leaves anything you walked
    # away from where it was: tracked, counted in the header, and not listed.
    little_herd_recent_turn_ms=7200000
    little_herd_recent_window_ms=43200000

    # The Codex account limits, from the files Codex writes them into.
    #
    # An account-wide fact recorded per machine, and machines do not run Codex
    # equally — the mini runs emailtriage twice a day, this Mac when someone
    # opens it — so the freshest copy is worth having wherever it lives. The
    # newest six rollouts only: limits are appended to every one of them, and
    # reading the whole directory to learn one number would cost what a full
    # scan costs, every sample. Measured at 99 ms.
    if command -v jq >/dev/null 2>&1 && [ -d "$HOME/.codex/sessions" ]; then
      little_herd_rollouts=$(ls -t "$HOME"/.codex/sessions/*/*/*/*.jsonl 2>/dev/null | head -6)
      if [ -n "$little_herd_rollouts" ]; then
        printf '%s\n' "$little_herd_rollouts" | while IFS= read -r rollout; do
          little_herd_limit_line=$(little_herd_lines '"primary":[{]' "$rollout" | tail -n 1)
          [ -n "$little_herd_limit_line" ] || continue
          printf '%s\n' "$little_herd_limit_line" | jq -r '
            .payload.rate_limits as $limits |
            [(.timestamp // ""),
             ($limits.primary.used_percent // -1),
             ($limits.primary.window_minutes // 0),
             ($limits.primary.resets_at // 0),
             ($limits.secondary.used_percent // -1),
             ($limits.secondary.window_minutes // 0),
             ($limits.secondary.resets_at // 0)] | @tsv' 2>/dev/null
        done | sort -r | head -n 1 | while IFS= read -r little_herd_limits; do
          [ -n "$little_herd_limits" ] || continue
          printf "agent_usage=codex\t%s\n" "$little_herd_limits"
        done
      fi
    fi

    # Which agents this account could actually run.
    #
    # Absolute paths, never the PATH. Measured on all three machines: not one
    # of them has `claude` or `codex` on the PATH a non-interactive ssh shell
    # sees, and all three have working binaries somewhere — inside an
    # application bundle on the Macs, in ~/.local/bin on the linux box. A probe
    # that asked `command -v` would report an empty herd.
    little_herd_agent_version() {
        # $1 provider, $2 path
        [ -x "$2" ] || return 0
        raw=$("$2" --version 2>/dev/null | head -1 | tr -d '\r')
        [ -n "$raw" ] || return 0
        # A mise shim answers --version with mise's own banner rather than the
        # agent's: "mise ~/.config/mise/config.toml tools: claude@2.1.234".
        # Measured on the linux box, where both agents are shims.
        case "$raw" in
          *"tools:"*)
            raw=$(printf '%s' "$raw" | sed 's/.*tools: *//' | cut -d' ' -f1)
            raw=$(printf '%s' "$raw" | sed 's/^[^@]*@//')
            ;;
        esac
        printf "agent_install=%s\t%s\t%s\n" "$1" \
          "$(printf '%s' "$raw" | base64 | tr -d '\n')" \
          "$(printf '%s' "$2" | base64 | tr -d '\n')"
    }
    # Which repositories this account has a checkout of.
    #
    # Read out of .git/config rather than by asking git, which means no process
    # per repository: 38 checkouts took 783 ms through `git remote get-url` and
    # 303 ms this way, for identical output. Scoped to the [remote "origin"]
    # section and not merely the first url in the file — one repository here
    # has a remote called "sites-origin", and taking the first url gave it a
    # different identity than git does.
    #
    # Matched later by the remote's slug rather than by directory name: this
    # herd has "keyboard-newswire" checked out in a directory called
    # "keyboard-wire", and the folder is not what the repository is.
    #
    # `find` rather than a glob, and this is the second time that lesson has had
    # to be learnt here. This script runs under zsh on a Mac, where a pattern
    # matching nothing is a *fatal* error that takes the whole script with it —
    # so a single empty ~/code cost every session in the AI panel, every agent
    # version, and, over ssh, the machine's entire metrics sample, because
    # `SSHCommandRunner` throws on a non-zero exit and the reading is discarded.
    # A machine would have read as down because a directory was empty. It
    # shipped in 0.1.33 and no machine in this herd happened to trip it.
    #
    # Depth three is the checkout's own `.git/config`, measured rather than
    # counted: two and four both find nothing while failing silently, which
    # looks exactly like an account with no repositories.
    for little_herd_root in "$HOME/local-code" "$HOME/code" "$HOME/src" "$HOME/Developer"; do
      [ -d "$little_herd_root" ] || continue
      find "$little_herd_root" -mindepth 3 -maxdepth 3 -type f \
        -path '*/.git/config' 2>/dev/null \
        | while IFS= read -r little_herd_config; do
        little_herd_checkout=${little_herd_config%/.git/config}
        little_herd_url=$(awk '
          /^[[:space:]]*\[remote "origin"\]/ { inorigin = 1; next }
          /^[[:space:]]*\[/ { inorigin = 0 }
          inorigin && /^[[:space:]]*url[[:space:]]*=/ {
            sub(/^[[:space:]]*url[[:space:]]*=[[:space:]]*/, ""); print; exit
          }' "$little_herd_config")
        [ -n "$little_herd_url" ] || continue
        printf "checkout=%s\t%s\n" \
          "$(printf '%s' "$little_herd_url" | sed 's#\.git$##' | sed 's#.*[/:]##')" \
          "$(printf '%s' "$little_herd_checkout" | base64 | tr -d '\n')"
      done
    done

    # Which Claude organisation this account is signed in to: the id alone.
    # The file rather than `claude auth status`, which over ssh reports the Air
    # as signed out. The organisation's name is left behind because it often
    # contains an email address.
    if command -v jq >/dev/null 2>&1 && [ -r "$HOME/.claude.json" ]; then
      little_herd_org=$(jq -r '.oauthAccount.organizationUuid? // empty' "$HOME/.claude.json" 2>/dev/null)
      [ -z "$little_herd_org" ] || printf "claude_account=%s\n" "$little_herd_org"
    fi

    little_herd_agent_version claude "$HOME/.local/bin/claude"
    # linux has kept Claude under mise, whose `latest` symlink survives
    # upgrades, and now as a system package. Both measured over plain ssh.
    little_herd_agent_version claude "$HOME/.local/share/mise/installs/claude/latest/claude"
    little_herd_agent_version claude "\#(ClaudeInstallationPaths.linuxPackage)"
    for little_herd_codex in \#(CodexInstallationPaths.shellPaths); do
      little_herd_agent_version codex "$little_herd_codex"
    done

    # `find` rather than a glob, because this script runs under zsh, and zsh
    # aborts the *whole script* on a pattern that matches nothing — where sh
    # would pass it through harmlessly. A Mac without that application bundle
    # would have lost every session in the AI panel, not just its agent
    # version. The repo's own shell tests caught it, which is what they are
    # for. `find` also survives the space in "Application Support" that any
    # unquoted expansion of the result would not.
    find "$HOME/Library/Application Support/Claude/claude-code" \
      -maxdepth 5 -name claude -type f -perm -u+x 2>/dev/null \
      | while IFS= read -r little_herd_candidate; do
      little_herd_agent_version claude "$little_herd_candidate"
    done

    codex_db="$HOME/.codex/state_5.sqlite"
    if command -v sqlite3 >/dev/null 2>&1 && [ -r "$codex_db" ]; then
      codex_cutoff_ms=$((little_herd_now_ms - little_herd_recent_window_ms))
      # **A Codex thread's name is in `name`, and `title` is a decoy.** `title`
      # holds the entire first user message — four thousand characters of it in
      # one live row, prompt-injection preamble and all — while `name` is the
      # short label Codex itself shows: "Build waka M0 skeleton", "Upload tax
      # returns to Drive". Reading neither is why a card fell back to its
      # directory and offered "Work In Local Code Waka Read", which is Codex's
      # own slug of that first message, round-tripped through a folder name and
      # Title Cased. Seen in a tooltip, which is what sent anyone looking.
      #
      # Selected LAST and flattened, because it is free text: a tab would split
      # a field and a newline would split a row, and this is parsed by `read`.
      # Asked for only when the column exists — an older Codex without it would
      # otherwise fail the whole query and report NO codex sessions at all,
      # which is a much worse bug than a plain title.
      codex_name_column=""
      if sqlite3 "$codex_db" "PRAGMA table_info(threads);" 2>/dev/null \
        | cut -d'|' -f2 | grep -qx name
      then
        codex_name_column=", replace(replace(COALESCE(name, ''), char(10), ' '), char(9), ' ')"
      fi
      # Apply exclusions before LIMIT. Source can be plain text or JSON,
      # and newer databases identify helpers independently in thread_source.
      codex_hidden="archived = 1 OR instr(rollout_path, '/archived_sessions/') > 0 OR source IN ('subagent','guardian_review')"
      if sqlite3 "$codex_db" "SELECT json_valid('{}');" 2>/dev/null | grep -qx 1; then
        codex_hidden="$codex_hidden OR CASE WHEN json_valid(source) THEN json_type(source, '$.subagent') IS NOT NULL ELSE 0 END"
      else
        codex_hidden="$codex_hidden OR replace(source, ' ', '') LIKE '{\"subagent\"%'"
      fi
      if sqlite3 "$codex_db" "PRAGMA table_info(threads);" 2>/dev/null | cut -d'|' -f2 | grep -qx thread_source; then
        codex_hidden="$codex_hidden OR coalesce(thread_source, '') IN ('guardian_review','subagent')"
      fi
      # Tell the companion which recent IDs to retire. No titles, paths or prompts.
      sqlite3 "$codex_db" "SELECT 'agent_retired=codex:' || id FROM threads WHERE recency_at_ms >= $((little_herd_now_ms - 86400000)) AND ($codex_hidden) AND id NOT GLOB '*[^A-Za-z0-9_-]*' ORDER BY recency_at_ms DESC LIMIT 512;" 2>/dev/null
      sqlite3 -separator "$(printf '\t')" "$codex_db" "SELECT id, cwd, rollout_path, recency_at_ms$codex_name_column FROM threads WHERE NOT coalesce(($codex_hidden),0) AND recency_at_ms >= $codex_cutoff_ms ORDER BY recency_at_ms DESC LIMIT 12;" 2>/dev/null | while IFS="$(printf '\t')" read -r codex_id codex_cwd codex_path codex_recency_ms codex_name; do
        if [ -n "$codex_id" ] && [ -n "$codex_cwd" ] && [ -n "$codex_recency_ms" ]; then
          codex_updated_ms=$codex_recency_ms
          codex_signal=""
          codex_asked=""
          codex_need=""
          codex_pause=""
          codex_event_ms=0
          codex_completed=0
          codex_total=0
          codex_current=0
          codex_step64=""

          if [ -n "$codex_path" ] && [ -r "$codex_path" ]; then
            if [ "$(uname -s)" = "Darwin" ]; then
              codex_mtime=$(stat -f '%m' "$codex_path" 2>/dev/null)
            else
              codex_mtime=$(stat -c '%Y' "$codex_path" 2>/dev/null)
            fi
            codex_mtime_ms=$((codex_mtime * 1000))
            if [ "$codex_mtime_ms" -gt "$codex_updated_ms" ]; then codex_updated_ms=$codex_mtime_ms; fi

            if command -v jq >/dev/null 2>&1; then
              # A later turn supersedes a stop. Ignore incomplete final lines
              # and don't let a rename, compaction or token update restart work.
              codex_events=$(tail -n 300 "$codex_path" 2>/dev/null | jq -Rn -r '
                reduce (inputs | fromjson? | select(.type=="event_msg" or .type=="response_item")) as $row
                  ({at:0,signal:"none",asked:0};
                   $row.payload as $p |
                   ($p.completed_at_ms // (try ($row.timestamp | sub("\\.[0-9]+Z$";"Z") | fromdateiso8601 * 1000) catch null)
                      // (if $p.type=="task_started" then (($p.started_at // 0) * 1000) else 0 end)) as $at |
                   if ($at|type)!="number" then .
                   elif $at > 0 and $row.type=="event_msg" and $p.type=="error" and
                     (["usage_limit_exceeded","usageLimitExceeded"] | index($p.codex_error_info)) != null
                     then .signal="usage" | .at=$at
                   elif .signal=="usage" and $p.type!="task_started" and $p.item.type?!="UserMessage" then .
                   elif $p.type=="task_complete" or $p.type=="turn_aborted" then .signal="completed" | .at=$at
                   elif $p.type=="task_started" or $p.item.type?=="UserMessage" then .asked=$at | .signal="working" | .at=$at
                   elif (["agent_reasoning","reasoning","custom_tool_call","function_call","function_call_output","custom_tool_call_output","item_completed"] | index($p.type)) != null
                     and .signal!="completed" then .signal="working" | .at=$at
                   else . end) |
                [.signal,(.at|floor),(.asked|floor)] | @tsv' 2>/dev/null)
              IFS="$(printf '\t')" read -r codex_signal codex_event_ms codex_asked <<EOF
    $codex_events
    EOF
              if [ "${codex_event_ms:-0}" -gt 0 ]; then codex_updated_ms=$codex_event_ms; fi
              if [ "$codex_asked" = 0 ]; then codex_asked=""; fi

              codex_plan=$(tail -n 500 "$codex_path" 2>/dev/null | jq -r '
                select(.type == "response_item" and
                  ((.payload.name // .name) == "update_plan")) |
                .payload.arguments
              ' 2>/dev/null | tail -n 1)
              if [ -n "$codex_plan" ]; then
                codex_progress=$(printf '%s' "$codex_plan" | jq -r '
                  (.plan // []) as $plan |
                  ($plan | to_entries) as $entries |
                  (($entries | map(select(.value.status == "in_progress")) | first)
                    // ($entries | map(select(.value.status == "pending")) | first)
                    // ($entries | last)
                    // {"key": -1, "value": {"step": ""}}) as $current |
                  [
                    ($entries | map(select(.value.status == "completed")) | length),
                    ($entries | length),
                    ($current.key + 1),
                    (($current.value.step // "") | @base64)
                  ] | @tsv
                ' 2>/dev/null)
              else
                codex_plan_input=$(tail -n 500 "$codex_path" 2>/dev/null | jq -sr '
                  [.[] | select(
                    .type == "response_item" and
                    .payload.type == "custom_tool_call" and
                    .payload.name == "exec" and
                    ((.payload.input // "") |
                      test("^const [A-Za-z_][A-Za-z0-9_]* = await tools\\.update_plan\\("))
                  )] | last | .payload.input // empty
                ' 2>/dev/null)
                if [ -n "$codex_plan_input" ]; then
                  codex_progress=$(printf '%s' "$codex_plan_input" | jq -Rrs '
                    [scan("\\{\\s*\"?step\"?\\s*:\\s*\"([^\"]+)\"\\s*,\\s*\"?status\"?\\s*:\\s*\"([^\"]+)\"") |
                      {step: .[0], status: .[1]}] as $plan |
                    ($plan | to_entries) as $entries |
                    (($entries | map(select(.value.status == "in_progress")) | first)
                      // ($entries | map(select(.value.status == "pending")) | first)
                      // ($entries | last)
                      // {"key": -1, "value": {"step": ""}}) as $current |
                    [
                      ($entries | map(select(.value.status == "completed")) | length),
                      ($entries | length),
                      ($current.key + 1),
                      (($current.value.step // "") | @base64)
                    ] | @tsv
                  ' 2>/dev/null)
                fi
              fi
              if [ -n "$codex_progress" ]; then
                IFS="$(printf '\t')" read -r codex_completed codex_total codex_current codex_step64 <<EOF
    $codex_progress
    EOF
              fi
            fi
          fi

          # A hook observes a request. Only the user can answer in Codex.
          # Missing or untrusted hooks leave transcript tracking intact.
          case "$codex_id" in
            *[!A-Za-z0-9_-]*) continue ;;
          esac
          codex_file="$HOME/.local/state/little-herd-observe/sessions/$codex_id.json"
          if [ -r "$codex_file" ] && command -v jq >/dev/null 2>&1; then
            codex_hook=$(jq -r 'select((.at | type)=="number" and ((.asked // 0)|type)=="number") |
              [.state,(.at|floor),((.asked // 0)|floor)] | @tsv' "$codex_file" 2>/dev/null)
            IFS="$(printf '\t')" read -r codex_state codex_at codex_prompt <<EOF
    $codex_hook
    EOF
            if [ "${codex_at:-0}" -gt 0 ] && [ "$codex_at" -le "$((little_herd_now_ms + 1000))" ]; then
              if [ "$codex_prompt" -gt "${codex_asked:-0}" ] && [ "$codex_prompt" -le "$codex_at" ]; then codex_asked=$codex_prompt; fi
              # Tool B finishing while A awaits a decision is not an answer to A.
              # A terminal event, a later prompt or expiry does supersede that request.
              if [ "$codex_at" -ge "${codex_event_ms:-0}" ] || {
                [ "$codex_state" = permission ] && [ "$codex_signal" != completed ] &&
                [ "${codex_asked:-0}" -le "$codex_at" ] &&
                [ "$((little_herd_now_ms - codex_at))" -le "$little_herd_recent_turn_ms" ]
              }; then
                case "$codex_state" in
                  permission) codex_signal=permission ;;
                  ended) if [ "$codex_signal" = usage ]; then codex_at=$codex_event_ms; else codex_signal=completed; fi ;;
                  closed) codex_signal=closed ;;
                  active) codex_signal=working ;;
                esac
                codex_updated_ms=$codex_at
              fi
            fi
          fi
          codex_age_ms=$((little_herd_now_ms - codex_updated_ms))
          if [ "$codex_signal" = usage ]; then
            codex_status=waiting
            codex_pause=usage
          elif [ "$codex_signal" = closed ]; then
            codex_status=completed
          elif [ "$codex_signal" = completed ]; then
            if [ "$codex_age_ms" -le "$little_herd_recent_turn_ms" ]; then
              codex_status=waiting
            else
              codex_status=completed
            fi
          elif [ "$codex_signal" = permission ] && [ "$codex_age_ms" -le "$little_herd_recent_turn_ms" ]; then
            codex_status=waiting
            codex_need=permission-prompt
          elif [ "$codex_age_ms" -le 600000 ]; then
            codex_status=active
          else
            codex_status=stalled
          fi
          codex_id64=$(printf '%s' "$codex_id" | base64 | tr -d '\n')
          # Empty stays empty rather than becoming the base64 of nothing, so a
          # thread Codex has not named yet still falls back to its project.
          codex_name64=""
          [ -n "${codex_name:-}" ] \
            && codex_name64=$(printf '%s' "$codex_name" | base64 | tr -d '\n')
          codex_cwd64=$(printf "%s" "$codex_cwd" | base64 | tr -d '\n')
          # Codex records more about itself than Claude does: the size of the
          # context, the window it is allowed, the model, and the last tool it
          # called — all in the rollout this probe is already reading.
          codex_context=""
          codex_window=""
          codex_model=""
          codex_tool=""
          if [ -n "$codex_path" ] && [ -r "$codex_path" ] && command -v jq >/dev/null 2>&1; then
            codex_usage=$(tail -n 400 "$codex_path" 2>/dev/null | jq -r '
              select(.payload.type == "token_count") | .payload.info |
              select(. != null) |
              [(.last_token_usage.total_tokens // 0),
               (.model_context_window // 0)] | @tsv
            ' 2>/dev/null | tail -n 1)
            codex_context=$(printf '%s' "$codex_usage" | cut -f1)
            codex_window=$(printf '%s' "$codex_usage" | cut -f2)
            codex_model=$(tail -n 400 "$codex_path" 2>/dev/null | jq -r '
              select(.type == "turn_context") | .payload.model // empty
            ' 2>/dev/null | tail -n 1)
            codex_tool=$(tail -n 200 "$codex_path" 2>/dev/null | jq -r '
              select(.type == "response_item") |
              select(.payload.type == "custom_tool_call" or .payload.type == "function_call") |
              .payload.name // empty
            ' 2>/dev/null | tail -n 1)
          fi

          printf "agent_session=codex\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
            "$codex_id64" "$codex_status" "$codex_updated_ms" "$codex_cwd64" \
            "$codex_completed" "$codex_total" "$codex_current" "$codex_step64" \
            "$codex_context" "$codex_name64" "$codex_tool" "" "$codex_model" "$codex_window" "" "" "$codex_need" "$codex_asked" "" "$codex_pause"
        fi
      done
    fi

    # What everything on this machine is costing it, agents among the rest.
    #
    # A session is one process and whatever it started. Measured on this Mac
    # with a burner child under an agent: the agent process read 1.0% of a core
    # and its tree read 101.2%. An agent waits on a model; a build, a test run
    # and a grep over a large tree are what cost the machine, and every one of
    # them is a child.
    #
    # An agent is known by its process name and not by where it is installed.
    # It used to be matched on `claude-code/` in its path, until an update moved
    # it to `claude-code-fixed/` and 15 of 17 sessions on the mini stopped being
    # measured, with nothing to say so.
    #
    # Two readings two seconds apart, because a lifetime total is not a rate.
    # What this cannot see is a child that starts and finishes between them.
    \#(MachineUseProbe.shell)
    if command -v lsof >/dev/null 2>&1; then
      little_herd_agent_pids=$(printf '%s\n' "$little_herd_use" | sed -n 's/^agent_tree=//p')
      if [ -n "$little_herd_agent_pids" ]; then
        little_herd_pid_list=$(printf '%s\n' "$little_herd_agent_pids" \
          | cut -f1 | paste -sd, -)
        little_herd_cwds=$(lsof -a -d cwd -p "$little_herd_pid_list" -Fpn 2>/dev/null \
          | awk '/^p/ {pid=substr($0,2)} /^n/ {print pid"\t"substr($0,2)}')
        printf '%s\n' "$little_herd_agent_pids" | while IFS="$(printf '\t')" read -r pid rss cputime little_herd_rate; do
          cwd=$(printf '%s\n' "$little_herd_cwds" | awk -F '\t' -v p="$pid" '$1 == p {print $2; exit}')
          [ -n "$cwd" ] || continue
          cwd64=$(printf '%s' "$cwd" | base64 | tr -d '\n')
          # Percent of one core. Empty when the agent itself was absent from the
          # first reading, which a reader must not read as a measurement of nothing.
          printf "agent_process=%s\t%s\t%s\t%s\t%s\n" \
            "$pid" "$rss" "$cputime" "$little_herd_rate" "$cwd64"
        done

        # Whether each session's work is anywhere but this disk.
        #
        # A session's working directory is a checkout, and three facts about it
        # decide whether the work could move: the branch it is on, how much is
        # uncommitted, and how much is committed but unpushed. The last two are
        # what a summary forgets and a transfer has to carry — a target machine
        # can fetch a branch and cannot fetch what was never pushed.
        #
        # Asked of the directories the running sessions are actually in, which
        # lsof has just produced, and only once each. Measured at about 126 ms
        # for three, which is cheap at the agent probe's cadence and would not
        # be at every sample.
        if command -v git >/dev/null 2>&1; then
          printf '%s\n' "$little_herd_cwds" | cut -f2- | sort -u \
            | while IFS= read -r dir; do
            [ -n "$dir" ] && [ -d "$dir" ] || continue
            branch=$(git -C "$dir" branch --show-current 2>/dev/null)
            [ -n "$branch" ] || continue
            slug=$(git -C "$dir" remote get-url origin 2>/dev/null \
              | sed 's#\.git$##' | sed 's#.*[/:]##')
            dirty=$(git -C "$dir" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
            ahead=$(git -C "$dir" rev-list --count '@{u}..HEAD' 2>/dev/null)
            # No upstream is not zero unpushed commits: it means the branch
            # exists nowhere else at all, which is the strongest form of "this
            # cannot be fetched from anywhere".
            [ -n "$ahead" ] || ahead=-1
            printf "repo_state=%s\t%s\t%s\t%s\t%s\n" \
              "$(printf '%s' "$dir" | base64 | tr -d '\n')" \
              "$(printf '%s' "$branch" | base64 | tr -d '\n')" \
              "$dirty" "$ahead" \
              "$(printf '%s' "$slug" | base64 | tr -d '\n')"
          done
        fi
      fi
    fi

    # An agent a conversation starts writes its own transcript under the
    # conversation's id. Read as sessions they were five rows with one name and
    # one id, and they used up the twelve places meant for conversations.
    if command -v jq >/dev/null 2>&1 && [ -d "$HOME/.claude/projects" ]; then
      if [ "$(uname -s)" = "Darwin" ]; then
        claude_candidates=$(find "$HOME/.claude/projects" -type f -name '*.jsonl' ! -path '*/subagents/*' -mtime -1 -exec stat -f '%m %N' {} \; 2>/dev/null | sort -nr | head -n 12)
      else
        claude_candidates=$(find "$HOME/.claude/projects" -type f -name '*.jsonl' ! -path '*/subagents/*' -mtime -1 -exec stat -c '%Y %n' {} \; 2>/dev/null | sort -nr | head -n 12)
      fi

      printf '%s\n' "$claude_candidates" | while read -r claude_mtime claude_file; do
        if [ -n "$claude_file" ] && [ -r "$claude_file" ]; then
          claude_metadata=$(head -n 40 "$claude_file" 2>/dev/null | jq -rs '
            map(select((.cwd? | type) == "string" and (.sessionId? | type) == "string")) |
            first | [(.sessionId // ""), ((.cwd // "") | @base64)] | @tsv
          ' 2>/dev/null)
          IFS="$(printf '\t')" read -r claude_id claude_cwd64 <<EOF
    $claude_metadata
    EOF
          if [ -n "$claude_id" ] && [ -n "$claude_cwd64" ] && [ -n "$claude_mtime" ]; then
            claude_signal=$(tail -n 180 "$claude_file" 2>/dev/null | jq -r '
              if .type == "assistant" and .isApiErrorMessage == true and .error == "rate_limit"
                and ((.message.content[0].text // "") | test("^You.ve hit your (weekly |session )?limit · resets "))
                then "usage:" + ((.timestamp[:19] + "Z" | fromdateiso8601) | tostring)
              elif .type == "assistant" and .message.stop_reason == "end_turn" then "completed"
              elif .type == "assistant" or .type == "user" then "working"
              else empty end
            ' 2>/dev/null | tail -n 1)
            claude_pause=""
            case "$claude_signal" in
              usage:*) claude_pause=usage; claude_paused_at=${claude_signal#usage:}; claude_signal=completed ;;
            esac
            claude_age_ms=$((little_herd_now_ms - claude_mtime * 1000))
            claude_helpers=0
            if [ -d "${claude_file%.jsonl}/subagents" ]; then
              claude_helpers=$(find "${claude_file%.jsonl}/subagents" -type f -name '*.jsonl' -mmin -2 2>/dev/null | wc -l | tr -d ' ')
            fi
            # A process that is running is running, whatever its transcript's
            # timestamp says. Checked before anything is inferred.
            case " $little_herd_live_ids " in
              *" $claude_id "*) claude_live=1 ;;
              *) claude_live=0 ;;
            esac
            # Its own word, where its version gives one. An idle agent has ended
            # its turn however its transcript ends: one stopped by hand ends in
            # the middle of a tool call, and read as working for days.
            claude_said=""
            claude_needs=""
            claude_asked=""
            case " $little_herd_told " in
              *" $claude_id="*)
                claude_told=${little_herd_told##* "$claude_id"=}
                claude_told=${claude_told%% *}
                claude_said=${claude_told%%/*}
                claude_asked=${claude_told##*/}
                claude_needs=${claude_told#*/}
                claude_needs=${claude_needs%%/*}
                ;;
            esac
            case "$claude_said" in
              busy) claude_signal=working ;;
              idle) claude_signal=completed ;;
            esac
            [ "$claude_said" = "waiting" ] || claude_needs=""
            claude_remote=""
            case " $little_herd_remote " in
              *" $claude_id="*)
                claude_remote=${little_herd_remote##* "$claude_id"=}
                claude_remote=${claude_remote%% *}
                ;;
            esac
            # A turn that ended with a command still running in the background
            # goes on by itself when the command does: Claude Code wakes the
            # agent. It was shown as waiting on somebody for as long as a test
            # run or an upload took. Starts, ends and stops are all in the
            # transcript. Only starts in the last half hour count, because a
            # server left running has no end and would hide a real wait.
            claude_jobs=0
            if [ "$claude_said" = "idle" ] && [ "$claude_live" = "1" ] && [ "$claude_age_ms" -le 1800000 ]; then
              claude_jobs=$(tail -n 3000 "$claude_file" 2>/dev/null \
                | little_herd_lines '"backgroundTaskId"|<task-id>|"(TaskStop|KillShell)"' - \
                | jq -r --argjson since "$((little_herd_now_ms / 1000 - 1800))" '
                  if .type == "user" and (.toolUseResult | type) == "object" and .toolUseResult.backgroundTaskId then
                    select((.timestamp[:19] + "Z" | fromdateiso8601) >= $since) | "B " + .toolUseResult.backgroundTaskId
                  elif .type == "queue-operation" and (.content | type) == "string" then
                    .content | scan("<task-id>([^<]+)</task-id>") | "E " + .[0]
                  elif .type == "assistant" then
                    .message.content[]? | select(.type? == "tool_use" and (.name == "TaskStop" or .name == "KillShell")) |
                    "E " + (.input.task_id // .input.shell_id // "")
                  else empty end
                ' 2>/dev/null | awk '$1 == "B" { open[$2] = 1 } $1 == "E" { delete open[$2] } END { n = 0; for (id in open) n++; print n }')
            fi
            if [ -n "$claude_needs" ]; then
              claude_status=waiting
            elif [ "$claude_live" = "1" ] && [ "$claude_signal" != "completed" ]; then
              claude_status=active
            elif [ "${claude_jobs:-0}" -gt 0 ]; then
              claude_status=active
            elif [ "$claude_helpers" -gt 0 ] && { [ "$claude_live" = "1" ] || [ "$little_herd_liveness" != "known" ]; }; then
              # It ended its own turn and is waiting on agents it started.
              claude_status=active
            elif [ "$claude_signal" = "completed" ] && [ "$little_herd_liveness" = "known" ] \
              && [ "$claude_live" = "0" ]; then
              # Its process has gone, so nobody can answer it and nothing is
              # waiting: it is history however recently it spoke. Seen on
              # 15 November: a session closed an hour earlier sat beside the
              # live one under the same name, and the tab counted 27 waiting.
              claude_status=completed
            elif [ "$claude_signal" = "completed" ]; then
              # A turn that ended recently leaves the session waiting on you,
              # not finished. Only once it has been quiet for hours is it
              # history.
              if [ "$claude_age_ms" -ge 0 ] && [ "$claude_age_ms" -le "$little_herd_recent_turn_ms" ]; then
                claude_status=waiting
              else
                claude_status=completed
              fi
            elif [ "$claude_age_ms" -ge 0 ] && [ "$claude_age_ms" -le "$little_herd_active_window_ms" ]; then
              claude_status=active
            else
              # Last entry is a tool call and nothing has moved since. That is
              # a run that stopped part-way — killed, crashed, or the machine
              # slept — not one holding for your next message. Saying
              # "waiting" put fourteen dead runs of one scheduled job in the
              # group meant for things that need a person.
              claude_status=stalled
            fi

            if [ -n "$claude_pause" ] && [ -z "$claude_needs" ] && [ "$claude_status" != active ]; then
              claude_status=waiting
              claude_mtime=$claude_paused_at
            else
              claude_pause=""
            fi

            # Every TaskCreate must be seen, not just recent ones. taskId is an
            # ordinal into creation order, so truncating the file to a tail drops
            # earlier creates and silently shifts every id onto the wrong task.
            # Only matching lines reach jq, which is what keeps this cheap.
            claude_progress=$(little_herd_lines '"(TaskCreate|TaskUpdate)"' "$claude_file" | jq -r '
              .message.content[]? |
              select(.type? == "tool_use") |
              if .name == "TaskCreate" then
                ["C", ((.input.subject // "") | @base64), ((.input.activeForm // .input.subject // "") | @base64), (.input.status // "pending")] | @tsv
              elif .name == "TaskUpdate" then
                ["U", (.input.taskId // ""), (.input.status // "")] | @tsv
              else empty end
            ' 2>/dev/null | awk -F '\t' '
              $1 == "C" {
                count++
                subject[count] = $2
                active[count] = $3
                status[count] = ($4 == "" ? "pending" : $4)
              }
              $1 == "U" {
                id = $2 + 0
                if (id > 0 && id <= count && $3 != "") status[id] = $3
              }
              END {
                if (count == 0) exit
                completed = 0
                current = 0
                for (i = 1; i <= count; i++) {
                  if (status[i] == "completed") completed++
                  if (current == 0 && status[i] == "in_progress") current = i
                }
                if (current == 0) {
                  for (i = 1; i <= count; i++) {
                    if (status[i] == "pending") { current = i; break }
                  }
                }
                if (current == 0) current = count
                step = status[current] == "in_progress" ? active[current] : subject[current]
                printf "%d\t%d\t%d\t%s", completed, count, current, step
              }
            ')
            claude_completed=0
            claude_total=0
            claude_current=0
            claude_step64=""
            if [ -n "$claude_progress" ]; then
              IFS="$(printf '\t')" read -r claude_completed claude_total claude_current claude_step64 <<EOF
    $claude_progress
    EOF
            fi

            # How much is in the model's context right now: the prompt of the
            # most recent assistant turn, which is what was cached plus what
            # was not. Read from the tail, because only the latest turn is the
            # current context — earlier turns describe a smaller conversation.
            claude_context=$(tail -n 400 "$claude_file" 2>/dev/null | jq -r '
              select(.type == "assistant") | .message.usage |
              select(. != null) |
              ((.input_tokens // 0) + (.cache_read_input_tokens // 0)
                + (.cache_creation_input_tokens // 0))
            ' 2>/dev/null | tail -n 1)

            # The session's own name, which is what the agent's own sidebar
            # shows: a title the user set, else the one the model wrote. Whole
            # file rather than the tail, because a title set early must not
            # expire out of view.
            claude_title=$(little_herd_lines '"customTitle":"[^"]*"' "$claude_file" | tail -n 1 | grep -o '"customTitle":"[^"]*"' \
              | tail -n 1 | sed 's/^"customTitle":"//; s/"$//')
            if [ -z "$claude_title" ]; then
              claude_title=$(little_herd_lines '"aiTitle":"[^"]*"' "$claude_file" | tail -n 1 | grep -o '"aiTitle":"[^"]*"' \
                | tail -n 1 | sed 's/^"aiTitle":"//; s/"$//')
            fi
            claude_title64=$(printf '%s' "$claude_title" | base64 | tr -d '\n')

            # Whose login ran it, from the last time Claude Code said. Not the
            # `ownerOrganizationUuid` on bridge records: that is who may see
            # the session remotely, and it named another account in 52 of the
            # Mini's transcripts.
            claude_org=$(little_herd_lines '"type":"credential_org"' "$claude_file" | jq -r '
              select(.attachment.type? == "credential_org") | .attachment.organizationUuid // empty
            ' 2>/dev/null | tail -n 1)

            # What it is doing, from the most recent tool call. Deliberately the
            # human description a tool call carries rather than its arguments:
            # a raw shell command in a menu-bar window is unreadable at this
            # width and can carry things that should not be on screen at all.
            claude_activity=$(tail -n 200 "$claude_file" 2>/dev/null | jq -r '
              select(.type == "assistant") | .message.content[]? |
              select(.type? == "tool_use") |
              [.name,
               ((.input.description
                 // (.input.file_path | if . then split("/") | last else null end)
                 // .input.pattern // .input.url // "") | tostring)] | @tsv
            ' 2>/dev/null | tail -n 1)
            claude_tool=$(printf '%s' "$claude_activity" | cut -f1)
            claude_detail64=$(printf '%s' "$claude_activity" | cut -f2- | base64 | tr -d '\n')

            # Which model, because the context a session may hold depends on it
            # and the limit is learned per model rather than assumed.
            claude_model=$(tail -n 200 "$claude_file" 2>/dev/null | jq -r '
              select(.type == "assistant") | .message.model // empty
            ' 2>/dev/null | tail -n 1)

            claude_id64=$(printf '%s' "$claude_id" | base64 | tr -d '\n')
            printf "agent_session=claude\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
              "$claude_id64" "$claude_status" "$((claude_mtime * 1000))" "$claude_cwd64" \
              "$claude_completed" "$claude_total" "$claude_current" "$claude_step64" \
              "$claude_context" "$claude_title64" "$claude_tool" "$claude_detail64" \
              "$claude_model" "" "$claude_helpers" "$claude_org" "$claude_needs" "$claude_asked" "$claude_remote" "$claude_pause"
          fi
        fi
      done
    fi
    """#

    static func readLocalSnapshot() async -> AgentProbeSnapshot {
        await readSnapshot()
    }

    /// `homeDirectory` exists so the shell itself can be tested against a
    /// fixture transcript tree. Production passes nil and reads the real home.
    static func readSnapshot(
        homeDirectory: String? = nil
    ) async -> AgentProbeSnapshot {
        let environment = homeDirectory.map { home -> [String: String] in
            var environment = ProcessInfo.processInfo.environment
            environment["HOME"] = home
            return environment
        }

        guard let output = await LocalProcessRunner.run(
            executablePath: "/bin/zsh",
            arguments: ["-c", shellCommand],
            environment: environment
        ) else {
            logger.error("The local task metadata probe did not complete")
            return .empty
        }

        let usage = MachineUseOutputParser.parse(output, at: .now)
        let snapshot = AgentProbeSnapshot(
            tasksByProvider: AgentTaskOutputParser.parse(output),
            sessions: AgentResourceJoin.attach(
                repoStates: AgentRepoStateOutputParser.parse(output),
                to: AgentResourceJoin.attach(
                    processes: AgentProcessOutputParser.parse(output),
                    usage: usage,
                    to: AgentSessionOutputParser.parse(output)
                )
            ),
            retiredSessions: AgentSessionOutputParser.retired(output),
            usage: usage,
            codexUsage: AgentUsageOutputParser.parse(output),
            destination: DestinationReport(
                installations: AgentInstallOutputParser.parse(output),
                checkouts: CheckoutOutputParser.parse(output),
                claudeOrganization: ClaudeAccountOutputParser.parse(output)
            )
        )
        logger.debug(
            "Task metadata probe found \(snapshot.sessions.count) sessions"
        )
        return snapshot
    }
}

nonisolated extension MachineActivityKind {
    var agentTaskProvider: AgentTaskProvider? {
        switch self {
        case .codex: .codex
        case .claudeCode: .claude
        default: nil
        }
    }
}
