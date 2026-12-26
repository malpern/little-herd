import UserNotifications
import AppKit
import ApplicationServices
import SwiftUI

private final class LittleHerdAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(
        _ sender: NSApplication
    ) -> Bool {
        false
    }
}

/// The real entry point, so that a question asked from a shell can be answered
/// before any of this becomes an application.
///
/// SwiftUI's `App` supplies its own `main()`, which starts AppKit and shows a
/// window. Standing in front of it is what lets `little-herd machines` print
/// and exit without a Dock icon appearing — and `disposition` is deliberately
/// conservative about what counts as a verb, because this code runs on every
/// launch including the ones Launch Services starts with arguments of its own.
@main
enum LittleHerdEntryPoint {
    static func main() {
        switch HerdCommand.disposition(for: CommandLine.arguments) {
        case .respond(let output, let code):
            let answer = HerdCommand.answer(
                for: CommandLine.arguments,
                fallback: output
            )
            if !answer.output.isEmpty {
                let handle = answer.code == 0
                    ? FileHandle.standardOutput
                    : FileHandle.standardError
                handle.write(Data((answer.output + "\n").utf8))
            }
            // The verb's own verdict wins: `disposition` only knows whether a
            // word is a verb, not whether the thing it asked for exists.
            exit(answer.code == 0 ? code : answer.code)
        case .launchTheApp:
            LittleHerdApp.main()
        }
    }
}

struct LittleHerdApp: App {
    @NSApplicationDelegateAdaptor(LittleHerdAppDelegate.self)
    private var appDelegate
    @State private var model: MonitorModel
    @State private var machineStore: MachineConfigurationStore
    @State private var placementSelection: String? = WorkPlacementView.initialSelection
    private let pickupAlerts = PickupAlerts()
    @State private var updater = SoftwareUpdater()
    /// Serves the herd to a phone while this Mac is the watcher. Held here
    /// because, like the thresholds seed below, it has to exist from launch
    /// and not from a window someone may never open.
    @State private var herdWatcher: HerdWatcher
    @AppStorage(LittleHerdPreferences.menuBarEnabledKey)
    private var menuBarEnabled = false
    @AppStorage(LittleHerdPreferences.showsOverloadKey)
    private var showsOverload = true
    @State private var overloadMonitor: MacOverloadMonitor
    @State private var menuBarPanelIsOpen = false
    /// Takes away what ended moves left on the machines they went to.
    @State private var leftoverKeeper: MoveLeftoverKeeper

    init() {
        UNUserNotificationCenter.current().delegate = pickupAlerts
        NSWindow.allowsAutomaticWindowTabbing = false
        LittleHerdPreferences.migrateLegacySettingsIfNeeded()
        let machineStore = MachineConfigurationStore()
        let isForcingNetworkOnboarding = ProcessInfo.processInfo.environment[
            "LITTLE_HERD_SHOW_NETWORK_ONBOARDING"
        ] == "1"
        _machineStore = State(initialValue: machineStore)
        let model = MonitorModel(
            configurations: machineStore.machines,
            networkStorageMonitoringEnabled:
                !isForcingNetworkOnboarding
                && UserDefaults.standard.bool(
                    forKey: LittleHerdPreferences
                        .networkVolumeAccessOnboardingCompletedKey
                )
        )
        // Remember the certificate a NAS presented the first time it answered,
        // so a later change to it is refused rather than trusted.
        model.onCertificateDiscovered = { [machineStore, weak model] machineID, fingerprint in
            guard var configuration = machineStore.machines.first(where: {
                $0.id == machineID
            }), configuration.dsmCertificateFingerprint == nil else {
                return
            }
            configuration.dsmCertificateFingerprint = fingerprint
            machineStore.update(configuration)
            // Rebuild so the pin takes effect now rather than on next launch.
            // Without this, the session that first sees a certificate keeps
            // running with nothing to check against — which is exactly the
            // session an impersonating server would want.
            model?.applyConfigurations(machineStore.machines)
        }
        _model = State(initialValue: model)
        _herdWatcher = State(initialValue: HerdWatcher(model: model))
        model.updateWatcherFromPreferences()
        let overloadMonitor = MacOverloadMonitor()
        _overloadMonitor = State(initialValue: overloadMonitor)
        let leftoverKeeper = MoveLeftoverKeeper(
            machines: { machineStore.machines },
            tell: { title, body in
                guard !UserDefaults.standard.bool(forKey: LittleHerdPreferences.alertsSuppressedKey)
                else { return }
                MachineAlertCenter.deliver(title: title, body: body)
            }
        )
        _leftoverKeeper = State(initialValue: leftoverKeeper)
        // The suite runs inside this app, usually on a Mac busy building it.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            overloadMonitor.start()
            leftoverKeeper.start()
        }

        // Started here rather than from a view.
        //
        // It hung off DashboardView's `.task` first, which never ran: this is a
        // menu-bar app, and it can launch with no window ever appearing. The
        // app was installed and left running for half a minute with an empty
        // thresholds store to prove it. Anything that has to happen once per
        // launch has to be attached to the launch, not to a screen someone may
        // never open.
        Task { [model] in
            await model.seedCompactionThresholdsIfNeeded()
        }
    }

    var body: some Scene {
        Window("Little Herd", id: LittleHerdWindowID.dashboard) {
            DashboardView(
                model: model,
                machineStore: machineStore,
                onConfigurationsChanged: model.applyConfigurations
            )
                .toolbar(removing: .title)
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .defaultSize(width: 420, height: 326)
        .windowResizability(.contentSize)
        .windowToolbarStyle(.unifiedCompact(showsTitle: false))
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Little Herd") {
                    AboutLittleHerdPresenter.present()
                }

                Button("Check for Updates…") {
                    updater.checkForUpdates()
                }
                .disabled(!updater.canCheckForUpdates)
                Toggle("Install Updates Automatically", isOn: $updater.automatic)
            }
            AddMachinesCommands()
            DashboardCommands(model: model, placementSelection: $placementSelection)
        }

        Window("Work Placement", id: LittleHerdWindowID.placement) {
            WorkPlacementView(monitor: model, selection: $placementSelection)
        }
        .handlesExternalEvents(matching: ["live", "handoff", "updates"])
        .defaultSize(width: 920, height: 650)
        .defaultLaunchBehavior(.suppressed)

        Window("Add Machines", id: LittleHerdWindowID.addMachines) {
            AddMachinesSceneView(
                store: machineStore,
                onConfigurationsChanged: model.applyConfigurations
            )
        }
        .defaultSize(width: 728, height: 503)
        .windowResizability(.contentSize)
        .windowToolbarStyle(.unifiedCompact(showsTitle: true))

        // **A window of its own, not a panel in the dashboard.** That window
        // is 324 points wide and sized to the point; a diff is the one thing
        // here that genuinely needs room, and it is read carefully and
        // occasionally rather than watched.
        Window("Transferred Work", id: LittleHerdWindowID.transferDiff) {
            TransferDiffSceneView(model: model)
        }
        .defaultSize(width: 720, height: 520)

        MenuBarExtra(isInserted: menuBarIsInserted) {
            MenuBarPanel(
                model: model,
                overload: overloadMonitor.overload,
                placementSelection: $placementSelection
            )
            .onAppear { menuBarPanelIsOpen = true }
            .onDisappear { menuBarPanelIsOpen = false }
        } label: {
            MenuBarStatusLabel(
                model: model,
                overload: menuBarVisibility.showsOverload ? overloadMonitor.overload : nil,
                isAlwaysShown: menuBarEnabled
            )
        }
        .menuBarExtraStyle(.window)

        Settings {
            LittleHerdSettingsView(
                machineStore: machineStore,
                model: model,
                herdWatcher: herdWatcher,
                onConfigurationsChanged: model.applyConfigurations
            )
        }
    }

    private var menuBarVisibility: MenuBarVisibility {
        MenuBarVisibility(alwaysShown: menuBarEnabled, showsOverload: showsOverload)
    }

    /// An item that left while its panel was open would leave the panel hanging
    /// from nothing, so recovery waits for it to close.
    private var menuBarShouldBeInserted: Bool {
        menuBarVisibility.isInserted(
            isOverloaded: overloadMonitor.overload != nil || menuBarPanelIsOpen
        )
    }

    private var menuBarIsInserted: Binding<Bool> {
        Binding {
            menuBarShouldBeInserted
        } set: { isInserted in
            // Someone dragged the item out of the menu bar, which turns off
            // whichever choice put it there. SwiftUI also writes false when the
            // item leaves by itself; taking that for a drag switched the warning
            // off for good the first time it cleared.
            guard !isInserted, menuBarShouldBeInserted else { return }
            if menuBarEnabled {
                menuBarEnabled = false
            } else {
                showsOverload = false
            }
        }
    }
}

enum LittleHerdPreferences {
    static let menuBarEnabledKey = "menuBarItemEnabled"
    /// Whether the menu bar item appears by itself while this Mac is
    /// overloaded. On by default: it shows nothing until something is wrong.
    static let showsOverloadKey = "menuBarShowsOverload"
    static let machineConfigurationsKey = "machineConfigurationsV1"
    static let alertsEnabledKey = "alertsEnabled"

    /// Whether this install is the one on duty for the herd.
    ///
    /// **The app can already say a machine is in trouble; it cannot say it when nobody
    /// is looking.** Alerts fire from whichever install happens to be open, so the most
    /// valuable moment — you are away and a disk fills — is exactly the moment no
    /// install is running. Marking an always-on Mac as the watcher is what closes that,
    /// and marking it is all a person should have to do.
    ///
    /// Two installs both alerting is the failure to avoid: one event, two notifications,
    /// which is how people learn to ignore them. So a non-watcher stays quiet **once a
    /// watcher has been nominated on this Mac's behalf** — see `alertsSuppressedKey`,
    /// which is the honest, transport-free half of that until installs can tell each
    /// other apart.
    static let watchesHerdKey = "watchesHerd"

    /// Whether this install should stay quiet because another one is on duty.
    ///
    /// Set by hand on the machines that are *not* the watcher. It is a separate switch
    /// rather than the inverse of `watchesHerd` because "I am not the watcher" and "stay
    /// quiet" are different claims: a laptop you are sitting at may reasonably want to
    /// alert too, and only you know which you want.
    static let alertsSuppressedKey = "alertsSuppressed"

    /// A command the watcher runs to deliver an alert, instead of only posting it here.
    ///
    /// **Without this the watcher is useless, which reading the code made plain.**
    /// Alerts are `UNUserNotification`s, so they appear on the screen of the Mac running
    /// the app — and a watcher is by definition a Mac nobody is looking at. A command
    /// is the general escape hatch: Pushover, ntfy, a webhook, an SMS gateway. The title
    /// and body are passed as arguments, never interpolated into a shell string, because
    /// a machine's name is user text and this would otherwise be an injection.
    static let alertCommandKey = "alertCommand"

    /// The port the watcher serves the herd on, when not the default. There
    /// is no interface for it: the default collides with nothing, and a
    /// person who needs another is one who can `defaults write`.
    static let herdServerPortKey = "herdServerPort"
    /// The code a phone must present to read the herd. Made by `HerdWatcher`
    /// the first time this Mac serves, shown in Settings, replaceable there.
    static let herdPairingCodeKey = "herdPairingCode"
    /// Whether Little Herd starts CodexBar when it finds it installed and not
    /// running. Default on, because the alternative is a usage figure that
    /// silently stops moving — but a setting rather than a habit, since this
    /// starts another developer's application on someone's Mac.
    static let startsUsageSourceKey = "startsUsageSource"
    /// Context sizes seen just before a compaction, by model. Learned from
    /// this Mac rather than shipped as a table — see `AgentCompactionThresholds`.
    ///
    /// The stored string keeps its old spelling deliberately. Renaming the
    /// Swift constant costs nothing; renaming the key would throw away every
    /// threshold already measured on this Mac and leave the panel silent again
    /// until each model was watched compacting a second time.
    static let observedCompactionThresholdsKey = "observedContextLimitsV1"
    /// Whether transcripts already on disk have been read for thresholds. Once,
    /// because the watching path keeps them current afterwards.
    static let hasSeededCompactionThresholdsKey = "hasSeededCompactionThresholdsV1"
    /// Whether a machine must be explicitly allowed before work can be moved
    /// to it. **Off by default, and that is the considered position rather
    /// than a convenience.** Little Herd reaches these machines over the
    /// user's own SSH keys, so a transfer can start nothing they could not
    /// already start from a shell — the switch is an accident boundary, not a
    /// security one, and dressing it as the latter would overclaim. On for
    /// anyone who wants a drop onto the wrong column to be recoverable.
    static let requiresDestinationApprovalKey = "requiresDestinationApproval"

    /// **Experiment: the thermometers fall back while a fan is raised.**
    ///
    /// Off by default, and a preference rather than a build flag so the two
    /// can be compared without a rebuild — this is a question about how a
    /// thing feels, and the only way to answer it is to look at both.
    ///
    /// The problem is real: app icons at twenty points sit over a field of
    /// coloured segments, and a bar floated across that field once read as
    /// "one more segment" rather than as a progress bar. The risk is equally
    /// real, and is why this is a flag: **the herd already had a hover dim and
    /// it was taken out** for being a large gesture in answer to a small
    /// question. The wager here is that receding the backdrop is a smaller
    /// move than fading the subjects was.
    static let recedesBarsUnderFanKey = "recedesBarsUnderFan"

    /// Whether a transfer carries the departing session's transcript instead
    /// of asking it to write a brief. See item 17.
    ///
    /// **On by default since 15 November.** It arrived switched off in 0.1.66
    /// as an experiment measured on one run. Then moves started leaving a live
    /// session that a person keeps talking to (roadmap item 10), and a session
    /// that only has the brief has forgotten the conversation, which is the
    /// whole of what the person wanted to continue. Micah chose the default.
    static let carriesTranscriptKey = "carriesTranscript"

    /// Whether a carried transcript is sent **unscrubbed** — every byte the session saw.
    ///
    /// **On by default since 15 November, by Micah's choice.** The transcript
    /// travels over ssh between his own machines and lands in
    /// `~/.claude/projects` there, as exposed as it already was on the source;
    /// the scrub is best-effort and can remove something the session needed,
    /// such as a config value that looked like a token. Turning the scrub back
    /// on is one click. Turning it off again still asks first, because a
    /// preference that ships everything should not be one accidental click
    /// away from one that ships less.
    static let carriesUnscrubbedTranscriptKey = "carriesUnscrubbedTranscript"

    /// The two settings as the transfer reads them, with their defaults: an
    /// unset key is "on", which `UserDefaults.bool` would read as off.
    static var carriesTranscript: Bool {
        UserDefaults.standard.object(forKey: carriesTranscriptKey) as? Bool ?? true
    }
    static var carriesUnscrubbed: Bool {
        UserDefaults.standard.object(forKey: carriesUnscrubbedTranscriptKey) as? Bool ?? true
    }
    static let networkVolumeAccessOnboardingCompletedKey =
        "networkVolumeAccessOnboardingCompleted"

    private static let legacyBundleIdentifier = "com.malpern.Pulseboard"
    private static let legacyMigrationCompletedKey =
        "didMigrateFromPulseboardPreferences"

    static func migrateLegacySettingsIfNeeded(
        defaults: UserDefaults = .standard,
        legacyDomain suppliedLegacyDomain: [String: Any]? = nil
    ) {
        guard !defaults.bool(forKey: legacyMigrationCompletedKey) else { return }

        let legacyDomain = suppliedLegacyDomain
            ?? defaults.persistentDomain(forName: legacyBundleIdentifier)
            ?? [:]
        for key in [
            menuBarEnabledKey,
            machineConfigurationsKey,
            networkVolumeAccessOnboardingCompletedKey,
        ] where defaults.object(forKey: key) == nil {
            if let value = legacyDomain[key] {
                defaults.set(value, forKey: key)
            }
        }
        defaults.set(true, forKey: legacyMigrationCompletedKey)
    }
}

enum LittleHerdWindowID {
    static let dashboard = "dashboard"
    static let placement = "placement"
    static let addMachines = "add-machines"
    static let transferDiff = "transfer-diff"
}

private extension MachineMonitorModel {
    var menuBarSnapshot: MenuBarMachineSnapshot {
        let diskMetric = metrics.first(where: { $0.kind == .disk })?.value
        return MenuBarMachineSnapshot(
            machine: machine,
            state: state,
            cpuPercent: cpu.value,
            memoryPressure: memoryPressure,
            diskUsedPercent: storageVolumes.map(\.usedPercent).max() ?? diskMetric,
            storageHealth: storageConcern?.health,
            sustainedCPUPercent: SustainedLoad.average(
                of: cpu.history,
                endingAt: lastUpdated ?? .now
            )
        )
    }
}

private struct MenuBarStatusLabel: View {
    let model: MonitorModel
    /// Comes before anything about the herd: it is the Mac being used.
    let overload: MacOverload?
    let isAlwaysShown: Bool

    var body: some View {
        Group {
            if let overload {
                OverloadMenuBarLabel(overload: overload)
            } else {
                herdStatus
            }
        }
        .onChange(of: isAlwaysShown, initial: true) {
            if isAlwaysShown {
                model.activate(.menuBar)
            } else {
                model.deactivate(.menuBar)
            }
        }
        .onDisappear {
            model.deactivate(.menuBar)
        }
    }

    @ViewBuilder
    private var herdStatus: some View {
        switch headline {
        case .connecting:
            Label("Connecting", systemImage: "ellipsis.circle")

        case let .normal(machine, cpuPercent, _, _):
            HStack(spacing: 3) {
                Image(systemName: "waveform.path.ecg")
                if let machine, let cpuPercent {
                    Text(model.shortName(for: machine))
                    Text("\(cpuPercent)%")
                } else {
                    Text("Live")
                }
            }

        case let .unavailable(live, total):
            Label("\(live)/\(total)", systemImage: "network.slash")

        case let .highCPU(machine, percent, critical):
            HStack(spacing: 3) {
                Image(systemName: critical ? "exclamationmark.triangle.fill" : "cpu.fill")
                Text(model.shortName(for: machine))
                Text("\(percent)%")
            }

        case let .memoryPressure(machine, critical):
            HStack(spacing: 3) {
                Image(systemName: critical ? "exclamationmark.triangle.fill" : "memorychip.fill")
                Text(model.shortName(for: machine))
                Text("RAM")
            }

        case let .lowDisk(machine, _, critical):
            HStack(spacing: 3) {
                Image(systemName: critical ? "exclamationmark.triangle.fill" : "internaldrive.fill")
                Text(model.shortName(for: machine))
                Text("Disk")
            }

        case let .storageUnhealthy(machine, critical):
            HStack(spacing: 3) {
                Image(systemName: critical ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                Text(model.shortName(for: machine))
                Text("Drive")
            }
        }
    }

    private var headline: MenuBarHeadline {
        MenuBarStatusSelector.headline(for: model.machines.map(\.menuBarSnapshot))
    }
}

private struct MenuBarPanel: View {
    let model: MonitorModel
    let overload: MacOverload?
    @Binding var placementSelection: String?
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let overload {
                    OverloadPanelHeader(overload: overload) {
                        placementSelection = WorkPlacementView.liveSelection
                        showPlacement()
                    }
                } else {
                    MenuBarHeadlineView(headline: headline, model: model)
                }
            }
            .padding(16)

            Divider()

            VStack(spacing: 4) {
                ForEach(model.machines) { machine in
                    MenuBarMachineRow(machine: machine)
                }
            }
            .padding(10)

            Divider()

            HStack(spacing: 12) {
                Button {
                    showDashboard()
                } label: {
                    Label("Show Little Herd", systemImage: "macwindow")
                }
                .buttonStyle(.plain)

                Spacer(minLength: 8)

                Button("Work", action: showPlacement)
                .buttonStyle(.plain)
                .help("Work Placement")

                SettingsLink()
                    .buttonStyle(.plain)
            }
            .font(.callout)
            .padding(12)
        }
        .frame(width: 320)
        .background(.background)
        .onAppear { model.activate(.menuBarPanel) }
        .onDisappear { model.deactivate(.menuBarPanel) }
    }

    private func showPlacement() {
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: LittleHerdWindowID.placement)
    }

    private var headline: MenuBarHeadline {
        MenuBarStatusSelector.headline(for: model.machines.map(\.menuBarSnapshot))
    }

    private func showDashboard() {
        // The dashboard is a single Window scene, so this focuses the existing
        // one and only creates it when there is none. Matching on the window's
        // title instead would break the moment the title is localized, and
        // every click would open another dashboard.
        openWindow(id: LittleHerdWindowID.dashboard)
        NSApp.activate()
    }
}

private struct MenuBarHeadlineView: View {
    let headline: MenuBarHeadline
    let model: MonitorModel

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: symbolName)
                .font(.title3.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                title
                    .font(.headline)
                    .lineLimit(1)

                detail
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
    }

    private var symbolName: String {
        switch headline {
        case .connecting: "ellipsis.circle"
        case .normal: "checkmark.circle.fill"
        case .unavailable: "network.slash"
        case let .highCPU(_, _, critical),
             let .memoryPressure(_, critical),
             let .lowDisk(_, _, critical):
            critical ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill"
        case let .storageUnhealthy(_, critical):
            critical ? "xmark.octagon.fill" : "exclamationmark.triangle.fill"
        }
    }

    private var tint: Color {
        switch headline {
        case .connecting: .secondary
        case .normal: .green
        case .unavailable: .red
        case let .highCPU(_, _, critical),
             let .memoryPressure(_, critical),
             let .lowDisk(_, _, critical):
            critical ? .red : .orange
        case let .storageUnhealthy(_, critical):
            critical ? .red : .orange
        }
    }

    @ViewBuilder
    private var title: some View {
        switch headline {
        case .connecting:
            Text("Connecting to machines")
        case .normal:
            Text("Systems steady")
        case let .unavailable(live, total):
            if total - live == 1 {
                Text("1 machine unavailable")
            } else {
                Text("\(total - live) machines unavailable")
            }
        case let .highCPU(machine, _, _):
            Text("High CPU on \(model.name(for: machine))")
        case let .memoryPressure(machine, _):
            Text("Memory pressure on \(model.name(for: machine))")
        case let .lowDisk(machine, _, _):
            Text("Storage low on \(model.name(for: machine))")
        case let .storageUnhealthy(machine, critical):
            if critical {
                Text("Drive failing on \(model.name(for: machine))")
            } else {
                Text("Drive needs attention on \(model.name(for: machine))")
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch headline {
        case let .connecting(live, total):
            Text("\(live) of \(total) live")
        case let .normal(_, cpuPercent, live, total):
            if let cpuPercent {
                Text("Busiest CPU is \(cpuPercent)% · \(live) of \(total) live")
            } else {
                Text("\(live) of \(total) live")
            }
        case let .unavailable(live, total):
            Text("\(live) of \(total) live")
        case let .highCPU(_, percent, _):
            Text("CPU is at \(percent)%")
        case let .memoryPressure(_, critical):
            Text(critical ? "Memory pressure is critical" : "Memory pressure is elevated")
        case let .lowDisk(_, usedPercent, _):
            Text("Disk is \(usedPercent)% full")
        case let .storageUnhealthy(_, critical):
            Text(
                critical
                    ? "A drive reports critical health"
                    : "A drive reports degraded health"
            )
        }
    }
}

private struct MenuBarMachineRow: View {
    let machine: MachineMonitorModel

    var body: some View {
        HStack(spacing: 9) {
            Circle()
                .fill(machine.status.tint)
                .frame(width: 6, height: 6)
                .accessibilityLabel(machine.status.label)

            MachineAvatarView(machine: machine.machine, size: 24)
                .frame(width: 24)

            Text(machine.name)
                .lineLimit(1)

            Spacer(minLength: 8)

            if machine.state == .live {
                if machine.memoryPressure == .warning || machine.memoryPressure == .critical {
                    Image(systemName: "memorychip.fill")
                        .foregroundStyle(machine.memoryPressure == .critical ? .red : .orange)
                        .help("Elevated memory pressure")
                }

                if diskUsedPercent >= 90 {
                    Image(systemName: "internaldrive.fill")
                        .foregroundStyle(diskUsedPercent >= 95 ? .red : .orange)
                        .help("Storage is nearly full")
                }

                Text(cpuText)
                    .monospacedDigit()
                    .foregroundStyle(cpuColor)
                    .frame(width: 38, alignment: .trailing)
            } else {
                Text(machine.status.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .help(unavailabilityHelp)
            }
        }
        .font(.callout)
        .padding(.horizontal, 7)
        .frame(height: 34)
        .contentShape(Rectangle())
    }

    private var diskUsedPercent: Double {
        machine.menuBarSnapshot.diskUsedPercent ?? 0
    }

    private var cpuText: String {
        guard let value = machine.cpu.value else { return "—" }
        return "\(min(max(Int(value.rounded()), 0), 100))%"
    }

    private var cpuColor: Color {
        guard let value = machine.cpu.value else { return .secondary }
        if value >= 95 { return .red }
        if value >= 80 { return .orange }
        return .primary
    }

    private var unavailabilityHelp: Text {
        guard let unavailability = machine.unavailability else { return Text("") }
        return Text(unavailability.detail(host: machine.hostname))
    }
}

private struct LittleHerdSettingsView: View {
    let machineStore: MachineConfigurationStore
    /// Read only for what each account has been measured to be capable of, so
    /// the checkbox can be set against what turning it on would actually get
    /// you.
    let model: MonitorModel
    /// Read only to say whether a phone can reach this Mac, and where.
    let herdWatcher: HerdWatcher
    let onConfigurationsChanged: ([MachineConfiguration]) -> Void
    @Environment(\.openWindow) private var openWindow
    @AppStorage(LittleHerdPreferences.menuBarEnabledKey)
    private var menuBarEnabled = false
    @AppStorage(LittleHerdPreferences.showsOverloadKey)
    private var showsOverload = true
    @AppStorage(LittleHerdPreferences.alertsEnabledKey)
    private var alertsEnabled = false
    @AppStorage(LittleHerdPreferences.watchesHerdKey)
    private var watchesHerd = false
    @AppStorage(LittleHerdPreferences.alertsSuppressedKey)
    private var alertsSuppressed = false
    @AppStorage(LittleHerdPreferences.alertCommandKey)
    private var alertCommand = ""
    @AppStorage(HerdPushRelay.keyPathKey) private var pushKeyPath = ""
    @AppStorage(HerdPushRelay.keyIDKey) private var pushKeyID = ""
    @AppStorage(LittleHerdPreferences.startsUsageSourceKey)
    private var startsUsageSource = true
    @AppStorage(LittleHerdPreferences.requiresDestinationApprovalKey)
    private var requiresDestinationApproval = false
    @AppStorage(LittleHerdPreferences.carriesTranscriptKey)
    private var carriesTranscript = true
    @AppStorage(LittleHerdPreferences.carriesUnscrubbedTranscriptKey)
    private var carriesUnscrubbed = true
    /// The second confirmation. Turning the scrub off is a two-step action on
    /// purpose — see `carriesUnscrubbedTranscriptKey`.
    @State private var confirmingUnscrubbed = false
    /// Read when Settings appears and after asking; macOS does not announce a grant.
    @State private var canArchiveInClaudeApp = AXIsProcessTrusted()
    @State private var configuringNAS: MachineConfiguration?
    /// Bumped when a password is saved.
    ///
    /// The row reads the keychain while drawing, and the keychain is not
    /// something SwiftUI observes. Saving a password for a machine that is
    /// already configured changes no stored value, so nothing invalidated the
    /// view and the row went on showing "Sign in again" after a sign-in that
    /// had in fact succeeded.
    @State private var credentialsRevision = 0

    private var herdServingStatus: String {
        if let error = herdWatcher.lastError {
            return "Your iPhone can’t reach the herd from this Mac: \(error)"
        }
        guard herdWatcher.isServing, let port = herdWatcher.port else {
            return "Starting to share the herd with your iPhone…"
        }
        let host = Host.current().localizedName ?? "this Mac"
        let reached = herdWatcher.requestsAnswered
        let count = reached == 0
            ? "Nothing has read it yet."
            : "Read \(reached) time\(reached == 1 ? "" : "s") since Little Herd started."
        // A refused announcement is worth a sentence of its own: the port
        // still serves, so a typed address works, but the phone will not
        // find this Mac by itself — and that reads as "the app is broken"
        // unless something says otherwise.
        let reach = herdWatcher.advertisingError.map { " \($0) A typed address still works." }
            ?? " Announced on this network."
        return "Little Herd on your iPhone can see the herd from “\(host)”, "
            + "port \(port).\(reach) \(count)"
    }

    var body: some View {
        TabView {
            general
                .tabItem { Label("General", systemImage: "gearshape") }
            machines
                .tabItem { Label("Machines", systemImage: "desktopcomputer") }
            handoffs
                .tabItem { Label("Handoffs", systemImage: "arrow.right.arrow.left") }
            advanced
                .tabItem { Label("Advanced", systemImage: "slider.horizontal.3") }
        }
        .frame(width: 560, height: 412)
        .onChange(of: alertsEnabled && watchesHerd && !alertsSuppressed) {
            model.updateWatcherFromPreferences()
        }
        .sheet(item: $configuringNAS) { machine in
            SynologyCredentialsView(machine: machine) { updated in
                machineStore.update(updated)
                onConfigurationsChanged(machineStore.machines)
                credentialsRevision += 1
            }
        }
    }

    private var general: some View {
        Form {
            Section("Appearance") {
                Picker("Show in menu bar", selection: menuBarVisibility) {
                    ForEach(MenuBarVisibility.allCases) { Text($0.title).tag($0) }
                }
                .help("Turns red when this Mac has too much work queued or is short of memory. Always also shows the busiest machine or the one that needs attention.")
            }

            Section("Notifications") {
                Toggle("Notify me when a machine needs attention", isOn: $alertsEnabled)
                    .help("Alerts for low disk space, critical memory pressure, unreachable machines, and this Mac being overloaded.")
                if alertsEnabled {
                    Toggle("Stay quiet when another Mac is watching", isOn: $alertsSuppressed)
                        .help("Turn on for a Mac that should leave alerts to your designated watcher.")
                }
            }

            Section("Usage") {
                Toggle("Start CodexBar automatically", isOn: $startsUsageSource)
                    .help("Little Herd uses CodexBar to refresh Codex and Claude usage figures.")
            }
        }
        .formStyle(.grouped)
    }

    private var menuBarVisibility: Binding<MenuBarVisibility> {
        Binding {
            MenuBarVisibility(alwaysShown: menuBarEnabled, showsOverload: showsOverload)
        } set: {
            menuBarEnabled = $0.alwaysShown
            showsOverload = $0.showsOverload
        }
    }

    private var machines: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Saved machines").font(.headline)
                    Text("Drag to reorder.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Add Machines…") {
                    openWindow(id: LittleHerdWindowID.addMachines)
                    NSApp.activate()
                }
            }
            List {
                ForEach(machineStore.machines) { machine in
                    SettingsMachineRow(
                        machine: machine,
                        canRemove: machineStore.canRemove(machine.id),
                        isReorderable: machineStore.machines.count > 1,
                        position: position(of: machine.id),
                        onRemove: { remove(machine.id) },
                        onConnect: { configuringNAS = machine },
                        onMove: { move(machine.id, by: $0) },
                        credentialsRevision: credentialsRevision
                    )
                    .listRowInsets(EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10))
                    .listRowSeparator(.visible)
                }
                .onMove { source, destination in
                    machineStore.move(fromOffsets: source, toOffset: destination)
                    onConfigurationsChanged(machineStore.machines)
                }
            }
            .listStyle(.inset)
        }
        .padding(20)
    }

    private var handoffs: some View {
        Form {
            Section("Destinations") {
                Toggle("Ask before a machine can take work", isOn: $requiresDestinationApproval)
                    .help("In the destination’s AI view, turn on “Allow work to be moved here.”")
            }

            Section("Conversation") {
                Toggle("Carry the session’s transcript", isOn: $carriesTranscript)
                if carriesTranscript {
                    if carriesUnscrubbed {
                        Label(
                            "Moves copy the full conversation over SSH, including secrets in files, output, or pasted text. The transcript is stored in ~/.claude/projects on the destination.",
                            systemImage: "hand.raised.fill"
                        )
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    Toggle("Send the transcript without scrubbing", isOn: Binding(
                        get: { carriesUnscrubbed },
                        set: { wants in
                            if wants { confirmingUnscrubbed = true } else { carriesUnscrubbed = false }
                        }
                    ))
                    .help("Scrubbing removes recognizable secrets on a best-effort basis.")
                } else {
                    Text("The next session starts with a short handoff brief.")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Claude app") {
                if canArchiveInClaudeApp {
                    Label("Archive the old session after a move", systemImage: "checkmark.circle")
                        .help("Available while Claude is open, for sessions with a dedicated worktree and a unique title.")
                } else {
                    LabeledContent("Archive the old session after a move") {
                        Button("Allow in Accessibility…") {
                            DesktopAppSessions.requestAccess()
                            canArchiveInClaudeApp = AXIsProcessTrusted()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { canArchiveInClaudeApp = AXIsProcessTrusted() }
        .confirmationDialog(
            "Send transcripts unscrubbed?",
            isPresented: $confirmingUnscrubbed,
            titleVisibility: .visible
        ) {
            Button("Send everything, including secrets", role: .destructive) {
                carriesUnscrubbed = true
            }
            Button("Keep scrubbing", role: .cancel) { carriesUnscrubbed = false }
        } message: {
            Text("The destination will receive everything the session saw, including file contents, command output, pasted text, passwords, and API keys.")
        }
    }

    private var advanced: some View {
        Form {
            Section("Herd watcher") {
                Toggle("This Mac watches the herd continuously", isOn: $watchesHerd)
                    .help("Use a Mac that stays awake with Little Herd running.")
                if watchesHerd {
                    DisclosureGroup("iPhone pairing") {
                        Text(herdServingStatus)
                            .foregroundStyle(.secondary)
                        LabeledContent("Pairing code") {
                            HStack {
                                Text(herdWatcher.pairingCode)
                                    .monospacedDigit()
                                    .textSelection(.enabled)
                                Button("New code") { herdWatcher.regeneratePairingCode() }
                                    .help("Resets paired devices. Pair again on the iPhone.")
                            }
                        }
                        Text("Enter the code in Little Herd on your iPhone while connected to Tailscale.")
                            .foregroundStyle(.secondary)
                        Text(herdWatcher.pairedDeviceNames.isEmpty
                             ? "No phones paired."
                             : "Paired: " + herdWatcher.pairedDeviceNames.joined(separator: ", "))
                            .foregroundStyle(.secondary)
                    }
                    .disclosureGroupStyle(MacDisclosureGroupStyle())
                    DisclosureGroup("Push delivery") {
                        TextField("APNs key path", text: $pushKeyPath, prompt: Text("Path to .p8 file"))
                        TextField("APNs key ID", text: $pushKeyID)
                        Text(herdWatcher.push.isConfigured
                             ? "Push alerts are enabled for paired iPhones."
                             : "Add an Apple Push Notification service key to deliver alerts while a paired iPhone is asleep.")
                            .foregroundStyle(.secondary)
                    }
                    .disclosureGroupStyle(MacDisclosureGroupStyle())
                }
            }

            if alertsEnabled {
                Section("Notifications") {
                    DisclosureGroup("Custom alert command") {
                        TextField("Executable", text: $alertCommand, prompt: Text("Absolute path"))
                        Text("Little Herd passes the notification title and message as arguments.")
                            .foregroundStyle(.secondary)
                    }
                    .disclosureGroupStyle(MacDisclosureGroupStyle())
                }
            }
        }
        .formStyle(.grouped)
    }

    private func remove(_ machineID: MachineID) {
        machineStore.remove(machineID)
        onConfigurationsChanged(machineStore.machines)
    }

    private func position(of machineID: MachineID) -> ListPosition {
        guard let index = machineStore.machines
            .firstIndex(where: { $0.id == machineID })
        else {
            return ListPosition(index: 0, count: machineStore.machines.count)
        }
        return ListPosition(index: index, count: machineStore.machines.count)
    }

    /// The same reordering the drag performs, reachable without a mouse.
    ///
    /// Dragging is the only way this list could be reordered, which quietly
    /// excluded anyone driving the app from the keyboard — and anyone who simply
    /// found a four-row drag fiddly.
    private func move(_ machineID: MachineID, by offset: Int) {
        guard let index = machineStore.machines
            .firstIndex(where: { $0.id == machineID }),
            let destination = ListPosition(
                index: index,
                count: machineStore.machines.count
            ).destination(movingBy: offset)
        else { return }

        machineStore.move(
            fromOffsets: IndexSet(integer: index),
            toOffset: destination
        )
        onConfigurationsChanged(machineStore.machines)
    }
}

/// The pointer half of "you can move this".
///
/// A `List` hands over reordering without ever mentioning it: the rows look
/// inert, the pointer stays an arrow, and the only hint is a sentence above the
/// list. An open hand on approach and a closed one once you have hold is the
/// oldest convention macOS has for direct manipulation.
///
/// The press is watched through a local event monitor rather than a
/// `DragGesture`, deliberately. The drag itself belongs to AppKit's table view,
/// and a SwiftUI gesture layered on top is liable to swallow the very drag it is
/// decorating — a monitor sees the click without consuming it.
///
/// Cursors are `set()` rather than pushed. The push/pop stack has to be balanced
/// across every way a view can lose the pointer — disappearing mid-hover, the
/// window resigning key, the row moving out from under the mouse as the list
/// reorders — and an unbalanced stack leaves the whole app wearing a hand
/// cursor.
private struct Grabbable: ViewModifier {
    let isEnabled: Bool

    @State private var isHovering = false
    @State private var isHolding = false
    @State private var pressMonitor: Any?

    func body(content: Content) -> some View {
        content
            .onHover { hovering in
                isHovering = hovering && isEnabled
                if isHovering {
                    startWatchingForPress()
                } else {
                    stopWatchingForPress()
                    isHolding = false
                }
                applyCursor()
            }
            .onChange(of: isEnabled) { _, enabled in
                guard !enabled else { return }
                isHovering = false
                releasePointer()
            }
            .onDisappear { releasePointer() }
    }

    private func applyCursor() {
        guard isHovering else { return NSCursor.arrow.set() }
        (isHolding ? NSCursor.closedHand : NSCursor.openHand).set()
    }

    private func releasePointer() {
        stopWatchingForPress()
        isHolding = false
        NSCursor.arrow.set()
    }

    private func startWatchingForPress() {
        guard pressMonitor == nil else { return }
        pressMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp]
        ) { event in
            isHolding = event.type == .leftMouseDown
            applyCursor()
            // Handed straight back: the drag depends on this event arriving.
            return event
        }
    }

    private func stopWatchingForPress() {
        guard let pressMonitor else { return }
        NSEvent.removeMonitor(pressMonitor)
        self.pressMonitor = nil
    }
}

extension View {
    func grabbable(_ isEnabled: Bool = true) -> some View {
        modifier(Grabbable(isEnabled: isEnabled))
    }
}

/// The visible half: something to aim at.
///
/// Reserved rather than revealed — the space is always there and only the glyph
/// fades in, because a grip that appears on hover and pushes the row sideways
/// moves the thing you were reaching for.
private struct DragGrip: View {
    let isVisible: Bool

    var body: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.tertiary)
            .frame(width: 11)
            .opacity(isVisible ? 1 : 0)
            .accessibilityHidden(true)
    }
}

/// Not private, and not a tidiness slip: `ImageRenderer` cannot lay out the
/// `List` this sits in, so the render harness reaches for the row itself. The
/// same reason `AIAgentPanelContent` is separated from its `ScrollView`.
struct SettingsMachineRow: View {
    let machine: MachineConfiguration
    let canRemove: Bool
    let isReorderable: Bool
    let position: ListPosition
    let onRemove: () -> Void
    let onConnect: () -> Void
    let onMove: (Int) -> Void
    /// What this account could host if it were allowed to. The checkbox
    /// carries the choice; this carries what the choice would get you, which
    /// is not the same question and has a different answer on two of this
    /// herd's machines.
    /// Read so that saving a password redraws this row. The keychain is not
    /// observable, so without it the label can outlive the thing it describes.
    let credentialsRevision: Int

    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Wide enough for "This Mac", which is the longest thing that goes here.
    static let trailingSlotWidth: CGFloat = 54

    /// What the row can honestly claim.
    ///
    /// This said "Connected" whenever the machine was configured for DSM, which
    /// describes the setting rather than the situation: after the saved password
    /// is removed — or when it was written by a different build and can no
    /// longer be read — the row went on claiming a connection that no longer
    /// existed. The keychain check cannot raise a dialog, so asking is free.
    private enum SignInState {
        case notSignedIn
        case signedIn(account: String)
        case passwordMissing(account: String)

        var label: String {
            switch self {
            case .notSignedIn: "Connect…"
            case .signedIn: "Signed in"
            case .passwordMissing: "Sign in again"
            }
        }

        var needsAttention: Bool {
            if case .passwordMissing = self { return true }
            return false
        }

        var help: String {
            switch self {
            case .notSignedIn:
                "Sign in to DSM to read capacity and drive health without a mounted share"
            case .signedIn(let account):
                "Signed in to DSM as \(account). Click to change."
            case .passwordMissing(let account):
                // Not "no saved password": the commoner cause is a password
                // that is saved and unreadable by this build, and telling
                // someone it is missing sends them looking for the wrong thing.
                "Little Herd can’t read a saved password for \(account) — enter it again to resume monitoring."
            }
        }
    }

    private var signInState: SignInState {
        guard let endpoint = machine.dsmEndpoint else { return .notSignedIn }
        return KeychainSecret.exists(
            account: KeychainSecret.account(for: endpoint)
        )
            ? .signedIn(account: endpoint.username)
            : .passwordMissing(account: endpoint.username)
    }

    var body: some View {
        HStack(spacing: 9) {
            // Everything up to the controls is the grab area. It carries the
            // pointer, so the whole of a row's identity reads as the handle —
            // the controls past it set their own pointer, and an open hand over
            // a button invites the wrong gesture entirely.
            HStack(spacing: 9) {
                DragGrip(isVisible: isReorderable && isHovering)

                Image(machine.avatar.assetName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 0) {
                    Text(machine.name)
                        .font(.callout)
                        .lineLimit(1)

                    Text(machine.hostname)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)
            }
            .contentShape(Rectangle())
            .grabbable(isReorderable)
            .onHover { isHovering = $0 }

            // Only a NAS has anything to sign in to. Storage machines start out
            // reading a mounted share; connecting to DSM is what gets them drive
            // health and measurements that do not depend on the Finder.
            if machine.isStorage {
                Button(signInState.label) { onConnect() }
                    .buttonStyle(.link)
                    .font(.caption)
                    .foregroundStyle(signInState.needsAttention ? .orange : .accentColor)
                    .help(signInState.help)
            }

            // Both trailing controls share one slot, so the column runs
            // straight down the list. Left to size themselves, they drifted
            // with whatever text happened to sit to their left — four rows,
            // four positions.
            Group {
                if canRemove {
                    Button(action: onRemove) {
                        Image(systemName: "minus.circle")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help("Remove \(machine.name) from the herd")
                    .accessibilityLabel("Remove \(machine.name)")
                } else {
                    Text("This Mac")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(width: Self.trailingSlotWidth, alignment: .trailing)
        }
        .frame(height: 36)
        // A row that lights up under the pointer is the other half of saying it
        // can be picked up, and it is what makes the drop target legible once
        // one is moving.
        .background {
            RoundedRectangle(cornerRadius: 5)
                .fill(.quaternary.opacity(isHovering && isReorderable ? 0.55 : 0))
                .padding(.horizontal, -4)
        }
        .animation(
            reduceMotion ? nil : .easeOut(duration: 0.12),
            value: isHovering
        )
        .contextMenu {
            Button("Move Up") { onMove(-1) }
                .disabled(!position.canMoveUp)
            Button("Move Down") { onMove(1) }
                .disabled(!position.canMoveDown)
        }
        // Read as one element, so VoiceOver says which machine and where it sits
        // rather than walking the avatar and the hostname separately.
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(machine.name), \(machine.hostname)")
        .accessibilityValue(position.description)
        .accessibilityActions {
            if position.canMoveUp {
                Button("Move Up") { onMove(-1) }
            }
            if position.canMoveDown {
                Button("Move Down") { onMove(1) }
            }
        }
    }
}

private struct AddMachinesCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add Machines…") {
                openWindow(id: LittleHerdWindowID.addMachines)
                NSApp.activate()
            }
            .keyboardShortcut("n", modifiers: .command)
        }
    }
}

private struct DashboardCommands: Commands {
    let model: MonitorModel
    @Binding var placementSelection: String?
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .windowArrangement) {
            Button("VM Lab") {
                placementSelection = WorkPlacementView.labSelection
                openWindow(id: LittleHerdWindowID.placement)
            }
        }

        CommandGroup(replacing: .toolbar) {
            OverviewDestinationButton(
                title: "CPU",
                symbolName: "cpu",
                shortcut: "1",
                metric: .cpu,
                model: model
            )

            OverviewDestinationButton(
                title: "RAM",
                symbolName: "memorychip",
                shortcut: "2",
                metric: .memory,
                model: model
            )

            OverviewDestinationButton(
                title: "Disk",
                symbolName: "internaldrive",
                shortcut: "3",
                metric: .disk,
                model: model
            )

            OverviewDestinationButton(
                title: "AI",
                symbolName: "sparkles",
                shortcut: "4",
                metric: .ai,
                model: model
            )

            Divider()

            ForEach(model.machines) { machine in
                DashboardDestinationButton(
                    title: machine.name,
                    symbolName: machine.symbolName,
                    destination: .machine(machine.machine),
                    model: model
                )
            }

        }
    }
}

private struct OverviewDestinationButton: View {
    let title: LocalizedStringResource
    let symbolName: String
    let shortcut: KeyEquivalent
    let metric: OverviewMetric
    let model: MonitorModel

    var body: some View {
        Button {
            model.showOverview(metric)
        } label: {
            Label(
                title,
                systemImage: isSelected ? "checkmark" : symbolName
            )
        }
        .keyboardShortcut(shortcut, modifiers: .command)
    }

    private var isSelected: Bool {
        model.selection == .overview && model.overviewMetric == metric
    }
}

private struct DashboardDestinationButton: View {
    let title: String
    let symbolName: String
    let destination: DashboardSelection
    let model: MonitorModel

    var body: some View {
        Button {
            model.selection = destination
        } label: {
            Label(
                title,
                systemImage: model.selection == destination ? "checkmark" : symbolName
            )
        }
    }
}
