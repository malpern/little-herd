import SwiftUI

#if HERD_WORK
    @main
    struct WorkPilot: App {
        var body: some Scene {
            Window("Work Placement", id: "placement") { WorkPlacementView() }
                .defaultSize(width: 920, height: 650)
        }
    }
#endif

private struct WorkSnapshot: Decodable {
    struct Host: Decodable {
        struct Inventory: Decodable { let at: Double }
        let tools: Inventory?
        let idlePct: Double?
        let slots, busy, runners, guests, simulators: Int?
    }

    struct Plan: Decodable {
        let inspectNext: String
        let reasons: [String: [String]]
    }

    struct Tool: Decodable {
        let tool, action: String
        let expected: String?
        let values: [String: String?]
    }

    let projects, lanes, runtimes: [String]
    let project, platform, runtime: String?
    let collectedAt: Double
    let comparison: [Tool]?
    let alerts: [String: [String]]
    let plans: [String: Plan]
    let hosts: [String: Host]
}

private struct WorkReport: Decodable {
    struct Host: Decodable {
        let missing, pressureWithFreeSlots, simulatorSamples, runnerSamples, guestSamples: Int
    }

    let samples: Int
    let longestGapSeconds: Int?
    let hosts: [String: Host]
    let recommendations: [String: [String: Int]]
}

/// Read the local mirror or contact the coordinator for explicit job commands. Drain stdout before waiting so a large snapshot cannot fill the pipe.
private enum WorkReader {
    nonisolated static func read(_ arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".local/bin/herd")
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.fileReadUnknown) }
        return data
    }
}

struct WorkPlacementView: View {
    #if !HERD_WORK
        var monitor: MonitorModel?
    #endif
    @State private var snapshot: WorkSnapshot?
    @State private var report: WorkReport?
    @State private var selection: String? = CommandLine.arguments.contains("--jobs") ? ".jobs" : nil
    @State private var lane = "full"
    @State private var runtime = ""
    @State private var revision = 0
    @State private var failed = false
    @State private var copied = false
    @State private var checking = false
    @State private var refreshMessage = ""

    private let machines = ["air", "mini", "linux"]
    private let labels = ["air": "MacBook Air", "mini": "Mac mini", "linux": "Linux", "wait": "Wait",
                          "full": "Full build", "focused": "Focused check", "simulator": "Simulator", "portable": "Portable check"]
    private var history: Bool { selection == ".history" }
    private var query: [String] {
        if selection == ".jobs" { return ["dashboard", "--fleet"] }
        if history { return ["report"] }
        var args = ["dashboard"]
        if !runtime.isEmpty { args += ["simulator", "--runtime", runtime] }
        if selection == ".fleet" { args.append("--fleet") } else if let selection { args += ["--project", selection] }
        return args
    }

    private func checkTools() {
        checking = true
        refreshMessage = "Checking this Mac…"
        Task {
            defer { checking = false }
            do {
                _ = try await Task.detached(priority: .utility) { try WorkReader.read(["refresh"]) }.value
                refreshMessage = "Checked this Mac. Results appear after the next collection."
            } catch {
                refreshMessage = "Could not check this Mac. Run herd refresh for details."
            }
            try? await Task.sleep(for: .seconds(6))
            refreshMessage = ""
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Projects") {
                    ForEach(snapshot?.projects ?? [], id: \.self) { name in
                        Label(name, systemImage: "folder")
                            .badge(snapshot?.alerts[name]?.count ?? 0).tag(name)
                    }
                }
                Section("Verification") {
                    Label("Activity", systemImage: "point.3.connected.trianglepath.dotted").tag(".jobs")
                }
                Section("Fleet") {
                    Label("All machines", systemImage: "network").tag(".fleet")
                    Label("Last 24 hours", systemImage: "chart.bar").tag(".history")
                }
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 250)
        } detail: {
            Group {
                if selection == ".jobs" {
                    VStack(spacing: 0) {
                        #if !HERD_WORK
                            if let monitor {
                                ForEach(monitor.transfers.order.prefix(2), id: \.self) { transfer in
                                    if let phase = monitor.transfers.phase(for: transfer) {
                                        VStack(alignment: .leading) {
                                            Label("Agent handoff   \(transfer.origin.rawValue) → \(transfer.destination.rawValue)", systemImage: "arrow.right.arrow.left")
                                            ProgressView(value: phase.progress)
                                            Text(phase.summary).font(.callout)
                                        }.padding(.horizontal).padding(.top, 8)
                                    }
                                }
                            }
                        #endif
                        KeyPathJobs(revision: revision)
                    }
                } else if failed {
                    ContentUnavailableView("Observation unavailable", systemImage: "antenna.radiowaves.left.and.right.slash",
                                           description: Text("Check ~/.local/bin/herd and the local mirror, then refresh."))
                } else if history, let report {
                    historyView(report)
                } else if !history, let snapshot, selection == (snapshot.project ?? ".fleet"), runtime.isEmpty || runtime == snapshot.runtime {
                    placement(snapshot)
                } else { ProgressView() }
            }
            .navigationTitle("Work Placement")
            .toolbar {
                Text(selection == ".jobs" ? "Opt-in pilot" : "Observation only").font(.callout).foregroundStyle(.secondary)
                Button { revision += 1 } label: { Label("Refresh mirror view", systemImage: "arrow.clockwise") }
                    .keyboardShortcut("r").help("Read the latest local observations")
            }
        }
        .frame(minWidth: 840, minHeight: 620)
        .onChange(of: lane) { if lane != "simulator" { runtime = "" } }
        .onChange(of: selection) { runtime = ""; lane = "full"; copied = false }
        .task(id: query + [String(revision)]) {
            let args = query
            guard !args.isEmpty else { return }
            while !Task.isCancelled {
                do {
                    let data = try await Task.detached(priority: .utility) { try WorkReader.read(args) }.value
                    guard !Task.isCancelled, args == query else { return }
                    if history {
                        report = try JSONDecoder().decode(WorkReport.self, from: data)
                    } else {
                        let fresh = try JSONDecoder().decode(WorkSnapshot.self, from: data)
                        snapshot = fresh
                        if selection == nil { selection = fresh.project ?? ".fleet" }
                        if !fresh.lanes.contains(lane) { lane = fresh.lanes.first ?? "full" }
                    }
                    failed = false
                } catch {
                    if !Task.isCancelled { failed = true }
                }
                try? await Task.sleep(for: .seconds(history ? 60 : 15))
            }
        }
    }

    private func placement(_ data: WorkSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(data.project ?? "Fleet").font(.title.bold())
                    Spacer()
                    if data.lanes.count > 1 {
                        Picker("Job", selection: $lane) {
                            ForEach(data.lanes, id: \.self) { Text(labels[$0] ?? $0).tag($0) }
                        }.labelsHidden().pickerStyle(.menu).fixedSize()
                    }
                    if lane == "simulator" {
                        Picker("Runtime", selection: $runtime) {
                            Text(runtime.isEmpty ? data.runtime ?? "Choose a build" : "Project default").tag("")
                            ForEach(data.runtimes.filter { $0.hasPrefix(data.platform ?? "") && ($0 != data.runtime || !runtime.isEmpty) }, id: \.self) { Text($0).tag($0) }
                        }.fixedSize()
                    }
                }
                if let plan = data.plans[lane] {
                    HStack(spacing: 14) {
                        let wait = plan.inspectNext == "wait"
                        Image(systemName: wait ? "clock" : "arrow.up.right.circle.fill")
                            .font(.largeTitle).foregroundStyle(wait ? Color.orange : Color.accentColor)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(wait ? "Wait for capacity or compatible tools" : "Check \(labels[plan.inspectNext] ?? plan.inspectNext) first").font(.title2.bold())
                            Text("Verify the revision and available capacity before starting work.").foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(copied ? "Copied" : "Copy CLI") {
                            var parts = ["herd", "plan", lane]
                            if let name = data.project { parts += ["--project", name] }
                            if lane == "simulator", let build = data.runtime { parts += ["--runtime", build] }
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(parts.joined(separator: " "), forType: .string)
                            copied = true
                            Task { try? await Task.sleep(for: .seconds(2)); copied = false }
                        }
                    }.padding(14).background(.tint.opacity(0.08), in: .rect(cornerRadius: 12))
                    VStack(spacing: 10) {
                        ForEach(machines, id: \.self) { id in
                            let reasons = plan.reasons[id] ?? ["Unknown"]
                            HStack(alignment: .top, spacing: 12) {
                                Label(labels[id] ?? id, systemImage: id == "air" ? "laptopcomputer" : id == "mini" ? "macmini" : "desktopcomputer")
                                    .frame(width: 125, alignment: .leading)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(reasons.isEmpty ? "Eligible for review" : reasons == ["outside lane"] ? (lane == "portable" ? "Linux job" : "Mac job") : reasons.joined(separator: ", ").capitalizedFirst)
                                        .foregroundStyle(reasons.isEmpty ? Color.green : Color.primary)
                                    if let host = data.hosts[id], let idle = host.idlePct, !reasons.contains("outside lane") {
                                        let slots = host.slots.map { "   ·   " + String(host.busy ?? 0) + "/" + String($0) + " slots used" } ?? ""
                                        Text("\(Int(idle))% idle\(slots)   ·   \(host.runners ?? 0) CI   ·   \(host.guests ?? 0) VM   ·   \(host.simulators ?? 0) simulator processes")
                                            .font(.callout).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                            }
                            if id != "linux" { Divider() }
                        }
                    }
                }
                if let tools = data.comparison {
                    HStack {
                        Text(data.project == nil ? "Mac tools" : "Project tools").font(.headline)
                        Spacer()
                        Button("Check This Mac", action: checkTools).disabled(checking)
                    }
                    if !refreshMessage.isEmpty { Text(refreshMessage).font(.callout).foregroundStyle(.secondary) }
                    Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 9) {
                        GridRow {
                            Text("Tool").frame(maxWidth: .infinity, alignment: .leading)
                            Text(data.project == nil ? "Target" : "Required")
                            ForEach(machines.filter { id in tools.contains { $0.values.keys.contains(id) } }, id: \.self) { Text(labels[$0] ?? $0) }
                        }.foregroundStyle(.secondary)
                        Divider()
                        ForEach(tools, id: \.tool) { item in
                            GridRow {
                                Text(item.tool)
                                Text(item.expected ?? (data.project == nil ? "—" : "Any"))
                                ForEach(machines.filter { id in tools.contains { $0.values.keys.contains(id) } }, id: \.self) { id in
                                    let value = item.values[id] ?? nil
                                    Text(value ?? "—").monospacedDigit()
                                        .foregroundStyle(!item.action.isEmpty && value != nil && (item.expected == nil || item.expected != value) ? Color.orange : Color.primary)
                                }
                            }
                            if !item.action.isEmpty {
                                Label(item.action, systemImage: "exclamationmark.triangle").foregroundStyle(.orange).gridCellColumns(4)
                            }
                        }
                    }.textSelection(.enabled)
                    Text("A dash means no confirmed version. A tool on one Mac is enough.").font(.callout).foregroundStyle(.secondary)
                }
                Divider()
                HStack {
                    Text("Sample \(Date(timeIntervalSince1970: data.collectedAt), style: .relative) ago")
                    Spacer()
                    ForEach(machines.prefix(2), id: \.self) { id in
                        if let at = data.hosts[id]?.tools?.at {
                            Text("\(labels[id] ?? id) tools \(Date(timeIntervalSince1970: at), style: .time)")
                        }
                    }
                }.font(.caption).foregroundStyle(.secondary)
            }.padding(24)
        }
    }

    private func historyView(_ data: WorkReport) -> some View {
        Form {
            Section("Fleet observations • last 24 hours") {
                LabeledContent("Samples", value: String(data.samples))
                LabeledContent("Longest gap", value: data.longestGapSeconds.map { "\($0) seconds" } ?? "Unknown")
            }
            Section("Fleet recommendations without project requirements") {
                ForEach(data.recommendations.keys.sorted(), id: \.self) { job in
                    LabeledContent(labels[job] ?? job, value: (machines + ["wait"]).map { "\(labels[$0] ?? $0) \(data.recommendations[job]?[$0] ?? 0)" }.joined(separator: "   "))
                }
                Text("Counts reflect generic observations. No jobs started.").foregroundStyle(.secondary)
            }
            ForEach(machines, id: \.self) { id in
                if let h = data.hosts[id] {
                    Section(labels[id] ?? id) {
                        LabeledContent("Missing samples", value: String(h.missing))
                        LabeledContent("Pressure with free slots", value: String(h.pressureWithFreeSlots))
                        LabeledContent("Simulator / CI / VM samples", value: "\(h.simulatorSamples) / \(h.runnerSamples) / \(h.guestSamples)")
                    }
                }
            }
        }.formStyle(.grouped)
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

private struct VerificationRequest: Decodable, Identifiable {
    let id, job, sha, kanata, host, owner, state, reason, lane: String
    let generation, count: Int?
    let requested: Double
    let expires, heartbeat, queue, setup, execution, total, sample: Double?
    let estimatedSetup, review, transfer, verification, sent, finished: Double?
    let remedy, agent, route, approvedBy: String?
    let evidence, admission: AdmissionSnapshot?
    let reserved, started, prepared, executionStart, executionEnd, interruptedAt, reconciledAt: Double?
    let phase, resultHash, resourceGrade, issueGrade, environment: String?
    var destination: String { host == "mini" ? "Mac mini" : "Linux" }
    var active: Bool { ["starting", "unknown", "running", "reserved"].contains(state) }
    var title: String { lane == "mac" ? "Focused Mac tests" : "Portable checks" }
}

private struct VerificationSummary: Decodable {
    struct Duration: Decodable { let n: Int; let median, p95: Double }
    let attempts, passed, failed, refused, retries, interrupted, stale: Int
    let firstVerified, commitToVerified, queue, setup: Duration?
}

private struct KeyPathJobs: View {
    let revision: Int
    @State private var jobs: [VerificationRequest] = []
    @State private var selected: String?
    @State private var busy = false
    @State private var loading = true
    @State private var unavailable = false
    @State private var message = ""
    @State private var lane = "mac"
    @State private var refresh = 0
    @State private var opened = false
    @State private var handoff: HandoffSignal?
    @State private var metrics: [String: VerificationSummary] = [:]
    @State private var showReport = false

    private var item: VerificationRequest? { jobs.first { $0.id == selected } }

    private func send(_ action: String, _ argument: String) {
        guard !busy else { return }
        busy = true
        message = ""
        Task {
            defer { busy = false; refresh += 1 }
            do {
                let data = try await Task.detached(priority: .utility) {
                    try WorkReader.read(["job", action, argument])
                }.value
                let row = try JSONDecoder().decode(VerificationRequest.self, from: data)
                jobs.removeAll { $0.id == row.id }
                jobs.insert(row, at: 0)
                selected = row.id
            } catch {
                message = "Could not confirm the change. Check the queue and reconcile the same ID before another launch."
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Work activity").font(.title2.bold())
                Spacer()
                if busy || loading { ProgressView().controlSize(.small) }
            }
            if let handoff {
                HStack {
                    Label(handoff.provider == "codex" ? "Codex" : "Claude Code", systemImage: "arrow.right.arrow.left")
                    Text(handoff.source); Image(systemName: "arrow.right"); Text(handoff.destination)
                    Spacer()
                    Text(handoff.status == "handingOff" ? "Moving" : handoff.status.capitalized)
                    Text(handoff.updatedAt, style: .time).foregroundStyle(.secondary)
                }.padding(10).background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            }
            if let latest = jobs.first(where: { $0.active }) ?? jobs.first(where: { $0.state != "cancelled" }) ?? jobs.first {
                Button { selected = latest.id } label: { RouteDiagram(row: latest, offline: unavailable) }.buttonStyle(.plain)
            }
            HStack {
                Picker("Check", selection: $lane) {
                    Text("Mac mini · 5 profile tests").tag("mac")
                    Text("Linux · Portable checks").tag("portable")
                }.labelsHidden().pickerStyle(.segmented)
                Button("Review Request…") { send("plan", lane) }
                    .disabled(busy || unavailable || loading)
            }
            if unavailable {
                Label("Coordinator unavailable. Results may be stale. Refresh before submitting work.", systemImage: "wifi.slash").foregroundStyle(.orange)
            }
            if !message.isEmpty, selected == nil { Text(message).foregroundStyle(.orange) }
            Divider()
            HStack {
                Text("KeyPath requests").font(.headline)
                Spacer()
                Button("Timing Report…") { showReport = true }.disabled(metrics.isEmpty)
            }
            if jobs.isEmpty && (loading || unavailable) {
                Spacer()
            } else if jobs.isEmpty {
                ContentUnavailableView("No requests", systemImage: "tray", description: Text("Review a check to see the exact source and destination before reserving capacity."))
            } else {
                List(jobs) { row in
                    Button { message = ""; selected = row.id } label: {
                        HStack {
                            Image(systemName: row.state == "passed" ? "checkmark.circle.fill" : row.active ? "clock" : "doc.text")
                                .foregroundStyle(tint(row)).frame(width: 22)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(row.title + (row.agent == "codex" ? " · Codex" : row.agent == "claude" ? " · Claude Code" : "")).font(.headline)
                                Text("\(row.destination)  ·  \(row.sha.prefix(9))  ·  \(row.id.prefix(8))").font(.callout.monospaced()).foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(row.state == "running" ? row.phase?.capitalized ?? "Running" : row.state.capitalized).foregroundStyle(tint(row))
                                Text(Date(timeIntervalSince1970: row.requested), style: .time).font(.caption).foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }.padding(.vertical, 6).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }.listStyle(.inset)
            }
            Text("These checks cover a subset of KeyPath verification. Signing, deployment and device input are disabled.").font(.callout).foregroundStyle(.secondary)
        }.padding(20)
            .task(id: [revision, refresh]) {
                while !Task.isCancelled {
                    do {
                        let data = try await Task.detached(priority: .utility) { try WorkReader.read(["job", "activity"]) }.value
                        guard !Task.isCancelled else { return }
                        if !busy {
                            let state = try JSONDecoder().decode(JobActivity.self, from: data)
                            jobs = state.jobs
                            metrics = state.metrics
                        }
                        if !opened, !busy {
                            opened = true
                            let options = CommandLine.arguments
                            if let index = options.firstIndex(of: "--review"), options.indices.contains(index + 1), jobs.contains(where: { $0.id == options[index + 1] }) {
                                selected = options[index + 1]
                            }
                        }
                        unavailable = false
                    } catch { if !Task.isCancelled { unavailable = true } }
                    loading = false
                    try? await Task.sleep(for: .seconds(jobs.contains(where: \.active) ? 3 : 8))
                }
            }
            .task {
                while !Task.isCancelled {
                    handoff = HandoffSignal.current()
                    try? await Task.sleep(for: .seconds(2))
                }
            }
            .sheet(isPresented: $showReport) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("KeyPath timing").font(.title2.bold())
                    Text("Median and p95 in seconds. First verification includes review time and counts each revision once.").foregroundStyle(.secondary)
                    Form {
                        ForEach(["mac", "portable"], id: \.self) { key in
                            if let stats = metrics[key] {
                                Section(key == "mac" ? "Mac mini" : "Linux") {
                                    LabeledContent("Passed / failed / refused", value: "\(stats.passed) / \(stats.failed) / \(stats.refused)")
                                    LabeledContent("Retries / interruptions / stale", value: "\(stats.retries) / \(stats.interrupted) / \(stats.stale)")
                                    duration("Request to verification", stats.firstVerified)
                                    duration("Commit to verification", stats.commitToVerified)
                                    duration("Slot wait", stats.queue)
                                    duration("Setup", stats.setup)
                                }
                            }
                        }
                    }.formStyle(.grouped)
                    Button("Done") { showReport = false }.keyboardShortcut(.cancelAction)
                }.padding(20).frame(width: 560, height: 560)
            }
            .sheet(isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
                if let row = item { review(row) }
            }
    }

    @ViewBuilder private func duration(_ title: String, _ metric: VerificationSummary.Duration?) -> some View {
        if let metric { LabeledContent(title, value: String(format: "%.2f / %.2f s  (n = %d)", metric.median, metric.p95, metric.n)) }
    }

    private func tint(_ row: VerificationRequest) -> Color {
        switch row.state {
        case "passed": .green
        case "failed", "refused", "unknown", "blocked": .orange
        default: .accentColor
        }
    }

    private func review(_ row: VerificationRequest) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(row.title).font(.title2.bold())
                Spacer()
                Text(row.state.capitalized).foregroundStyle(tint(row))
            }
            Form {
                Section {
                    RouteDiagram(row: row, offline: unavailable)
                }
                Section("Decision timeline") {
                    JobTimeline(row: row).padding(.vertical, 6)
                }
                Section("Approved inputs") {
                    LabeledContent("Destination", value: row.destination)
                    LabeledContent("Verifier", value: row.job)
                    LabeledContent("KeyPath", value: row.sha)
                    LabeledContent("Kanata", value: row.kanata)
                    LabeledContent("Request", value: row.id)
                    LabeledContent("Submitted from", value: row.owner)
                    if let sample = row.sample { LabeledContent("Capacity sample") { Text(Date(timeIntervalSince1970: sample), style: .time) } }
                }
                Section("Admission") {
                    Text(row.reason)
                    if row.state == "planned" || row.state == "blocked" {
                        if let remedy = row.remedy { Text(remedy).foregroundStyle(.secondary) }
                        LabeledContent("Expected setup", value: row.estimatedSetup.map { String(format: "%.1f s", $0) } ?? "No matching history")
                    }
                    if let phase = row.phase { LabeledContent("Stage", value: phase.capitalized) }
                    if let number = row.generation { LabeledContent("Lease generation", value: String(number)) }
                    if row.active, let expiry = row.expires { LabeledContent("Lease until") { Text(Date(timeIntervalSince1970: expiry), style: .time) } }
                    if let beat = row.heartbeat { LabeledContent("Last worker update") { Text(Date(timeIntervalSince1970: beat), style: .relative); Text("ago") } }
                    if row.state == "unknown" { Text("The check may still be running. Other launches stay blocked until its status is known.").foregroundStyle(.orange) }
                    if jobs.contains(where: { $0.active && $0.id != row.id }) { Text("Another request owns the pilot. Wait for its result before reserving.").foregroundStyle(.secondary) }
                }
                if let hash = row.resultHash {
                    Section("Evidence") {
                        if let env = row.environment { Text(env) }
                        if let count = row.count { LabeledContent(row.lane == "mac" ? "Passed tests" : "Simulations", value: String(count)) }
                        if let start = row.sent, let end = row.finished { LabeledContent("Launch to result", value: String(format: "%.2f s", end - start)) }
                        if let total = row.total { LabeledContent("Request to result", value: String(format: "%.2f s", total)) }
                        if let q = row.queue, let s = row.setup, let e = row.execution { LabeledContent("Queue / setup / execution", value: String(format: "%.2f / %.2f / %.2f s", q, s, e)) }
                        LabeledContent("Resource use / worst issue", value: "\(row.resourceGrade ?? "N/A") / \(row.issueGrade ?? "N/A")")
                        Text(hash).font(.caption.monospaced())
                    }
                }
            }.formStyle(.grouped).textSelection(.enabled)
            if unavailable || !message.isEmpty { Text(unavailable ? "Coordinator offline. Check status before retrying." : message).foregroundStyle(.orange) }
            HStack {
                Button("Done") { selected = nil; message = "" }.keyboardShortcut(.cancelAction)
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                if ["planned", "reserved"].contains(row.state) { Button("Cancel Request") { send("cancel", row.id) } }
                if row.state == "planned" {
                    Button("Approve & Reserve") { send("reserve", row.id) }
                        .disabled(unavailable || jobs.contains(where: \.active)).buttonStyle(.borderedProminent)
                } else if row.state == "reserved" {
                    Button("Run on \(row.destination)") { send("launch", row.id) }.disabled(unavailable).buttonStyle(.borderedProminent)
                } else if row.active {
                    Button("Reconcile") { send("reconcile", row.id) }
                }
            }.disabled(busy).padding(.top, 4)
        }.padding(20).frame(width: 620, height: 570)
    }
}

private struct JobActivity: Decodable {
    let jobs: [VerificationRequest]
    let metrics: [String: VerificationSummary]
}

private struct AdmissionSnapshot: Decodable {
    let idlePct, swapMiB: Double?
    let freeGiB, slots, busy, runners, guests, pressure: Int?
    var summary: String {
        var parts = [String]()
        if let idlePct { parts.append("\(Int(idlePct))% idle") }
        if let freeGiB { parts.append("\(freeGiB) GiB free") }
        if let pressure { parts.append(pressure == 1 ? "Normal pressure" : "Memory pressure") }
        if let slots, let busy { parts.append("\(slots - busy) free slots") }
        if let runners, let guests { parts.append("\(runners) CI · \(guests) VM") }
        return parts.joined(separator: "   ·   ")
    }
}

private struct HandoffSignal: Decodable {
    let source, destination, provider, status: String
    let updatedAt: Date
    static func current() -> Self? {
        let file = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".local/state/little-herd/transfer.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let raw = try? Data(contentsOf: file), let event = try? decoder.decode(Self.self, from: raw),
              ["codex", "claude"].contains(event.provider), ["handingOff", "arrived", "failed"].contains(event.status),
              (0 ..< 600).contains(-event.updatedAt.timeIntervalSinceNow) else { return nil }
        return event
    }
}

private struct RouteDiagram: View {
    let row: VerificationRequest
    let offline: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var color: Color {
        if offline { return .secondary }
        if row.state == "passed" { return .green }
        if row.state == "cancelled" { return .secondary }
        return row.active && row.state != "unknown" || row.state == "planned" ? .accentColor : .orange
    }

    private func node(_ symbol: String, _ title: String, _ note: String, _ confirmed: Bool) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 20, weight: .medium)).frame(width: 44, height: 34)
                .foregroundStyle(confirmed ? color : .secondary)
                .background((confirmed ? color : Color.secondary).opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            Text(title).font(.headline)
            Text(note).font(.caption).foregroundStyle(.secondary)
        }.frame(minWidth: 100)
    }

    private func link(_ confirmed: Bool) -> some View {
        HStack(spacing: 0) {
            Rectangle().frame(height: 2)
            Image(systemName: "arrowtriangle.right.fill").font(.caption2)
        }.foregroundStyle(confirmed ? color : Color.secondary.opacity(0.25)).padding(.bottom, 34)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(row.title).font(.headline)
                Spacer()
                if row.state == "running" && !offline && !reduceMotion { ProgressView().controlSize(.mini) }
                Text(offline ? "Last known state" : row.state == "running" ? row.phase?.capitalized ?? "Running" : row.state.capitalized).font(.callout.bold()).foregroundStyle(color)
                if let start = row.sent, let end = row.finished { Text(String(format: "%.1f s", end - start)).monospacedDigit() }
                else if let start = row.started, row.state == "running", !offline { Text(Date(timeIntervalSince1970: start), style: .timer).monospacedDigit() }
            }
            HStack(spacing: 4) {
                node(row.owner == "air" ? "laptopcomputer" : "macmini", row.owner == "air" ? "Air" : "Mac mini", row.agent == "codex" ? "Codex" : row.agent == "claude" ? "Claude Code" : "Request", true)
                link(row.reserved != nil)
                node("point.3.connected.trianglepath.dotted", "Little Herd", row.reserved == nil ? "Review" : "Lease #\(row.generation ?? 0)", row.reserved != nil)
                link(row.started != nil)
                node(row.host == "mini" ? "macmini" : "desktopcomputer", row.destination, row.started == nil ? "Proposed" : "Worker", row.started != nil)
                link(row.finished != nil && row.sent != nil)
                node(row.state == "passed" ? "checkmark.seal.fill" : row.finished != nil ? "exclamationmark.triangle" : "flag", row.state == "passed" ? "Verified" : "Result", row.count.map { "\($0) " + (row.lane == "mac" ? "tests" : "simulations") } ?? (row.state == "blocked" ? "Blocked" : row.finished == nil ? "Pending" : "Stopped"), row.finished != nil)
            }
            Text(row.route ?? (row.lane == "mac" ? "The Mini runs unsigned Swift tests. The Air stays available for interactive work." : "Linux runs the portable Rust checks. Both Macs stay available.")).font(.callout).foregroundStyle(.secondary)
            if let evidence = row.admission ?? row.evidence, !evidence.summary.isEmpty { Text(evidence.summary).font(.caption).foregroundStyle(.secondary) }
            if ["blocked", "refused", "unknown", "failed"].contains(row.state) { Label(row.reason, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
        }.padding(14).background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct JobTimeline: View {
    let row: VerificationRequest
    private var steps: [(Double, String, String)] {
        var points = [(row.requested, "Requested", row.job)]
        func add(_ time: Double?, _ name: String, _ note: String) { if let time { points.append((time, name, note)) } }
        add(row.reserved, "Approved", "Reserved on the Mini by " + (row.approvedBy ?? "a pilot client"))
        add(row.sent, "Dispatched", row.destination)
        add(row.started, "Acknowledged", "The worker started a separate checkout.")
        add(row.prepared, "Inputs checked", "Pinned source, Kanata and toolchain matched.")
        add(row.executionStart, "Running", row.lane == "mac" ? "Acquired build-slot for five tests." : "Started portable checks and simulation.")
        add(row.executionEnd, "Checking result", "Recheck source and tool versions.")
        add(row.interruptedAt, "Connection lost", "Capacity remains held until reconciliation.")
        add(row.reconciledAt, "Reconciled", "Received the original worker record.")
        add(row.finished, row.state.capitalized, row.reason)
        return points.sorted { $0.0 < $1.0 }
    }

    var body: some View {
        let events = steps
        VStack(alignment: .leading, spacing: 0) {
            ForEach(events.indices, id: \.self) { i in
                let event = events[i]
                HStack(alignment: .top, spacing: 12) {
                    Text(Date(timeIntervalSince1970: event.0), format: .dateTime.hour().minute().second()).monospacedDigit().frame(width: 100, alignment: .trailing)
                    VStack(spacing: 2) {
                        Circle().fill(Color.accentColor).frame(width: 9, height: 9).padding(.top, 4)
                        if i < events.count - 1 { Rectangle().fill(.tertiary).frame(width: 2, height: 29) }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.1).bold()
                        Text(event.2).foregroundStyle(.secondary).font(.callout)
                    }
                }
            }
        }
    }
}
