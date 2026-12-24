import SwiftUI

/// One row of a machine's list, with its share of the machine already worked out.
struct LiveUseRow: Identifiable {
    let host: LiveWorkHost
    /// Nil for work that is known to be there and could not be measured.
    let use: MachineUse?
    var session: MachineAgentSession?
    var guest: LabSnapshot.Guest?
    let title: String
    let subtitle: String?
    var project: String?
    /// Percent of the whole machine, by whatever the list is ranked on.
    let share: Double?
    let cpuShare: Double

    /// The work's own identity where it has one, so a row a person has selected
    /// survives a sample in which its process was not found.
    var id: String {
        "\(host.rawValue):\(session?.id ?? guest.map { "lab:\($0.id)" } ?? use?.id ?? title)"
    }
    var bytes: Double { use?.bytes ?? 0 }
}

/// One machine's agents and lab guests, and everything else it is doing.
///
/// The agents are the subject. The rest is kept, because a machine can be busy
/// for a reason that is not an agent, and the two add up to its own figure.
struct LiveUsage {
    enum Basis { case cpu, memory }

    let host: LiveWorkHost
    let basis: Basis
    let measuredAt: Date?
    /// Memory every program holds, which can be more than there is.
    let held: Double
    let capacity: Double?
    /// Every working agent and open lab guest, however little it uses.
    let work: [LiveUseRow]
    let others: [LiveUseRow]

    /// Below this share a row's place says nothing, so it is held by name.
    static let floor = 2.0

    var all: [LiveUseRow] { work + others }
    var total: Double { Self.sum(all) }
    var othersShare: Double { Self.sum(others) }
    var othersBytes: Double { others.reduce(0) { $0 + $1.bytes } }

    private static func sum(_ rows: [LiveUseRow]) -> Double { rows.reduce(0) { $0 + ($1.share ?? 0) } }

    /// Memory decides the order only when the kernel says the machine is short
    /// of it. Otherwise a large idle agent would sit above the one whose build
    /// is making the machine slow.
    init(
        host: LiveWorkHost, usage: MachineUsage?, cores: Int?, memoryBytes: Double?,
        pressure: MemoryPressureLevel?, sessions: [MachineAgentSession], guests: [LabSnapshot.Guest] = []
    ) {
        self.host = host
        let cores = Double(max(cores ?? 0, 0))
        let usage = cores > 0 ? usage : nil
        measuredAt = usage?.measuredAt
        let short = pressure == .warning || pressure == .critical
        let capacity = memoryBytes.flatMap { $0 > 0 ? $0 : nil }
        let basis: Basis = short && capacity != nil ? .memory : .cpu
        self.basis = basis

        // One conversation open in two windows is one thing to a person.
        var uses: [MachineUse] = []
        for use in usage?.uses ?? [] {
            if use.sessionID != nil, let index = uses.firstIndex(where: { $0.id == use.id }) {
                uses[index].cpuPercent += use.cpuPercent
                uses[index].bytes += use.bytes
            } else { uses.append(use) }
        }

        // Programs hold more than the machine has once the system compresses
        // and swaps, so a share is of whichever is larger.
        let held = uses.reduce(0) { $0 + $1.bytes }
        self.held = held
        self.capacity = capacity
        let memory = max(held, capacity ?? 1)

        func cpu(_ use: MachineUse?) -> Double { use.map { $0.cpuPercent / cores } ?? 0 }
        func share(_ use: MachineUse?) -> Double? {
            guard let use else { return nil }
            return basis == .cpu ? cpu(use) : use.bytes / memory * 100
        }
        func row(_ use: MachineUse) -> LiveUseRow {
            let naming = Self.naming(use)
            return LiveUseRow(host: host, use: use, title: naming.title, subtitle: naming.subtitle,
                              share: share(use), cpuShare: cpu(use))
        }

        var work: [LiveUseRow] = [], taken: Set<String> = []

        for session in sessions where session.session.provider == .claude {
            let use = uses.first { $0.sessionID == session.session.bareIdentifier }
            let costly = (share(use) ?? 0) >= Self.floor
            guard session.session.state == .active || costly else { continue }
            if let use { taken.insert(use.id) }
            work.append(LiveUseRow(
                host: host, use: use, session: session, title: session.session.liveTitle,
                subtitle: Self.subtitle(session.session, mostly: costly ? use?.mostly : nil),
                project: session.session.projectName, share: share(use), cpuShare: cpu(use)
            ))
        }

        // Codex runs its sessions in shared processes, so they share a row too.
        let threads = sessions.filter { $0.session.provider == .codex && $0.session.state == .active }
        let codex = uses.first { $0.kind == .codex }
        if !threads.isEmpty || (share(codex) ?? 0) >= Self.floor {
            if let codex { taken.insert(codex.id) }
            let one = threads.count == 1 ? threads[0] : nil
            let subtitle = threads.count > 1
                ? "\(threads.count) sessions · \(threads.map(\.session.liveTitle).joined(separator: ", "))"
                : one.flatMap { Self.subtitle($0.session, mostly: codex?.mostly) } ?? codex?.mostly.map { "Mostly \($0)" }
            work.append(LiveUseRow(
                host: host, use: codex, session: one,
                title: one?.session.liveTitle ?? "Codex", subtitle: subtitle, project: one?.session.projectName,
                share: share(codex), cpuShare: cpu(codex)
            ))
        }

        // An agent no session explains is still an agent, once it costs something.
        for use in uses where use.kind == .claude && !taken.contains(use.id) && (share(use) ?? 0) >= Self.floor {
            taken.insert(use.id)
            work.append(row(use))
        }

        // The lab and the process list share no identifier, so a guest is given
        // a figure only when there is one of each and it can be no other.
        let open = guests.filter(\.countsTowardCapacity)
        let machines = uses.filter { $0.kind == .vm && $0.detail != "claude" && $0.detail != "containers" }
        let match = open.count == 1 && machines.count == 1 ? machines[0] : nil
        if let match { taken.insert(match.id) }
        for guest in open {
            let tenant = guest.tenant.map(LiveWork.projectTitle)
            let state = guest.stateTitle(at: (usage?.measuredAt ?? .now).timeIntervalSince1970)
            work.append(LiveUseRow(
                host: host, use: match, guest: guest, title: tenant.map { "VM Lab · \($0)" } ?? "VM Lab",
                subtitle: [guest.macOS.map { "macOS \($0)" }, state].compactMap { $0 }.joined(separator: " · "),
                project: guest.tenant, share: share(match), cpuShare: cpu(match)
            ))
        }

        // Ranked by cost while cost means something. Under the floor the order
        // would change at every sample for no reason, so names hold it still.
        self.work = work.sorted { (a: LiveUseRow, b: LiveUseRow) in
            let left = (a.share ?? 0) >= Self.floor ? a.share ?? 0 : 0
            let right = (b.share ?? 0) >= Self.floor ? b.share ?? 0 : 0
            if left != right { return left > right }
            let order = a.title.localizedStandardCompare(b.title)
            return order == .orderedSame ? a.id < b.id : order == .orderedAscending
        }
        let rest = uses.filter { !taken.contains($0.id) }.map(row)
        others = rest.sorted { (a: LiveUseRow, b: LiveUseRow) in
            let left = a.share ?? 0, right = b.share ?? 0
            return left == right ? a.id < b.id : left > right
        }
    }

    private static func subtitle(_ session: AgentSession, mostly: String?) -> String? {
        let parts: [String?] = [
            session.projectName == session.liveTitle ? nil : session.namedProject,
            session.helpers > 0 ? "\(session.helpers) \(session.helpers == 1 ? "helper" : "helpers")" : nil,
            mostly.map { "Mostly \($0)" },
        ]
        let line = parts.compactMap { $0 }.joined(separator: " · ")
        return line.isEmpty ? nil : line
    }

    private static func naming(_ use: MachineUse) -> (title: String, subtitle: String?) {
        let mostly = use.mostly.map { "Mostly \($0)" }
        switch use.kind {
        case .claude:
            let folder = use.directory.map { ($0 as NSString).lastPathComponent }
            return ("Claude Code", mostly ?? folder.map { "In \($0)" })
        case .codex: return ("Codex", mostly)
        case .ci: return (use.detail.map { "\(LiveWork.projectTitle($0)) CI" } ?? "CI job", mostly)
        case .vm:
            switch use.detail {
            case "claude": return ("Claude’s virtual machine", nil)
            case "containers": return ("Container virtual machine", nil)
            default: return ("Virtual machine", nil)
            }
        case .app:
            // An app's busiest program is one of its own helpers.
            return (plainName(use.name), nil)
        case .rest, .system: return (use.name, nil)
        }
    }
}

extension LiveUsage {
    /// What the system's own programs do, for the few that turn up at the top.
    /// The kernel keeps sixteen characters of a name, so some are cut short.
    nonisolated static func plainName(_ program: String) -> String {
        let name = program.lowercased()
        return switch true {
        case name == "mds", name.hasPrefix("mds_"), name.hasPrefix("mdworker"): "Spotlight indexing"
        case name == "windowserver": "Screen drawing"
        case name.hasPrefix("screensharinga"), name == "screensharingd": "Screen sharing to another device"
        case name == "backupd": "Time Machine"
        case name == "coreaudiod": "Sound"
        case name.hasPrefix("com.apple.webkit"): "Web pages in apps"
        default: program
        }
    }
}

extension AgentSession {
    /// Nil for a folder the desktop app named itself, which identifies nothing.
    var namedProject: String? { projectName.hasPrefix("Scratch 20") ? nil : projectName }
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

    var memorySize: String {
        let gigabytes = self / 1_073_741_824
        return gigabytes >= 0.95
            ? "\(gigabytes.formatted(.number.precision(.fractionLength(1)))) GB"
            : "\((self / 1_048_576).formatted(.number.precision(.fractionLength(0)))) MB"
    }
}

struct LiveUseIcon: View {
    let row: LiveUseRow
    var size: CGFloat = 18

    var body: some View {
        if let session = row.session {
            AgentProviderIcon(provider: session.session.provider, size: size)
        } else if row.guest != nil {
            symbol("macwindow.on.rectangle").foregroundStyle(.tint)
        } else {
            switch row.use?.kind {
            case .claude: AgentProviderIcon(provider: .claude, size: size)
            case .codex, nil: AgentProviderIcon(provider: .codex, size: size)
            case .vm: symbol("macwindow.on.rectangle").foregroundStyle(.secondary)
            case .ci: symbol("checklist").foregroundStyle(.secondary)
            case .app: symbol(appSymbol).foregroundStyle(.secondary)
            case .rest, .system: symbol("gearshape").foregroundStyle(.secondary)
            }
        }
    }

    private var appSymbol: String {
        switch row.title {
        case "Spotlight indexing": "magnifyingglass"
        case "Screen drawing": "display"
        case "Screen sharing to another device": "rectangle.on.rectangle"
        case "Time Machine": "clock.arrow.circlepath"
        case "Sound": "speaker.wave.2"
        default: "macwindow"
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).accessibilityHidden(true)
    }
}

/// Bar, share and memory in columns of one width, so they read down the list.
struct LiveUseFigures: View {
    let share: Double?
    let bytes: Double
    let basis: LiveUsage.Basis
    /// Agents and lab guests carry the accent colour. What is behind the
    /// disclosure stays grey.
    var isWork = true

    var body: some View {
        HStack(spacing: 8) {
            Capsule().fill(.quaternary)
                .frame(width: 44, height: 5)
                .overlay(alignment: .leading) {
                    if let share {
                        Capsule().fill(isWork ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                            .frame(width: max(2, 44 * min(share, 100) / 100), height: 5)
                    }
                }
                .accessibilityHidden(true)
            Text(share?.machineShare ?? "—").frame(width: 38, alignment: .trailing)
                .accessibilityLabel(share.map { "\($0.machineShare) of \(basis == .cpu ? "CPU" : "memory")" } ?? "Not measured")
            Text(bytes > 0 ? bytes.memorySize : "").foregroundStyle(.secondary).frame(width: 58, alignment: .trailing)
        }
        .font(.callout.monospacedDigit())
        .lineLimit(1)
        .fixedSize()
    }
}

struct LiveUseRowView: View {
    let row: LiveUseRow
    let basis: LiveUsage.Basis
    var isWork = true

    var body: some View {
        HStack(spacing: 8) {
            LiveUseIcon(row: row, size: isWork ? 20 : 16).frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.title).fontWeight(isWork ? .medium : .regular).lineLimit(1)
                if let subtitle = row.subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            LiveUseFigures(share: row.share, bytes: row.bytes, basis: basis, isWork: isWork)
        }
        .padding(.vertical, isWork ? 4 : 1)
        .help(row.session?.session.statusLine ?? row.subtitle ?? row.title)
        .accessibilityElement(children: .combine)
    }
}

/// The part of the inspector that says what a row costs.
struct LiveUseDetail: View {
    let row: LiveUseRow
    let startedBy: String?

    var body: some View {
        if let use = row.use {
            LabeledContent("CPU", value: "\(row.cpuShare.machineShare) of \(row.host.name)")
            if use.bytes > 0 { LabeledContent("Memory", value: use.bytes.memorySize) }
            if use.kind == .app, row.title != use.name { LabeledContent("Program", value: use.name) }
            if let busiest = use.mostly { LabeledContent("Busiest program", value: busiest) }
            if let startedBy { LabeledContent("Started by", value: startedBy) }
        } else {
            Text("Its share could not be measured.").foregroundStyle(.secondary)
        }
    }
}
