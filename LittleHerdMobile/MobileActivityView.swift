import SwiftUI

struct MobileActivityView: View {
    let client: HerdClient

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reading: WorkActivitySnapshot?
    @State private var message: String?
    @State private var fetching = false
    @State private var selected: Item?
    @State private var sheet: Item?
    @State private var recentExpanded = false
    @State private var routed: Set<String> = []

    private typealias Host = WorkActivitySnapshot.Host
    private typealias Check = WorkActivitySnapshot.Check

    var body: some View {
        let selection = selected
        let detail = selection.map(current)
        Group {
            if let reading {
                HerdResponsiveDetail {
                    board(reading, compact: false, selection: selection?.id)
                } secondary: {
                    if let detail { inspector(detail) }
                    else {
                        ContentUnavailableView("Select activity", systemImage: "list.bullet.rectangle")
                    }
                } compact: {
                    board(reading, compact: true)
                        .sheet(item: $sheet) { item in
                            NavigationStack {
                                inspector(current(item))
                                    .navigationTitle("Details")
                                    .navigationBarTitleDisplayMode(.inline)
                                    .toolbar {
                                        ToolbarItem(placement: .confirmationAction) {
                                            Button("Done") { sheet = nil }
                                        }
                                    }
                            }
                        }
                }
            } else if let message {
                ContentUnavailableView {
                    Label("Activity unavailable", systemImage: "waveform.path")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try Again") { Task { await refresh() } }
                }
            } else {
                ProgressView("Connecting to Activity")
            }
        }
        .navigationTitle("Activity")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: scenePhase == .background) {
            guard scenePhase != .background else { return }
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    private func refresh() async {
        guard !fetching else { return }
        fetching = true
        defer { fetching = false }
        do {
            let fresh = try await client.readActivity()
            guard !Task.isCancelled else { return }
            let preceding = message == nil ? reading?.checks ?? [] : []
            let moves = fresh.checks.filter { check in
                check.justStartedRemotely(after: preceding.first { $0.id == check.id })
            }
            routed.formUnion(moves.map(\.id))
            routed.formIntersection(fresh.checks.map(\.id))
            withAnimation(moves.isEmpty || reduceMotion ? nil : .smooth(duration: 0.35)) {
                reading = fresh
                message = nil
            }
        } catch HerdFetcher.Failure.status(404) {
            guard !Task.isCancelled else { return }
            message = "Update Little Herd on your watcher Mac to see Activity here."
        } catch {
            guard !Task.isCancelled else { return }
            message = "Make sure Little Herd can reach your paired watcher."
        }
    }

    private func board(_ reading: WorkActivitySnapshot, compact: Bool, selection: String? = nil) -> some View {
        List {
            if let message {
                Section {
                    StaleBanner(since: Date(timeIntervalSince1970: reading.at), error: message)
                }
            } else if !reading.unavailable.isEmpty {
                Label("Some activity is unavailable", systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)
            }
            ForEach(Host.allCases) { host in
                let work = reading.checks.filter { !$0.status.isFinished && $0.machine == host }
                let machine = machine(for: host)
                let agents = sessions(on: machine)
                Section {
                    if agents.isEmpty && work.isEmpty {
                        Text(emptyLabel(for: machine)).foregroundStyle(.secondary)
                    }
                    ForEach(work) { check in
                        row(.check(check), compact: compact, selection: selection)
                    }
                    ForEach(agents) { session in
                        row(.agent(host, session), compact: compact, selection: selection)
                    }
                } header: {
                    HStack(spacing: 8) {
                        Image(host.avatar).resizable().scaledToFit().frame(width: 32, height: 32)
                            .accessibilityHidden(true)
                        Text(host.title).font(.title3.bold()).foregroundStyle(.primary)
                    }
                    .textCase(nil)
                }
            }
            let recent = reading.checks.filter { $0.status.isFinished }
                .sorted { $0.at > $1.at }.prefix(8)
            if !recent.isEmpty {
                Section {
                    DisclosureGroup("Recent checks", isExpanded: $recentExpanded) {
                        ForEach(recent) { row(.check($0), compact: compact, selection: selection) }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(16)
        .refreshable { await refresh() }
    }

    private func row(_ item: Item, compact: Bool, selection: String?) -> some View {
        Button {
            selected = item
            if compact { sheet = item }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                providerIcon(item.provider)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary).lineLimit(2)
                    Label(item.summary, systemImage: item.symbol)
                        .font(.caption).foregroundStyle(item.color)
                    if case .check(let check) = item, let started = check.started, started != check.source {
                        route(check, destination: started)
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                }
                Spacer(minLength: 0)
                if compact {
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary).accessibilityHidden(true)
                }
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(selection == item.id ? HerdTheme.forest.opacity(0.12) : nil)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selection == item.id ? .isSelected : [])
    }

    private func route(_ check: Check, destination: Host) -> some View {
        HStack(spacing: 6) {
            Text(check.source.title)
            Image(systemName: "arrow.right")
                .symbolEffect(.bounce, value: !reduceMotion && routed.contains(check.id))
                .accessibilityHidden(true)
            Text(destination.title)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Started on \(destination.title) from \(check.source.title)")
    }

    private func inspector(_ item: Item) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    providerIcon(item.provider)
                    Text(item.title).font(.title3.weight(.semibold))
                    Label(item.summary, systemImage: item.symbol).foregroundStyle(item.color)
                    if message != nil { Text("Last recorded").font(.caption).foregroundStyle(.secondary) }
                }
                .padding(.vertical, 4)
            }
            switch item {
            case .agent(let host, let agent):
                Section {
                    LabeledContent("Machine", value: host.title)
                    LabeledContent("Agent", value: agent.provider == "claude" ? "Claude Code" : "Codex")
                    LabeledContent("Last active") { Text(agent.updatedAt, style: .relative) }
                }
                if let description = agent.activity, !description.isEmpty {
                    Section { Text(description) }
                }
            case .check(let check):
                Section {
                    LabeledContent("Requested from", value: check.source.title)
                    if let suggestion = check.waitSuggested ? "Wait" : check.suggested?.title {
                        LabeledContent("Suggested", value: suggestion)
                    }
                    if let reason = check.reason {
                        Text(reason).foregroundStyle(.secondary)
                    }
                    if let planned = check.planned { LabeledContent("Planned", value: planned.title) }
                    if let started = check.started { LabeledContent("Started on", value: started.title) }
                    if let observed = check.observed, observed != check.started {
                        LabeledContent("Receipt on", value: observed.title)
                    }
                    if let evidence = check.evidence { Text(evidence).foregroundStyle(.secondary) }
                    if check.earlierFailure {
                        Label("Earlier attempt failed", systemImage: "exclamationmark.circle")
                            .foregroundStyle(.orange)
                    }
                }
                if let count = check.verifiedCount {
                    Section { LabeledContent("Verified", value: count.formatted()) }
                }
                if !check.attempts.isEmpty {
                    Section("Build receipts") {
                        ForEach(check.attempts) { attempt in
                            LabeledContent {
                                Text(Date(timeIntervalSince1970: attempt.at), style: .time)
                            } label: {
                                Label("\(attempt.passed ? "Passed" : "Failed") on \(attempt.host.title)",
                                      systemImage: attempt.passed ? "checkmark.circle" : "xmark.circle")
                                    .foregroundStyle(attempt.passed ? Color.green : .red)
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func machine(for host: Host) -> HerdWire.Machine? {
        client.snapshot?.machines.first {
            !$0.isStorage && ($0.shortName.lowercased() == host.rawValue || $0.avatar == host.avatar)
        }
    }

    private func emptyLabel(for machine: HerdWire.Machine?) -> String {
        guard let machine, machine.state == "live" else { return "Machine status unavailable" }
        return "No active work observed"
    }

    private func sessions(on machine: HerdWire.Machine?) -> [HerdWire.Session] {
        guard let machine, machine.state == "live",
              let updated = machine.lastUpdated, let sampled = client.snapshot?.generatedAt,
              sampled.timeIntervalSince(updated) <= 90 else { return [] }
        return machine.sessions.filter {
            $0.state == "active" || (["waiting", "stalled"].contains($0.state) && updated.timeIntervalSince($0.updatedAt) < 1_200)
        }.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func current(_ item: Item) -> Item {
        switch item {
        case .check(let check):
            reading?.checks.first { $0.id == check.id }.map(Item.check) ?? item
        case .agent(let host, let session):
            machine(for: host)?.sessions.first { $0.id == session.id }.map { .agent(host, $0) } ?? item
        }
    }

    @ViewBuilder
    private func providerIcon(_ provider: String) -> some View {
        if ["codex", "claude"].contains(provider) {
            ProviderMark(provider: provider)
        } else {
            Image(systemName: "checklist").font(.callout.weight(.medium))
                .frame(width: 32, height: 32)
                .foregroundStyle(.secondary)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
        }
    }

    private enum Item: Identifiable {
        case check(Check)
        case agent(Host, HerdWire.Session)

        var id: String {
            switch self {
            case .check(let check): "check/\(check.id)"
            case .agent(let host, let agent): "agent/\(host.rawValue)/\(agent.id)"
            }
        }

        var title: String {
            switch self {
            case .check(let check): "\(check.project) · \(check.title)"
            case .agent(_, let agent): agent.title
            }
        }

        var provider: String {
            switch self {
            case .check(let check): check.provider
            case .agent(_, let agent): agent.provider
            }
        }

        var status: WorkActivitySnapshot.Status {
            switch self {
            case .check(let check): check.status
            case .agent(_, let agent):
                switch agent.state {
                case "active": .running
                case "waiting": .waiting
                case "stalled": .stopped
                default: .stopped
                }
            }
        }

        var summary: String {
            switch self {
            case .check(let check) where check.status == .suggested:
                if check.waitSuggested { return "Wait suggested" }
                if let suggested = check.suggested { return "\(suggested.title) suggested" }
            case .agent(_, let agent) where agent.state == "stalled": return "Stalled"
            case .agent(_, let agent) where agent.state == "waiting": return agent.needs ?? "Your turn"
            case .agent(_, let agent) where agent.state == "active":
                return agent.activity ?? "Working"
            default: break
            }
            return status.title
        }

        var symbol: String {
            switch status {
            case .running, .verifying, .preparing: "waveform"
            case .passed: "checkmark.circle"
            case .failed: "xmark.circle"
            case .blocked: "exclamationmark.circle"
            case .suggested: "arrow.turn.up.right"
            case .unconfirmed: "questionmark.circle"
            default: "clock"
            }
        }

        var color: Color {
            if case .agent(_, let agent) = self, agent.needsYou { return .orange }
            return switch status {
            case .running, .verifying: .blue
            case .passed: .green
            case .failed: .red
            case .blocked: .orange
            default: .secondary
            }
        }
    }
}
