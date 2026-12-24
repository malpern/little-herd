import SwiftUI

nonisolated enum LiveWorkHost: String, CaseIterable, Identifiable, Sendable {
    case air, mini, linux

    var id: Self { self }

    init?(machineName: String) {
        let host = machineName.lowercased().split(separator: ".").first ?? ""
        let words = host.split { !$0.isLetter && !$0.isNumber }
        let compact = words.joined()
        switch compact {
        case "air", "macbookair": self = .air
        case "mini", "macmini": self = .mini
        case "linux": self = .linux
        default:
            guard compact.hasSuffix("macbookair") else { return nil }
            self = .air
        }
    }

    init?(configuration: MachineConfiguration) {
        guard !configuration.isStorage,
              let host = [configuration.hostname, configuration.id.rawValue, configuration.name]
                  .lazy.compactMap(Self.init(machineName:)).first
        else { return nil }
        self = host
    }

    var name: String { self == .linux ? "Linux" : rawValue.capitalized }

    var avatar: HerdwareAvatar {
        switch self {
        case .air: .chickLaptop
        case .mini: .calfMini
        case .linux: .rabbitNUC
        }
    }
}

extension LiveWork.Event {
    /// Only a linked Herd job can establish a remote start here. Receipts
    /// matched by timing still belong to the recommendation's activity detail.
    var executionHost: LiveWorkHost? {
        guard job != nil, executed == true, let host else { return nil }
        return LiveWorkHost(rawValue: host)
    }

    var boardHost: LiveWorkHost? { executionHost ?? LiveWorkHost(rawValue: source) }

    func belongsOnMachineBoard(at sample: Double?) -> Bool {
        guard job != nil, let state else { return false }
        switch state {
        case "running", "starting", "queued", "reserved", "unknown":
            return true
        case "planned", "blocked", "failed", "refused":
            return sample.map { at >= $0 - 1_200 } ?? false
        default:
            return false
        }
    }

    var workingOnCheck: Bool { state == "running" || state == "starting" }

    func startedRemotely(since previous: Self) -> Bool {
        guard id == previous.id, state == "running",
              let executionHost, let origin = LiveWorkHost(rawValue: source)
        else { return false }
        return executionHost != origin && previous.boardHost == origin
            && previous.executionHost == nil
    }

    var isBoardCheck: Bool {
        job != nil || builds?.isEmpty == false
    }

    var boardCheckStatus: String {
        if let state {
            let status: String
            switch state {
            case "planned":
                status = "Waiting for approval"
            case "blocked":
                status = sourceBlocker == nil ? "On hold" : "Blocked"
            case "running":
                let destination = plannedDestination
                if phase == "verifying" {
                    status = "Verifying"
                } else {
                    status = executionHost != nil ? "Running" : destination.map { "Preparing on \($0)" } ?? "Preparing"
                }
            case "queued", "reserved", "starting":
                let destination = LiveWorkHost(rawValue: host ?? target ?? "")?.name
                let preposition = state == "starting" ? "on" : "for"
                status = destination.map { "\(state.capitalized) \(preposition) \($0)" } ?? state.capitalized
            case "unknown": status = "Start or result unconfirmed"
            default: status = state.capitalized
            }
            return hasBoardFailure && state != "failed" ? "\(status) · earlier failure" : status
        }
        if let builds, builds.count == 1, let result = builds.first {
            let outcome = result.outcome.capitalized
            if result.host != source, let machine = LiveWorkHost(rawValue: result.host) {
                return "\(outcome) on \(machine.name)"
            }
            return outcome
        }
        if let builds, builds.count > 1 {
            let failed = builds.count { $0.outcome == "failed" }
            let passed = builds.count { $0.outcome == "passed" }
            if failed == 0 { return "\(passed) passed" }
            if passed == 0 { return "\(failed) failed" }
            return "\(failed) failed · \(passed) passed"
        }
        if target == "wait" { return "Hold off" }
        if let destination = LiveWorkHost(rawValue: target ?? "") { return "\(destination.name) suggested" }
        return "Check unavailable"
    }
}

/// One line of the Live list. A row carries one status in plain words. What the
/// agent is doing this second belongs to the pointer and the inspector.
struct LiveWorkRowModel: Identifiable {
    /// Declared in reading order: what needs a person, then what is moving,
    /// then what is standing by.
    enum Tone: Int { case attention, working, pending, ready }

    let item: LiveWorkItem
    let title, status, symbol, project: String
    let provider: AgentTaskProvider?
    let tone: Tone
    let context: String?

    var id: LiveWorkItem.ID { item.id }

    init(_ row: MachineAgentSession) {
        let session = row.session
        item = .agent(row)
        title = session.liveTitle
        status = String(localized: session.liveStateTitle)
        symbol = session.liveStateSymbol
        project = session.projectName
        provider = session.provider
        tone = switch session.state {
        case .stalled: .attention
        case .active: .working
        case .waiting, .completed: .ready
        }
        context = session.statusLine
    }

    init(_ event: LiveWork.Event) {
        item = .check(event)
        title = event.boardCheckTitle
        status = event.boardCheckStatus
        project = event.project
        provider = switch event.provider {
        case "claude": .claude
        case "codex": .codex
        default: nil
        }
        switch event.state {
        case "running", "starting":
            tone = .working
            symbol = "hammer"
        case "queued", "reserved":
            tone = .pending
            symbol = "clock"
        case "planned":
            tone = .attention
            symbol = "hand.raised"
        default:
            tone = .attention
            symbol = event.state == "failed" ? "xmark.circle" : "exclamationmark.circle"
        }
        context = event.routingReason ?? event.route
    }
}

struct LiveWorkGroup: Identifiable {
    let host: LiveWorkHost
    let rows: [LiveWorkRowModel]
    var id: LiveWorkHost { host }

    /// How long a stopped session or an undecided check stays on the list. Past
    /// this it is history, which the inspector and Checks hold.
    static let window: TimeInterval = 1_200

    /// A session that ended its turn is ready for a message and waits in its
    /// machine's inspector. On the list those outnumbered the work two to one
    /// and gave an idle machine a section of its own.
    static func isCurrent(_ session: AgentSession, at sample: Date) -> Bool {
        switch session.state {
        case .active: true
        case .stalled: sample.timeIntervalSince(session.updatedAt) < window
        case .waiting, .completed: false
        }
    }

    /// Advice is left out: a suggestion nobody has accepted is not work. Rows
    /// sort by name inside a tone, because sorting by time would reshuffle the
    /// list under the pointer at every sample.
    static func groups(
        sessions: [LiveWorkHost: [MachineAgentSession]], events: [LiveWork.Event], sampledAt: Double?
    ) -> [LiveWorkGroup] {
        LiveWorkHost.allCases.compactMap { host in
            let checks = events.filter { $0.boardHost == host && $0.belongsOnMachineBoard(at: sampledAt) }
            let rows = ((sessions[host] ?? []).map(LiveWorkRowModel.init) + checks.map(LiveWorkRowModel.init))
                .sorted {
                    if $0.tone != $1.tone { return $0.tone.rawValue < $1.tone.rawValue }
                    let order = $0.title.localizedStandardCompare($1.title)
                    return order == .orderedSame ? $0.id.sortKey < $1.id.sortKey : order == .orderedAscending
                }
            return rows.isEmpty ? nil : LiveWorkGroup(host: host, rows: rows)
        }
    }
}

struct LiveWorkFleet: View {
    let machines: [MachineMonitorModel]
    let events: [LiveWork.Event]
    let sampledAt: Double?
    let machineActivity: [String: LiveWork.MachineActivity]
    let unavailableSources: [String]
    let feedPaused: Bool
    let checkRecords: [String: LiveCheckRecord]
    let arrivals: Set<String>
    var labGuests: [LabSnapshot.Guest] = []
    let openCheck: (String?) -> Void

    @State private var selection: LiveWorkItem?
    @AppStorage("liveInspectorVisible") private var showsInspector = true
    @FocusState private var listFocused: Bool
    @State private var tookFocus = false
    @State private var expanded: Set<LiveWorkHost> = []

    private func accounts(_ host: LiveWorkHost) -> [MachineMonitorModel] {
        machines.filter { LiveWorkHost(configuration: $0.configuration) == host }
    }

    /// One Mac can be watched through two accounts. Its freshest reading speaks for it.
    private func machine(_ host: LiveWorkHost) -> MachineMonitorModel? {
        let accounts = accounts(host)
        return accounts.filter { $0.state == .live }.max {
            ($0.lastUpdated ?? .distantPast) < ($1.lastUpdated ?? .distantPast)
        } ?? accounts.first
    }

    private var awaitsReadings: Bool {
        (sampledAt == nil && !feedPaused)
            || LiveWorkHost.allCases.contains { host in machine(host).map { $0.state != .live && $0.state != .offline } ?? false }
    }

    private func sessions(_ host: LiveWorkHost, current: Bool) -> [MachineAgentSession] {
        accounts(host).filter { $0.state == .live }.flatMap { machine in
            machine.agentSessions
                .filter { LiveWorkGroup.isCurrent($0, at: machine.lastUpdated ?? .now) == current }
                .map {
                    MachineAgentSession(machine: machine.machine, session: $0,
                                        machineName: host.name, machineSymbolName: machine.symbolName)
                }
        }
    }

    /// The freshest account answers for the machine, because the process list is
    /// the whole machine's whoever asks. Only the account that owns a session
    /// can say which process it is, so the others lend what they know.
    private func usage(_ host: LiveWorkHost) -> LiveUsage? {
        guard let machine = machine(host), machine.state == .live else { return nil }
        let known = accounts(host).compactMap(\.usage).flatMap(\.uses).filter { $0.sessionID != nil }
        let measured = machine.usage.map { usage in
            MachineUsage(uses: usage.uses.map { use in
                guard use.kind == .claude, use.sessionID == nil,
                      let match = known.first(where: { $0.pid == use.pid }) else { return use }
                var use = use
                use.sessionID = match.sessionID
                return use
            }, measuredAt: usage.measuredAt)
        }
        return LiveUsage(
            host: host, usage: measured, cores: machine.coreCount,
            memoryBytes: machine.memory.capacity, pressure: machine.memoryPressure,
            sessions: sessions(host, current: true) + sessions(host, current: false),
            guests: host == .mini ? labGuests : []
        )
    }

    var body: some View {
        let groups = LiveWorkGroup.groups(
            sessions: Dictionary(uniqueKeysWithValues: LiveWorkHost.allCases.map { ($0, sessions($0, current: true)) }),
            events: events, sampledAt: sampledAt
        )
        let usages = LiveWorkHost.allCases.compactMap(usage)
        VStack(spacing: 0) {
            LiveMachineStrip(machine: machine, groups: groups, selection: machineSelection)
            Divider()
            HSplitView {
                list(groups, usages)
                    .frame(minWidth: 300, maxWidth: .infinity, maxHeight: .infinity)
                    .layoutPriority(1)
                if showsInspector {
                    inspector(usages)
                        .frame(minWidth: 240, idealWidth: 290, maxWidth: 380, maxHeight: .infinity)
                }
            }
        }
        // The strip comes first in the window, so AppKit would hand it the
        // keyboard. The list gets it once, when there is first a list.
        .onChange(of: groups.isEmpty && usages.isEmpty, initial: true) {
            guard !(groups.isEmpty && usages.isEmpty), !tookFocus else { return }
            tookFocus = true
            Task { listFocused = true }
        }
        .toolbar {
            ToolbarItem {
                Button { showsInspector.toggle() } label: {
                    Label(showsInspector ? "Hide Inspector" : "Show Inspector", systemImage: "sidebar.trailing")
                }
                .keyboardShortcut("i", modifiers: [.command, .option])
                .help(showsInspector ? "Hide the inspector" : "Show the inspector")
            }
        }
    }

    private var machineSelection: Binding<LiveWorkHost?> {
        Binding {
            if case .machine(let host) = selection { host } else { nil }
        } set: { host in
            selection = host.map(LiveWorkItem.machine)
        }
    }

    private func rowSelection(_ groups: [LiveWorkGroup], _ usages: [LiveUsage]) -> Binding<LiveWorkItem.ID?> {
        let items = groups.flatMap(\.rows).map(\.item) + usages.flatMap { usage in
            usage.all.map(LiveWorkItem.use) + [.others(usage.host)]
        }
        return Binding { selection?.id } set: { id in
            if let id {
                selection = items.first { $0.id == id }
            } else if let current = selection?.id, items.contains(where: { $0.id == current }) {
                selection = nil
            }
            // Otherwise the row ended and the list let go of it. The inspector
            // keeps what was being read and labels it as last seen.
        }
    }

    @ViewBuilder
    private func list(_ groups: [LiveWorkGroup], _ usages: [LiveUsage]) -> some View {
        if groups.isEmpty, usages.isEmpty, awaitsReadings {
            // An empty list is a claim about the machines. Wait until they answer.
            ProgressView("Reading the machines…").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if groups.isEmpty, usages.isEmpty {
            ContentUnavailableView("No active work", systemImage: "moon.zzz",
                                   description: Text("What each machine is doing appears here when it answers."))
        } else {
            let attention = groups.flatMap { group in group.rows.filter { $0.tone == .attention }.map { (group.host, $0) } }
            List(selection: rowSelection(groups, usages)) {
                if !attention.isEmpty {
                    Section("Needs you") {
                        ForEach(attention, id: \.1.id) { host, row in
                            LiveWorkRowView(row: row, arrived: arrivals.contains(row.id.sortKey), host: host).tag(row.id)
                        }
                    }
                }
                ForEach(LiveWorkHost.allCases) { host in
                    let usage = usages.first { $0.host == host }
                    // Agents have their own rows below, with what they cost.
                    let checks = (groups.first { $0.host == host }?.rows ?? []).filter {
                        if case .check = $0.item { return $0.tone != .attention }
                        return false
                    }
                    if usage != nil || !checks.isEmpty {
                        Section {
                            if let usage {
                                ForEach(usage.work) { row in
                                    LiveUseRowView(row: row, basis: usage.basis).tag(LiveWorkItem.ID.use(row.id))
                                }
                            }
                            ForEach(checks) { row in
                                LiveWorkRowView(row: row, arrived: arrivals.contains(row.id.sortKey)).tag(row.id)
                            }
                            if let usage {
                                if usage.work.isEmpty, checks.isEmpty {
                                    Text("No agents working").foregroundStyle(.secondary)
                                        .padding(.leading, 18).padding(.vertical, 2)
                                        .selectionDisabled()
                                }
                                if usage.measuredAt != nil { otherActivity(usage) }
                            }
                        } header: { header(host, usage) }
                    }
                }
            }
            .listStyle(.inset)
            .focused($listFocused)
            .accessibilityLabel("Agents on each machine")
        }
    }

    private func header(_ host: LiveWorkHost, _ usage: LiveUsage?) -> some View {
        HStack {
            Text(host.name)
            Spacer()
            if let usage, let measuredAt = usage.measuredAt {
                Text(usage.basis == .cpu ? "\(usage.total.machineShare) CPU"
                    : "Low on memory · \(usage.held.memorySize) held, \((usage.capacity ?? 0).memorySize) fitted")
                    .monospacedDigit()
                    .help("Measured over two seconds at \(measuredAt.formatted(date: .omitted, time: .standard)). \(usage.basis == .cpu ? "The rows add up to this. The meter above is live." : "Programs hold more than fits because macOS compresses and swaps memory. Shares are of what is held.")")
            }
        }
    }

    /// What the machine is doing besides agents: one line, open on request.
    private func otherActivity(_ usage: LiveUsage) -> some View {
        DisclosureGroup(isExpanded: Binding { expanded.contains(usage.host) } set: { open in
            if open { expanded.insert(usage.host) } else { expanded.remove(usage.host) }
        }) {
            ForEach(usage.others.prefix(8)) { row in
                LiveUseRowView(row: row, basis: usage.basis, isWork: false).tag(LiveWorkItem.ID.use(row.id))
            }
            if usage.others.count > 8 {
                Button("Show All \(usage.others.count)") { selection = .others(usage.host); showsInspector = true }
                    .buttonStyle(.link).padding(.leading, 30)
                    .selectionDisabled()
            }
        } label: {
            HStack(spacing: 8) {
                Text("Other activity").foregroundStyle(.secondary)
                Spacer(minLength: 8)
                LiveUseFigures(share: usage.othersShare, bytes: usage.othersBytes, basis: usage.basis, isWork: false)
            }
            .accessibilityElement(children: .combine)
            .tag(LiveWorkItem.ID.others(usage.host))
        }
    }

    private func current(_ item: LiveWorkItem) -> (item: LiveWorkItem, machine: MachineMonitorModel?, isCurrent: Bool) {
        switch item {
        case .agent(let row):
            let machine = machines.first { $0.id == row.machine }
            if let machine, machine.state == .live, let session = machine.agentSessions.first(where: { $0.id == row.session.id }) {
                let current = MachineAgentSession(machine: row.machine, session: session,
                                                  machineName: row.machineName, machineSymbolName: row.machineSymbolName)
                return (.agent(current), machine, true)
            }
            return (item, machine, false)
        case .check(let event):
            let recent = events.first { $0.id == event.id || (event.job != nil && $0.job == event.job) }
            let current = recent ?? event
            let unavailable = unavailableSources.contains(current.source)
                || (current.job != nil && unavailableSources.contains("checks"))
            return (.check(current), nil, recent != nil && !feedPaused && !unavailable)
        case .use(let row):
            let fresh = usage(row.host).flatMap { $0.all.first { $0.id == row.id } }
            return (.use(fresh ?? row), machine(row.host), fresh != nil)
        case .machine(let host), .others(let host):
            let machine = machine(host)
            return (item, machine, machine?.state == .live)
        }
    }

    @ViewBuilder
    private func inspector(_ usages: [LiveUsage]) -> some View {
        if let selection {
            let detail = current(selection)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch detail.item {
                    case .agent(let row):
                        let rows = usages.flatMap(\.all)
                        LiveSessionDetail(row: row, machine: detail.machine, isCurrent: detail.isCurrent,
                                          use: rows.first { $0.session?.id == row.id })
                    case .use(let row):
                        let startedBy = usages.first { $0.host == row.host }.flatMap { usage in
                            row.use?.startedBy.flatMap { pid in usage.all.first { $0.use?.pid == pid } }
                        }?.title
                        if let session = row.session {
                            LiveSessionDetail(row: session, machine: detail.machine, isCurrent: detail.isCurrent, use: row)
                        } else {
                            LiveUseOnlyDetail(row: row, startedBy: startedBy, isCurrent: detail.isCurrent)
                        }
                    case .others(let host):
                        LiveOthersDetail(host: host, usage: usages.first { $0.host == host })
                    case .check(let event):
                        LiveCheckDetail(event: event, record: event.job.flatMap { checkRecords[$0] }, isCurrent: detail.isCurrent)
                        if let job = event.job {
                            Button(event.state == "planned" ? "Review in Checks…" : "Show in Checks") { openCheck(job) }
                        }
                    case .machine(let host):
                        LiveMachineDetail(
                            host: host, machine: detail.machine, usage: usages.first { $0.host == host },
                            alsoRunning: machineActivity[host.rawValue]?.labels ?? [],
                            advice: advice(for: host),
                            recent: sessions(host, current: false).sorted { $0.session.updatedAt > $1.session.updatedAt }
                        ) { self.selection = .agent($0) }
                    }
                }
                .padding(16)
            }
            .id(selection.id)
        } else {
            Text("No Selection").font(.title3).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func advice(for host: LiveWorkHost) -> LiveWork.Event? {
        guard let sampledAt else { return nil }
        return events.first {
            $0.source == host.rawValue && $0.target != nil && !$0.isBoardCheck
                && $0.at >= sampledAt - LiveWorkGroup.window
        }
    }
}

/// The dashboard's animals and meters, made small enough to sit above the work.
/// Every machine keeps its place here, including one with nothing to do.
private struct LiveMachineStrip: View {
    let machine: (LiveWorkHost) -> MachineMonitorModel?
    let groups: [LiveWorkGroup]
    @Binding var selection: LiveWorkHost?
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            ForEach(LiveWorkHost.allCases) { host in
                Button {
                    selection = host
                    focused = true
                } label: { tile(host, machine: machine(host)) }
                    .buttonStyle(.plain)
                    .focusable(false)
                    .accessibilityAddTraits(selection == host ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        // One stop for the Tab key, then arrows between machines, the way a
        // segmented control behaves.
        .focusable()
        .focused($focused)
        .focusEffectDisabled(selection != nil)
        .onMoveCommand { direction in
            let hosts = LiveWorkHost.allCases
            let index = selection.flatMap(hosts.firstIndex)
            switch direction {
            case .left: selection = hosts[max(0, (index ?? 1) - 1)]
            case .right: selection = hosts[min(hosts.count - 1, (index ?? -1) + 1)]
            default: break
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Machines")
    }

    private func tile(_ host: LiveWorkHost, machine: MachineMonitorModel?) -> some View {
        let live = machine?.state == .live
        let percent = live ? machine?.cpu.value.flatMap { $0.isFinite ? min(max($0, 0), 100) : nil } : nil
        let selected = selection == host
        return HStack(spacing: 8) {
            MachineAvatarView(avatar: machine?.avatar ?? host.avatar, size: 34)
                .opacity(live ? 1 : 0.5)
            VStack(alignment: .leading, spacing: 1) {
                Text(host.name).font(.headline)
                caption(host, machine: machine).font(.caption).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(percent.map { ($0 / 100).formatted(.percent.precision(.fractionLength(0))) } ?? "—")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .fixedSize()
                .accessibilityLabel(percent.map { "\(Int($0.rounded())) percent CPU" } ?? "CPU unavailable")
            SegmentedThermometer(value: percent, blockWidth: 16, blockHeight: 2.5, spacing: 1.5)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(selected && focused ? Color.accentColor.opacity(0.22) : Color.primary.opacity(selected ? 0.09 : 0))
        }
        .overlay {
            if selected && focused { RoundedRectangle(cornerRadius: 8).strokeBorder(Color.accentColor, lineWidth: 1.5) }
        }
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .help("Total CPU. Select for processes and recent sessions.")
    }

    private func caption(_ host: LiveWorkHost, machine: MachineMonitorModel?) -> Text {
        guard let machine, machine.state == .live else {
            return machine?.state == .offline
                ? Text("Offline").foregroundStyle(.orange) : Text("No reading").foregroundStyle(.secondary)
        }
        switch machine.memoryPressure {
        case .critical: return Text("Memory critical").foregroundStyle(.red)
        case .warning: return Text("Memory pressure").foregroundStyle(.orange)
        default: break
        }
        let working = groups.first { $0.host == host }?.rows.count { $0.tone == .working } ?? 0
        return Text(working == 0 ? "Idle" : "\(working) active").foregroundStyle(.secondary)
    }
}

private struct LiveWorkRowView: View {
    let row: LiveWorkRowModel
    let arrived: Bool
    /// Given where the section does not already say which machine this is on.
    var host: LiveWorkHost?

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let provider = row.provider {
                    AgentProviderIcon(provider: provider, size: 18)
                } else {
                    Image(systemName: "person.crop.circle").foregroundStyle(.secondary)
                        .accessibilityLabel("Started by hand")
                }
            }.frame(width: 20)
            LiveProjectIcon(project: row.project, size: 18).frame(width: 20)
            Text(row.title).lineLimit(1)
            Spacer(minLength: 8)
            Label(host.map { "\(row.status) · \($0.name)" } ?? row.status, systemImage: row.symbol)
                .labelStyle(LiveStatusLabelStyle(tint: tint))
                .font(.callout)
                // The title gives way first. A clipped status says nothing.
                .fixedSize()
        }
        .padding(.vertical, 3)
        .background {
            RoundedRectangle(cornerRadius: 6).fill(Color.accentColor.opacity(arrived ? 0.2 : 0)).padding(.horizontal, -4)
        }
        .help(row.context ?? row.title)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(row.project))
    }

    private var tint: Color {
        switch row.tone {
        case .attention: row.symbol == "xmark.circle" ? .red : .orange
        case .working: .accentColor
        case .pending, .ready: .secondary
        }
    }
}

/// Color stays on the symbol so the words keep their contrast in a selected row.
private struct LiveStatusLabelStyle: LabelStyle {
    let tint: Color
    @Environment(\.backgroundProminence) private var prominence

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.title.foregroundStyle(.secondary).lineLimit(1)
            configuration.icon
                .foregroundStyle(prominence == .increased ? AnyShapeStyle(.primary) : AnyShapeStyle(tint))
                .frame(width: 18)
        }
    }
}

struct LiveProjectIcon: View {
    let project: String
    let size: CGFloat

    var body: some View {
        let name = project.lowercased().replacingOccurrences(of: " ", with: "-")
        Group {
            if name == "keypath" || name.hasPrefix("keypath-") {
                Image(nsImage: AgentProviderIcons.keyPath).resizable().scaledToFit()
            } else if name == "little-herd" || name.hasPrefix("little-herd-") {
                Image(nsImage: NSApp.applicationIconImage).resizable().scaledToFit()
            } else {
                Image(systemName: "folder").font(.system(size: size * 0.67)).foregroundStyle(.secondary)
            }
        }.frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
