import SwiftUI

/// One row of the ranked list, with its share of the machine already worked out.
struct LiveUseRow: Identifiable {
    let host: LiveWorkHost
    let use: MachineUse
    let session: MachineAgentSession?
    let title: String
    let subtitle: String?
    let project: String?
    /// Percent of the whole machine, by whatever the list is ranked on.
    let share: Double
    let cpuShare: Double

    var id: String { "\(host.rawValue):\(use.id)" }
    var bytes: Double { use.bytes }
}

/// What is using one machine, most first, in rows that add up to the total.
struct LiveUsage {
    enum Basis { case cpu, memory }

    let host: LiveWorkHost
    let basis: Basis
    let measuredAt: Date
    let shown: [LiveUseRow]
    let others: [LiveUseRow]
    /// Working sessions that cost next to nothing, so are not in `shown`.
    let quiet: [MachineAgentSession]

    static let limit = 5
    /// Below this share a row says nothing about why a machine is busy.
    static let floor = 2.0

    var total: Double { (shown + others).reduce(0) { $0 + $1.share } }
    var othersShare: Double { others.reduce(0) { $0 + $1.share } }
    var othersBytes: Double { others.reduce(0) { $0 + $1.bytes } }

    /// Memory decides the order only when the kernel says the machine is short
    /// of it. Otherwise a large idle browser would sit above the build that is
    /// making the machine slow.
    init?(
        host: LiveWorkHost, usage: MachineUsage?, cores: Int?, memoryBytes: Double?,
        pressure: MemoryPressureLevel?, sessions: [MachineAgentSession], guests: [LabSnapshot.Guest] = []
    ) {
        guard let usage, let cores, cores > 0 else { return nil }
        self.host = host
        measuredAt = usage.measuredAt
        let short = pressure == .warning || pressure == .critical
        let capacity = memoryBytes.flatMap { $0 > 0 ? $0 : nil }
        basis = short && capacity != nil ? .memory : .cpu
        let basis = basis

        // One conversation open in two windows is one thing to a person.
        var uses: [MachineUse] = []
        for use in usage.uses {
            if use.sessionID != nil, let index = uses.firstIndex(where: { $0.id == use.id }) {
                uses[index].cpuPercent += use.cpuPercent
                uses[index].bytes += use.bytes
            } else { uses.append(use) }
        }
        let machines = uses.filter { $0.kind == .vm && $0.detail != "claude" && $0.detail != "containers" }
        let active = guests.filter(\.countsTowardCapacity)
        // The lab and the process list share no identifier, so a guest is named
        // only when there is one of each.
        let guest = machines.count == 1 && active.count == 1 ? active[0] : nil

        var rows: [LiveUseRow] = []
        for use in uses {
            let session = use.sessionID.flatMap { id in sessions.first { $0.session.bareIdentifier == id } }
            let naming = Self.naming(use, session: session, guest: machines.first?.id == use.id ? guest : nil)
            let cpu = use.cpuPercent / Double(cores)
            let share = basis == .cpu ? cpu : use.bytes / (capacity ?? 1) * 100
            rows.append(LiveUseRow(
                host: host, use: use, session: session, title: naming.title, subtitle: naming.subtitle,
                project: naming.project, share: share, cpuShare: cpu
            ))
        }
        rows.sort { (a: LiveUseRow, b: LiveUseRow) in a.share == b.share ? a.id < b.id : a.share > b.share }

        let large = rows.filter { (row: LiveUseRow) in
            row.share >= Self.floor && row.use.kind != .rest && row.use.kind != .system
        }
        let shown = Array(large.prefix(Self.limit))
        let named = Set(shown.map { $0.id })
        self.shown = shown
        others = rows.filter { !named.contains($0.id) }
        let costly = Set(shown.compactMap { $0.session?.id })
        quiet = sessions.filter { $0.session.state == .active && !costly.contains($0.id) }
    }

    private static func naming(
        _ use: MachineUse, session: MachineAgentSession?, guest: LabSnapshot.Guest?
    ) -> (title: String, subtitle: String?, project: String?) {
        let mostly = use.mostly.map { "Mostly \($0)" }
        switch use.kind {
        case .claude:
            if let session { return (session.session.liveTitle, mostly, session.session.projectName) }
            let folder = use.directory.map { ($0 as NSString).lastPathComponent }
            return ("Claude Code", mostly ?? folder.map { "In \($0)" }, folder)
        case .codex: return ("Codex", mostly ?? "All its sessions together", nil)
        case .ci: return (use.detail.map { "\(LiveWork.projectTitle($0)) CI" } ?? "CI job", mostly, use.detail)
        case .vm:
            if let guest {
                let tenant = guest.tenant.map(LiveWork.projectTitle)
                return ("VM Lab", tenant.map { "\($0) guest" } ?? "Guest open", guest.tenant)
            }
            switch use.detail {
            case "claude": return ("Claude’s virtual machine", "Not VM Lab", nil)
            case "containers": return ("Container virtual machine", "Not VM Lab", nil)
            default: return ("Virtual machine", nil, nil)
            }
        case .app: return (use.name, mostly, nil)
        case .rest, .system: return (use.name, nil, nil)
        }
    }
}

extension LiveWork {
    nonisolated static func projectTitle(_ name: String) -> String {
        switch name.lowercased() {
        case "little-herd": "Little Herd"
        case "keypath": "KeyPath"
        case "typover": "Typover"
        default: name
        }
    }
}

extension Double {
    /// "24%" of a machine. Something that is there but rounds to nothing says so.
    var machineShare: String {
        if self > 0, self < 1 { return "<1%" }
        return (self / 100).formatted(.percent.precision(.fractionLength(0)))
    }

    var memorySize: String { Int64(self).formatted(.byteCount(style: .memory, allowedUnits: [.gb, .mb])) }
}

struct LiveUseIcon: View {
    let row: LiveUseRow
    var size: CGFloat = 18

    var body: some View {
        switch row.use.kind {
        case .claude: AgentProviderIcon(provider: .claude, size: size)
        case .codex: AgentProviderIcon(provider: .codex, size: size)
        case .vm: symbol("macwindow.on.rectangle")
        case .ci: symbol("checklist")
        case .app: symbol("app")
        case .rest, .system: symbol("gearshape")
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).foregroundStyle(.secondary).accessibilityHidden(true)
    }
}

/// Bar, share and memory in columns of one width, so they read down the list.
struct LiveUseFigures: View {
    let share: Double
    let bytes: Double
    let basis: LiveUsage.Basis

    var body: some View {
        HStack(spacing: 8) {
            Capsule().fill(.quaternary)
                .frame(width: 44, height: 5)
                .overlay(alignment: .leading) {
                    Capsule().fill(.tint).frame(width: max(2, 44 * min(share, 100) / 100), height: 5)
                }
                .accessibilityHidden(true)
            Text(share.machineShare).frame(width: 38, alignment: .trailing)
                .accessibilityLabel("\(share.machineShare) of \(basis == .cpu ? "CPU" : "memory")")
            Text(bytes > 0 ? bytes.memorySize : "").foregroundStyle(.secondary).frame(width: 62, alignment: .trailing)
        }
        .font(.callout.monospacedDigit())
        .lineLimit(1)
        .fixedSize()
    }
}

struct LiveUseRowView: View {
    let row: LiveUseRow
    let basis: LiveUsage.Basis

    var body: some View {
        HStack(spacing: 8) {
            LiveUseIcon(row: row).frame(width: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.title).lineLimit(1)
                if let subtitle = row.subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            LiveUseFigures(share: row.share, bytes: row.bytes, basis: basis)
        }
        .padding(.vertical, 3)
        .help(row.session?.session.statusLine ?? row.subtitle ?? row.title)
        .accessibilityElement(children: .combine)
    }
}

/// The part of the inspector that says what a row costs.
struct LiveUseDetail: View {
    let row: LiveUseRow
    let startedBy: String?

    var body: some View {
        LabeledContent("CPU", value: "\(row.cpuShare.machineShare) of \(row.host.name)")
        if row.bytes > 0 { LabeledContent("Memory", value: row.bytes.memorySize) }
        if let busiest = row.use.mostly { LabeledContent("Busiest program", value: busiest) }
        if let startedBy { LabeledContent("Started by", value: startedBy) }
    }
}
