import SwiftUI

enum LiveWorkItem {
    enum ID: Hashable {
        case agent(String)
        case check(String)
        case machine(LiveWorkHost)

        var sortKey: String {
            switch self {
            case .agent(let id), .check(let id): id
            case .machine(let host): host.rawValue
            }
        }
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

/// What the shared queue recorded about a check. The Live feed carries only the
/// time of its latest event, and Checks already polls the rest.
struct LiveCheckRecord {
    let revision: String
    let requested: Double
    let started, finished, expectedFinish: Double?
    let reason: String
    let capacity: String?
    let approvedBy: String?
}

private struct LiveDetailHeading<Icon: View>: View {
    let title, subtitle: String
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            icon.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(subtitle).font(.callout).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

private struct LiveDetailSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .labeledContentStyle(LiveDetailRowStyle())
        .textSelection(.enabled)
    }
}

private struct LiveDetailRowStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.label.foregroundStyle(.secondary).layoutPriority(1)
            Spacer(minLength: 0)
            configuration.content.multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

struct LiveSessionDetail: View {
    let row: MachineAgentSession
    let machine: MachineMonitorModel?
    let isCurrent: Bool

    var body: some View {
        let session = row.session
        LiveDetailHeading(title: session.liveTitle, subtitle: "\(session.liveProviderName) on \(row.machineName)") {
            AgentProviderIcon(provider: session.provider, size: 24)
        }
        Label {
            Text(isCurrent ? session.liveStateTitle : "Last seen")
        } icon: {
            Image(systemName: isCurrent ? session.liveStateSymbol : "clock")
                .foregroundStyle(isCurrent ? session.liveStateColor : .secondary)
        }
        if session.state == .active, let activity = session.statusLine, !activity.isEmpty, activity != session.liveTitle {
            Text(activity).font(.callout).foregroundStyle(.secondary)
        }
        if !session.projectName.isEmpty || session.repo != nil {
            LiveDetailSection(title: "Source") {
                if !session.projectName.isEmpty { LabeledContent("Project", value: session.projectName) }
                if let repo = session.repo, !repo.branch.isEmpty {
                    LabeledContent("Branch", value: repo.branch)
                    if repo.uncommittedFileCount > 0 {
                        LabeledContent("Local edits", value: repo.uncommittedFileCount.formatted())
                    }
                }
            }
        }
        LiveDetailSection(title: "Timing") {
            LabeledContent("Last activity") { Text(session.updatedAt, style: .relative) }
        }
        LiveDetailSection(title: "Evidence") {
            Text("Read from the session on \(row.machineName). No placement decision is linked to it.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if isCurrent, let cpu = session.liveCPU { LabeledContent("Process CPU", value: cpu) }
            if isCurrent, let memory = session.liveMemory { LabeledContent("Memory", value: memory) }
            if let model = session.model, !model.isEmpty { LabeledContent("Model", value: model) }
            LabeledContent("Session") {
                Text(session.bareIdentifier).lineLimit(1).truncationMode(.middle).help(session.bareIdentifier)
            }
        }
    }
}

struct LiveCheckDetail: View {
    let event: LiveWork.Event
    let record: LiveCheckRecord?
    let isCurrent: Bool

    private var origin: String { LiveWorkHost(rawValue: event.source)?.name ?? event.source.capitalized }

    private var reason: String? {
        event.routingReason ?? event.route ?? record.flatMap { $0.reason.isEmpty ? nil : $0.reason } ?? event.waitSummary
    }

    private var revision: String? { [event.revision, record?.revision].compactMap { $0 }.first { !$0.isEmpty } }

    var body: some View {
        LiveDetailHeading(title: event.boardCheckTitle, subtitle: "\(event.title) · \(event.boardAgentName)") {
            LiveProjectIcon(project: event.project, size: 24)
        }
        VStack(alignment: .leading, spacing: 4) {
            Text(event.boardCheckStatus)
                .foregroundStyle(event.hasBoardFailure ? Color.red : event.state == "blocked" ? .orange : .primary)
            if !isCurrent {
                Label("Last recorded", systemImage: "clock").font(.callout).foregroundStyle(.secondary)
            }
            if let remedy = event.remedy {
                Text(remedy).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        LiveDetailSection(title: "Placement") {
            LabeledContent("Requested from", value: origin)
            if let destination = event.actualDestination {
                LabeledContent("Ran on", value: destination)
            } else if let destination = event.plannedDestination ?? event.suggestedDestination {
                LabeledContent("Planned for", value: destination)
            }
            if let reason {
                Text(reason).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if let capacity = record?.capacity, !capacity.isEmpty {
                Text(capacity).font(.callout).foregroundStyle(.secondary)
            }
        }
        if revision != nil || event.branch != nil {
            LiveDetailSection(title: "Revision") {
                if let branch = event.branch { LabeledContent("Branch", value: branch) }
                if let revision {
                    // Forty characters wrap here, and the hyphen the wrap adds
                    // reads as part of the commit. Copy carries the whole one.
                    LabeledContent("Commit") {
                        HStack(spacing: 6) {
                            Text(revision.prefix(12)).monospaced().help(revision)
                                .accessibilityLabel(revision)
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(revision, forType: .string)
                            } label: { Label("Copy Full Commit", systemImage: "doc.on.doc").labelStyle(.iconOnly) }
                                .buttonStyle(.borderless)
                                .help("Copy \(revision)")
                        }
                    }
                    .accessibilityElement(children: .contain)
                }
            }
        }
        LiveDetailSection(title: "Timing") {
            if let record {
                time("Requested", record.requested)
                time("Started", record.started)
                time("Finished", record.finished)
                if record.finished == nil { time("Expected finish", record.expectedFinish) }
            }
            time("Last update", event.at)
        }
        LiveDetailSection(title: "Evidence") {
            Text(event.executionEvidence ?? "No worker has confirmed a start")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let approver = record?.approvedBy { LabeledContent("Approved by", value: approver) }
            if let count = event.verifiedCount {
                switch event.lane {
                case "herd-portable": LabeledContent("Verified suites", value: count.formatted())
                case "portable": LabeledContent("Verified simulations", value: count.formatted())
                case "mac", "workload", "suite": LabeledContent("Verified tests", value: count.formatted())
                default: EmptyView()
                }
            }
            if let job = event.job {
                LabeledContent("Request") { Text(job).lineLimit(1).truncationMode(.middle).help(job) }
            }
            if let builds = event.builds, !builds.isEmpty { BuildResults(builds: builds) }
        }
    }

    @ViewBuilder
    private func time(_ title: LocalizedStringKey, _ value: Double?) -> some View {
        if let value {
            LabeledContent(title) {
                let date = Date(timeIntervalSince1970: value)
                let time = Date.FormatStyle.dateTime.hour().minute().second()
                Text(date, format: Calendar.current.isDateInToday(date) ? time : time.month(.abbreviated).day())
                    .monospacedDigit()
            }
        }
    }
}

struct LiveMachineDetail: View {
    let host: LiveWorkHost
    let machine: MachineMonitorModel?
    let alsoRunning: [String]
    let advice: LiveWork.Event?
    let recent: [MachineAgentSession]
    let select: (MachineAgentSession) -> Void

    var body: some View {
        let live = machine?.state == .live
        LiveDetailHeading(title: host.name, subtitle: subtitle) {
            MachineAvatarView(avatar: machine?.avatar ?? host.avatar, size: 32)
        }
        if live, let machine {
            LiveDetailSection(title: "Load") {
                LabeledContent("Total CPU", value: percentage(machine.cpu.value))
                LabeledContent("Memory", value: percentage(machine.memory.auxiliaryValue.flatMap { used in
                    machine.memory.capacity.flatMap { $0 > 0 ? used / $0 * 100 : nil }
                }))
                ForEach(alsoRunning, id: \.self) { Text($0).foregroundStyle(.secondary) }
            }
            let processes = Array(machine.activities.prefix(3).enumerated())
            if !processes.isEmpty {
                LiveDetailSection(title: "Top processes") {
                    ForEach(processes, id: \.offset) { _, activity in
                        LabeledContent {
                            Text("\(activity.cpuCores.formatted(.number.precision(.fractionLength(1)))) cores").monospacedDigit()
                        } label: { Text(activity.shortLabel).lineLimit(1) }
                    }
                }
            }
        }
        if let advice {
            LiveDetailSection(title: "Latest advice") {
                Text(advice.boardCheckTitle)
                Text([advice.boardCheckStatus, advice.response].joined(separator: " · ")).foregroundStyle(.secondary)
                if let reason = advice.waitSummary { Text(reason).foregroundStyle(.secondary) }
            }
        }
        if !recent.isEmpty {
            LiveDetailSection(title: "Recent sessions") {
                ForEach(recent.prefix(6)) { row in
                    Button { select(row) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            AgentProviderIcon(provider: row.session.provider, size: 16)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(row.session.liveTitle).lineLimit(1)
                                Text("\(Text(row.session.liveStateTitle)) · \(Text(row.session.updatedAt, format: .relative(presentation: .named, unitsStyle: .narrow)))")
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
        if let time = machine?.lastUpdated {
            LiveDetailSection(title: "Evidence") {
                LabeledContent("Sampled") { Text(time, format: .dateTime.hour().minute().second()).monospacedDigit() }
            }
        }
    }

    private var subtitle: String {
        guard let machine, machine.state == .live else {
            return machine?.state == .offline ? "Offline" : "Machine data unavailable"
        }
        return switch machine.memoryPressure {
        case .critical: "Critical memory pressure"
        case .warning: "Memory pressure"
        default: "Reporting"
        }
    }

    private func percentage(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "Unavailable" }
        return value.formatted(.number.precision(.fractionLength(0))) + "%"
    }
}
