import SwiftUI

enum LiveWorkItem {
    enum ID: Hashable {
        case agent(String)
        case check(String)
        case machine(LiveWorkHost)
    }

    case agent(MachineAgentSession)
    case check(LiveWork.Event)
    case machine(LiveWorkHost)

    var id: ID {
        switch self {
        case .agent(let row): .agent(row.id)
        case .check(let event): .check(event.id)
        case .machine(let host): .machine(host)
        }
    }
}

extension LiveWork.Event {
    var hasBoardFailure: Bool {
        state == "failed" || builds?.contains { $0.outcome == "failed" } == true
    }

    var boardAgentName: String { provider == "unknown" ? "Agent unknown" : agent }

    var executionEvidence: String? {
        if executionHost != nil { return "Herd worker confirmed the start" }
        if observation == "corroborated" { return "Build receipt matched by timing" }
        if observation == "mixed" { return "Observed activity on both Macs" }
        if builds?.isEmpty == false { return "Build-slot receipt" }
        if observation == "local" { return "Local command observed" }
        if observation == "attempt" { return "Command seen · Start unconfirmed" }
        if choice == "followed" { return "Agent reported following · Start unconfirmed" }
        if target != nil { return "Start unconfirmed" }
        return nil
    }

    var suggestedDestination: String? {
        if target == "wait" { return nil }
        return target.map { LiveWorkHost(rawValue: $0)?.name ?? $0.capitalized }
    }

    var plannedDestination: String? {
        guard job != nil, let host else { return nil }
        return LiveWorkHost(rawValue: host)?.name
    }

    var actualDestination: String? {
        if let executionHost { return executionHost.name }
        if choice == "build", let receipt = builds?.first {
            return LiveWorkHost(rawValue: receipt.host)?.name ?? receipt.host.capitalized
        }
        return nil
    }
}

extension AgentSession {
    var liveProviderName: String { provider == .claude ? "Claude Code" : "Codex" }

    var liveTitle: String { displayTitle.isEmpty ? liveProviderName : displayTitle }

    var liveStateTitle: LocalizedStringResource {
        switch state {
        case .waiting: "Ready for a message"
        case .stalled: "Stopped mid-task"
        case .active, .completed: state.title
        }
    }

    var liveStateSymbol: String {
        switch state {
        case .active: "waveform"
        case .waiting: "bubble.left"
        case .stalled: "exclamationmark.circle"
        case .completed: "checkmark.circle"
        }
    }

    var liveStateColor: Color {
        switch state {
        case .active: .accentColor
        case .waiting: .secondary
        case .stalled: .orange
        case .completed: .green
        }
    }

    var liveProcessCPUPercent: Double? {
        guard let resource, let percent = resource.measuredCPUPercent ?? resource.cpuPercent,
              percent.isFinite, percent >= 0
        else { return nil }
        return percent
    }

    var liveCPU: String? {
        liveProcessCPUPercent.map { $0.formatted(.number.precision(.fractionLength(0))) + "%" }
    }

    var liveMemory: String? {
        guard let resource, resource.residentBytes > 0 else { return nil }
        return resource.residentLabel
    }
}

/// Both surfaces read the same sampled metadata. Only the inspector keeps
/// workspace details and attempt history open.
struct LiveWorkDetail: View {
    let item: LiveWorkItem
    let machine: MachineMonitorModel?
    let isCurrent: Bool
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 9 : 14) {
            switch item {
            case .agent(let row): agentDetail(row)
            case .check(let event): checkDetail(event)
            case .machine(let host): machineDetail(host)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func heading<Icon: View>(_ title: String, _ subtitle: String, @ViewBuilder icon: () -> Icon) -> some View {
        HStack(alignment: .top, spacing: 9) {
            icon().accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(compact ? .callout.weight(.semibold) : .headline).lineLimit(compact ? 2 : nil)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(compact ? 2 : nil)
            }
        }
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func agentDetail(_ row: MachineAgentSession) -> some View {
        let session = row.session
        heading(session.liveTitle, [session.liveProviderName, row.machineName].joined(separator: " · ")) {
            AgentProviderIcon(provider: session.provider, size: compact ? 20 : 24)
        }
        if !session.projectName.isEmpty {
            HStack(spacing: 5) {
                LiveProjectIcon(project: session.projectName, size: 14)
                Text(session.projectName).font(.caption).foregroundStyle(.secondary)
            }
        }
        HStack(spacing: 6) {
            Label {
                if isCurrent { Text(session.liveStateTitle) } else { Text("Last seen") }
            } icon: {
                Image(systemName: isCurrent ? session.liveStateSymbol : "clock")
            }
            .foregroundStyle(isCurrent ? session.liveStateColor : Color.secondary)
            Spacer(minLength: 6)
            Text("Updated \(session.updatedAt, style: .relative) ago").foregroundStyle(.secondary)
        }
        .font(.caption.weight(.medium))
        if session.state == .active, let activity = session.statusLine,
           !activity.isEmpty, activity != session.liveTitle {
            Text(activity).font(.callout).lineLimit(compact ? 2 : nil)
        }
        if isCurrent {
            resourceTiles(cpu: session.liveCPU, memory: session.liveMemory)
        }
        if !compact {
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                if let model = session.model, !model.isEmpty {
                    LabeledContent("Model", value: model)
                }
                if let repo = session.repo, !repo.branch.isEmpty {
                    LabeledContent("Branch", value: repo.branch)
                    if repo.uncommittedFileCount > 0 {
                        LabeledContent("Local edits", value: repo.uncommittedFileCount.formatted())
                    }
                }
                LabeledContent("Session", value: session.bareIdentifier)
            }
            .font(.callout)
            .textSelection(.enabled)
        }
    }

    @ViewBuilder
    private func checkDetail(_ event: LiveWork.Event) -> some View {
        let origin = LiveWorkHost(rawValue: event.source)?.name ?? event.source.capitalized
        heading(event.boardCheckTitle, "\(event.title) · \(event.boardAgentName)") {
            LiveProjectIcon(project: event.project, size: compact ? 20 : 24)
        }
        HStack(spacing: 5) {
            Text(origin).fontWeight(.semibold)
            if let destination = event.actualDestination ?? event.plannedDestination ?? event.suggestedDestination, origin != destination {
                Image(systemName: "arrow.right").foregroundStyle(.secondary).accessibilityHidden(true)
                Text(destination).fontWeight(.semibold)
                if event.actualDestination == nil {
                    Text(event.plannedDestination != nil ? "Planned" : "Suggested").foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .font(.caption)
        .accessibilityElement(children: .combine)

        if !isCurrent {
            Label("Last recorded", systemImage: "clock").font(.caption).foregroundStyle(.secondary)
        }
        if event.sourceBlocker != nil {
            Label(event.boardCheckStatus, systemImage: "exclamationmark.circle")
                .font(.callout.weight(.medium)).foregroundStyle(.orange)
        } else {
            Text(event.boardCheckStatus).font(.callout.weight(.medium))
                .foregroundStyle(event.hasBoardFailure ? Color.red : Color.primary)
        }
        let explanation = switch event.state {
        case "blocked", "refused", "failed", "unknown": event.routingReason ?? event.executionEvidence
        default: (event.job == nil ? event.waitSummary : nil) ?? event.executionEvidence ?? event.route
        }
        if let explanation {
            Text(explanation).font(.caption).foregroundStyle(.secondary).lineLimit(compact ? 2 : nil)
        }
        if !compact {
            if let remedy = event.remedy { Text(remedy).font(.caption).foregroundStyle(.secondary) }
            if let route = event.route, route != explanation, event.sourceBlocker == nil {
                Text(route).font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                LabeledContent("Requested from", value: origin)
                if let branch = event.branch { LabeledContent("Branch", value: branch) }
                if let revision = event.revision, !revision.isEmpty {
                    LabeledContent("Revision", value: String(revision.prefix(9)))
                }
                if let destination = event.suggestedDestination {
                    LabeledContent("Suggestion", value: destination)
                }
                if let destination = event.plannedDestination, event.actualDestination == nil {
                    LabeledContent("Planned for", value: destination)
                }
                if let destination = event.actualDestination {
                    LabeledContent("Executed on", value: destination)
                }
                if let count = event.verifiedCount {
                    if event.lane == "herd-portable" {
                        LabeledContent("Verified suites", value: count.formatted())
                    } else if event.lane == "portable" {
                        LabeledContent("Verified simulations", value: count.formatted())
                    } else if ["mac", "workload", "suite"].contains(event.lane ?? "") {
                        LabeledContent("Verified tests", value: count.formatted())
                    }
                }
                if event.target != nil {
                    LabeledContent("Agent response", value: event.response)
                }
                LabeledContent("Updated") {
                    Text(Date(timeIntervalSince1970: event.at), format: .dateTime.hour().minute().second())
                }
            }.font(.callout)
            if let builds = event.builds, !builds.isEmpty {
                Divider()
                Text("Attempts").font(.headline)
                BuildResults(builds: builds)
            }
        }
    }

    @ViewBuilder
    private func machineDetail(_ host: LiveWorkHost) -> some View {
        let live = machine?.state == .live
        let pressure = live && (machine?.memoryPressure == .warning || machine?.memoryPressure == .critical)
        heading(host.name, pressure ? "Memory pressure" : live ? "Reporting" : machine?.state == .offline ? "Offline" : "Machine data unavailable") {
            MachineAvatarView(avatar: machine?.avatar ?? host.avatar, size: compact ? 22 : 27)
        }
        if live {
            let used = machine?.memory.auxiliaryValue
            let total = machine?.memory.capacity
            let memoryUsed = used.flatMap { used in total.flatMap { $0 > 0 ? used / $0 * 100 : nil } }
            resourceTiles(cpu: percentage(machine?.cpu.value), memory: percentage(memoryUsed), cpuTitle: "Total CPU")
            if !compact, let processes = machine?.activities.prefix(3), !processes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Top processes").font(.caption.weight(.medium))
                    ForEach(Array(processes.enumerated()), id: \.offset) { _, activity in
                        LabeledContent {
                            Text("\(activity.cpuCores.formatted(.number.precision(.fractionLength(1)))) cores")
                                .monospacedDigit()
                        } label: {
                            Text(activity.shortLabel).lineLimit(1)
                        }
                        .font(.caption)
                    }
                }.foregroundStyle(.secondary)
            }
        }
        if let time = machine?.lastUpdated {
            HStack(spacing: 4) {
                Text("Sampled")
                Text(time, style: .relative)
            }.font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func resourceTiles(cpu: String?, memory: String?, cpuTitle: String = "CPU") -> some View {
        if cpu != nil || memory != nil {
            HStack(spacing: 7) {
                if let cpu { tile(cpuTitle, value: cpu, symbol: "cpu") }
                if let memory { tile("Memory", value: memory, symbol: "memorychip") }
            }
        }
    }

    private func tile(_ title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(title, systemImage: symbol).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.callout.weight(.semibold)).monospacedDigit()
        }
        .padding(7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 6))
        .accessibilityElement(children: .combine)
    }

    private func percentage(_ value: Double?) -> String? {
        guard let value, value.isFinite else { return nil }
        return value.formatted(.number.precision(.fractionLength(0))) + "%"
    }
}
