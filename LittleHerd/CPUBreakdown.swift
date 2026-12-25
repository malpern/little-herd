import Foundation

/// Everything one machine spent its processor on, biggest first, adding up to
/// what the machine itself said it was doing.
///
/// The CPU page used to list processes from `ps`, twenty at most. On a Mac
/// building software most of the work is programs that live for a fraction of
/// a second and the kernel starting them, so a machine at 100% showed a list
/// that came to a third of that, and nothing said where the rest had gone.
struct CPUBreakdown {
    struct Row: Identifiable {
        let id: String
        let title: String
        let subtitle: String?
        /// Said on hover. The two remainders need a sentence, and a row has no
        /// room for one.
        var explanation: String?
        /// Percent of the whole machine.
        let share: Double
        let cores: Double
        let provider: AgentTaskProvider?
        let symbolName: String
    }

    let rows: [Row]
    let measuredAt: Date
    var total: Double { rows.reduce(0) { $0 + $1.share } }

    /// Above the list, so nobody scrolls to learn why it differs from the figure
    /// beside the chart. That one moves every few seconds and this list every
    /// thirty, so they rarely agree. Each says when it is from.
    var caption: String {
        "\(total.machineShare) at \(measuredAt.formatted(.dateTime.hour().minute().second())), made up of:"
    }

    static func now(_ percent: Double) -> String { "\(percent.machineShare) now" }

    /// A row under this share of the machine is folded into the small ones.
    static let floor = 1.0

    /// Nil when the machine sent no such reading, or never said how many cores
    /// it has, which is not the same as a machine doing nothing.
    init?(usage: MachineUsage?, cores: Int?, sessions: [AgentSession]) {
        guard let usage, let cores, cores > 0 else { return nil }
        measuredAt = usage.measuredAt

        var named: [Row] = [], small = 0.0, unseen: MachineUse?
        for use in usage.byConversation {
            let share = use.cpuPercent / Double(cores)
            if use.kind == .system { unseen = use; continue }
            if use.kind == .rest || share < Self.floor { small += use.cpuPercent; continue }
            let naming = LiveUsage.naming(use)
            let session = use.sessionID.flatMap { id in
                sessions.first { $0.provider == .claude && $0.bareIdentifier == id }
            }
            named.append(Row(
                id: use.id, title: session?.liveTitle ?? naming.title, subtitle: naming.subtitle,
                share: share, cores: use.cpuPercent / 100,
                provider: use.kind == .claude ? .claude : use.kind == .codex ? .codex : nil,
                symbolName: use.symbolName
            ))
        }
        named.sort { $0.share == $1.share ? $0.id < $1.id : $0.share > $1.share }

        // The two that are not one thing go last, whatever they come to.
        func remainder(_ id: String, _ title: String, _ percent: Double, _ explanation: String) -> [Row] {
            guard percent / Double(cores) >= 0.05 else { return [] }
            return [Row(id: id, title: title, subtitle: nil, explanation: explanation, share: percent / Double(cores),
                        cores: percent / 100, provider: nil, symbolName: "gearshape")]
        }
        rows = named
            + remainder("rest", "Small processes", small, "Programs that each use under 1% of this machine.")
            + remainder("system", unseen?.name ?? "", unseen?.cpuPercent ?? 0,
                        "The system itself, and programs that started and finished too quickly to name.")
    }
}
