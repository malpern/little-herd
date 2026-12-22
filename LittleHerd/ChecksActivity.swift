import SwiftUI

nonisolated enum PlacementActivity {
    static func isFresh(_ sample: Double, at now: Double, within seconds: Double) -> Bool {
        let age = now - sample
        return (-5...seconds).contains(age)
    }

    static func buildIsRunning(
        state: String, heartbeat: Double?, started: Double?, finished: Double?, at now: Double
    ) -> Bool {
        guard state == "running", finished == nil, let heartbeat, let started, started <= now + 5
        else { return false }
        return isFresh(heartbeat, at: now, within: 90)
    }
}

extension LabSnapshot {
    nonisolated func isWorking(at now: Double) -> Bool {
        guard version == 1, PlacementActivity.isFresh(at, at: now, within: 30) else { return false }
        return !admitting.isEmpty || guests.contains {
            $0.countsTowardCapacity && !$0.cleanupFailed &&
                (["created", "provisioning", "settling"].contains($0.state) ||
                 ($0.state == "ready" && $0.setup != nil) || $0.reportedCheck?.phase == .running)
        }
    }
}

nonisolated struct GitHubActionsSnapshot: Decodable, Sendable {
    struct Project: Decodable, Identifiable, Sendable {
        let project, repository: String
        let runs: [Run]
        let running, queued: Int
        let available: Bool

        var id: String { project }
        var title: String { project == "keypath" ? "KeyPath" : "Little Herd" }
    }

    struct Run: Decodable, Identifiable, Sendable {
        struct Job: Decodable, Sendable {
            let name: String
            let url: URL
        }

        let id, attempt: Int
        let sha, name, branch, status: String
        let conclusion: String?
        let url: URL
        let job: Job?

        var outcome: Outcome {
            switch (status, conclusion) {
            case ("in_progress", _): .running
            case ("queued", _), ("waiting", _), ("pending", _), ("requested", _): .queued
            case ("completed", "success"): .passed
            case ("completed", "failure"), ("completed", "timed_out"),
                 ("completed", "action_required"), ("completed", "startup_failure"): .failed
            case ("completed", "cancelled"): .cancelled
            case ("completed", "skipped"), ("completed", "neutral"): .skipped
            default: .unknown
            }
        }
    }

    enum Outcome: String, Sendable {
        case running, queued, passed, failed, cancelled, skipped, unknown

        var title: String { self == .unknown ? "Unknown" : rawValue.capitalized }

        var symbol: String {
            switch self {
            case .running: "play.circle.fill"
            case .queued: "clock"
            case .passed: "checkmark.circle.fill"
            case .failed: "xmark.circle.fill"
            case .cancelled, .skipped: "minus.circle"
            case .unknown: "questionmark.circle"
            }
        }
    }

    let at: Double
    let projects: [Project]

    var running: Int { projects.filter(\.available).reduce(0) { $0 + $1.running } }
    var queued: Int { projects.filter(\.available).reduce(0) { $0 + $1.queued } }

    static func read(project: String? = nil, sha: String? = nil) throws -> Self {
        var args = ["ci", "--json"]
        if let project, let sha { args += ["--project", project, "--sha", sha] }
        let helper = Bundle.main.resourceURL?.appending(path: "Placement/herd")
        let data = try WorkReader.read(args, executable: helper)
        return try JSONDecoder().decode(Self.self, from: data)
    }
}

struct SidebarActivityLabel: View {
    let title: LocalizedStringKey
    let icon: String
    let running: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack {
            Label(title, systemImage: icon)
            Spacer(minLength: 8)
            if running {
                Circle().fill(Color.red)
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: running)
        .accessibilityElement(children: .combine)
        .accessibilityValue(running ? Text("Running") : Text(""))
    }
}

struct GitHubActionsLink: View {
    let snapshot: GitHubActionsSnapshot?
    let unavailable: Bool

    @State private var showRuns = false

    var body: some View {
        Button { showRuns = true } label: {
            HStack(spacing: 8) {
                Label("GitHub Actions", systemImage: "arrow.triangle.branch")
                Spacer()
                if unavailable {
                    Text("Unavailable")
                        .foregroundStyle(.secondary)
                } else if let snapshot {
                    Text(summary(snapshot))
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView().controlSize(.small)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(10)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
        .sheet(isPresented: $showRuns) {
            VStack(alignment: .leading, spacing: 10) {
                Text("GitHub Actions").font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                List {
                    if unavailable {
                        Label("GitHub unavailable. Showing the last update.", systemImage: "wifi.slash")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(snapshot?.projects ?? []) { project in
                        Section(project.title) {
                            if !project.available {
                                Text("GitHub status unavailable").foregroundStyle(.secondary)
                            } else if project.runs.isEmpty {
                                Text("No workflow runs").foregroundStyle(.secondary)
                            } else {
                                ForEach(project.runs) { GitHubRunRow(run: $0) }
                            }
                        }
                    }
                }
                .listStyle(.inset)
                HStack {
                    Spacer()
                    Button("Done") { showRuns = false }.keyboardShortcut(.cancelAction)
                }
            }
            .padding(20)
            .frame(width: 550, height: 490)
        }
    }

    private func summary(_ snapshot: GitHubActionsSnapshot) -> String {
        let running = snapshot.running
        let queued = snapshot.queued
        if running > 0 && queued > 0 { return "\(running) running · \(queued) queued" }
        if running > 0 { return "\(running) running" }
        if queued > 0 { return "\(queued) queued" }
        return "Recent runs"
    }
}

struct CheckCommitActions: View {
    let project, sha: String
    @State private var status: GitHubActionsSnapshot.Project?
    @State private var unavailable = false

    var body: some View {
        Section("GitHub Actions for This Commit") {
            if unavailable {
                Text("GitHub status unavailable").foregroundStyle(.secondary)
            } else if let status {
                if status.runs.isEmpty {
                    Text("No workflow runs for this commit").foregroundStyle(.secondary)
                } else {
                    ForEach(status.runs) { GitHubRunRow(run: $0) }
                }
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .task(id: [project, sha]) {
            status = nil
            unavailable = false
            while !Task.isCancelled {
                let result = await Task.detached(priority: .utility) { [project, sha] in
                    try? GitHubActionsSnapshot.read(project: project, sha: sha)
                }.value
                guard !Task.isCancelled else { return }
                status = result?.projects.first
                unavailable = status?.available != true
                try? await Task.sleep(for: .seconds(25))
            }
        }
    }
}

private struct GitHubRunRow: View {
    let run: GitHubActionsSnapshot.Run

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: run.outcome.symbol)
                .foregroundStyle(tint)
                .frame(width: 16)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(run.name).font(.callout.weight(.medium)).lineLimit(1)
                if let job = run.job {
                    Text(job.name).font(.caption).lineLimit(1)
                }
                Text([run.branch, String(run.sha.prefix(9))].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Text(run.outcome.title).font(.caption).foregroundStyle(tint)
            Link(destination: run.job?.url ?? run.url) {
                Image(systemName: "arrow.up.right.square")
                    .imageScale(.medium)
                    .accessibilityLabel("Open in GitHub")
            }
            .help("Open in GitHub")
        }
        .padding(.vertical, 3)
    }

    private var tint: Color {
        switch run.outcome {
        case .running: .accentColor
        case .passed: .green
        case .failed: .red
        default: .secondary
        }
    }
}
