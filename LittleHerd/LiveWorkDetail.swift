import SwiftUI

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
        case .waiting: needPhrase == nil ? "Ready for a message" : "Needs you"
        case .stalled: "Stalled"
        case .active, .completed: state.title
        }
    }

    var liveStateSymbol: String {
        switch state {
        case .active: "waveform"
        case .waiting: "bubble.left"
        case .stalled: "pause.circle"
        case .completed: "checkmark.circle"
        }
    }

    var liveStateColor: Color {
        switch state {
        case .active: .accentColor
        case .waiting: needPhrase == nil ? .secondary : .orange
        case .stalled: .secondary
        case .completed: .green
        }
    }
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
    let use: LiveUseRow

    var body: some View {
        let session = row.session
        LiveDetailHeading(title: session.liveTitle, subtitle: "\(session.liveProviderName) on \(row.machineName)") {
            AgentProviderIcon(provider: session.provider, size: 24)
        }
        Label {
            Text(session.liveStateTitle)
        } icon: {
            Image(systemName: session.liveStateSymbol).foregroundStyle(session.liveStateColor)
        }
        if session.state == .active, let activity = session.statusLine, !activity.isEmpty, activity != session.liveTitle {
            Text(activity).font(.callout).foregroundStyle(.secondary)
        }
        LiveDetailSection(title: "Using") {
            LiveUseDetail(row: use)
            Text("Includes everything the session started.").font(.callout).foregroundStyle(.secondary)
        }
        if session.namedProject != nil || session.repo != nil {
            LiveDetailSection(title: "Source") {
                if let project = session.namedProject { LabeledContent("Project", value: project) }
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
    }
}

struct LiveUseOnlyDetail: View {
    let row: LiveUseRow

    var body: some View {
        LiveDetailHeading(title: row.title, subtitle: [row.subtitle, "On \(row.host.name)"].compactMap { $0 }.joined(separator: " · ")) {
            LiveUseIcon(row: row, size: 24)
        }
        LiveDetailSection(title: "Using") { LiveUseDetail(row: row) }
        if let explanation {
            LiveDetailSection(title: "How it’s known") {
                Text(explanation).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var explanation: String? {
        if row.guest != nil {
            return row.use == nil
                ? "The lab does not say which process a guest is, so its share cannot be told from another machine’s."
                : "One lab guest is open and one unexplained virtual machine is running, so they are taken to be the same."
        }
        return switch row.use?.kind {
        case .claude: "This Claude Code process has no session Little Herd can read. It may belong to another account on the machine."
        case .codex: "Codex runs its sessions in shared processes, so one session’s cost cannot be told from another’s."
        case .vm: row.use?.detail == nil ? "The machine does not say which app opened it." : "Known from the disk it has open."
        case .ci: "A GitHub Actions job with everything it started."
        case .app, .rest, .system, nil: nil
        }
    }
}
