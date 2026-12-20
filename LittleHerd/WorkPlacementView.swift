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

/// Read a local mirror only. Drain stdout before waiting so a large snapshot cannot fill the pipe.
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
    @State private var snapshot: WorkSnapshot?
    @State private var report: WorkReport?
    @State private var selection: String?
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
                Section("Fleet") {
                    Label("All machines", systemImage: "network").tag(".fleet")
                    Label("Last 24 hours", systemImage: "chart.bar").tag(".history")
                }
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 250)
        } detail: {
            Group {
                if failed {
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
                Text("Observation only").font(.callout).foregroundStyle(.secondary)
                Button { revision += 1 } label: { Label("Refresh mirror view", systemImage: "arrow.clockwise") }
                    .keyboardShortcut("r").help("Read the latest local observations")
            }
        }
        .frame(minWidth: 800, minHeight: 540)
        .onChange(of: lane) { if lane != "simulator" { runtime = "" } }
        .onChange(of: selection) { runtime = ""; lane = "full"; copied = false }
        .task(id: query + [String(revision)]) {
            let args = query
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
