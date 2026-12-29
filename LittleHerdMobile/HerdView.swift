import SwiftUI

/// The herd, laid out the way the Mac dashboard lays it out.
///
/// **The Mac's navigation, held in a hand.** Four lenses in the bottom or side toolbar —
/// CPU, Memory, Disk, AI — that stay with the dashboard and machine detail; the herd as columns,
/// each a figure, a thermometer and an animal; and a tap on a column opens that
/// machine through the same lens. Changing lens on a machine's page re-lenses
/// the machine rather than returning to the herd, which is what the Mac does
/// while the system places the toolbar for the current display.
///
/// The path holds machine ids, not machines: a page pushed with a copy of a
/// machine would freeze at the reading it was opened with while the herd
/// underneath kept moving.
struct HerdView: View {
    let client: HerdClient
    @AppStorage("herdLens") private var lens: HerdLens = .cpu
    @State private var choosingWatcher = false
    @State private var showingLab = false
    @State private var showingActivity = false
    @State private var path: [String] = []
    @State private var moveIntent: MoveIntent?
    @State private var askedForNotifications = false

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let snapshot = client.snapshot {
                    HerdOverview(
                        snapshot: snapshot,
                        lens: lens,
                        client: client,
                        onOpen: { path.append($0) },
                        onMove: { moveIntent = $0 }
                    )
                } else {
                    waiting
                }
            }
            .background(HerdTheme.background.ignoresSafeArea())
            .toolbar {
                if let snapshot = client.snapshot {
                    lensToolbar(snapshot)
                }
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Activity", systemImage: "waveform.path") { showingActivity = true }
                    Button("VM Lab", systemImage: "macwindow.on.rectangle") { showingLab = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        choosingWatcher = true
                    } label: {
                        Label("Watcher", systemImage: "desktopcomputer")
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $showingActivity) {
                MobileActivityView(client: client)
            }
            .navigationDestination(isPresented: $showingLab) {
                MobileLabView(client: client)
            }
            .navigationDestination(for: String.self) { id in
                MachineLensView(machineID: id, lens: lens, client: client, onMove: { moveIntent = $0 })
                    .toolbar {
                        if let snapshot = client.snapshot {
                            lensToolbar(snapshot)
                        }
                    }
            }
        }
        .tint(HerdTheme.forest)
        .sheet(isPresented: $choosingWatcher) {
            WatcherPicker(client: client)
        }
        .sheet(item: $moveIntent) { intent in
            MoveSheet(intent: intent, client: client)
        }
        .sensoryFeedback(.selection, trigger: lens)
        .task { await client.keepFresh() }
        .onChange(of: client.snapshot) { _, snapshot in
            guard let snapshot else { return }
            HerdNotifier.shared.observe(snapshot)
            if moveIntent == nil,
               ProcessInfo.processInfo.environment["LITTLE_HERD_OPEN_MOVE"] == "1",
               let machine = snapshot.machines.first(where: { $0.sessions.contains(where: \.isMovable) }),
               let session = machine.sessions.first(where: \.isMovable),
               let destination = session.move?.destinations.first {
                moveIntent = MoveIntent(session: session, from: machine.id, to: destination.machine)
            } else if moveIntent == nil,
                      let named = ProcessInfo.processInfo.environment["LITTLE_HERD_OPEN_MOVE"],
                      named.contains(":"),
                      case let parts = named.split(separator: ":").map(String.init),
                      parts.count == 2,
                      let machine = snapshot.machines.first(where: { $0.sessions.contains { $0.short == parts[0] } }),
                      let session = machine.sessions.first(where: { $0.short == parts[0] }) {
                // One named session to one named machine — `short:machine`.
                // For proving a real move without any chance of the harness
                // choosing somebody's actual work.
                moveIntent = MoveIntent(session: session, from: machine.id, to: parts[1])
            } else if moveIntent == nil,
                      ProcessInfo.processInfo.environment["LITTLE_HERD_OPEN_MOVE"] == "probe",
                      let machine = snapshot.machines.first(where: { $0.sessions.contains { $0.state == "waiting" } }),
                      let session = machine.sessions.first(where: { $0.state == "waiting" }),
                      let other = snapshot.machines.first(where: { $0.id != machine.id }) {
                // Asks the watcher about a move it will refuse — the whole
                // signed path, pairing included, with no chance of starting
                // anything. Harness only.
                moveIntent = MoveIntent(session: session, from: machine.id, to: other.id)
            }
            // The harness is looked at by screenshot; a system prompt over it
            // would hide the page being judged.
            let isHarness = ProcessInfo.processInfo.environment["LITTLE_HERD_FIXTURE"] == "1"
            if !askedForNotifications, !isHarness {
                askedForNotifications = true
                Task { await HerdNotifier.shared.requestAuthorizationIfNeeded() }
            }
        }
        .onAppear {
            HerdNotifier.shared.onOpenMachine = { id in
                withAnimation { path = [id] }
            }
        }
        .onAppear(perform: applyHarness)
        // A screen nobody has looked at is a screen with a defect in it, and
        // the simulator cannot be tapped from a script. These open a lens and
        // the first machine on arrival so each page can be captured; they are
        // set by nothing but a test harness.
        .onChange(of: client.snapshot?.machines.first?.id) { _, first in
            guard path.isEmpty, let first,
                  ProcessInfo.processInfo.environment["LITTLE_HERD_OPEN_FIRST_MACHINE"] == "1"
            else { return }
            path = [first]
        }
    }

    private func applyHarness() {
        if ProcessInfo.processInfo.environment["LITTLE_HERD_FIXTURE"] == "1",
           ProcessInfo.processInfo.environment["LITTLE_HERD_OPEN_LAB"] == "1" {
            showingLab = true
        }
        if ProcessInfo.processInfo.environment["LITTLE_HERD_FIXTURE"] == "1",
           ProcessInfo.processInfo.environment["LITTLE_HERD_OPEN_ACTIVITY"] == "1" {
            showingActivity = true
        }
        if let raw = ProcessInfo.processInfo.environment["LITTLE_HERD_LENS"],
           let chosen = HerdLens(rawValue: raw) {
            lens = chosen
        }
    }

    private func lensToolbar(_ snapshot: HerdWire.Snapshot) -> some ToolbarContent {
        HerdLensToolbar(selection: lens, alarms: alarms(in: snapshot)) { chosen in
            withAnimation(.smooth(duration: 0.3)) { lens = chosen }
        }
    }

    private func alarms(in snapshot: HerdWire.Snapshot) -> [HerdLens: ThermometerBand] {
        var result: [HerdLens: ThermometerBand] = [:]
        for lens in HerdLens.allCases {
            result[lens] = lens.alarm(in: snapshot)
        }
        return result
    }

    /// Nothing to draw yet. Says which of the three reasons applies, because
    /// "no watcher", "watcher not answering" and "still looking" want three
    /// different things from a person.
    private var waiting: some View {
        GeometryReader { geometry in
            let fold = geometry.verticalFold
            ScrollView {
                waitingContent
                    .frame(maxWidth: min(420, fold?.minX ?? 420))
                    .frame(maxWidth: .infinity, alignment: fold == nil ? .center : .leading)
            }
        }
    }

    private var waitingContent: some View {
        VStack(spacing: 16) {
            Image("chick-laptop")
                .resizable()
                .scaledToFit()
                .frame(width: 120)
                .opacity(0.9)

            if let error = client.lastError {
                Text(error)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            } else if let watcher = client.current {
                ProgressView()
                Text("Asking “\(watcher.displayName)”…")
                    .foregroundStyle(.secondary)
            } else {
                Text("Looking for the Mac that watches your herd…")
                    .foregroundStyle(.secondary)
                Text("It announces itself on this network when "
                    + "“This Mac watches the herd continuously” is on in "
                    + "Little Herd’s settings. Off this network, type its "
                    + "Tailscale name.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.tertiary)
            }

            Button("Choose a watcher") { choosingWatcher = true }
                .buttonStyle(.bordered)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// One lens on the whole herd: the header, then columns — or, for AI, the
/// sessions grouped by machine.
struct HerdOverview: View {
    let snapshot: HerdWire.Snapshot
    let lens: HerdLens
    let client: HerdClient
    let onOpen: (String) -> Void
    let onMove: (MoveIntent) -> Void

    /// After this long without a successful read, what is on screen is a
    /// memory rather than a report, and it has to look like one. Three of the
    /// Mac's sampling intervals: one missed read is a blip, three is news.
    static let staleAfter: TimeInterval = 30

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            let stale = client.lastFetched.map {
                context.date.timeIntervalSince($0) > Self.staleAfter
            } ?? false
            GeometryReader { geometry in
                let fold = geometry.verticalFold
                let metricsFirst = geometry.size.height < 440 && geometry.size.width > geometry.size.height
                let metrics = metricContent(width: geometry.size.width, fold: fold, stale: stale)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        OverviewHeader(snapshot: snapshot, lens: lens)
                            .padding(.horizontal, 20)
                            .padding(.bottom, 14)

                        Divider().padding(.horizontal, 20)

                        if metricsFirst { metrics }
                        notices(stale: stale)
                            .frame(maxWidth: fold.map { $0.minX - 8 } ?? 940, alignment: .leading)
                        if !metricsFirst { metrics }

                        footer(showsError: !stale)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 24)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .refreshable { await client.refresh() }
            }
        }
    }

    @ViewBuilder
    private func notices(stale: Bool) -> some View {
        if let transfers = snapshot.transfers, !transfers.isEmpty {
            TransfersStrip(transfers: transfers, machines: snapshot.machines)
                .padding(.horizontal, 16)
                .padding(.top, 14)
        }
        if !lensAlerts.isEmpty {
            AlertsCallout(alerts: lensAlerts, onOpen: onOpen)
                .padding(.horizontal, 16)
                .padding(.top, 14)
        }
        if stale {
            StaleBanner(since: client.lastFetched, error: client.lastError)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 16)
                .padding(.top, 14)
        }
    }

    private func metricContent(width: CGFloat, fold: CGRect?, stale: Bool) -> some View {
        Group {
            if lens == .ai {
                AIOverview(snapshot: snapshot, canWrite: client.canWrite, onOpen: onOpen, onMove: onMove)
                    .frame(maxWidth: fold.map { $0.minX - 8 } ?? 780, alignment: .leading)
            } else {
                HerdColumnsView(snapshot: snapshot, lens: lens, width: width, fold: fold, onOpen: onOpen)
            }
        }
        .saturation(stale ? 0.2 : 1)
        // CPU, Memory, and Disk keep the same columns when changing lens.
        .id(lens == .ai)
        .transition(.opacity)
    }

    /// The alerts this lens is about. Unreachable and signed-out machines are
    /// news on the lens a person lands on; memory and disk trouble on theirs.
    private var lensAlerts: [HerdWire.Alert] {
        let kinds: Set<String> = switch lens {
        case .cpu: ["unreachable", "signInLost"]
        case .memory: ["memoryCritical"]
        case .disk: ["diskFull", "storageUnhealthy"]
        case .ai: []
        }
        return (snapshot.alerts ?? []).filter { kinds.contains($0.kind) }
    }

    private func footer(showsError: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let fetched = client.lastFetched {
                Text("From \(snapshot.watcher) · read \(fetched, style: .relative) ago")
            } else {
                Text("From \(snapshot.watcher)")
            }
            if showsError, let error = client.lastError {
                Text(error).foregroundStyle(.orange)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}

/// The metric's mark, its name, and how much of the herd is answering — the
/// Mac's header, word for word.
struct OverviewHeader: View {
    let snapshot: HerdWire.Snapshot
    let lens: HerdLens

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: lens.symbol)
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(HerdTheme.forest)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(lens.title)
                    .font(.title2.weight(.bold))
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 7, height: 7)
                    Text(subtitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
    }

    /// The machines this lens draws, so the count agrees with the columns.
    private var counted: [HerdWire.Machine] {
        guard lens == .cpu || lens == .memory else { return snapshot.machines }
        return snapshot.machines.filter { !$0.isStorage || $0.cpuPercent != nil }
    }
    private var live: Int { counted.filter { $0.state == "live" }.count }
    private var sessions: [HerdWire.Session] { snapshot.machines.flatMap(\.sessions) }

    private var subtitle: String {
        if lens == .ai {
            let active = sessions.filter { $0.state == "active" }.count
            let waiting = sessions.filter(\.needsYou).count
            return waiting > 0
                ? "\(active) active · \(waiting) waiting on you"
                : "\(active) active · \(sessions.count) tracked"
        }
        return "\(live) of \(counted.count) live"
    }

    private var dotColor: Color {
        if lens == .ai {
            return sessions.contains(where: \.needsYou) ? .orange : .green
        }
        return live == counted.count ? .green : .orange
    }
}

/// The herd as columns: figure, thermometer, animal, name.
struct HerdColumnsView: View {
    let snapshot: HerdWire.Snapshot
    let lens: HerdLens
    let width: CGFloat
    let fold: CGRect?
    let onOpen: (String) -> Void
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 76
    @Environment(\.dynamicTypeSize) private var typeSize

    /// A NAS that reports only capacity has nothing to say on CPU or
    /// Memory; the Mac leaves it out of those overviews and so does this.
    private var shown: [HerdWire.Machine] {
        guard lens == .cpu || lens == .memory else { return snapshot.machines }
        return snapshot.machines.filter { !$0.isStorage || $0.cpuPercent != nil }
    }

    var body: some View {
        Group {
            if let fold, !shown.isEmpty {
                let first = (shown.count + 1) / 2
                HStack(alignment: .top, spacing: 0) {
                    grid(shown.prefix(first), width: fold.minX)
                        .frame(width: fold.minX)
                    Color.clear.frame(width: fold.width, height: 1).accessibilityHidden(true)
                    grid(shown.dropFirst(first), width: width - fold.maxX)
                        .frame(width: width - fold.maxX)
                }
            } else {
                grid(shown[...], width: min(width, 940))
                    .frame(maxWidth: 940)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 24)
    }

    private func grid(_ machines: ArraySlice<HerdWire.Machine>, width: CGFloat) -> some View {
        let fittingColumns = max(1, min(machines.count, 4, Int(max(0, width - 18) / (cardWidth + 6))))
        let count = typeSize.isAccessibilitySize ? 1 : fittingColumns
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: count)
        return LazyVGrid(columns: columns, spacing: 24) {
            ForEach(machines) { machine in
                Button {
                    onOpen(machine.id)
                } label: {
                    HerdColumn(machine: machine, lens: lens, blockWidth: blockWidth(count))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("machine-\(machine.id)")
            }
        }
        .padding(.horizontal, 12)
    }

    private func blockWidth(_ count: Int) -> CGFloat {
        switch count {
        case 1, 2: 72
        case 3: 60
        default: 52
        }
    }
}

struct HerdColumn: View {
    let machine: HerdWire.Machine
    let lens: HerdLens
    var blockWidth: CGFloat = 52
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                HStack(spacing: 10) {
                    MachineAvatar(machine: machine, size: 42)
                    machineName
                    Spacer(minLength: 4)
                    LensValue(machine: machine, lens: lens, font: .body.bold())
                    SegmentedThermometer(
                        value: lens.value(for: machine), blockWidth: 14, blockHeight: 3, spacing: 1
                    )
                }
                .padding(.horizontal, 8)
            } else {
                VStack(spacing: 10) {
                    // Align ordinary readings while letting larger text expand.
                    LensValue(machine: machine, lens: lens, font: .title2.bold())
                        .frame(minHeight: 34)
                    SegmentedThermometer(value: lens.value(for: machine), blockWidth: blockWidth)
                    VStack(spacing: 4) {
                        MachineAvatar(machine: machine, size: 60)
                        machineName
                    }
                    .padding(.top, 4)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(machine.name), \(accessibilityValue)")
        .accessibilityAddTraits(.isButton)
    }

    private var machineName: some View {
        HStack(spacing: 5) {
            StateDot(state: machine.state)
            Text(machine.shortName)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .center)
                .lineLimit(2)
        }
    }

    private var accessibilityValue: String {
        if lens == .memory, let word = HerdLens.pressureWord(for: machine) {
            return "memory pressure \(word)"
        }
        guard let value = lens.value(for: machine) else { return "no reading" }
        return "\(lens.title) \(Int(value.rounded())) percent"
    }
}

/// The figure above a thermometer. A dash when there is no reading, and for
/// memory under pressure, the verdict instead of the percentage.
struct LensValue: View {
    let machine: HerdWire.Machine
    let lens: HerdLens
    var font: Font

    var body: some View {
        Group {
            if lens == .memory, machine.state == "live",
               let word = HerdLens.pressureWord(for: machine) {
                // A word is wider than a figure, so it steps down a size to
                // stay inside its column rather than shoving the neighbours.
                Text(word)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(machine.memoryPressure == "critical" ? .red : .orange)
            } else if let value = lens.value(for: machine) {
                Text("\(Int(value.rounded()))%")
                    .contentTransition(.numericText(value: value))
            } else {
                Text("—").foregroundStyle(.tertiary)
            }
        }
        .font(font)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

struct MachineAvatar: View {
    let machine: HerdWire.Machine
    let size: CGFloat

    var body: some View {
        Image(machine.avatar)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .saturation(machine.state == "live" ? 1 : 0.15)
            .opacity(machine.state == "live" ? 1 : 0.55)
            .accessibilityHidden(true)
    }
}

/// The AI lens: every session the herd is carrying, grouped by machine, the
/// machines with someone waiting first and, inside each, the one you have kept
/// waiting longest first.
struct AIOverview: View {
    let snapshot: HerdWire.Snapshot
    let canWrite: Bool
    let onOpen: (String) -> Void
    let onMove: (MoveIntent) -> Void

    @State private var carrying: CarriedSession?

    var body: some View {
        let groups = Self.groups(in: snapshot)
        VStack(alignment: .leading, spacing: 22) {
            if canWrite, groups.contains(where: { $0.sessions.contains(where: \.isMovable) }) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(carrying == nil
                        ? "Hold a session to drag it to another machine"
                        : "Drop on a machine to move it there")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                        .contentTransition(.opacity)
                    MachinePens(snapshot: snapshot, carrying: $carrying, onDrop: onMove)
                }
            }
            if groups.isEmpty {
                Text("Nothing running across the herd.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
            }
            ForEach(groups, id: \.machine.id) { group in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        MachineAvatar(machine: group.machine, size: 22)
                        Text(group.machine.shortName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 20)

                    ForEach(group.sessions) { session in
                        Button {
                            onOpen(group.machine.id)
                        } label: {
                            AISessionRow(session: session)
                        }
                        .buttonStyle(.plain)
                        .movable(
                            session,
                            from: group.machine,
                            in: snapshot,
                            canWrite: canWrite,
                            carrying: $carrying,
                            onMove: onMove
                        )
                        Divider().padding(.leading, 64)
                    }
                    if group.finished > 0 {
                        Text("^[\(group.finished) finished](inflect: true)")
                            .font(.footnote)
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 64)
                            .padding(.top, 2)
                    }
                }
            }
        }
        .padding(.top, 18)
    }

    struct SessionGroup {
        let machine: HerdWire.Machine
        let sessions: [HerdWire.Session]
        let finished: Int
    }

    static func groups(in snapshot: HerdWire.Snapshot) -> [SessionGroup] {
        let groups = snapshot.machines
            .filter { !$0.isStorage }
            .compactMap { machine -> SessionGroup? in
                let open = machine.sessions
                    .filter { $0.state != "completed" }
                    .sorted(by: order)
                guard !open.isEmpty else { return nil }
                return SessionGroup(
                    machine: machine,
                    sessions: open,
                    finished: machine.sessions.count - open.count
                )
            }
        // Stable: machines keep the herd's order within each half.
        return groups.filter { $0.sessions.contains(where: \.needsYou) }
            + groups.filter { !$0.sessions.contains(where: \.needsYou) }
    }

    /// Waiting, then stalled, then working; oldest first within each, since
    /// the session kept waiting longest is the one to answer.
    static func order(_ a: HerdWire.Session, _ b: HerdWire.Session) -> Bool {
        if a.needsYou != b.needsYou { return a.needsYou }
        let rank = ["waiting": 0, "stalled": 1, "active": 2]
        let ra = rank[a.state] ?? 3
        let rb = rank[b.state] ?? 3
        return ra != rb ? ra < rb : a.updatedAt < b.updatedAt
    }
}

/// One session, the way the Mac's AI panel draws it: the provider's mark with
/// a state dot on its corner, the title, what it is doing, and how long ago.
struct AISessionRow: View {
    let session: HerdWire.Session

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ProviderMark(provider: session.provider)
                .overlay(alignment: .bottomTrailing) {
                    Circle()
                        .fill(stateColor)
                        .frame(width: 11, height: 11)
                        .overlay(Circle().stroke(HerdTheme.background, lineWidth: 2))
                        .offset(x: 3, y: 3)
                }
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(session.title)
                        .font(.body.weight(.semibold))
                        .lineLimit(2)
                    Spacer(minLength: 8)
                    Text(session.updatedAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                }
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(session.needsYou ? .orange : .secondary)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    private var detail: String {
        switch session.state {
        case "waiting": session.needs ?? "Your turn"
        case "stalled": "Stalled — no word for a while"
        default: session.activity ?? "Working"
        }
    }

    private var stateColor: Color {
        switch session.state {
        case "active": .green
        case "waiting": session.needsYou ? .orange : .secondary
        case "stalled": .secondary
        default: .gray
        }
    }
}

/// Claude's orange or Codex's black, as a rounded square: the Mac draws the
/// provider's own icon here, which a phone reading JSON does not have.
struct ProviderMark: View {
    let provider: String

    var body: some View {
        let isClaude = provider == "claude"
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(isClaude ? Color(red: 0.80, green: 0.47, blue: 0.36) : Color.primary)
            .frame(width: 32, height: 32)
            .overlay {
                Image(systemName: isClaude ? "asterisk" : "chevron.left.forwardslash.chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(isClaude ? Color.white : Color(uiColor: .systemBackground))
            }
            .accessibilityLabel(isClaude ? "Claude" : "Codex")
    }
}

/// What is on screen is old, and here is why. Shown above the herd rather
/// than instead of it: the last good reading is still worth more than a
/// blank page, as long as it is plainly marked as the last good reading.
struct StaleBanner: View {
    let since: Date?
    let error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                if let since {
                    Text("Not updating — last read \(since, style: .relative) ago")
                        .font(.subheadline.weight(.medium))
                } else {
                    Text("Not updating")
                        .font(.subheadline.weight(.medium))
                }
            }
            if let error {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct StateDot: View {
    let state: String

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .accessibilityLabel(state)
    }

    private var color: Color {
        switch state {
        case "live": .green
        case "connecting": .yellow
        case "offline": .red
        default: .gray
        }
    }
}
