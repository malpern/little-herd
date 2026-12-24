import SwiftUI

/// Live: how busy each machine is, why, and what can be done about it.
///
/// It says as little as is true. A quiet herd is one sentence and three calm
/// machines; what each of them is running is a click away on its card.
struct LiveNowView: View {
    let machines: [MachineMonitorModel]
    let events: [LiveWork.Event]
    let sampledAt: Double?
    let feedPaused: Bool
    var labGuests: [LabSnapshot.Guest] = []
    /// A check that has just started on another machine.
    var arrival: LiveWork.Event?
    let transfers: TransferCoordinator?
    let move: (AgentSession, MachineID, MachineID) -> Void
    let openCheck: (String?) -> Void
    let openLab: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(LittleHerdPreferences.requiresDestinationApprovalKey) private var requiresApproval = false
    @Namespace private var space
    @State private var opened: LiveWorkHost?
    @State private var wasBusy: Set<LiveWorkHost> = []
    @State private var choice: LiveChoice?
    @State private var revealed = 0
    @State private var landed = false
    @State private var shownChoices: [String: Double] = [:]

    // MARK: - Reading the machines

    private func accounts(_ host: LiveWorkHost) -> [MachineMonitorModel] {
        machines.filter { LiveWorkHost(configuration: $0.configuration) == host }
    }

    /// One Mac can be watched through two accounts. Its freshest reading speaks for it.
    private func machine(_ host: LiveWorkHost) -> MachineMonitorModel? {
        let accounts = accounts(host)
        return accounts.filter { $0.state == .live }.max {
            ($0.lastUpdated ?? .distantPast) < ($1.lastUpdated ?? .distantPast)
        } ?? accounts.first
    }

    private func sessions(_ host: LiveWorkHost) -> [MachineAgentSession] {
        accounts(host).filter { $0.state == .live }.flatMap { machine in
            machine.agentSessions.map {
                MachineAgentSession(machine: machine.machine, session: $0,
                                    machineName: host.name, machineSymbolName: machine.symbolName)
            }
        }
    }

    /// The freshest account answers for the machine, because the process list is
    /// the whole machine's whoever asks. Only the account that owns a session
    /// can say which process it is, so the others lend what they know.
    private func usage(_ host: LiveWorkHost) -> LiveUsage? {
        guard let machine = machine(host), machine.state == .live else { return nil }
        let known = accounts(host).compactMap(\.usage).flatMap(\.uses).filter { $0.sessionID != nil }
        let measured = machine.usage.map { usage in
            MachineUsage(uses: usage.uses.map { use in
                guard use.kind == .claude, use.sessionID == nil,
                      let match = known.first(where: { $0.pid == use.pid }) else { return use }
                var use = use
                use.sessionID = match.sessionID
                return use
            }, measuredAt: usage.measuredAt)
        }
        return LiveUsage(
            host: host, usage: measured, cores: machine.coreCount,
            memoryBytes: machine.memory.capacity, pressure: machine.memoryPressure,
            sessions: sessions(host), guests: host == .mini ? labGuests : []
        )
    }

    private func percent(_ host: LiveWorkHost) -> Double? {
        guard let machine = machine(host), machine.state == .live else { return nil }
        return machine.cpu.value.flatMap { $0.isFinite ? min(max($0, 0), 100) : nil }
    }

    private func load(_ host: LiveWorkHost) -> LiveLoad {
        guard let machine = machine(host), machine.state == .live else { return .unknown }
        return LiveLoad.reading(percent: percent(host), pressure: machine.memoryPressure, wasBusy: wasBusy.contains(host))
    }

    private var now: LiveNow {
        LiveNow(machines: LiveWorkHost.allCases.map { host in
            LiveNow.Machine(host: host, percent: percent(host), load: load(host),
                            isOffline: machine(host)?.state == .offline, usage: usage(host))
        })
    }

    private var awaitsReadings: Bool {
        !machines.contains { $0.state == .live }
            && machines.contains { $0.state != .live && $0.state != .offline }
    }

    private var transfer: (transfer: Transfer, phase: TransferPhase)? {
        guard let transfers else { return nil }
        return transfers.order.lazy.compactMap { item in transfers.phase(for: item).map { (item, $0) } }.first
    }

    private func host(_ id: MachineID) -> LiveWorkHost? {
        machines.first { $0.machine == id }.flatMap { LiveWorkHost(configuration: $0.configuration) }
    }

    // MARK: - The page

    var body: some View {
        let now = now
        Group {
            if awaitsReadings {
                // Quiet is a claim about the machines. Wait until they answer.
                ProgressView("Reading the machines…").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        heading(now)
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(now.machines) { card($0) }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        if let transfer { LiveMoveProgress(transfer: transfer.transfer, phase: transfer.phase,
                                                           name: { host($0)?.name ?? $0.rawValue.capitalized },
                                                           stop: { transfers?.cancel(transfer.transfer) },
                                                           dismiss: { transfers?.dismiss(transfer.transfer) }) }
                        reasons(now)
                        tasks
                        if let opened, let machine = now.machines.first(where: { $0.host == opened }) { everything(machine) }
                    }
                    .padding(24)
                    .frame(maxWidth: 760)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .onChange(of: LiveWorkHost.allCases.filter { load($0) == .busy }, initial: true) { _, busy in
            wasBusy = Set(busy)
        }
        .task(id: sampledAt) { await consider() }
        .onChange(of: arrival?.id) {
            landed = reduceMotion
            guard arrival != nil, !reduceMotion else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(700))
                withAnimation(.smooth(duration: 0.6)) { landed = true }
            }
        }
    }

    private func heading(_ now: LiveNow) -> some View {
        let words: (String, String) = if let transfer {
            LiveMoveProgress.heading(transfer.transfer, transfer.phase) { host($0)?.name ?? $0.rawValue.capitalized }
        } else if let arrival, let there = arrival.executionHost {
            ("\(arrival.title)’s check is now on \(there.name)",
             "It was sent from \(LiveWorkHost(rawValue: arrival.source)?.name ?? arrival.source.capitalized), and \(there.name) has started it.")
        } else if let choice {
            revealed > choice.order.count ? (choice.answer, choice.consequence)
                : (choice.headline, "Little Herd is comparing the machines.")
        } else {
            (now.headline, now.explanation)
        }
        return VStack(alignment: .leading, spacing: 4) {
            Text(words.0).font(.title.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            Text(words.1).font(.title3).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        // Two lines are always kept, so the machines stay where they are
        // while the words above them change.
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .topLeading)
        .contentTransition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits([.isHeader, .updatesFrequently])
    }

    private func card(_ machine: LiveNow.Machine) -> some View {
        let isOpen = opened == machine.host
        let verdict = verdict(for: machine.host)
        return Button {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { opened = isOpen ? nil : machine.host }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    MachineAvatarView(avatar: self.machine(machine.host)?.avatar ?? machine.host.avatar, size: 44)
                        .opacity(machine.load == .unknown ? 0.5 : 1)
                    Text(machine.host.name).font(.headline)
                    Spacer(minLength: 0)
                    Text(machine.percent.map(\.machineShare) ?? "—")
                        .font(.title3.monospacedDigit()).foregroundStyle(.secondary)
                }
                Capsule().fill(.quaternary).frame(height: 6)
                    .overlay(alignment: .leading) {
                        GeometryReader { space in
                            Capsule().fill(tint(machine))
                                .frame(width: max(machine.percent == nil ? 0 : 4, space.size.width * (machine.percent ?? 0) / 100))
                        }
                    }
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if let verdict {
                        Image(systemName: verdict.isPick ? "checkmark.circle.fill" : "xmark.circle")
                            .foregroundStyle(verdict.isPick ? Color.green : .secondary)
                    }
                    Text(verdict?.reason ?? (isWeighing ? "Checking…" : machine.phrase))
                        .foregroundStyle(machine.load.isTrouble && choice == nil ? Color.primary : .secondary)
                }
                .font(.callout)
                .lineLimit(2, reservesSpace: true)
                if showsTokens {
                    // Every card keeps the space, so a task changes places
                    // without the machines changing size.
                    ZStack {
                        Color.clear
                        if let token, token.host == machine.host { tokenView(token) }
                    }
                    .frame(height: 28)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(verdict?.isPick == true ? AnyShapeStyle(Color.green) : isOpen ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary),
                                  lineWidth: verdict?.isPick == true || isOpen ? 1.5 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .help(isOpen ? "Hide what \(machine.host.name) is running" : "Show what \(machine.host.name) is running")
        .accessibilityLabel(machine.host.name)
        .accessibilityValue("\(machine.percent.map { "\($0.machineShare) CPU, " } ?? "")\(verdict?.reason ?? machine.phrase)")
        .accessibilityHint(isOpen ? "Hides what it is doing" : "Shows what it is doing")
    }

    private func tint(_ machine: LiveNow.Machine) -> Color {
        switch machine.load {
        case .busy: .red
        case .shortOfMemory: .orange
        case .room: .yellow
        case .quiet: .green
        case .unknown: .secondary
        }
    }

    // MARK: - Why

    @ViewBuilder
    private func reasons(_ now: LiveNow) -> some View {
        ForEach(now.troubled) { machine in
            let causes = machine.causes
            if !causes.isEmpty {
                LivePanel {
                    ForEach(Array(causes.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { Divider() }
                        LiveCauseRow(row: row, basis: machine.usage?.basis ?? .cpu, action: action(for: row, in: now))
                    }
                }
            }
        }
    }

    private func action(for row: LiveUseRow, in now: LiveNow) -> LiveCauseRow.Action? {
        if row.guest != nil { return .lab(openLab) }
        guard let session = row.session, transfers != nil else { return nil }
        let herd = machines.map(\.destinationAccount)
        let candidates = machines.compactMap { machine -> LiveMoveOption.Candidate? in
            guard machine.state == .live, let host = LiveWorkHost(configuration: machine.configuration) else { return nil }
            return .init(host: host, machine: machine.machine, load: now.machines.first { $0.host == host }?.load ?? .unknown)
        }
        return .move(
            refusal: LiveMoveOption.refusal(for: session, herd: herd),
            options: LiveMoveOption.options(for: row, candidates: candidates, herd: herd, requiresApproval: requiresApproval)
        ) { destination in move(session.session, session.machine, destination) }
    }

    // MARK: - Checks and lab guests

    /// Work that has a beginning and an end, shown only while there is some.
    @ViewBuilder
    private var tasks: some View {
        let checks = LiveWorkRowModel.checks(in: events, sampledAt: sampledAt)
        let guests = labGuests.filter(\.countsTowardCapacity)
        if !checks.isEmpty || !guests.isEmpty {
            LivePanel {
                ForEach(checks) { row in
                    if row.id != checks.first?.id { Divider() }
                    LiveTaskRow(icon: { LiveProjectIcon(project: row.project, size: 20) }, title: row.title,
                                detail: row.status, isTrouble: row.tone == .attention,
                                button: row.needsApproval ? "Review…" : "Show") { openCheck(row.job) }
                        .help(row.context ?? row.title)
                }
                ForEach(guests) { guest in
                    if !checks.isEmpty || guest.id != guests.first?.id { Divider() }
                    LiveTaskRow(icon: { Image(systemName: "macwindow.on.rectangle").foregroundStyle(.tint) },
                                title: guest.tenant.map { "VM Lab · \(LiveWork.projectTitle($0))" } ?? "VM Lab",
                                detail: [guest.macOS.map { "macOS \($0) on Mini" }, guest.stateTitle(at: Date.now.timeIntervalSince1970)]
                                    .compactMap { $0 }.joined(separator: " · "),
                                isTrouble: guest.cleanupFailed, button: "Show", action: openLab)
                }
            }
        }
    }

    // MARK: - Everything, when asked

    private func everything(_ machine: LiveNow.Machine) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(machine.causes.isEmpty ? "Running on \(machine.host.name)" : "Also running on \(machine.host.name)").font(.headline)
                Spacer()
                Button("Done") { opened = nil }.buttonStyle(.link).accessibilityLabel("Close \(machine.host.name)’s list")
            }
            LivePanel {
                if let usage = machine.usage, usage.measuredAt != nil {
                    let rest = usage.others.filter { row in !machine.causes.contains { $0.id == row.id } }
                    let others = rest.prefix(8)
                    if usage.work.isEmpty { Text("No agents are working here.").foregroundStyle(.secondary) }
                    ForEach(usage.work.filter { row in !machine.causes.contains { $0.id == row.id } }) { row in
                        LiveCauseRow(row: row, basis: usage.basis, action: action(for: row, in: now), isCompact: true)
                    }
                    if !others.isEmpty { Divider() }
                    ForEach(others) { row in
                        LiveUseRowView(row: row, basis: usage.basis, isWork: false)
                    }
                    if rest.count > 8 {
                        let tail = rest.dropFirst(8)
                        HStack {
                            Text("\(tail.count) more").foregroundStyle(.secondary).padding(.leading, 30)
                            Spacer()
                            LiveUseFigures(share: tail.reduce(0) { $0 + ($1.share ?? 0) },
                                           bytes: tail.reduce(0) { $0 + $1.bytes }, basis: usage.basis, isWork: false)
                        }
                    }
                } else {
                    Text(machine.isOffline ? "\(machine.host.name) isn’t answering." : "Waiting for a reading.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .transition(.opacity)
    }

    // MARK: - Watching it choose

    private var isWeighing: Bool { choice != nil && transfer == nil && arrival == nil }

    private func verdict(for host: LiveWorkHost) -> LiveChoice.Verdict? {
        guard isWeighing, let choice, let place = choice.order.firstIndex(of: host), place < revealed else { return nil }
        return choice.verdicts[host]
    }

    /// Plays a decision back slowly enough to follow. The planner itself takes a
    /// fraction of a second, so this is its real answer and its real reasons at
    /// a person's speed, not a wait invented for show.
    private func consider() async {
        guard choice == nil, transfer == nil, arrival == nil, !feedPaused,
              let next = LiveChoice.next(in: events, now: Date.now.timeIntervalSince1970, shown: shownChoices)
        else { return }
        shownChoices[next.repeats] = Date.now.timeIntervalSince1970
        // Not tied to this task, which ends at the next sample.
        Task {
            let motion: Animation? = reduceMotion ? nil : .smooth(duration: 0.45)
            revealed = reduceMotion ? next.order.count + 1 : 0
            withAnimation(motion) { choice = next }
            if !reduceMotion {
                for step in 1 ... next.order.count + 1 {
                    try? await Task.sleep(for: .milliseconds(step == next.order.count + 1 ? 350 : 900))
                    withAnimation(motion) { revealed = step }
                }
            }
            try? await Task.sleep(for: .seconds(7))
            withAnimation(motion) { choice = nil }
        }
    }

    // MARK: - The task itself, on the machine that has it

    private struct Token {
        let id, title: String
        let host: LiveWorkHost
        /// A suggestion is outlined. Only work that has gone is solid.
        let isSolid: Bool
    }

    private var showsTokens: Bool { transfer != nil || arrival != nil || choice != nil }

    private var token: Token? {
        if let transfer {
            let id = transfer.phase.hasLeft ? transfer.transfer.destination : transfer.transfer.origin
            return host(id).map { Token(id: transfer.transfer.branch, title: transfer.transfer.title, host: $0, isSolid: true) }
        }
        if let arrival, let there = arrival.executionHost {
            let place = landed ? there : LiveWorkHost(rawValue: arrival.source) ?? there
            return Token(id: arrival.id, title: arrival.boardCheckTitle, host: place, isSolid: true)
        }
        guard let choice else { return nil }
        let decided = revealed > choice.order.count
        return Token(id: choice.id, title: "\(choice.project) check", host: decided ? choice.pick ?? choice.source : choice.source, isSolid: false)
    }

    private func tokenView(_ token: Token) -> some View {
        Text(token.title)
            .font(.caption.weight(.medium)).lineLimit(1)
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background { Capsule().fill(Color.accentColor.opacity(token.isSolid ? 0.25 : 0.08)) }
            .overlay {
                Capsule().strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 1, dash: token.isSolid ? [] : [3, 3]))
            }
            .matchedGeometryEffect(id: token.id, in: space)
            .accessibilityHidden(true)
    }
}

/// A quiet box around rows that belong together.
struct LivePanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// One thing that explains a busy machine, with what can be done about it.
struct LiveCauseRow: View {
    enum Action {
        case lab(() -> Void)
        case move(refusal: String?, options: [LiveMoveOption], start: (MachineID) -> Void)
    }

    let row: LiveUseRow
    let basis: LiveUsage.Basis
    let action: Action?
    var isCompact = false
    @State private var showsDetail = false
    @State private var showsMove = false

    var body: some View {
        HStack(spacing: 10) {
            Button { showsDetail = true } label: {
                HStack(spacing: 10) {
                    LiveUseIcon(row: row, size: isCompact ? 18 : 24).frame(width: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title).fontWeight(.medium).lineLimit(1)
                        Text(detail).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Show details")
            .popover(isPresented: $showsDetail, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 14) {
                    if let session = row.session {
                        LiveSessionDetail(row: session, use: row)
                    } else {
                        LiveUseOnlyDetail(row: row)
                    }
                }
                .padding(16).frame(width: 300)
            }
            switch action {
            case .lab(let open): Button("Show", action: open).accessibilityLabel("Show \(row.title)")
            case .move(let refusal, let options, let start):
                Button("Move…") { showsMove = true }
                    .accessibilityLabel("Move \(row.title)")
                    .popover(isPresented: $showsMove, arrowEdge: .bottom) {
                        LiveMovePopover(row: row, refusal: refusal, options: options) { showsMove = false; start($0) }
                    }
            case nil: EmptyView()
            }
        }
    }

    private var detail: String {
        let cost = basis == .memory ? "\(row.bytes.memorySize) of \(row.host.name)’s memory"
            : row.share.map { "\($0.machineShare) of \(row.host.name)" } ?? "Not measured"
        let doing = row.activity.map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? (row.guest == nil ? nil : row.subtitle)
        return [cost, doing].compactMap { $0 }.joined(separator: " · ")
    }
}

struct LiveMovePopover: View {
    let row: LiveUseRow
    let refusal: String?
    let options: [LiveMoveOption]
    let start: (MachineID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Move “\(row.title)”").font(.headline).lineLimit(2)
            if let refusal {
                Text(refusal).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(options) { option in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: option.fit == .ready ? "checkmark.circle.fill" : option.fit == .needsSetup ? "wrench.and.screwdriver" : "xmark.circle")
                            .foregroundStyle(option.fit == .ready ? Color.green : .secondary)
                            .frame(width: 18)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(option.host.name)
                            Text(option.reason).font(.callout).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 12)
                        if let machine = option.machine, option.fit != .no {
                            Button(option.fit == .ready ? "Move" : "Set Up and Move") { start(machine) }
                                .accessibilityLabel(option.fit == .ready ? "Move to \(option.host.name)" : "Set up \(option.host.name) and move")
                        }
                    }
                }
                if options.contains(where: { $0.fit != .no }) {
                    Text(consequence).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(width: 330)
    }

    /// A session that is part-way through something is not ended by a move, and
    /// somebody who expected it to go would find two.
    private var consequence: String {
        row.session?.session.state == .active
            ? "It’s in the middle of something. It writes down where it got to, pushes a branch, and a copy carries on there. This one stays open."
            : "It writes down where it got to, pushes a branch, and carries on there."
    }
}

private struct LiveTaskRow<Icon: View>: View {
    @ViewBuilder let icon: Icon
    let title, detail: String
    let isTrouble: Bool
    let button: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            icon.frame(width: 26).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium).lineLimit(1)
                Text(detail).font(.callout).foregroundStyle(isTrouble ? Color.orange : .secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Button(button, action: action).accessibilityLabel("\(button) \(title)")
        }
        .accessibilityElement(children: .contain)
    }
}

extension TransferPhase {
    /// Whether the work is on the destination yet.
    var hasLeft: Bool {
        switch self {
        case .fixing, .preparing: false
        case .running: true
        case .finished(let outcome): outcome.result == .landed || outcome.result == .checkFailed
        }
    }
}

/// A move under way, in the four steps a person would name.
struct LiveMoveProgress: View {
    let transfer: Transfer
    let phase: TransferPhase
    let name: (MachineID) -> String
    let stop: () -> Void
    let dismiss: () -> Void

    static func heading(_ transfer: Transfer, _ phase: TransferPhase, name: (MachineID) -> String) -> (String, String) {
        guard case .finished(let outcome) = phase else {
            return ("Moving “\(transfer.title)” to \(name(transfer.destination))", phase.detail)
        }
        let title = outcome.result == .landed
            ? "“\(transfer.title)” moved to \(name(transfer.destination))"
            : "“\(transfer.title)” didn’t move"
        return (title, phase.detail)
    }

    private var steps: [(title: String, isDone: Bool, isNow: Bool)] {
        let place: Int = switch phase {
        case .fixing: 0
        case .preparing: 1
        case .running(.worktree), .running(.prompt): 2
        case .running(.agent): 3
        case .running: 4
        case .finished: 5
        }
        var titles = ["Write down where it got to", "Send the branch to \(name(transfer.destination))",
                      "Carry on there", "Check the result"]
        if place == 0 { titles.insert("Set up \(name(transfer.destination))", at: 0) }
        let offset = place == 0 ? 0 : 1
        return titles.enumerated().map { index, title in
            (title, index + offset < place, index + offset == place)
        }
    }

    var body: some View {
        LivePanel {
            if case .finished = phase {
                HStack {
                    Label(phase.summary, systemImage: phase.tint == .landed ? "checkmark.circle.fill" : "exclamationmark.circle")
                        .foregroundStyle(phase.tint == .landed ? Color.green : .orange)
                    Spacer()
                    Button("Close", action: dismiss)
                }
            } else {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(steps, id: \.title) { step in
                            HStack(spacing: 8) {
                                Group {
                                    if step.isDone {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                    } else if step.isNow {
                                        ProgressView().controlSize(.small)
                                    } else {
                                        Image(systemName: "circle").foregroundStyle(.tertiary)
                                    }
                                }.frame(width: 18)
                                Text(step.title).foregroundStyle(step.isDone || step.isNow ? .primary : .secondary)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityValue(step.isDone ? "Done" : step.isNow ? "Under way" : "Not started")
                        }
                    }
                    Spacer()
                    Button("Stop", action: stop)
                }
            }
        }
    }
}
