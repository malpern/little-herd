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
            switch state {
            case "running":
                if executionHost != nil { return "Running" }
                return LiveWorkHost(rawValue: host ?? "").map { "Preparing on \($0.name)" } ?? "Preparing"
            case "queued", "reserved", "starting":
                let destination = LiveWorkHost(rawValue: host ?? target ?? "")?.name
                return destination.map { "\(state.capitalized) for \($0)" } ?? state.capitalized
            case "unknown": return "Start or result unconfirmed"
            default: return state.capitalized
            }
        }
        if let builds, builds.count == 1, let result = builds.first {
            let outcome = result.outcome.capitalized
            if result.host != source, let machine = LiveWorkHost(rawValue: result.host) {
                return "\(outcome) on \(machine.name)"
            }
            return outcome
        }
        if let builds, builds.count > 1 { return "\(builds.count) attempts" }
        if target == "wait" { return "Wait suggested" }
        if let destination = LiveWorkHost(rawValue: target ?? "") { return "\(destination.name) suggested" }
        return "Check unavailable"
    }
}

struct LiveWorkFleet: View {
    let machines: [MachineMonitorModel]
    let events: [LiveWork.Event]
    let sampledAt: Double?
    let inspect: (LiveWork.Event) -> Void
    @Namespace private var checkRoute

    private var activeSessions: [MachineAgentSession] {
        MachineAgentSessionBuilder.visibleSessions(from: machines.flatMap { machine in
            guard machine.state == .live else { return [MachineAgentSession]() }
            return machine.agentSessions.filter { $0.state == .active }.map {
                MachineAgentSession(machine: machine.machine, session: $0,
                                    machineName: machine.shortName, machineSymbolName: machine.symbolName)
            }
        })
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
        let sessions = activeSessions
        let suggestions = suggestions
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 176, maximum: 420), spacing: 12, alignment: .top)],
                      alignment: .leading, spacing: 12) {
                ForEach(LiveWorkHost.allCases) { host in
                    let machines = machines.filter { role(for: $0) == host }
                    let machineIDs = Set(machines.map(\.id))
                    lane(host, machines: machines, sessions: sessions.filter { machineIDs.contains($0.machine) },
                         suggestions: suggestions)
                }
            }
            .padding(16)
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
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                MachineAvatarView(avatar: live.first?.avatar ?? machines.first?.avatar ?? host.avatar, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(host.name).font(.headline)
                    if live.contains(where: { $0.memoryPressure == .warning || $0.memoryPressure == .critical }) {
                        Label("Memory pressure", systemImage: "exclamationmark.circle")
                            .foregroundStyle(.orange)
                    } else if !live.isEmpty {
                        Text("Reporting").foregroundStyle(.secondary)
                    } else {
                        Text(machines.isEmpty ? "Session data unavailable" : "Waiting for machine")
                            .foregroundStyle(.secondary)
                    }
                }.font(.caption)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            if sessions.isEmpty, !live.isEmpty {
                Text("No active agents").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(sessions.prefix(3)) { row in
                LiveAgentActivityRow(session: row.session)
            }
            if sessions.count > 3 {
                DisclosureGroup("\(sessions.count - 3) more active") {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(sessions.dropFirst(3)) { row in
                            LiveAgentActivityRow(session: row.session)
                        }
                    }.padding(.top, 5)
                }.font(.caption)
            }

            if !checks.isEmpty || suggestion != nil || incoming != nil {
                Divider()
                ForEach(checks.prefix(3)) { event in
                    checkButton(event)
                }
                if let suggestion { checkButton(suggestion) }
                if let incoming {
                    let source = LiveWorkHost(rawValue: incoming.source)?.name ?? incoming.source
                    Button {
                        inspect(incoming)
                    } label: {
                        Label("Suggested from \(source)", systemImage: "arrow.down.to.line")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background {
                                RoundedRectangle(cornerRadius: 7)
                                    .strokeBorder(.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            }
                    }.buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func checkButton(_ event: LiveWork.Event) -> some View {
        Button {
            inspect(event)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                LiveProjectIcon(project: event.project, size: 20)
                VStack(alignment: .leading, spacing: 3) {
                    Text(event.boardCheckTitle).font(.callout.weight(.semibold))
                    let origin = LiveWorkHost(rawValue: event.source)?.name
                    if event.executionHost != nil, event.source != event.host, let origin {
                        Text("\(event.title) · \(event.agent) on \(origin)")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    } else {
                        Text("\(event.title) · \(event.provider == "unknown" ? "Agent unknown" : event.agent)")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    if event.state == "passed" || event.builds?.map(\.outcome) == ["passed"] {
                        Label(event.boardCheckStatus, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else if event.state == "failed" || event.builds?.map(\.outcome) == ["failed"] {
                        Label(event.boardCheckStatus, systemImage: "xmark.circle.fill").foregroundStyle(.red)
                    } else {
                        Label(event.boardCheckStatus, systemImage: event.isBoardCheck ? "clock" : "arrow.right")
                            .foregroundStyle(event.executionHost != nil ? Color.accentColor : Color.secondary)
                    }
                }.font(.caption)
                Spacer(minLength: 0)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.accentColor.opacity(event.executionHost != nil ? 0.12 : 0.06),
                        in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .matchedGeometryEffect(id: event.id, in: checkRoute)
        .accessibilityElement(children: .combine)
    }
}

private struct LiveAgentActivityRow: View {
    let session: AgentSession

    var body: some View {
        let name = session.provider == .claude ? "Claude Code" : "Codex"
        let title = session.displayTitle
        let project = session.projectName
        let activity = session.statusLine
        HStack(alignment: .top, spacing: 8) {
            AgentProviderIcon(provider: session.provider, size: 23)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title.isEmpty ? name : title).font(.callout.weight(.medium)).lineLimit(1)
                if let activity, !activity.isEmpty, activity != title {
                    Text(activity).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                HStack(spacing: 4) {
                    if !project.isEmpty, project != title {
                        LiveProjectIcon(project: project, size: 12)
                        Text(project).lineLimit(1)
                        Text("·").accessibilityHidden(true)
                    }
                    Text(name).fixedSize()
                }.font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct LiveProjectIcon: View {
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
