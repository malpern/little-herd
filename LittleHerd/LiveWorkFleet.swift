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

    var boardCheckTitle: String {
        if let checkTitle { return checkTitle }
        if let operation = operation ?? builds?.last?.operation {
            switch operation {
            case "swift-test": return "Swift tests"
            case "swift-build": return "Swift build"
            case "xcodebuild": return "Xcode build"
            default: break
            }
        }
        switch lane {
        case "suite": return "Full test suite"
        case "full": return "Full check"
        case "focused": return "Focused check"
        case "portable": return "Portable check"
        case "simulator": return "Simulator check"
        default: return "Check"
        }
    }

    var boardCheckStatus: String {
        if let state {
            let status: String
            switch state {
            case "planned":
                status = plannedDestination.map { "\($0) planned" } ?? "Planned"
            case "blocked":
                status = sourceBlocker == nil ? "Waiting" : "Blocked"
            case "running":
                let destination = plannedDestination
                if phase == "verifying" {
                    status = "Verifying"
                } else {
                    status = executionHost != nil ? "Running" : destination.map { "Preparing on \($0)" } ?? "Preparing"
                }
            case "queued", "reserved", "starting":
                let destination = LiveWorkHost(rawValue: host ?? target ?? "")?.name
                status = destination.map { "\(state.capitalized) for \($0)" } ?? state.capitalized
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
        if target == "wait" { return "Wait suggested" }
        if let destination = LiveWorkHost(rawValue: target ?? "") { return "\(destination.name) suggested" }
        return "Check unavailable"
    }
}

private enum LiveBoardLayout {
    static let iconColumn: CGFloat = 34
    static let iconSpacing: CGFloat = 8
    static let rowInset: CGFloat = 4
    static let workIconSize: CGFloat = 18
}

struct LiveWorkFleet: View {
    let machines: [MachineMonitorModel]
    let events: [LiveWork.Event]
    let sampledAt: Double?
    let unavailableSources: [String]
    let feedPaused: Bool
    let openMachineActivity: () -> Void
    let openChecks: () -> Void

    @Namespace private var checkRoute
    @State private var hovered: LiveWorkHover?
    @State private var previewID: LiveWorkAnchor?
    @State private var previewHeight: CGFloat = 140
    @State private var selection: LiveWorkItem?

    private var visibleSessions: [MachineAgentSession] {
        machines.flatMap { machine -> [MachineAgentSession] in
            guard machine.state == .live else { return [] }
            let lastSample = machine.lastUpdated ?? .now
            return machine.agentSessions.filter {
                $0.state == .active || (($0.state == .waiting || $0.state == .stalled)
                    && lastSample.timeIntervalSince($0.updatedAt) < 1_200)
            }.map {
                MachineAgentSession(machine: machine.machine, session: $0,
                                    machineName: role(for: machine)?.name ?? machine.shortName,
                                    machineSymbolName: machine.symbolName)
            }
        }.sorted {
            let order: [AgentSessionState] = [.stalled, .active, .waiting]
            let lhs = order.firstIndex(of: $0.session.state) ?? order.count
            let rhs = order.firstIndex(of: $1.session.state) ?? order.count
            if lhs != rhs { return lhs < rhs }
            if $0.session.updatedAt != $1.session.updatedAt { return $0.session.updatedAt > $1.session.updatedAt }
            return $0.id < $1.id
        }
    }

    private var suggestions: [LiveWork.Event] {
        guard let sampledAt else { return [] }
        return LiveWorkHost.allCases.compactMap { host in
            events.first {
                $0.source == host.rawValue && $0.target != nil && !$0.isBoardCheck
                    && $0.project != "capacity" && ["unknown", "followed"].contains($0.choice)
                    && $0.at >= sampledAt - 1_200
            }
        }
    }

    var body: some View {
        HSplitView {
            board
            if let selection {
                inspector(selection)
                    .frame(minWidth: 256, idealWidth: 288, maxWidth: 360)
            }
        }
    }

    private var board: some View {
        let sessions = visibleSessions
        let suggestions = suggestions
        let board = GeometryReader { geometry in
            let padding: CGFloat = 16
            let spacing: CGFloat = 12
            let minimumCardWidth: CGFloat = 176
            let available = max(0, geometry.size.width - padding * 2)
            let fit = Int((available + spacing) / (minimumCardWidth + spacing))
            let count = min(LiveWorkHost.allCases.count, max(1, fit))
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: count),
                          alignment: .leading, spacing: spacing) {
                    ForEach(LiveWorkHost.allCases) { host in
                        let machines = machines.filter { role(for: $0) == host }
                        let machineIDs = Set(machines.map(\.id))
                        lane(host, machines: machines, sessions: sessions.filter { machineIDs.contains($0.machine) },
                             suggestions: suggestions)
                    }
                }
                .padding(padding)
            }
        }
        return Group {
            if #available(macOS 26, *) {
                // The board sits below its own heading, so there is no overlapping toolbar to fade into.
                board.scrollEdgeEffectHidden(for: .top)
            } else {
                board
            }
        }
        .overlayPreferenceValue(LiveWorkAnchors.self) { anchors in
            GeometryReader { geometry in
                if let hovered, previewID == hovered.anchor, let anchor = anchors[hovered.anchor] {
                    let row = geometry[anchor]
                    if row.intersects(CGRect(origin: .zero, size: geometry.size)) {
                        preview(hovered.item, row: row, in: geometry.size)
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .task(id: hovered?.anchor) {
            guard let id = hovered?.anchor else { return }
            try? await Task.sleep(for: .milliseconds(280))
            guard !Task.isCancelled, hovered?.anchor == id else { return }
            previewID = id
        }

    }

    private func role(for machine: MachineMonitorModel) -> LiveWorkHost? {
        guard !machine.isStorage else { return nil }
        return [machine.hostname, machine.machine.rawValue, machine.name]
            .lazy.compactMap(LiveWorkHost.init(machineName:)).first
    }

    private func lane(
        _ host: LiveWorkHost, machines: [MachineMonitorModel], sessions: [MachineAgentSession],
        suggestions: [LiveWork.Event]
    ) -> some View {
        let live = machines.filter { $0.state == .live }
        let checks = events.filter { $0.isBoardCheck && $0.boardHost == host }
        let suggestion = suggestions.first { $0.source == host.rawValue }
        let incoming = suggestions.first { $0.source != host.rawValue && $0.target == host.rawValue }
        return VStack(alignment: .leading, spacing: 10) {
            inspectable(.machine(host)) {
                HStack(spacing: LiveBoardLayout.iconSpacing) {
                    MachineAvatarView(avatar: live.first?.avatar ?? machines.first?.avatar ?? host.avatar, size: 40)
                        .frame(width: LiveBoardLayout.iconColumn)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(host.name).font(.title2.weight(.semibold))
                        if live.contains(where: { $0.memoryPressure == .warning || $0.memoryPressure == .critical }) {
                            Label("Memory pressure", systemImage: "exclamationmark.circle")
                                .foregroundStyle(.orange)
                        } else if !live.isEmpty {
                            Text("\(sessions.count { $0.session.state == .active }) active")
                                .foregroundStyle(.secondary)
                        } else if machines.contains(where: { $0.state == .offline }) {
                            Label("Offline", systemImage: "wifi.slash").foregroundStyle(.orange)
                        } else {
                            Text(machines.isEmpty ? "Session data unavailable" : "Waiting for machine")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(.caption)
                    .layoutPriority(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, LiveBoardLayout.rowInset)
                .padding(.vertical, 5)
            }
            .accessibilityAddTraits(.isHeader)
            .padding(.bottom, 3)

            ForEach(sessions.prefix(3)) { row in
                agentButton(row)
            }
            if sessions.count > 3 {
                DisclosureGroup("\(sessions.count - 3) more sessions") {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(sessions.dropFirst(3)) { row in
                            agentButton(row)
                        }
                    }.padding(.top, 5)
                }.font(.caption)
            }

            if !checks.isEmpty || suggestion != nil || incoming != nil {
                Divider()
                ForEach(checks.prefix(3)) { event in
                    checkButton(event)
                }
                if checks.count > 3 {
                    DisclosureGroup("\(checks.count - 3) more checks") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(checks.dropFirst(3)) { event in
                                checkButton(event)
                            }
                        }.padding(.top, 5)
                    }.font(.caption)
                }
                if let suggestion { checkButton(suggestion) }
                if let incoming {
                    let source = LiveWorkHost(rawValue: incoming.source)?.name ?? incoming.source
                    inspectable(.check(incoming), isDestination: true) {
                        HStack(spacing: LiveBoardLayout.iconSpacing) {
                            Image(systemName: "arrow.down.to.line")
                                .frame(width: LiveBoardLayout.iconColumn)
                                .accessibilityHidden(true)
                            Text("Suggested from \(source)")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, LiveBoardLayout.rowInset)
                        .padding(.vertical, 7)
                        .background {
                            RoundedRectangle(cornerRadius: 7)
                                .strokeBorder(.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func agentButton(_ row: MachineAgentSession) -> some View {
        inspectable(.agent(row)) {
            LiveAgentActivityRow(session: row.session)
                .padding(.horizontal, LiveBoardLayout.rowInset)
                .padding(.vertical, 4)
        }
        .accessibilityValue(Text(row.session.liveProviderName + " · " + row.session.projectName))
    }

    private func checkButton(_ event: LiveWork.Event) -> some View {
        inspectable(.check(event)) {
            HStack(alignment: .top, spacing: LiveBoardLayout.iconSpacing) {
                LiveProjectIcon(project: event.project, size: LiveBoardLayout.workIconSize)
                    .frame(width: LiveBoardLayout.iconColumn)
                VStack(alignment: .leading, spacing: 3) {
                    Text(event.boardCheckTitle).font(.callout.weight(.medium))
                    if event.hasBoardFailure {
                        Label(event.boardCheckStatus, systemImage: "xmark.circle.fill").foregroundStyle(.red)
                    } else if event.state == "passed" || event.builds?.contains(where: { $0.outcome == "passed" }) == true {
                        Label(event.boardCheckStatus, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Label(event.boardCheckStatus, systemImage: event.isBoardCheck ? "clock" : "arrow.right")
                            .foregroundStyle(event.executionHost != nil ? Color.accentColor : Color.secondary)
                    }
                }.font(.caption)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, LiveBoardLayout.rowInset)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.accentColor.opacity(event.executionHost != nil ? 0.12 : 0.06),
                        in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .matchedGeometryEffect(id: event.id, in: checkRoute)
        .accessibilityValue(Text(event.title + " · " + event.boardAgentName))
    }

    private func inspectable<Content: View>(
        _ item: LiveWorkItem, isDestination: Bool = false, @ViewBuilder content: () -> Content
    ) -> some View {
        let anchor = LiveWorkAnchor(item: item.id, isDestination: isDestination)
        return Button {
            hovered = nil
            previewID = nil
            selection = item
        } label: {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    if hovered?.anchor == anchor || selection?.id == item.id {
                        RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.06))
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .accessibilityHint("Opens the inspector")
        .onHover { entered in
            if entered {
                previewID = nil
                hovered = LiveWorkHover(item: item, anchor: anchor)
            } else {
                endHover(at: anchor)
            }
        }
        .onDisappear { endHover(at: anchor) }
        .anchorPreference(key: LiveWorkAnchors.self, value: .bounds) { [anchor: $0] }
    }

    private func endHover(at anchor: LiveWorkAnchor) {
        guard hovered?.anchor == anchor else { return }
        hovered = nil
        previewID = nil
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
        case .machine(let host):
            let accounts = machines.filter { role(for: $0) == host }
            let machine = accounts.first { $0.state == .live } ?? accounts.first
            return (item, machine, machine?.state == .live)
        }
    }

    private func preview(_ item: LiveWorkItem, row: CGRect, in size: CGSize) -> some View {
        let detail = current(item)
        let width = max(0, min(268, size.width - 16))
        let x = min(max(8, row.minX), max(8, size.width - width - 8))
        let below = row.maxY + 6
        let above = row.minY - previewHeight - 6
        let bottom = max(8, size.height - previewHeight - 8)
        let y = max(8, min(below <= bottom ? below : above, bottom))

        return LiveWorkDetail(item: detail.item, machine: detail.machine, isCurrent: detail.isCurrent, compact: true)
            .padding(11)
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.secondary.opacity(0.22)) }
            .shadow(color: .black.opacity(0.16), radius: 9, y: 4)
            .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { previewHeight = $0 }
            .offset(x: x, y: y)
    }

    private func inspector(_ item: LiveWorkItem) -> some View {
        let detail = current(item)
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Inspector").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        selection = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).keyboardShortcut(.cancelAction)
                    .accessibilityLabel("Close inspector")
                }
                LiveWorkDetail(item: detail.item, machine: detail.machine, isCurrent: detail.isCurrent, compact: false)
                if case .machine = detail.item {
                    Button("Machine Activity", action: openMachineActivity)
                } else if case .check(let event) = detail.item, event.job != nil {
                    Button("View Checks", action: openChecks)
                }
            }.padding(14)
        }
        .background(.bar)
    }

}

private struct LiveWorkAnchor: Hashable {
    let item: LiveWorkItem.ID
    let isDestination: Bool
}

private struct LiveWorkHover {
    let item: LiveWorkItem
    let anchor: LiveWorkAnchor
}

private struct LiveWorkAnchors: PreferenceKey {
    static var defaultValue: [LiveWorkAnchor: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [LiveWorkAnchor: Anchor<CGRect>], nextValue: () -> [LiveWorkAnchor: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

private struct LiveAgentActivityRow: View {
    let session: AgentSession

    var body: some View {
        HStack(alignment: .top, spacing: LiveBoardLayout.iconSpacing) {
            AgentProviderIcon(provider: session.provider, size: LiveBoardLayout.workIconSize)
                .frame(width: LiveBoardLayout.iconColumn)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(session.liveTitle).font(.callout.weight(.medium)).lineLimit(2)
                Label {
                    if session.state == .active, let activity = session.statusLine,
                       !activity.isEmpty, activity != session.liveTitle {
                        Text(activity).lineLimit(1).foregroundStyle(.secondary)
                    } else {
                        Text(session.state.title)
                    }
                } icon: {
                    Image(systemName: session.liveStateSymbol).foregroundStyle(session.liveStateColor)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text(session.state.title))
                .accessibilityValue(Text(session.statusLine ?? ""))
            }
            .layoutPriority(1)
            Spacer(minLength: 0)
            if !session.projectName.isEmpty {
                LiveProjectIcon(project: session.projectName, size: 14)
            }
        }
        .accessibilityElement(children: .combine)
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
