import SwiftUI

import UserNotifications

    final class PickupAlerts: NSObject, UNUserNotificationCenterDelegate {
        nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
            let id = response.notification.request.identifier
            guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
                  id.range(of: "^[a-f0-9]{32}$", options: .regularExpression) != nil,
                  let url = URL(string: "littleherd-work://handoff/\(id)") else { return }
            await MainActor.run { _ = NSWorkspace.shared.open(url) }
        }
    }

#if HERD_WORK
    @main
    struct WorkPilot: App {
        private let alerts = PickupAlerts()
        @State private var selection: String? = WorkPlacementView.initialSelection
        init() { UNUserNotificationCenter.current().delegate = alerts }
        var body: some Scene {
            Window("Work Placement", id: "placement") {
                WorkPlacementView(selection: $selection)
            }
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
enum WorkReader {
    nonisolated static func read(_ arguments: [String], input: String? = nil, executable: URL? = nil, timeout: TimeInterval? = nil) throws -> Data {
        let process = Process()
        process.executableURL = executable ?? FileManager.default.homeDirectoryForCurrentUser.appending(path: ".local/bin/herd")
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        let stdin = Pipe()
        if input != nil { process.standardInput = stdin }
        try process.run()
        let watchdog = timeout.map { ProbeWatchdog(process: process, after: $0) }
        defer { _ = watchdog?.finish() }
        if let input {
            try stdin.fileHandleForWriting.write(contentsOf: Data(input.utf8))
            try stdin.fileHandleForWriting.close()
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            if let object = try? JSONDecoder().decode([String: String].self, from: data), let message = object["error"] {
                throw NSError(domain: "Herd", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
            }
            throw CocoaError(.fileReadUnknown)
        }
        return data
    }
}

struct WorkPlacementView: View {
    static let labSelection = ".lab"
    static let activitySelection = ".activity"
    static let historySelection = ".past"
    static let setupSelection = ".setup"

    /// The sidebar holds what a person comes here to ask. The older pages are
    /// opened from History and Setup, and links to them still work.
    static func section(for selection: String?) -> String? {
        switch selection {
        case nil, ".live", ".jobs", labSelection, historySelection, setupSelection: selection
        case activitySelection, ".moves", ".impact", ".history": historySelection
        default: setupSelection
        }
    }

    static let liveSelection = ".live"

    static var initialSelection: String {
        if CommandLine.arguments.contains("--effectiveness") { return ".impact" }
        if CommandLine.arguments.contains("--handoffs") { return ".moves" }
        return liveSelection
    }

    #if !HERD_WORK
        var monitor: MonitorModel?
    #endif
    @Binding var selection: String?
    @State private var snapshot: WorkSnapshot?
    @State private var report: WorkReport?
    @Environment(\.scenePhase) private var scenePhase
    @State private var checkActivity: JobActivity?
    @State private var checksUnavailable = false
    @State private var refreshChecks = 0
    #if !HERD_WORK
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var ciActivity: GitHubActionsSnapshot?
        @State private var ciUnavailable = false
        @State private var labActivity: LabSnapshot?
        @State private var labUnavailable = false
    #endif
    @State private var openingCheck: String?
    @State private var chosenMove: String?
    @State private var moves: HandoffFeed?
    @State private var offline = false
    @State private var reloadMoves = 0
        @AppStorage("handoffAlerts") private var alertsEnabled = false
        @AppStorage("lastPickup") private var lastPickup = ""
    private var incoming: HandoffFeed.Move? {
        guard let moves, !offline else { return nil }
        return moves.rows.first { ($0.target == moves.role && $0.state == "offered") || ($0.source == moves.role && $0.state == "review") }
    }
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
        if selection == ".live" || selection == ".updates" || selection == Self.labSelection || selection == Self.activitySelection || selection == Self.historySelection { return [] }
        if selection == Self.setupSelection { return ["dashboard", "--fleet"] }
        if selection == ".impact" || selection == ".moves" || selection == ".jobs" { return ["dashboard", "--fleet"] }
        if history { return ["report"] }
        var args = ["dashboard"]
        if !runtime.isEmpty { args += ["simulator", "--runtime", runtime] }
        if selection == ".fleet" { args.append("--fleet") } else if let selection { args += ["--project", selection] }
        return args
    }

    private func projectTitle(_ name: String) -> String {
        switch name {
        case "little-herd": "Little Herd"
        case "keypath": "KeyPath"
        case "churn-tvos": "Churn Home for Apple TV"
        case "churn-ios": "Churn Home for iPhone"
        default: name.capitalizedFirst
        }
    }

    /// Named only for a page that was opened from another one.
    private var pageTitle: String {
        guard let selection, Self.section(for: selection) != selection else { return "Work Placement" }
        return switch selection {
        case Self.activitySelection: "What Happened"
        case ".moves": "Handed Between Macs"
        case ".impact": "Is It Helping?"
        case ".history": "Machine Readings"
        case ".updates": "Little Herd on Each Mac"
        case ".fleet": "All Tools"
        default: projectTitle(selection)
        }
    }

    private var parentPage: (tag: String, title: String)? {
        guard let section = Self.section(for: selection), section != selection else { return nil }
        return (section, section == Self.historySelection ? "History" : "Setup")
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

    private var sidebar: some View {
        List(selection: Binding(get: { Self.section(for: selection) }, set: { selection = $0 })) {
            Section {
                Label("Live", systemImage: "waveform.path.ecg").tag(".live")
                #if !HERD_WORK
                    TimelineView(.periodic(from: .now, by: 5)) { context in
                        let now = context.date.timeIntervalSince1970
                        let building = !checksUnavailable && checkActivity?.isRunning(at: now) == true
                        let ciRunning = ciActivity.map {
                            !ciUnavailable && PlacementActivity.isFresh($0.at, at: now, within: 55) && $0.running > 0
                        } ?? false
                        SidebarActivityLabel(title: "Checks", icon: "checkmark.circle", running: building || ciRunning)
                    }.tag(".jobs")
                    TimelineView(.periodic(from: .now, by: 5)) { context in
                        let running = !labUnavailable && labActivity?.isWorking(at: context.date.timeIntervalSince1970) == true
                        SidebarActivityLabel(title: "VM Lab", icon: "macwindow.on.rectangle", running: running)
                    }.tag(Self.labSelection)
                #else
                    Label("Checks", systemImage: "checkmark.circle").tag(".jobs")
                #endif
            }
            Section {
                Label("History", systemImage: "clock").badge(incoming == nil ? 0 : 1).tag(Self.historySelection)
                Label("Setup", systemImage: "wrench.and.screwdriver")
                    .badge(snapshot?.alerts.values.count { !$0.isEmpty } ?? 0).tag(Self.setupSelection)
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 250)
    }

    private var detail: some View {
        page
        #if !HERD_WORK
            .disclosureGroupStyle(MacDisclosureGroupStyle())
        #endif
        .navigationTitle(pageTitle)
        .toolbar {
            if let parentPage {
                ToolbarItem(placement: .navigation) {
                    Button { selection = parentPage.tag } label: { Label(parentPage.title, systemImage: "chevron.left") }
                        .keyboardShortcut("[").help("Back to \(parentPage.title)")
                }
            }
            ToolbarItem {
                Button { revision += 1 } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                    .keyboardShortcut("r").help("Refresh the current view")
            }
        }
    }

    var body: some View {
        NavigationSplitView { sidebar } detail: { detail }
        .frame(minWidth: 840, minHeight: 620)
        .onOpenURL { url in
            if url.scheme == "littleherd-work", url.host == "live" { selection = ".live"; return }
            if url.scheme == "littleherd-work", url.host == "updates" { selection = ".updates"; return }
            guard url.scheme == "littleherd-work", url.host == "handoff", url.path.range(of: "^/[a-f0-9]{32}$", options: .regularExpression) != nil else { return }
            chosenMove = url.lastPathComponent
            selection = ".moves"
            reloadMoves += 1
        }
        .safeAreaInset(edge: .bottom) {
            if selection != ".moves", let incoming {
                HStack {
                    Label(incoming.state == "review" ? "Session ready to hand off" : "A session is ready to pick up", systemImage: "arrow.right.arrow.left")
                    Spacer()
                    Button("Review") { chosenMove = incoming.id; selection = ".moves" }
                }.padding().background(.bar)
            }
        }
        .task(id: [revision, reloadMoves, selection == ".moves" ? 1 : 0]) {
            while !Task.isCancelled {
                do {
                    let data = try await Task.detached(priority: .utility) { try WorkReader.read(["handoff", "list"]) }.value
                    guard !Task.isCancelled else { return }
                    moves = try JSONDecoder().decode(HandoffFeed.self, from: data)
                    offline = false
                        if alertsEnabled, let incoming, incoming.id != lastPickup {
                            let content = UNMutableNotificationContent()
                            content.title = incoming.state == "review" ? "Ready to hand off" : "Ready to pick up"
                            content.body = incoming.provider == "codex" ? "Review the Codex session in Little Herd." : "Review the Claude Code session in Little Herd."
                            do {
                                try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: incoming.id, content: content, trigger: nil))
                                lastPickup = incoming.id
                            } catch { alertsEnabled = false }
                        }
                } catch { if !Task.isCancelled { offline = true } }
                try? await Task.sleep(for: .seconds(selection == ".moves" ? 5 : 45))
            }
        }
        .task(id: [revision, refreshChecks, scenePhase == .background ? 1 : 0]) {
            guard scenePhase != .background else { return }
            while !Task.isCancelled {
                do {
                    let data = try await Task.detached(priority: .utility) { try WorkReader.read(["job", "activity"]) }.value
                    guard !Task.isCancelled else { return }
                    checkActivity = try JSONDecoder().decode(JobActivity.self, from: data)
                    checksUnavailable = false
                } catch {
                    if !Task.isCancelled { checksUnavailable = true }
                }
                try? await Task.sleep(for: .seconds(checkActivity?.jobs.contains(where: \.active) == true ? 3 : 8))
            }
        }
        #if !HERD_WORK
            .task(id: [revision, scenePhase == .background ? 1 : 0]) {
                guard scenePhase != .background else { return }
                while !Task.isCancelled {
                    let fresh = await Task.detached(priority: .utility) { try? GitHubActionsSnapshot.read() }.value
                    guard !Task.isCancelled else { return }
                    if let fresh { ciActivity = fresh }
                    ciUnavailable = fresh?.projects.contains(where: \.available) != true
                    try? await Task.sleep(for: .seconds(ciUnavailable ? 45 : 20))
                }
            }
            .task(id: [revision, scenePhase == .background ? 1 : 0]) {
                guard scenePhase != .background else { return }
                while !Task.isCancelled {
                    let fresh = await Task.detached(priority: .utility) { LabSnapshotReader.read() }.value
                    guard !Task.isCancelled else { return }
                    if let fresh, fresh.version == 1,
                       PlacementActivity.isFresh(fresh.at, at: Date.now.timeIntervalSince1970, within: 30) {
                        let animate = selection == Self.labSelection && labActivity != nil && !labUnavailable && !reduceMotion
                        withAnimation(animate ? .smooth(duration: 0.36) : nil) {
                            labActivity = fresh
                            labUnavailable = false
                        }
                    } else {
                        labUnavailable = true
                    }
                    try? await Task.sleep(for: .seconds(selection == Self.labSelection ? 5 : 8))
                }
            }
        #endif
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

    /// What the sidebar opens.
    @ViewBuilder
    private var page: some View {
        if selection == Self.labSelection {
            #if !HERD_WORK
                LabBoard(monitor: monitor, reading: labActivity, unavailable: labUnavailable)
            #endif
        } else if selection == ".updates" {
            PlacementUpdates(revision: revision)
        } else if selection == ".live" {
            #if HERD_WORK
                LiveWorkPane(revision: revision)
            #else
                LiveWorkPane(revision: revision, monitor: monitor,
                             labGuests: labUnavailable ? [] : labActivity?.guests ?? [],
                             openLab: { selection = Self.labSelection }) {
                    openingCheck = $0
                    selection = ".jobs"
                }
            #endif
        } else if selection == Self.historySelection {
            HistoryPage(revision: revision, incoming: incoming != nil, sessions: moves?.rows.count) { selection = $0 }
        } else if selection == Self.setupSelection {
            SetupPage(revision: revision, snapshot: snapshot, failed: failed, projectTitle: projectTitle) { selection = $0 }
        } else if selection == ".jobs" {
            #if !HERD_WORK
                ProjectChecks(activity: checkActivity, unavailable: checksUnavailable, refresh: { refreshChecks += 1 },
                              ciActivity: ciActivity, ciUnavailable: ciUnavailable, opening: $openingCheck)
            #else
                ProjectChecks(activity: checkActivity, unavailable: checksUnavailable, refresh: { refreshChecks += 1 },
                              opening: $openingCheck)
            #endif
        } else { openedPage }
    }

    /// What History and Setup open.
    @ViewBuilder
    private var openedPage: some View {
        if selection == Self.activitySelection {
            LiveWorkPane(revision: revision, history: true)
        } else if selection == ".impact" {
            EffectivenessPane(revision: revision)
        } else if selection == ".moves" {
            if offline {
                ContentUnavailableView("Can’t reach Handoffs", systemImage: "wifi.slash", description: Text("Check the Mac mini connection and the handoff installation on both Macs."))
            } else if let moves {
                HandoffPane(feed: moves, chosen: $chosenMove) { reloadMoves += 1 }
            } else { ProgressView() }
        } else if failed {
            ContentUnavailableView("Observation unavailable", systemImage: "antenna.radiowaves.left.and.right.slash",
                                   description: Text("Check ~/.local/bin/herd and the local mirror, then refresh."))
        } else if history, let report {
            historyView(report)
        } else if !history, let snapshot, selection == (snapshot.project ?? ".fleet"), runtime.isEmpty || runtime == snapshot.runtime {
            placement(snapshot)
        } else { ProgressView() }
    }

    private func placement(_ data: WorkSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                placementHeader(data)
                if let plan = data.plans[lane] {
                    recommendation(data, plan)
                    machineRows(data, plan)
                }
                if let tools = data.comparison { toolComparison(data, tools) }
                Divider()
                sampleTimes(data)
            }.padding(24)
        }
    }

    @ViewBuilder
    private func placementHeader(_ data: WorkSnapshot) -> some View {
        HStack {
            Text(data.project == "little-herd" ? "Little Herd" : data.project == "keypath" ? "KeyPath" : data.project ?? "All Macs").font(.title.bold())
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
    }

    @ViewBuilder
    private func recommendation(_ data: WorkSnapshot, _ plan: WorkSnapshot.Plan) -> some View {
        HStack(spacing: 14) {
            let wait = plan.inspectNext == "wait"
            Image(systemName: wait ? "clock" : "arrow.up.right.circle.fill")
                .font(.largeTitle).foregroundStyle(wait ? Color.orange : Color.accentColor)
            VStack(alignment: .leading, spacing: 3) {
                Text(wait ? "Wait for capacity or compatible tools" : "Check \(labels[plan.inspectNext] ?? plan.inspectNext) first").font(.title2.bold())
                Text("Based on the latest tool and activity checks.").foregroundStyle(.secondary)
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
    }

    @ViewBuilder
    private func machineRows(_ data: WorkSnapshot, _ plan: WorkSnapshot.Plan) -> some View {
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
                            let slots = host.slots.map { "   ·   \(host.busy ?? 0)/\($0) slots used" } ?? ""
                            DisclosureGroup("Machine details") {
                                Text("\(Int(idle))% idle\(slots)   ·   \(host.runners ?? 0) CI   ·   \(host.guests ?? 0) VM   ·   \(host.simulators ?? 0) simulator processes")
                                    .font(.callout).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Spacer()
                }
                if id != "linux" { Divider() }
            }
        }
    }

    @ViewBuilder
    private func toolComparison(_ data: WorkSnapshot, _ tools: [WorkSnapshot.Tool]) -> some View {
        HStack {
            Text(data.project == nil ? "Mac tools" : "Project tools").font(.headline)
            Spacer()
            Button("Check This Mac", action: checkTools).disabled(checking)
        }
        if !refreshMessage.isEmpty { Text(refreshMessage).font(.callout).foregroundStyle(.secondary) }
        let columns = machines.filter { id in tools.contains { $0.values.keys.contains(id) } }
        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 9) {
            GridRow {
                Text("Tool").frame(maxWidth: .infinity, alignment: .leading)
                Text(data.project == nil ? "Target" : "Required")
                ForEach(columns, id: \.self) { Text(labels[$0] ?? $0) }
            }.foregroundStyle(.secondary)
            Divider()
            ForEach(tools, id: \.tool) { item in
                GridRow {
                    Text(item.tool)
                    Text(item.expected ?? (data.project == nil ? "—" : "Any"))
                    ForEach(columns, id: \.self) { id in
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

    @ViewBuilder
    private func sampleTimes(_ data: WorkSnapshot) -> some View {
        HStack {
            Text("Sample \(Date(timeIntervalSince1970: data.collectedAt), style: .relative) ago")
            Spacer()
            ForEach(machines.prefix(2), id: \.self) { id in
                if let at = data.hosts[id]?.tools?.at {
                    Text("\(labels[id] ?? id) tools \(Date(timeIntervalSince1970: at), style: .time)")
                }
            }
        }.font(.caption).foregroundStyle(.secondary)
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

/// What a page has to say, before anything it could show.
struct PageVerdict: View {
    let title, detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.title.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            Text(detail).font(.title3).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

private struct PageLink: View {
    let title, detail, icon: String
    var needsAttention = false
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.title3).foregroundStyle(needsAttention ? Color.orange : .secondary)
                    .frame(width: 26).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).fontWeight(.medium)
                    Text(detail).font(.callout).foregroundStyle(needsAttention ? Color.orange : .secondary).lineLimit(2)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct PageLinks<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { Divider().padding(.leading, 52) }
                    row
                }
            }
        }
        .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct HistoryPage: View {
    let revision: Int
    let incoming: Bool
    let sessions: Int?
    let open: (String) -> Void
    @State private var week: Impact?
    @State private var failed = false

    private var title: String {
        guard let week else { return failed ? "Can’t read this week’s record" : "This week" }
        guard let away = week.offloaded else { return "Can’t reach the shared queue" }
        return switch away {
        case 0: "No checks ran away from the Air this week"
        case 1: "One check ran away from the Air this week"
        default: "\(away) checks ran away from the Air this week"
        }
    }

    private var detail: String {
        guard let week else { return failed ? "Refresh to try again." : "Reading the record…" }
        let total = week.decisions.values.reduce(0, +)
        if total == 0 { return "Little Herd made no suggestions on this Mac." }
        return "On this Mac, agents reported following \(week.decisions["followed"] ?? 0) of \(total) suggestions."
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageVerdict(title: title, detail: detail)
                PageLinks {
                    PageLink(title: "What happened", detail: "Suggestions, builds and checks, newest first",
                             icon: "list.bullet") { open(WorkPlacementView.activitySelection) }
                    PageLink(title: "Handed between Macs",
                             detail: incoming ? "A session is waiting for you"
                                 : (sessions ?? 0) == 0 ? "Start a session here and pick it up on the other Mac"
                                 : "\(sessions ?? 0) recent \(sessions == 1 ? "session" : "sessions")",
                             icon: "arrow.right.arrow.left", needsAttention: incoming) { open(".moves") }
                    PageLink(title: "Is it helping?", detail: "What was suggested, what was followed, and how the builds went",
                             icon: "chart.line.uptrend.xyaxis") { open(".impact") }
                    PageLink(title: "Machine readings", detail: "The last 24 hours, and any gaps in them",
                             icon: "chart.bar") { open(".history") }
                }
            }
            .padding(24).frame(maxWidth: 760).frame(maxWidth: .infinity)
        }
        .task(id: revision) {
            failed = false
            do {
                let bytes = try await Task.detached(priority: .utility) { try WorkReader.read(["effectiveness"]) }.value
                try Task.checkCancellation()
                week = try JSONDecoder().decode(Impact.self, from: bytes)
            } catch { if !Task.isCancelled { failed = true } }
        }
    }
}

private struct SetupPage: View {
    let revision: Int
    let snapshot: WorkSnapshot?
    let failed: Bool
    let projectTitle: (String) -> String
    let open: (String) -> Void
    @State private var status: PlacementUpdates.Status?
    @State private var updatesFailed = false
    @SceneStorage("placementSetupExpanded") private var showsAll = false

    private func project(_ name: String) -> some View {
        let alerts = snapshot?.alerts[name] ?? []
        return PageLink(title: projectTitle(name), detail: alerts.first?.capitalizedFirst ?? "Has the tools it needs",
                        icon: "folder", needsAttention: !alerts.isEmpty) { open(name) }
    }

    private var updatesLink: some View {
        PageLink(title: "Little Herd on each Mac", detail: updates.detail,
                 icon: "arrow.down.circle", needsAttention: updates.needsAttention) { open(".updates") }
    }

    private var troubled: [String] {
        (snapshot?.projects ?? []).filter { snapshot?.alerts[$0]?.isEmpty == false }
    }

    private var updates: (detail: String, needsAttention: Bool) {
        guard let status else {
            return updatesFailed ? ("Couldn’t read the installed versions", true) : ("Checking both Macs…", false)
        }
        return switch status.aligned {
        case true?: ("Both Macs are in sync", false)
        case false?: ("The Macs differ", true)
        case nil: ("One Mac is unavailable", true)
        }
    }

    private var verdict: (String, String) {
        guard snapshot != nil else {
            return failed ? ("Can’t check the setup", "Refresh to try again.") : ("Checking the setup", "Reading each machine’s tools…")
        }
        if !troubled.isEmpty {
            let names = troubled.map(projectTitle).formatted(.list(type: .and))
            return ("\(names) \(troubled.count == 1 ? "needs" : "need") attention", "Open it to see what’s missing and where.")
        }
        // Ready is a claim about both halves, so it waits for both.
        if status == nil, !updatesFailed { return ("Checking the setup", "Reading each Mac’s version…") }
        if updates.needsAttention { return ("Little Herd needs a look", updates.detail + ".") }
        return ("Everything is ready", "Every project has the tools it needs, and both Macs match.")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageVerdict(title: verdict.0, detail: verdict.1)
                // What is wrong is on the page. What is fine is one click away.
                if !troubled.isEmpty || updates.needsAttention {
                    PageLinks {
                        ForEach(troubled, id: \.self) { project($0) }
                        if updates.needsAttention { updatesLink }
                    }
                }
                if let snapshot {
                    DisclosureGroup("Projects and tools", isExpanded: $showsAll) {
                        PageLinks {
                            ForEach(snapshot.projects.filter { !troubled.contains($0) }, id: \.self) { project($0) }
                            if !updates.needsAttention { updatesLink }
                            PageLink(title: "All tools", detail: "Versions on every machine", icon: "wrench.and.screwdriver") { open(".fleet") }
                        }
                        .padding(.top, 8)
                    }
                }
            }
            .padding(24).frame(maxWidth: 760).frame(maxWidth: .infinity)
        }
        .task(id: revision) {
            updatesFailed = false
            do {
                let data = try await Task.detached(priority: .utility) { try WorkReader.read(["updates", "status"]) }.value
                try Task.checkCancellation()
                status = try JSONDecoder().decode(PlacementUpdates.Status.self, from: data)
            } catch { if !Task.isCancelled { updatesFailed = true } }
        }
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

private struct HostChoice: Decodable {
    let host, reason: String
    let seconds: Double
    let parts: [String: Double]
    let n: Int
    let margin, wait: Double?
    let warm: Bool
}

private func checkName(_ id: String) -> String {
    switch id {
    case "suite": "Full Mac suite"
    case "workload": "Workload tests"
    case "ios": "iOS 27.3 build"
    case "tvos": "tvOS 27.3 build"
    case "warm": "Prepare source"
    case "mac": "Profile tests"
    case "herd-portable": "Observation CLI tests"
    default: "Portable checks"
    }
}

private struct VerificationRequest: Decodable, Identifiable {
    let id, job, sha, host, owner, state, reason, lane: String
    let kanata, project, runtime, sharedWith, artifact, sharedState, batch: String?
    let slotAcquired, preflight: Double?
    let local: Bool?
    let expectedFinish, estimate: Double?
    let choices: [HostChoice]?
    var projectName: String { project == "little-herd" ? "Little Herd" : "KeyPath" }
    var label: String { checkName(lane) }
    var outcome: String {
        switch state {
        case "planned": "Ready"
        case "blocked": sourceBlocker == nil ? "Waiting" : "Blocked"
        case "unknown": "Checking connection"
        case "shared": "Shared · " + (sharedState?.capitalized ?? "Following")
        case "running": phase == "staging" ? "Preparing" : phase == "slot" ? "Waiting to build" : phase == "verifying" ? "Verifying" : "Running"
        default: state.capitalized
        }
    }
    var result: String {
        guard let count else { return ["failed", "refused", "cancelled"].contains(state) ? "Stopped" : "Pending" }
        switch lane {
        case "portable": return "\(count) simulations"
        case "herd-portable": return "\(count) CLI suites"
        case "ios", "tvos": return "Swift library"
        case "warm": return "Source ready"
        default: return "\(count) tests"
        }
    }
    let generation, count: Int?
    let requested: Double
    let expires, heartbeat, queue, setup, execution, total, sample: Double?
    let estimatedSetup, review, transfer, verification, sent, finished: Double?
    let remedy, agent, route, approvedBy, sourceBlocker, branch: String?
    let revisionPolicy: Int?
    let evidence, admission: AdmissionSnapshot?
    let reserved, started, prepared, executionStart, executionEnd, interruptedAt, reconciledAt: Double?
    let phase, resultHash, resourceGrade, issueGrade, environment: String?
    var destination: String { host == "mini" ? "Mac mini" : host == "air" ? "MacBook Air" : "Linux" }
    var active: Bool { ["starting", "unknown", "running", "reserved"].contains(state) }
    var title: String { projectName + " · " + label }
}

private struct VerificationSummary: Decodable {
    struct Duration: Decodable { let n: Int; let median, p95: Double }
    let duplicates: Int?
    let attempts, passed, failed, refused, retries, interrupted, stale: Int
    let firstVerified, commitToVerified, queue, setup, estimateError, preflight: Duration?
}

private struct VerificationPlanSet: Decodable {
    let checks: [VerificationRequest]
}

private struct ProjectChecks: View {
    let activity: JobActivity?
    let unavailable: Bool
    let refresh: () -> Void
    #if !HERD_WORK
        let ciActivity: GitHubActionsSnapshot?
        let ciUnavailable: Bool
    #endif
    /// A request another page asked to see. Taken once.
    @Binding var opening: String?
    @State private var jobs: [VerificationRequest] = []
    @State private var selected: String?
    @State private var busy = false
    private var loading: Bool { activity == nil && !unavailable }
    @State private var message = ""
    @State private var project = "little-herd"
    @State private var lane = "workload"
    @State private var local = false
    @State private var paused = [String]()
    @State private var showHistory = false
    @State private var showDetails = false
    private var lanes: [String] { project == "little-herd" ? ["workload", "suite", "ios", "tvos", "herd-portable", "warm"] : ["mac", "portable"] }
    private var recent: [VerificationRequest] {
        jobs.filter { row in
            showHistory || !["cancelled", "blocked", "shared"].contains(row.state)
                || row.sourceBlocker != nil || row.branch != nil || (row.batch != nil && row.batch == item?.batch)
        }
    }
    @State private var opened = false
    @State private var handoff: HandoffSignal?
    @State private var metrics: [String: VerificationSummary] = [:]
    @State private var showReport = false

    @State private var showsNew = false
    @State private var showsRecent = false

    /// A plan nobody approved is only a question for as long as Live asks it.
    private func isAsking(_ row: VerificationRequest) -> Bool {
        row.state == "planned" && Date.now.timeIntervalSince1970 - row.requested < 1_200
    }

    private var last: VerificationRequest? {
        jobs.filter { $0.finished != nil && $0.sent != nil }.max { ($0.finished ?? 0) < ($1.finished ?? 0) }
    }

    /// The one check worth drawing: what is asking, what is running, or what
    /// went wrong last. One that passed has nothing left to say.
    private var current: VerificationRequest? {
        jobs.first(where: isAsking) ?? jobs.first(where: \.active) ?? last.flatMap { $0.state == "passed" ? nil : $0 }
    }

    private var verdict: (String, String) {
        if jobs.isEmpty {
            if unavailable { return ("Can’t reach the Mac mini", "It keeps the list of checks.") }
            return loading ? ("Checks", "Reading the list…") : ("No checks yet", "Run one to see where it can go.")
        }
        let asking = jobs.filter(isAsking), active = jobs.filter(\.active)
        if let first = asking.first {
            return (asking.count == 1 ? "One check is waiting for you" : "\(asking.count) checks are waiting for you",
                    "\(first.title), planned for \(first.destination).")
        }
        if let first = active.first {
            return (active.count == 1 ? "One check is running" : "\(active.count) checks are running",
                    "\(first.title), on \(first.destination).")
        }
        #if !HERD_WORK
            if !ciUnavailable, let running = ciActivity?.running, running > 0 {
                return ("GitHub is running \(running == 1 ? "a check" : "\(running) checks")", "Little Herd isn’t running any of its own.")
            }
        #endif
        guard let last, let end = last.finished else { return ("Nothing is running", "No check has finished yet.") }
        let when = Date(timeIntervalSince1970: end).formatted(.relative(presentation: .named))
        return (last.state == "passed" ? "Nothing is running" : "The last check didn’t pass",
                "\(last.title) \(last.state == "passed" ? "passed" : "stopped") on \(last.destination) \(when).")
    }

    private var newCheck: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Run a check").font(.headline)
            Form {
                Picker("Project", selection: $project) {
                    Text("Little Herd").tag("little-herd")
                    Text("KeyPath").tag("keypath")
                }.onChange(of: project) { lane = lanes[0]; local = false }
                Picker("Check", selection: $lane) {
                    ForEach(lanes, id: \.self) { Text(checkName($0)).tag($0) }
                }
                if project == "little-herd" && lane != "herd-portable" {
                    Picker("Run on", selection: $local) {
                        Text("Best Mac").tag(false)
                        Text("This Mac").tag(true)
                    }.help("Choose where the check runs")
                }
            }
            if project == "keypath" {
                HStack {
                    Button("Copy Full Verification Command") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString("python3 -B Scripts/fleet/fleet.py verify", forType: .string)
                    }
                    Text("Run on the Air from a clean, pushed KeyPath checkout.").foregroundStyle(.secondary)
                }
            } else if lane == "suite" {
                Text("Checks pinned main only. Review the revision before running.").foregroundStyle(.secondary)
            } else if lane == "herd-portable" {
                Text("Runs the Python command-line suites on Linux.").foregroundStyle(.secondary)
            }
            if paused.contains(lane) {
                Label("Check paused", systemImage: "pause.circle")
                Button("Resume") { send("enable", lane) }
            } else if lane == "ios" || lane == "tvos" {
                Text("Builds shared Swift code for the simulator. No device starts.").foregroundStyle(.secondary)
            } else if lane == "warm" {
                Text("Saves the approved source on an idle Mac for future checks.").foregroundStyle(.secondary)
            }
            Button("Review…") {
                let type = switch lane {
                case "workload", "mac": "mac-test"
                case "suite": "mac-suite"
                case "ios", "tvos": "simulator"
                case "herd-portable": "portable"
                case "warm": "prepare-source"
                default: lane
                }
                showsNew = false
                send("plan", type)
            }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                .disabled(busy || unavailable || loading || paused.contains(lane))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func followers(_ row: VerificationRequest) -> Int { jobs.filter { $0.sharedWith == row.id }.count }
    private var item: VerificationRequest? { jobs.first { $0.id == selected } }

    private func send(_ action: String, _ argument: String) {
        guard !busy else { return }
        busy = true
        message = ""
        var args = ["job", action, argument]
        if action == "plan" || action == "plan-set" { args += ["--project", project] }
        if action == "plan" {
            if local && project == "little-herd" && lane != "herd-portable" { args.append("--local") }
            if lane == "ios" || lane == "tvos" { args += ["--runtime", lane == "ios" ? "iOS-27.3@24C64" : "tvOS-27.3@24K310"] }
        }
        let command = args
        Task {
            defer { busy = false; refresh() }
            do {
                let data = try await Task.detached(priority: .utility) {
                    try WorkReader.read(command)
                }.value
                if action == "disable" || action == "enable" { return }
                let decoder = JSONDecoder()
                let rows = if action == "plan-set" {
                    try decoder.decode(VerificationPlanSet.self, from: data).checks
                } else {
                    [try decoder.decode(VerificationRequest.self, from: data)]
                }
                let ids = Set(rows.map(\.id))
                jobs.removeAll { ids.contains($0.id) }
                jobs.insert(contentsOf: rows, at: 0)
                selected = rows.first?.id
            } catch {
                message = "Couldn’t confirm the change. Refresh to see whether the check started."
            }
        }
    }

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                PageVerdict(title: verdict.0, detail: verdict.1)
                if busy || loading { ProgressView().controlSize(.small) }
                Button("Run a Check…") { showsNew = true }
                    .keyboardShortcut("n", modifiers: [.command])
                    .disabled(unavailable || loading)
                    .popover(isPresented: $showsNew, arrowEdge: .bottom) { newCheck.padding(16).frame(width: 340) }
                Menu {
                    Button("Review Mac and Linux Checks…") { send("plan-set", "portable,mac-test") }
                        .disabled(busy || loading || unavailable)
                    Divider()
                    Button("Compare Run Times…") { showReport = true }.disabled(metrics.isEmpty)
                    Divider()
                    ForEach(lanes, id: \.self) { code in
                        Button((paused.contains(code) ? "Resume " : "Pause ") + checkName(code)) {
                            send(paused.contains(code) ? "enable" : "disable", code)
                        }
                    }
                } label: { Image(systemName: "ellipsis.circle").font(.title2) }
                    .menuStyle(.borderlessButton).fixedSize().accessibilityLabel("More check actions")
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
            if let current { Button { selected = current.id } label: { RouteDiagram(row: current, offline: unavailable) }.buttonStyle(.plain) }
            if unavailable {
                Label("Can’t reach the Mac mini. Showing the last known results.", systemImage: "wifi.slash").foregroundStyle(.orange)
            }
            if !message.isEmpty, selected == nil { Text(message).foregroundStyle(.orange) }
            #if !HERD_WORK
                GitHubActionsLink(snapshot: ciActivity, unavailable: ciUnavailable)
            #endif
            HStack {
                Button { showsRecent.toggle() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                            .rotationEffect(.degrees(showsRecent ? 90 : 0)).foregroundStyle(.secondary)
                        Text("Earlier checks")
                    }.contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityValue(showsRecent ? "Expanded" : "Collapsed")
                Spacer()
                if showsRecent { Toggle("Include cancelled", isOn: $showHistory).toggleStyle(.checkbox) }
            }
            if !showsRecent || jobs.isEmpty && (loading || unavailable) {
                EmptyView()
            } else if recent.isEmpty {
                ContentUnavailableView("No requests", systemImage: "tray", description: Text("Choose Run a Check to see where one can run."))
            } else {
                LazyVStack(spacing: 0) {
                ForEach(recent) { row in
                    Divider()
                    Button { message = ""; selected = row.id } label: {
                        HStack {
                            Image(systemName: row.state == "passed" ? "checkmark.circle.fill" : row.active ? "clock" : "doc.text")
                                .foregroundStyle(tint(row)).frame(width: 22)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(row.title).font(.headline)
                                    if followers(row) > 0 {
                                        Label("Shared", systemImage: "person.2").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Text(row.destination + (row.count != nil ? "  ·  " + row.result : "") + (row.agent == "codex" ? "  ·  Codex" : row.agent == "claude" ? "  ·  Claude Code" : "")).font(.callout).foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(row.outcome).foregroundStyle(tint(row))
                                Text(Date(timeIntervalSince1970: row.requested), style: .time).font(.caption).foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }.padding(.vertical, 6).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                }
            }
        }.padding(24).frame(maxWidth: 760).frame(maxWidth: .infinity)
        }
            .onChange(of: activity?.at, initial: true) {
                guard !busy, let activity else { return }
                jobs = activity.jobs
                metrics = activity.metrics
                paused = activity.disabled ?? []
                if let id = opening {
                    opening = nil
                    if jobs.contains(where: { $0.id == id }) { selected = id }
                }
                if !opened {
                    opened = true
                    let options = CommandLine.arguments
                    if let index = options.firstIndex(of: "--review"), options.indices.contains(index + 1),
                       jobs.contains(where: { $0.id == options[index + 1] }) {
                        selected = options[index + 1]
                    }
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
                    Text("Run Times").font(.title2.bold())
                    Text("Median and p95 in seconds. First verification includes review time and counts each revision once.").foregroundStyle(.secondary)
                    Form {
                        ForEach(["workload", "suite", "ios", "tvos", "herd-portable", "warm", "mac", "portable"], id: \.self) { key in
                            if let stats = metrics[key] {
                                Section((["mac", "portable"].contains(key) ? "KeyPath · " : "Little Herd · ") + checkName(key)) {
                                    LabeledContent("Shared runs", value: String(stats.duplicates ?? 0))
                                    LabeledContent("Passed / failed / refused", value: "\(stats.passed) / \(stats.failed) / \(stats.refused)")
                                    LabeledContent("Retries / interruptions / stale", value: "\(stats.retries) / \(stats.interrupted) / \(stats.stale)")
                                    duration("Request to verification", stats.firstVerified)
                                    duration("Commit to verification", stats.commitToVerified)
                                    duration("Build wait", stats.queue)
                                    duration("Final checks", stats.preflight)
                                    duration("Setup", stats.setup)
                                    duration("Actual minus estimate", stats.estimateError)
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
                Text(row.state == "planned" ? "Review Check" : "Check Details").font(.title2.bold())
                Spacer()
                Menu {
                    if ["planned", "queued"].contains(row.state) {
                        Button("Reserve Only") { send("reserve", row.id) }.disabled(unavailable || paused.contains(row.lane))
                    }
                    if ["planned", "queued", "reserved"].contains(row.state) { Button("Cancel Request") { send("cancel", row.id) } }
                    Button(paused.contains(row.lane) ? "Resume This Check" : "Pause This Check") {
                        send(paused.contains(row.lane) ? "enable" : "disable", row.lane)
                    }
                } label: { Image(systemName: "ellipsis.circle").font(.title2) }.menuStyle(.borderlessButton).fixedSize()
                    .disabled(unavailable || busy).help("Check options")
            }
            Form {
                Section {
                    RouteDiagram(row: jobs.first { $0.id == row.sharedWith } ?? row, offline: unavailable)
                    if followers(row) > 0 {
                        Label("\(followers(row) + 1) requests share this run.", systemImage: "person.2")
                    }
                }
                if let branch = row.branch {
                    Section("Linux request") {
                        LabeledContent("Branch", value: branch)
                        LabeledContent("Commit", value: String(row.sha.prefix(9)))
                        if let commit = URL(string: (row.project == "little-herd"
                            ? "https://github.com/malpern/little-herd/commit/"
                            : "https://github.com/malpern-labs/KeyPath/commit/") + row.sha) {
                            Link("Open Commit", destination: commit)
                        }
                        if row.state == "planned" { Text("Approval applies to this commit.").foregroundStyle(.secondary) }
                    }
                }
                #if !HERD_WORK
                    let projectID = row.project ?? "keypath"
                    if ["keypath", "little-herd"].contains(projectID),
                       row.sha.range(of: "^[0-9a-f]{40}$", options: .regularExpression) != nil {
                        CheckCommitActions(project: projectID, sha: row.sha)
                    }
                #endif
                if let blocker = row.sourceBlocker {
                    Section("Before this check can run") {
                        if let remedy = row.remedy { Text(remedy).foregroundStyle(.secondary) }
                        if row.branch == nil && !row.sha.isEmpty {
                            LabeledContent("Revision", value: String(row.sha.prefix(9)))
                        }
                    }
                    .accessibilityIdentifier("KeyPathSourceBlocker-" + blocker)
                }
                if let seconds = row.estimate, let start = row.sent, let end = row.finished {
                    LabeledContent("Duration", value: String(format: "%.1f s  ·  Estimated %.1f s", end - start, seconds))
                }
                if let link = row.sharedWith {
                    Button("View Shared Result") { selected = link }
                }
                if row.state == "planned" || row.state == "queued" || row.active {
                    Section {
                        if let seconds = row.estimate {
                            let finish = Date(timeIntervalSinceNow: seconds)
                            LabeledContent("Expected duration", value: "About \(Int(seconds.rounded())) seconds")
                            if row.state == "planned" {
                                LabeledContent("If you start now") { Text("Done around \(finish, style: .time)") }
                            }
                        }
                        if let end = row.expectedFinish, row.active, end > Date.now.timeIntervalSince1970 {
                            LabeledContent("Expected finish") { Text(Date(timeIntervalSince1970: end), style: .time) }
                        }
                        if row.branch == nil {
                            LabeledContent(row.revisionPolicy == nil ? "Revision" : "KeyPath revision",
                                           value: String(row.sha.prefix(9)))
                            if row.revisionPolicy != nil && row.state == "planned" {
                                Text("Approval applies to this commit.").foregroundStyle(.secondary)
                            }
                        }
                        if let rt = row.runtime { LabeledContent("Simulator", value: rt) }
                        if row.state == "queued" { Text(row.reason) }
                    }
                }
                Section {
                    DisclosureGroup(row.state == "blocked" ? "Availability" : "Why here?") {
                        if let evidence = row.admission ?? row.evidence { Text(evidence.summary).foregroundStyle(.secondary) }
                        ForEach(row.choices ?? [], id: \.host) { choice in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(choice.host == "air" ? "MacBook Air" : choice.host == "linux" ? "Linux" : "Mac mini").bold()
                                if choice.reason.isEmpty {
                                    Text("About \(Int(choice.seconds)) s · \(choice.warm ? "Saved source" : "Fresh checkout") · \(choice.n == 0 ? "Initial estimate" : "\(choice.n) earlier runs")")
                                    Text(["queue", "setup", "transfer", "preflight", "execution", "verification", "receipt"].filter { choice.parts[$0] != nil }.map { "\($0.capitalized) \(Int((choice.parts[$0] ?? 0).rounded()))s" }.joined(separator: " · ")).font(.callout).foregroundStyle(.secondary)
                                } else {
                                    Text(choice.reason.capitalizedFirst)
                                    if let wait = choice.wait, wait > 0 {
                                        Text("Allow another \(Int(wait)) seconds before checking again.").foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        if row.sourceBlocker == nil, let remedy = row.remedy { Text(remedy) }
                    }
                    DisclosureGroup("Timeline", isExpanded: $showDetails) { JobTimeline(row: row).padding(.vertical, 6) }
                    DisclosureGroup("Technical Details") {
                        VStack(alignment: .leading, spacing: 8) {

                            LabeledContent("Destination", value: row.destination)
                            LabeledContent("Verifier", value: row.job)
                            LabeledContent(row.projectName, value: row.sha)
                            if let pin = row.kanata { LabeledContent("Kanata", value: pin) }
                            LabeledContent("Request", value: row.id)
                            LabeledContent("Submitted from", value: row.owner)
                            if let sample = row.sample { LabeledContent("Capacity sample") { Text(Date(timeIntervalSince1970: sample), style: .time) } }

                            if row.sourceBlocker == nil { Text(row.reason) }
                            if row.sourceBlocker == nil && ["planned", "blocked"].contains(row.state) {
                                if let remedy = row.remedy { Text(remedy).foregroundStyle(.secondary) }
                                LabeledContent("Expected setup", value: row.estimatedSetup.map { String(format: "%.1f s", $0) } ?? "No matching history")
                            }
                            if let phase = row.phase { LabeledContent("Stage", value: phase.capitalized) }
                            if let number = row.generation { LabeledContent("Lease generation", value: String(number)) }
                            if row.active, let expiry = row.expires { LabeledContent("Lease until") { Text(Date(timeIntervalSince1970: expiry), style: .time) } }
                            if let beat = row.heartbeat { LabeledContent("Last worker update") { Text(Date(timeIntervalSince1970: beat), style: .relative); Text("ago") } }
                            if row.state == "unknown" { Text("The check may still be running. Other launches stay blocked until its status is known.").foregroundStyle(.orange) }
                            if jobs.contains(where: { $0.active && $0.id != row.id }) { Text("Another check is running. This one can wait its turn.").foregroundStyle(.secondary) }
                            if let hash = row.resultHash {
                                if let artifact = row.artifact { Text(artifact).font(.caption.monospaced()) }
                                if let env = row.environment { Text(env) }
                                if row.count != nil { LabeledContent("Result", value: row.result) }
                                if let start = row.sent, let end = row.finished { LabeledContent("Launch to result", value: String(format: "%.2f s", end - start)) }
                                if let total = row.total { LabeledContent("Request to result", value: String(format: "%.2f s", total)) }
                                if let preflight = row.preflight { LabeledContent("Final checks", value: String(format: "%.2f s", preflight)) }
                                if let q = row.queue, let s = row.setup, let e = row.execution { LabeledContent("Queue / setup / execution", value: String(format: "%.2f / %.2f / %.2f s", q, s, e)) }
                                LabeledContent("Resource use / worst issue", value: "\(row.resourceGrade ?? "N/A") / \(row.issueGrade ?? "N/A")")
                                Text(hash).font(.caption.monospaced())
                            }
                        }
                    }
                }
            }.formStyle(.grouped).textSelection(.enabled)
            if unavailable || !message.isEmpty { Text(unavailable ? "Can’t reach the Mac mini. Refresh before trying again." : message).foregroundStyle(.orange) }
            HStack {
                Button("Done") { selected = nil; message = "" }.keyboardShortcut(.cancelAction)
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                if row.branch == nil && ["blocked", "refused"].contains(row.state) {
                    Button("Review Again") {
                        project = row.project ?? "keypath"
                        lane = row.lane
                        local = row.local ?? false
                        send("plan", row.lane == "workload" ? "mac" : ["ios", "tvos"].contains(row.lane) ? "simulator" : row.lane)
                    }.disabled(unavailable || paused.contains(row.lane))
                } else if ["planned", "queued"].contains(row.state) {
                    Button(row.revisionPolicy != nil ? "Approve for \(row.destination)" :
                           jobs.contains(where: { $0.active && $0.id != row.id }) ? "Join Queue" : "Run on \(row.destination)") {
                        send("approve", row.id)
                    }
                        .disabled(unavailable || paused.contains(row.lane)).buttonStyle(.borderedProminent)
                } else if row.state == "reserved" {
                    Button("Run on \(row.destination)") { send("launch", row.id) }.disabled(unavailable || paused.contains(row.lane)).buttonStyle(.borderedProminent)
                } else if row.active {
                    Button("Check Status") { send("reconcile", row.id) }
                }
            }.disabled(busy).padding(.top, 4)
        }.padding(20).frame(width: 620, height: 570)
    }
}

private struct JobActivity: Decodable {
    let at: Double?
    let disabled: [String]?
    let jobs: [VerificationRequest]
    let metrics: [String: VerificationSummary]

    #if !HERD_WORK
        func isRunning(at now: Double) -> Bool {
            guard let at, PlacementActivity.isFresh(at, at: now, within: 25) else { return false }
            return jobs.contains {
                PlacementActivity.buildIsRunning(
                    state: $0.state, heartbeat: $0.heartbeat, started: $0.executionStart,
                    finished: $0.executionEnd, at: now
                )
            }
        }
    #endif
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
                Text(offline ? "Last known state" : row.outcome).font(.callout.bold()).foregroundStyle(color)
                if let start = row.sent, let end = row.finished { Text(String(format: "%.1f s", end - start)).monospacedDigit() }
                else if let start = row.started, row.state == "running", !offline { Text(Date(timeIntervalSince1970: start), style: .timer).monospacedDigit() }
            }
            HStack(spacing: 4) {
                if row.owner != row.host {
                    node(row.owner == "air" ? "laptopcomputer" : row.owner == "linux" ? "desktopcomputer" : "macmini",
                         row.owner == "air" ? "MacBook Air" : row.owner == "linux" ? "Linux" : "Mac mini",
                         row.agent == "codex" ? "Codex" : row.agent == "claude" ? "Claude Code" : "Requested", true)
                    link(row.reserved != nil)
                }
                node(row.lane == "ios" ? "iphone" : row.lane == "tvos" ? "appletv" : row.lane == "warm" ? "shippingbox" : "hammer", row.lane == "ios" || row.lane == "tvos" ? "Build" : row.lane == "warm" ? "Source" : "Tests", row.reserved == nil ? "Review" : "Approved", true)
                link(row.started != nil)
                node(row.host == "mini" ? "macmini" : row.host == "air" ? "laptopcomputer" : "desktopcomputer", row.destination, row.started == nil ? (row.state == "blocked" ? "Unavailable" : "Suggested") : row.finished == nil ? row.outcome : "Ran here", row.started != nil)
                link(row.finished != nil && row.sent != nil)
                node(row.state == "passed" ? "checkmark.seal.fill" : row.finished != nil ? "exclamationmark.triangle" : "flag", row.state == "passed" ? "Verified" : "Result", row.result, row.finished != nil)
            }
            if row.finished == nil && row.state != "blocked" {
                Text(row.route ?? (row.lane == "mac" ? "The Mini runs unsigned Swift tests. The Air stays available for interactive work." : "Linux runs the portable Rust checks. Both Macs stay available.")).font(.callout).foregroundStyle(.secondary)
            }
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
        add(row.prepared, "Inputs checked", "Source and tool versions matched.")
        add(row.slotAcquired, "Build slot acquired", "Rechecking tools and available capacity.")
        add(row.executionStart, "Running", row.lane == "mac" ? "Acquired build-slot for five tests." : "Started " + row.label.lowercased() + ".")
        add(row.executionEnd, "Checking result", "Recheck source and tool versions.")
        add(row.interruptedAt, "Status unavailable", "Waiting for confirmation from the original worker.")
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

private struct HandoffFeed: Decodable {
    struct Host: Decodable {
        let reason: String
        let age, agents, builds, guests, runners: Int?
    }
    struct Move: Identifiable, Decodable {
        struct Event: Decodable { let state: String; let at: Double }
        let id, source, target, provider, task, sha, state: String
        let history: [Event]
        let at: Double
        var done: Bool { ["finished", "cancelled", "stopped"].contains(state) }
    }
    let rows: [Move]
    let hosts: [String: Host]
    let role, sha: String
    let hooks: [String: Bool]
    let completion: [String: Bool]?
}

private struct HandoffPane: View {
    let feed: HandoffFeed
    @Binding var chosen: String?
    let refresh: () -> Void
    @State private var provider = "codex"
    @State private var purpose = "review"
    @State private var sending = false
    @State private var error = ""
        @AppStorage("handoffAlerts") private var alertsEnabled = false
    @State private var confirmation: HandoffFeed.Move?
    @State private var note = ""
    private let titles = ["starting": "Preparing the project", "working": "In Terminal", "review": "Ready to hand off", "offered": "Waiting for pickup", "preparing": "Opening on the other Mac", "waiting": "Confirm the new session", "accepted": "Picked up", "finished": "Finished", "stopped": "Stopped", "cancelled": "Cancelled"]
    private let tasks = ["review": "Review workload recommendations", "tests": "Review test coverage", "plan": "Plan the next change"]
    private func mac(_ host: String) -> String { host == "air" ? "MacBook Air" : "Mac mini" }
    private func name(_ key: String) -> String { key == "codex" ? "Codex" : "Claude Code" }

    private func send(_ args: [String], note: String? = nil) {
        sending = true
        error = ""
        Task {
            defer { sending = false; refresh() }
            do {
                _ = try await Task.detached(priority: .userInitiated) { try WorkReader.read(args, input: note) }.value
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func terminal(_ args: [String]) {
        guard args.allSatisfy({ $0.range(of: "^[a-z0-9]+$", options: .regularExpression) != nil }) else { return }
        do {
            let file = FileManager.default.temporaryDirectory.appending(path: "Little Herd \(UUID().uuidString).command")
            let command = "#!/bin/zsh\n/usr/bin/unlink \"$0\"\nexec \"$HOME/.local/bin/herd\" handoff " + args.joined(separator: " ") + "\n"
            try command.write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
            if !NSWorkspace.shared.open(file) { self.error = "Couldn’t open Terminal." }
            chosen = nil
        } catch { self.error = error.localizedDescription }
    }

    private func device(_ host: String, active: Bool) -> some View {
        VStack(spacing: 8) {
            Image(systemName: host == "air" ? "laptopcomputer" : "macmini")
                .font(.system(size: 42, weight: .medium)).frame(height: 54)
                .foregroundStyle(active ? Color.accentColor : .secondary)
            Text(mac(host)).font(.headline)
            Text(host == feed.role ? "This Mac" : "Other Mac").font(.callout).foregroundStyle(.secondary)
        }.frame(width: 130)
    }

    private func route(_ row: HandoffFeed.Move?) -> some View {
        let source = row?.source ?? feed.role
        let target = row?.target ?? (source == "air" ? "mini" : "air")
        let arrived = ["accepted", "finished"].contains(row?.state ?? "")
        let moving = ["offered", "preparing", "waiting"].contains(row?.state ?? "")
        return HStack(spacing: 10) {
            device(source, active:!arrived)
            VStack(spacing: 6) {
                HStack(spacing: 5) {
                    Capsule().fill(Color.accentColor.opacity(0.45)).frame(height: 2)
                    Image(systemName: arrived ? "checkmark.circle.fill" : moving ? "arrow.right.circle.fill" : "terminal.fill")
                        .font(.title).foregroundStyle(arrived ? Color.green : Color.accentColor)
                    Capsule().fill((arrived || moving ? Color.accentColor : .secondary).opacity(0.45)).frame(height: 2)
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
                Text(name(row?.provider ?? provider)).font(.callout.weight(.medium))
            }.frame(maxWidth: 200)
            device(target, active: arrived || moving)
        }.frame(maxWidth: .infinity).padding(.vertical, 20)
            .background(LinearGradient(colors: [Color.accentColor.opacity(0.10), Color.indigo.opacity(0.045)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 18))
    }

    private func availability(_ target: String) -> some View {
        let host = feed.hosts[target]
        let reason = host?.reason ?? "Waiting for a fresh report"
        return DisclosureGroup {
            if let host, let age = host.age {
                Text("\(host.agents ?? 0) agent processes · \(host.builds ?? 0) builds · \(host.runners ?? 0) CI workers · \(host.guests ?? 0) guests · \(age)s ago")
            }
            Text("Little Herd checks the revision and tools again before opening Terminal.").foregroundStyle(.secondary)
        } label: {
            Label(reason.isEmpty ? "\(mac(target)) has capacity" : "\(mac(target)) · \(reason)", systemImage: reason.isEmpty ? "checkmark.circle" : "clock")
                .foregroundStyle(reason.isEmpty ? Color.secondary : .orange)
        }
    }

    @ViewBuilder private func controls(_ r: HandoffFeed.Move) -> some View {
        let ready = feed.hosts[r.target]?.reason.isEmpty == true && r.sha == feed.sha && Date().timeIntervalSince1970 - r.at <= 86400
        Text(titles[r.state] ?? "Check Terminal").font(.title2.bold())
        if ["review", "offered"].contains(r.state) {
            availability(r.target)
            if Date().timeIntervalSince1970 - r.at > 86400 || r.sha != feed.sha { Text("This review expired. Start a new session.") }
        }
        if r.state == "working" {
            Text("Finish your turn and quit \(name(r.provider)) on \(mac(r.source)). A clean checkout can then be handed off.")
        } else if r.state == "stopped" {
            Text("Check the original Terminal for changes or a setup problem. Your checkout stays on that Mac.")
        } else if r.state == "offered" && r.source == feed.role {
            Text("Open Handoffs on \(mac(r.target)) to pick this up.")
        } else if r.state == "waiting" {
            Text("Only confirm once you see \(name(r.provider)) open on \(mac(r.target)).")
        }
        HStack {
            if r.source == feed.role && ["review", "offered"].contains(r.state) {
                Button("Cancel Handoff") { send(["handoff", "cancel", r.id]) }
                if r.state == "review" {
                    Button("Hand Off…") { note = ""; confirmation = r }.buttonStyle(.borderedProminent).disabled(!ready)
                }
            } else if r.target == feed.role && r.state == "offered" {
                Button("Pick Up in Terminal") { terminal(["accept", r.id]) }.buttonStyle(.borderedProminent).disabled(!ready)
            } else if r.target == feed.role && r.state == "waiting" {
                Button("I See the Session") { send(["handoff", "ack", r.id]) }.buttonStyle(.borderedProminent)
            }
        }
        DisclosureGroup("Activity") {
            ForEach(r.history.indices, id: \.self) { index in
                let step = r.history[index]
                HStack {
                    Text(Date(timeIntervalSince1970: step.at), style: .time).foregroundStyle(.secondary)
                    Text(titles[step.state] ?? step.state)
                    Spacer()
                }
            }
            Text(r.id).font(.caption.monospaced()).textSelection(.enabled)
            if !r.done { Button("Recover Saved Exit") { send(["handoff", "recover", r.id]) } }
        }
    }

    var body: some View {
        let current = chosen == nil ? feed.rows.first(where: { !$0.done }) : feed.rows.first(where: { $0.id == chosen })
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Handoffs").font(.largeTitle.bold())
                    Spacer()
                    if current != nil { Button("New Session") { chosen = "" } }
                }
                if let current {
                    Text("Little Herd  ·  \(tasks[current.task] ?? current.task)  ·  \(current.sha.prefix(8))")
                    route(current)
                    controls(current)
                } else if let chosen, !chosen.isEmpty {
                    Text("This handoff isn’t available.").foregroundStyle(.secondary)
                    Button("Show Sessions") { self.chosen = nil }
                } else {
                    route(nil)
                    Text("Start here, pick up on another Mac").font(.title2.bold())
                    Text("Start a Little Herd session in Terminal. When you quit, choose whether to send the task and revision. Your conversation and edits stay here.").foregroundStyle(.secondary)
                    HStack {
                        Picker("Agent", selection: $provider) {
                            Text("Codex").tag("codex")
                            Text("Claude Code").tag("claude")
                        }.labelsHidden().pickerStyle(.segmented).frame(width: 200)
                        Picker("Task", selection: $purpose) {
                            ForEach(["review", "tests", "plan"], id: \.self) { key in Text(tasks[key] ?? key).tag(key) }
                        }.labelsHidden()
                    }
                    Button("Start in Terminal") { terminal(["start", provider, purpose]) }.buttonStyle(.borderedProminent).controlSize(.large)
                    availability(feed.role == "mini" ? "air" : "mini")
                }
                if !error.isEmpty { Text(error).foregroundStyle(.orange) }
                Divider()
                if !feed.rows.isEmpty {
                    Text("Recent Sessions").font(.headline)
                    ForEach(feed.rows) { r in
                        Button { chosen = r.id } label: {
                            HStack {
                                Image(systemName: r.done ? "clock" : "terminal").foregroundStyle(.secondary)
                                Text(name(r.provider))
                                Text(tasks[r.task] ?? r.task).foregroundStyle(.secondary)
                                Spacer()
                                Text(titles[r.state] ?? r.state)
                                Text(Date(timeIntervalSince1970: r.at), style: .time).foregroundStyle(.secondary)
                                Image(systemName: "chevron.right").font(.caption)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
                    Toggle("Notify me when a handoff needs review", isOn: Binding(get: { alertsEnabled }, set: { value in
                        if !value { alertsEnabled = false; return }
                        Task {
                            alertsEnabled = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])) == true
                            if !alertsEnabled { error = "Allow notifications for Little Herd Work in System Settings." }
                            refresh()
                        }
                    }))
                DisclosureGroup("Build suggestions on this Mac") {
                    Text("Adds prompt and shell hooks. Little Herd checks cached capacity and recognizes builds without saving commands. Start a new session and review hook trust.").foregroundStyle(.secondary)
                    ForEach(["codex", "claude"], id: \.self) { key in
                        Toggle("Observe " + name(key) + " command outcomes", isOn: Binding(get: { feed.completion?[key] == true }, set: { send(["observe", key, $0 ? "enable" : "disable"]) })).toggleStyle(.switch).disabled(feed.hooks[key] != true && feed.completion?[key] != true)
                        Toggle(name(key), isOn: Binding(get: { feed.hooks[key] == true }, set: { send(["hook", key, $0 ? "enable" : "disable"]) })).toggleStyle(.switch)
                    }
                }
            }.padding(28).frame(maxWidth: 760).frame(maxWidth: .infinity).disabled(sending)
        }
        .sheet(item: $confirmation) { r in
            VStack(alignment: .leading, spacing: 16) {
                Text("Hand off to \(mac(r.target))?").font(.title2.bold())
                Label("\(name(r.provider))  ·  Little Herd  ·  \(r.sha.prefix(8))", systemImage: "terminal")
                Text(tasks[r.task] ?? r.task)
                TextField("Optional next step", text: $note)
                Text("The other Mac gets a fresh checkout and your note. Leave out secrets, code and conversation history.").foregroundStyle(.secondary)
                HStack {
                    Text("\(note.count)/500").foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel") { confirmation = nil }.keyboardShortcut(.cancelAction)
                    Button("Hand Off") {
                        send(["handoff", "confirm", r.id, "--note-stdin"], note: note)
                        confirmation = nil
                    }.keyboardShortcut(.defaultAction).disabled(note.unicodeScalars.count > 500)
                }
            }.padding(24).frame(width: 430)
        }
    }
}

private struct Impact: Decodable {
    let localReceipts: [String: Int]?
    let buildOutcomes: [String: [String: Int]]?
    let placement, observations: [String: [String: Int]]?
    let peerAvailable: Bool?
    struct Sample: Decodable {
        let n, failed: Int
        let median, p95: Double?
        var label: String {
            guard let median, let p95 else { return "No samples" }
            return "\(n) runs · \(failed) nonzero · \(median.formatted())s median · \(p95.formatted())s p95"
        }
    }

    struct Hint: Decodable, Identifiable {
        let id, project, provider, target, choice: String
    }

    let passed, failed, offloaded, reused, pressure, samples: Int?
    let role: String
    struct Coverage: Decodable {
        let prompts, matched, capacity, builds, projectBuilds: Int
    }

    let coverage: [String: Coverage]?
    let decisions, providers: [String: Int]
    let recent: [Hint]
    let baseline, current: Sample?
    let keypath: [String: Sample]?
    let start: Double
    let complete: Bool
}

private struct EffectivenessPane: View {
    let revision: Int
    @State private var trial = false
    @State private var data: Impact?
    @State private var error = false
    @State private var reload = 0
    @State private var recording = false
    @State private var rejected = false

    private func record(_ id: String, _ choice: String) {
        recording = true
        Task {
            defer { recording = false; reload += 1 }
            do {
                _ = try await Task.detached { try WorkReader.read(["decision", id, choice]) }.value
                rejected = false
            } catch { rejected = true }
        }
    }

    var body: some View {
        VStack {
            Picker("Period", selection: $trial) {
                Text("Last 7 days").tag(false)
                Text("Dec 21–25, 2026").tag(true)
            }.labelsHidden().pickerStyle(.segmented).fixedSize().padding(.top)
            if error {
                ContentUnavailableView("Report unavailable", systemImage: "clock.badge.exclamation",
                                       description: Text("Refresh to check the local Herd installation."))
            } else if let data {
                if trial && Date().timeIntervalSince1970 < data.start {
                    ContentUnavailableView("Starts Monday", systemImage: "calendar",
                                           description: Text("The pilot follows your normal checks through Friday, Pacific time."))
                } else {
                    report(data)
                }
            } else { Spacer(); ProgressView(); Spacer() }
        }
        .task(id: [revision, reload, trial ? 1 : 0]) {
            let args = trial ? ["effectiveness", "--week", "2026-12-21"] : ["effectiveness"]
            data = nil
            error = false
            while !Task.isCancelled {
                do {
                    let bytes = try await Task.detached(priority: .utility) { try WorkReader.read(args) }.value
                    guard !Task.isCancelled else { return }
                    data = try JSONDecoder().decode(Impact.self, from: bytes)
                    error = false
                } catch {
                    guard !Task.isCancelled else { return }
                    self.error = true
                }
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    private func report(_ d: Impact) -> some View {
        Form {
            Section {
                if let count = d.offloaded, let passed = d.passed, let failed = d.failed {
                    HStack(spacing: 15) {
                        Image(systemName: "laptopcomputer")
                        Image(systemName: "arrow.right").foregroundStyle(.secondary)
                        Image(systemName: "macmini").foregroundStyle(.tint)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(count) verified away from the Air").font(.title2.bold())
                            Text("Shared queue · \(passed) passed · \(failed) failed · \(d.reused ?? 0) reused")
                                .font(.body).foregroundStyle(.secondary)
                        }
                    }.font(.title).padding(.vertical, 8)
                } else { Label("Shared queue unavailable", systemImage: "wifi.slash") }
                if let n = d.samples, n > 0, let pressure = d.pressure {
                    LabeledContent("Air under memory pressure", value: "\(pressure) of \(n) readings")
                } else { Text("No Air readings available").foregroundStyle(.secondary) }
            } header: { Text(trial && !d.complete ? "Checks so far" : "Checks") }
            if let receipts = d.localReceipts {
                Section("Builds on this Mac") {
                    BuildTotals(counts: receipts)
                    Text("Each build-slot run counts once, including retries and runs without an identified agent.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            Section("Observed outside Little Herd") {
                ForEach(["codex", "claude"], id: \.self) { key in
                    let counts = d.placement?[key] ?? [:]
                    let evidence = d.observations?[key] ?? [:]
                    DisclosureGroup(key == "codex" ? "Codex" : "Claude Code") {
                        LabeledContent("Matched suggestion", value: String(counts["consistent"] ?? 0))
                        LabeledContent("Ran elsewhere", value: String(counts["elsewhere"] ?? 0))
                        if let results = d.buildOutcomes?[key] {
                            LabeledContent("Likely builds on either Mac") { BuildTotals(counts: results) }
                        }
                        LabeledContent("Both Macs", value: String(evidence["mixed"] ?? 0))
                        LabeledContent("Attempt only", value: String(evidence["attempt"] ?? 0))
                    }
                }
                if d.peerAvailable == false { Text("Other Mac unavailable. Some outcomes may be missing.").foregroundStyle(.secondary) }
            }
            Section("Suggestions on this Mac") {
                ForEach(["codex", "claude"], id: \.self) { key in
                    let label = key == "codex" ? "Codex" : "Claude Code"
                    let count = d.providers[key] ?? 0
                    if let c = d.coverage?[key] {
                        DisclosureGroup {
                            LabeledContent("Prompts seen", value: String(c.prompts))
                            LabeledContent("In a known project", value: String(c.matched))
                            LabeledContent("Capacity hints outside projects", value: String(c.capacity))
                            LabeledContent("Build commands in known projects", value: "\(c.projectBuilds) of \(c.builds)")
                            Text("Counts start when the hooks are installed. A detected command doesn’t confirm execution or a placement decision.").foregroundStyle(.secondary)
                        } label: {
                            LabeledContent(label, value: "Suggestions  \(count)   ·   Builds detected  \(c.builds)")
                        }
                    } else {
                        LabeledContent(label, value: String(count))
                    }
                }
                if d.recent.isEmpty {
                    Text("You’ll see suggestions in supported projects and when the Air is busy.").foregroundStyle(.secondary)
                } else {
                    DisclosureGroup("Reported decisions · \(d.decisions["followed"] ?? 0) followed · \(d.decisions["unknown"] ?? 0) unknown") {
                        Text("\(d.decisions["declined"] ?? 0) declined · \(d.decisions["bypassed"] ?? 0) bypassed").foregroundStyle(.secondary)
                        ForEach(d.recent) { hint in
                            HStack {
                                Text("\(hint.provider.capitalized) · \(hint.project) → \(hint.target)")
                                Spacer()
                                if hint.choice == "unknown" {
                                    Menu("Record…") {
                                        ForEach(["followed", "declined", "bypassed"], id: \.self) { choice in
                                            Button(choice.capitalized) { record(hint.id, choice) }
                                        }
                                    }.fixedSize().disabled(recording)
                                } else { Text(hint.choice.capitalized) }
                            }
                        }
                    }
                    if rejected { Text("Couldn’t record that decision. It may have already been answered.") }
                }
            }
            Section("Build slots on this Mac") {
                LabeledContent(trial ? "Dec 21–25" : "Last 7 days", value: d.current?.label ?? "Unavailable")
                LabeledContent(trial ? "Dec 14–18" : "Prior 7 days", value: d.baseline?.label ?? "Unavailable")
                Text("Includes waiting and mixed projects. Only equivalent checks can establish time saved.")
                    .foregroundStyle(.secondary)
            }
            if d.role == "air" {
                Section("KeyPath fleet") {
                    if let groups = d.keypath {
                        if groups.isEmpty { Text("No completed fleet checks").foregroundStyle(.secondary) }
                        ForEach(groups.keys.sorted(), id: \.self) { key in
                            LabeledContent(key, value: groups[key]?.label ?? "Unavailable")
                        }
                    } else { Text("Fleet history unavailable") }
                }
            }
        }.formStyle(.grouped)
    }
}

private struct BuildTotals: View {
    let counts: [String: Int]

    var body: some View {
        HStack(spacing: 16) {
            Label("\(counts["passed"] ?? 0) passed", systemImage: "checkmark.circle")
            Label("\(counts["failed"] ?? 0) failed", systemImage: "xmark.circle")
                .foregroundStyle((counts["failed"] ?? 0) > 0 ? Color.red : .primary)
            if let n = counts["unknown"], n > 0 {
                Label("\(n) unconfirmed", systemImage: "questionmark.circle").foregroundStyle(.secondary)
            }
        }.monospacedDigit()
    }
}

/// The `herd live` feed, as Live or as the raw log behind it.
private struct LiveWorkPane: View {
    let revision: Int
    #if !HERD_WORK
        var monitor: MonitorModel?
        var labGuests: [LabSnapshot.Guest] = []
        var openLab: () -> Void = {}
        /// A check whose worker confirmed a start on another machine a moment ago.
        @State private var arrival: LiveWork.Event?
    #endif
    var history = false
    var openCheck: (String?) -> Void = { _ in }
    @State private var filter = "all"
    @State private var feed: LiveWork?
    @State private var failed = false
    @Environment(\.scenePhase) private var phase

    /// Said only when something is wrong. A healthy feed needs no announcement.
    private var problem: String? {
        if failed {
            guard let feed else { return "Placement feed unavailable. Retrying." }
            let time = Date(timeIntervalSince1970: feed.at).formatted(date: .omitted, time: .shortened)
            return "Updates paused. Showing \(time)."
        }
        guard let missing = feed?.missing, !missing.isEmpty else { return nil }
        return "No placement data from " + missing.map(\.capitalizedFirst).joined(separator: ", ") + "."
    }

    var body: some View {
        VStack(spacing: 0) {
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                Divider()
            }
            #if !HERD_WORK
                if history { historyList } else {
                    LiveNowView(machines: monitor?.machines ?? [], events: feed?.events ?? [], sampledAt: feed?.at,
                                feedPaused: failed, labGuests: labGuests, arrival: arrival, transfers: monitor?.transfers,
                                move: { monitor?.beginTransfer(of: $0, from: $1, to: $2, askingOn: .live) },
                                openCheck: openCheck, openLab: openLab)
                        .accountChangeAlert(for: monitor, on: .live)
                        .onAppear { monitor?.activate(.workPlacement) }
                        .onDisappear { monitor?.deactivate(.workPlacement) }
                }
            #else
                historyList
            #endif
        }
        .task(id: "\(revision)-\(phase == .background)") {
            guard phase != .background else { return }
            while !Task.isCancelled {
                do {
                    let bytes = try await Task.detached(priority: .utility) { try WorkReader.read(["live"]) }.value
                    guard !Task.isCancelled else { return }
                    update(try JSONDecoder().decode(LiveWork.self, from: bytes))
                    failed = false
                } catch { if !Task.isCancelled { failed = true } }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    private var historyList: some View {
        VStack(spacing: 0) {
            HStack {
                Text("“Likely ran” uses build timing. “Reported followed” comes from the agent.")
                    .font(.callout).foregroundStyle(.secondary)
                Spacer()
                Picker("Show", selection: $filter) {
                    Text("All").tag("all")
                    Text("Suggestions").tag("suggestions")
                }.labelsHidden().pickerStyle(.segmented).fixedSize()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            Divider()
            activityList
        }
    }

    /// A check crosses to another machine only when its worker confirms the start.
    private func update(_ fresh: LiveWork) {
        #if !HERD_WORK
        if !history, let feed {
            let previous = Dictionary(feed.events.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            if let started = fresh.events.first(where: { event in
                previous[event.id].map { event.startedRemotely(since: $0) } ?? false
            }) {
                arrival = started
                Task {
                    try? await Task.sleep(for: .seconds(8))
                    if arrival?.id == started.id { arrival = nil }
                }
            }
        }
        #endif
        feed = fresh
    }

    @ViewBuilder
    private var activityList: some View {
        if let feed {
            let rows = feed.events.filter {
                filter == "all" || $0.target != nil
            }
            if rows.isEmpty {
                ContentUnavailableView(feed.missing.isEmpty && !failed ? "No recent activity" : "No activity available",
                                       systemImage: "waveform.path.ecg",
                                       description: Text(filter == "suggestions" ? "Suggestions appear here as you work. Choose All to see build attempts and handoffs." : "Suggestions, builds, checks and handoffs appear here as you work."))
            } else {
                List(rows) { event in
                    LiveWorkRow(event: event)
                }.listStyle(.inset)
            }
        } else if failed {
            ContentUnavailableView("Can’t load activity", systemImage: "wifi.slash",
                                   description: Text("Check the Herd helper on this Mac. Retrying automatically."))
        } else {
            Spacer()
            ProgressView()
            Spacer()
        }
    }
}

private struct LiveWorkRow: View {
    let event: LiveWork.Event

    private var activity: (title: String, icon: String, color: Color) {
        if event.choice == "handoff" {
            let title = event.host.map { "Handoff to " + $0.capitalized } ?? "Handoff"
            return (title, "arrow.right.arrow.left", .purple)
        }
        if let next = event.nextTarget {
            return (next == "wait" ? "Hold off next time" : "Next check on " + next.capitalized,
                    "hammer", .secondary)
        }
        if let target = event.target {
            return (target == "wait" ? "Hold off" : target.capitalized + " suggested",
                    target == "wait" ? "pause.circle" : "arrow.right", .accentColor)
        }
        if event.choice == "build" {
            return ("Build result", "hammer", .secondary)
        }
        if event.job != nil {
            return ("Herd check", "checklist", .accentColor)
        }
        return ("Build detected", "hammer", .secondary)
    }

    var body: some View {
        let activity = activity
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: activity.icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(activity.color)
                .frame(width: 34, height: 34)
                .background(activity.color.opacity(0.11), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(activity.title).font(.headline)
                    Spacer(minLength: 0)
                    Text(Date(timeIntervalSince1970: event.at), style: .relative)
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .layoutPriority(1)
                }

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    context
                    Spacer(minLength: 0)
                    if event.choice != "build", event.choice != "check" {
                        Label(event.response, systemImage: event.responseSymbol)
                            .foregroundStyle(event.choice == "followed" ? Color.accentColor : .secondary)
                    }
                }
                .font(.callout)

                evidence
                    .font(.callout)
            }
        }
        .padding(.vertical, 8)
    }

    private var context: some View {
        let agent = event.choice == "build" ? event.response : event.agent
        return HStack(spacing: 6) {
            Text(event.title)
            Text("·").accessibilityHidden(true)
            Text(agent)
            Text("·").accessibilityHidden(true)
            Label(event.source.capitalized, systemImage: event.source == "air" ? "laptopcomputer" : "macmini")
        }
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var evidence: some View {
        if let observation = event.observation {
            switch observation {
            case "mixed":
                Label("Activity on both Macs", systemImage: "arrow.left.arrow.right")
            case "attempt":
                Label("Command seen · Execution unconfirmed", systemImage: "clock")
                    .foregroundStyle(.secondary)
            default:
                let prefix = observation == "local" ? "Observed on " : "Likely ran on "
                let detail = event.consistent.map { $0 ? " · Matches suggestion" : " · Different location" } ?? ""
                Label(prefix + (event.observedHost?.capitalized ?? "unknown") + detail, systemImage: "eye")
                    .foregroundStyle(event.consistent == false ? Color.orange : .secondary)
            }
        }

        if event.target == "wait", let reason = event.waitSummary, event.job == nil {
            Text(reason).foregroundStyle(.secondary)
        }

        if let builds = event.builds {
            BuildResults(builds: builds)
        }

        if let job = event.job {
            HStack(spacing: 8) {
                if let matched = event.matched {
                    Label(matched ? "Ran as suggested" : "Ran elsewhere",
                          systemImage: matched ? "checkmark.circle.fill" : "arrow.triangle.branch")
                        .foregroundStyle(matched ? Color.green : .orange)
                }
                if let state = event.state {
                    Text([event.boardCheckTitle, event.host?.capitalized, state.capitalized]
                        .compactMap { $0 }.joined(separator: " · "))
                        .foregroundStyle(state == "failed" ? Color.red : .primary)
                } else {
                    Text("Check unavailable")
                }
            }
            .help(job)
        }
    }
}

struct BuildResults: View {
    let builds: [LiveWork.Build]

    var body: some View {
        if builds.count > 1 {
            DisclosureGroup {
                ForEach(builds) { build in
                    HStack {
                        result(build)
                        Spacer()
                        Text(Date(timeIntervalSince1970: build.at), style: .time).foregroundStyle(.secondary)
                    }
                }
            } label: {
                BuildTotals(counts: Dictionary(grouping: builds, by: \.outcome).mapValues(\.count))
            }
        } else if let build = builds.first {
            result(build)
        }
    }

    private func result(_ build: LiveWork.Build) -> some View {
        let passed = build.outcome == "passed"
        return HStack(spacing: 6) {
            Label(passed ? "Passed" : "Failed", systemImage: passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(passed ? Color.green : .red)
            Text(build.title + " · " + build.host.capitalized).foregroundStyle(.secondary)
        }.font(.callout).help("Exit status recorded by build-slot. Agent matches use timing.")
    }
}

private struct PlacementUpdates: View {
    struct Status: Decodable {
        struct Mac: Decodable {
            let version, build: String
            let automatic, checks, bundled, receipts: Bool?
            let completion: [String: Bool]?
        }
        let machines: [String: Mac]
        let aligned: Bool?
    }

    let revision: Int
    @State private var status: Status?
    @State private var failed = false

    var body: some View {
        Form {
            if let status {
                Section {
                    Label(status.aligned.map { $0 ? "Both Macs are in sync" : "Check the app and tools on each Mac" } ?? "One Mac is unavailable",
                          systemImage: status.aligned == true ? "checkmark.circle.fill" : "info.circle")
                    Text("Use Little Herd → Install Updates Automatically on each Mac. Refresh after relaunching.")
                        .foregroundStyle(.secondary)
                }
                ForEach(["air", "mini"], id: \.self) { key in
                    Section(key == "air" ? "MacBook Air" : "Mac mini") {
                        if let mac = status.machines[key] {
                            LabeledContent("Little Herd", value: "\(mac.version) (\(mac.build))")
                            LabeledContent("Automatic updates", value: mac.automatic == true && mac.checks == true ? "On" : "Check settings")
                            DisclosureGroup("Developer tools") {
                                LabeledContent("Command line", value: mac.bundled == true ? "Updates with app" : "Separate install")
                                LabeledContent("Build receipts", value: mac.receipts == true ? "On" : "Off")
                                ForEach(["codex", "claude"], id: \.self) { provider in
                                    LabeledContent(provider == "codex" ? "Codex completion hook" : "Claude Code completion hook",
                                                   value: mac.completion?[provider] == true ? "Configured" : "Off")
                                }
                            }
                        } else { Text("Unavailable").foregroundStyle(.secondary) }
                    }
                }
            } else if failed {
                Text("Couldn’t read the installed tools. Check the herd command and refresh.")
            } else { ProgressView("Checking both Macs…") }
        }
        .formStyle(.grouped)
        .task(id: revision) {
            failed = false
            status = nil
            do {
                let data = try await Task.detached { try WorkReader.read(["updates", "status"]) }.value
                try Task.checkCancellation()
                status = try JSONDecoder().decode(Status.self, from: data)
            } catch { if !Task.isCancelled { failed = true } }
        }
    }
}
