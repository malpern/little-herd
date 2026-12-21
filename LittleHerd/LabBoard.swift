import SwiftUI

nonisolated struct LabSnapshot: Decodable, Sendable {
    nonisolated struct Lane: Decodable, Identifiable, Sendable {
        let provider: String
        let limit, occupied: Int
        var id: String { provider }
        var open: Int { max(0, limit - occupied) }
        var name: String { provider == "tart" ? "Tart" : "Parallels" }
    }

    nonisolated struct Guest: Decodable, Identifiable, Sendable {
        let id, provider, state: String
        let requestID, macOS, lane, tenant, requester: String?
        let expiresAt, createdAt: Double?
        let countsTowardCapacity, cleanupFailed: Bool
        let check: Check?

        var reportedCheck: Check? {
            guard countsTowardCapacity, !cleanupFailed, state == "ready",
                  check?.kind == "keypath-virtual-remap", check?.phase != nil
            else { return nil }
            return check
        }
    }

    nonisolated struct Check: Decodable, Sendable {
        enum Phase: String, Sendable {
            case running, passed, failed, interrupted

            var title: String {
                switch self {
                case .running: "Running"
                case .passed: "Passed"
                case .failed: "Failed"
                case .interrupted: "Interrupted"
                }
            }

            var symbol: String {
                switch self {
                case .running: "play.circle.fill"
                case .passed: "checkmark.circle.fill"
                case .failed: "xmark.circle.fill"
                case .interrupted: "pause.circle.fill"
                }
            }

            var tint: Color {
                switch self {
                case .running: .accentColor
                case .passed: .green
                case .failed, .interrupted: .orange
                }
            }
        }

        let kind, status: String
        let milestone: String?
        let confirmedAt: Double?

        var phase: Phase? { Phase(rawValue: status) }
        var title: String { "Virtual remap" }

        var confirmation: String? {
            switch milestone {
            case "signed-app-verified": "Signed app verified"
            case "baseline-verified": "Baseline verified"
            case "remap-verified": "Remap verified"
            case "relaunch-verified": "Remap verified after reopening"
            default: nil
            }
        }
    }

    nonisolated struct Request: Decodable, Identifiable, Sendable {
        let id, provider: String
        let macOS, lane, tenant, requester: String?
        let since: Double
    }

    nonisolated struct Health: Decodable, Sendable {
        let diskFreeGiB: Int?
        let diskReserveGiB, overdue, cleanupFailed: Int
        let parallelsSession: Bool

        var diskReady: Bool? { diskFreeGiB.map { $0 >= diskReserveGiB } }
        var needsAttention: Bool {
            diskReady == false || !parallelsSession || overdue > 0 || cleanupFailed > 0
        }
    }

    let version: Int
    let at: Double
    let lanes: [Lane]
    let guests: [Guest]
    let waiting, admitting: [Request]
    let health: Health
}

struct LabBoard: View {
    let monitor: MonitorModel?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var route
    @State private var reading: LabSnapshot?
    @State private var unavailable = false
    @State private var inspectedGuest: LabSnapshot.Guest?
    @State private var revision = 0

    var body: some View {
        Group {
            if let reading {
                ScrollView {
                    labContent(reading)
                }
            } else if unavailable {
                ContentUnavailableView("VM Lab unavailable", systemImage: "macwindow.on.rectangle",
                    description: Text("Check the Mini connection and VM Lab’s status command."))
            } else {
                ProgressView("Connecting to VM Lab")
            }
        }
        .toolbar {
            Button {
                revision += 1
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .keyboardShortcut("r")
        }
        .sheet(item: $inspectedGuest) { selected in
            inspector(reading?.guests.first { $0.id == selected.id } ?? selected)
                .frame(width: 320)
        }
        .task(id: revision) { await refresh() }
    }

    private func labContent(_ reading: LabSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            header(reading)
            ForEach(reading.lanes) { lane in
                laneCard(lane, in: reading)
            }
            admission(reading)
            health(reading.health)
        }
        .padding(14)
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity)
    }

    private func refresh() async {
        while !Task.isCancelled {
            let fresh = try? await Task.detached(priority: .utility) {
                try JSONDecoder().decode(LabSnapshot.self, from: WorkReader.read(["lab", "--json"]))
            }.value
            guard !Task.isCancelled else { return }
            if let fresh, fresh.version == 1, abs(Date.now.timeIntervalSince1970 - fresh.at) < 30 {
                let motion = reading != nil && !unavailable && !reduceMotion
                withAnimation(motion ? .smooth(duration: 0.36) : nil) {
                    reading = fresh
                    unavailable = false
                    if let selected = inspectedGuest, !fresh.guests.contains(where: { $0.id == selected.id }) {
                        inspectedGuest = nil
                    }
                }
            } else {
                unavailable = true
            }
            try? await Task.sleep(for: .seconds(5))
        }
    }

    private func header(_ reading: LabSnapshot) -> some View {
        let open = reading.lanes.reduce(0) { $0 + $1.open }
        let total = reading.lanes.reduce(0) { $0 + $1.limit }
        return HStack(spacing: 10) {
            MachineAvatarView(avatar: .calfMini, size: 36).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Mac mini").font(.headline).accessibilityAddTraits(.isHeader)
                if unavailable {
                    Label("Last known state", systemImage: "clock").foregroundStyle(.orange)
                } else {
                    Text("\(open) of \(total) lanes open")
                        .foregroundStyle(.secondary).contentTransition(.numericText())
                }
            }
            Spacer()
            if let load = miniCPU {
                HStack(spacing: 7) {
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(load / 100, format: .percent.precision(.fractionLength(0)))
                            .font(.title3.weight(.semibold).monospacedDigit())
                        Text("Mini CPU").font(.caption).foregroundStyle(.secondary)
                    }
                    SegmentedThermometer(value: load, blockWidth: 18, blockHeight: 3, spacing: 1.5)
                }
                .help("Total Mac mini CPU across the lab, development, and other work")
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var miniCPU: Double? {
        monitor?.machines.first {
            $0.state == .live && LiveWorkHost(configuration: $0.configuration) == .mini
        }?.cpu.value.flatMap { $0.isFinite ? min(max($0, 0), 100) : nil }
    }

    private func laneCard(_ lane: LabSnapshot.Lane, in snapshot: LabSnapshot) -> some View {
        let guests = snapshot.guests.filter { $0.provider == lane.provider }
        let starting = snapshot.admitting.filter { $0.provider == lane.provider }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(lane.name, systemImage: lane.provider == "tart" ? "macwindow" : "macwindow.on.rectangle")
                    .font(.headline)
                Spacer()
                Text("\(lane.open) open")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            ForEach(starting) { item in
                request(item, stage: "Admitting", icon: "hourglass")
            }
            ForEach(guests) { guest in
                guestButton(guest)
            }
            ForEach(0..<min(lane.open, 12), id: \.self) { _ in
                Label("Available", systemImage: "macwindow")
                    .font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(.secondary.opacity(0.23), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func guestButton(_ guest: LabSnapshot.Guest) -> some View {
        Button { inspectedGuest = guest } label: {
            HStack(spacing: 10) {
                Image(systemName: "macwindow")
                    .font(.title3)
                    .foregroundStyle(tint(guest))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title(guest.tenant, macOS: guest.macOS)).font(.callout.weight(.semibold))
                    Label(guestState(guest), systemImage: guest.state == "ready" ? "checkmark.circle.fill" : "circle.dotted")
                        .font(.caption)
                        .foregroundStyle(tint(guest))
                    if let check = guest.reportedCheck {
                        LabCheckStatus(check: check)
                            .padding(.top, 4)
                    } else if let stage = setupStage(guest) {
                        setupStrip(stage, detailed: false)
                    }
                }
                Spacer(minLength: 4)
                if let expires = guest.expiresAt {
                    TimelineView(.periodic(from: .now, by: 15)) { context in
                        let seconds = max(0, expires - context.date.timeIntervalSince1970)
                        HStack(spacing: 4) {
                            if let created = guest.createdAt, created < expires {
                                let remaining = min(1, seconds / (expires - created))
                                Circle().stroke(.quaternary, lineWidth: 1.5)
                                    .overlay {
                                        Circle().trim(from: 0, to: remaining)
                                            .stroke(tint(guest), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                                            .rotationEffect(.degrees(-90))
                                    }
                                    .frame(width: 12, height: 12)
                                    .accessibilityHidden(true)
                            }
                            Text("\(Int(ceil(seconds / 60)))m")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .fixedSize()
                        .help("Minutes until the lease expires")
                    }
                }
                requesterIcon(guest.requester)
            }
            .padding(10)
            .background(tint(guest).opacity(inspectedGuest?.id == guest.id ? 0.16 : 0.08),
                        in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the lease inspector")
        .matchedGeometryEffect(id: guest.requestID ?? guest.id, in: route)
        .transition(.opacity.combined(with: .scale(scale: 0.97)))
    }

    private func admission(_ reading: LabSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Admission queue").font(.headline)
            if reading.waiting.isEmpty {
                Text(unavailable ? "Queue status unavailable" : "No requests waiting for admission")
                    .font(.callout).foregroundStyle(.secondary)
            }
            ForEach(reading.waiting) { item in
                request(item, stage: "Waiting for \(item.provider == "tart" ? "Tart" : "Parallels")",
                        icon: "clock")
            }
        }
    }

    private func request(_ item: LabSnapshot.Request, stage: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(.secondary).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title(item.tenant, macOS: item.macOS)).font(.callout.weight(.semibold))
                Text(stage).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            requesterIcon(item.requester)
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .matchedGeometryEffect(id: item.id, in: route)
        .transition(.opacity.combined(with: .scale(scale: 0.97)))
    }

    private func health(_ health: LabSnapshot.Health) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Lab health").font(.headline)
                if !unavailable, health.needsAttention {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(.orange)
                        .accessibilityLabel("Needs attention")
                }
            }
            if let free = health.diskFreeGiB {
                Label("\(free) GiB free · \(health.diskReserveGiB) GiB reserved", systemImage: "internaldrive")
                    .foregroundStyle(health.diskReady == true ? Color.secondary : .orange)
            } else {
                Label("Disk reading unavailable", systemImage: "internaldrive").foregroundStyle(.secondary)
            }
            if !health.parallelsSession {
                Label("Parallels needs the Mini’s login session", systemImage: "person.crop.circle.badge.exclamationmark")
                    .foregroundStyle(.orange)
            }
            if health.overdue > 0 || health.cleanupFailed > 0 {
                Label("\(health.overdue) expired · \(health.cleanupFailed) cleanup failures", systemImage: "exclamationmark.circle")
                    .foregroundStyle(.orange)
            }
        }
        .font(.callout)
    }

    private func inspector(_ guest: LabSnapshot.Guest) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Lease").font(.headline)
            Text(title(guest.tenant, macOS: guest.macOS)).font(.title3.bold())
            LabeledContent("State", value: guestState(guest))
            if let stage = setupStage(guest) {
                setupStrip(stage, detailed: true)
            }
            if let check = guest.reportedCheck, let phase = check.phase {
                Divider()
                LabeledContent(phase == .running ? "Current check" : "Last check") {
                    Label(check.title, systemImage: phase.symbol)
                        .foregroundStyle(phase.tint)
                }
                LabeledContent("Check status", value: phase.title)
                if let confirmation = check.confirmation {
                    LabeledContent("Latest milestone", value: confirmation)
                    if let epoch = check.confirmedAt {
                        LabeledContent("Confirmed at") {
                            Text(Date(timeIntervalSince1970: epoch), format: .dateTime.hour().minute().second())
                        }
                    }
                }
                Divider()
            }
            if let lane = guest.lane { LabeledContent("Lane", value: lane == "unmanaged-ui" ? "Desktop testing" : "Managed testing") }
            LabeledContent("Requester", value: requesterName(guest.requester))
            if let expires = guest.expiresAt {
                LabeledContent("Expires") { Text(Date(timeIntervalSince1970: expires), style: .time) }
            }
            LabeledContent("Lease ID", value: guest.id).textSelection(.enabled)
            Button("Done") { inspectedGuest = nil }
                .keyboardShortcut(.cancelAction)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.callout)
        .padding(16)
    }

    private func title(_ tenant: String?, macOS: String?) -> String {
        let name = tenant == "keypath" ? "KeyPath" : tenant == "little-herd" ? "Little Herd" : tenant?.capitalized
        let title = [name, macOS.map { "macOS \($0)" }].compactMap { $0 }.joined(separator: " · ")
        return title.isEmpty ? "Lab guest" : title
    }

    private func setupStage(_ guest: LabSnapshot.Guest) -> Int? {
        guard guest.countsTowardCapacity else { return nil }
        switch guest.state {
        case "created", "provisioning": return 0
        case "settling": return 1
        case "ready": return 2
        default: return nil
        }
    }

    private func setupStrip(_ stage: Int, detailed: Bool) -> some View {
        let labels = ["Provision", "Verify", "Ready"]
        return HStack(spacing: 3) {
            ForEach(labels.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 4) {
                    Capsule()
                        .fill(index > stage ? Color.secondary.opacity(0.24) : index == 2 ? .green : .accentColor)
                        .frame(width: detailed ? nil : 14, height: 3)
                    if detailed {
                        Text(labels[index]).font(.caption2)
                            .foregroundStyle(index == stage ? Color.primary : .secondary)
                    }
                }
                .frame(maxWidth: detailed ? .infinity : nil, alignment: .leading)
            }
        }
        .accessibilityLabel("Guest setup")
        .accessibilityValue(Text(labels[stage]))
        .accessibilityElement(children: .ignore)
        .help("Guest setup: Provision, Verify, Ready")
    }

    private func guestState(_ guest: LabSnapshot.Guest) -> String {
        if guest.cleanupFailed { return "Cleanup needs attention" }
        if !guest.countsTowardCapacity, let expires = guest.expiresAt, expires <= Date.now.timeIntervalSince1970 {
            return "Expired · awaiting cleanup"
        }
        switch guest.state {
        case "created", "provisioning": return "Provisioning"
        case "settling": return "Waiting for the desktop"
        case "ready": return "Ready"
        case "provisioning-failed", "settling-failed", "verification-failed", "managed-policy-failed": return "Setup failed"
        case "destroyed": return "Cleaning up"
        default: return "State unavailable"
        }
    }

    private func tint(_ guest: LabSnapshot.Guest) -> Color {
        if guest.cleanupFailed || !guest.countsTowardCapacity || guest.state.hasSuffix("-failed") { return .orange }
        return guest.state == "ready" ? .green : .accentColor
    }

    private func requesterName(_ value: String?) -> String {
        switch value {
        case "codex": "Codex"
        case "claude": "Claude Code"
        case "manual": "Manual"
        default: "Unknown"
        }
    }

    @ViewBuilder
    private func requesterIcon(_ value: String?) -> some View {
        if value == "claude" || value == "codex" {
            AgentProviderIcon(provider: value == "claude" ? .claude : .codex, size: 16)
                .help(requesterName(value))
                .accessibilityLabel(Text(requesterName(value)))
        }
    }
}


struct LabCheckStatus: View {
    let check: LabSnapshot.Check

    var body: some View {
        if let phase = check.phase {
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: phase.symbol)
                    .foregroundStyle(phase.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(check.title).fontWeight(.semibold)
                    Text([phase.title, check.confirmation].compactMap { $0 }.joined(separator: " · "))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                }
            }
            .font(.caption)
            .accessibilityElement(children: .combine)
        }
    }
}
