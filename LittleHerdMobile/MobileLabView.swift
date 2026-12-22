import SwiftUI

struct MobileLabView: View {
    let client: HerdClient

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reading: LabSnapshot?
    @State private var message: String?
    @State private var fetching = false

    var body: some View {
        Group {
            if let reading {
                HerdResponsiveDetail {
                    List {
                        labOverview(reading)
                        labLanes(reading)
                    }
                    .listStyle(.insetGrouped)
                } secondary: {
                    List { labStatus(reading) }
                        .listStyle(.insetGrouped)
                } compact: {
                    List {
                        labOverview(reading)
                        labLanes(reading)
                        labStatus(reading)
                    }
                    .listStyle(.insetGrouped)
                }
            } else if let message {
                ContentUnavailableView("VM Lab unavailable", systemImage: "macwindow.on.rectangle",
                                       description: Text(message))
            } else {
                ProgressView("Connecting to VM Lab")
            }
        }
        .navigationTitle("VM Lab")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await refresh() }
        .task {
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    @ViewBuilder
    private func labOverview(_ reading: LabSnapshot) -> some View {
        if message != nil {
            Label("Last known lab state", systemImage: "clock").foregroundStyle(.orange)
        }
        Section { overview(reading) }
    }

    @ViewBuilder
    private func labLanes(_ reading: LabSnapshot) -> some View {
        ForEach(reading.lanes) { lane in
            laneSection(lane, reading: reading)
        }
    }

    @ViewBuilder
    private func labStatus(_ reading: LabSnapshot) -> some View {
        Section("Admission queue") {
            if reading.waiting.isEmpty {
                Text("No requests waiting").foregroundStyle(.secondary)
            }
            ForEach(reading.waiting) { request in
                requestRow(request, status: "Waiting for \(providerName(request.provider))", at: reading.at)
            }
        }
        Section {
            DisclosureGroup {
                healthDetails(reading.health)
            } label: {
                Label("Lab health", systemImage: reading.health.needsAttention
                      ? "exclamationmark.circle" : "checkmark.circle")
                    .foregroundStyle(reading.health.needsAttention ? Color.orange : Color.primary)
            }
        }
    }

    private func refresh() async {
        guard !fetching else { return }
        fetching = true
        defer { fetching = false }
        do {
            let fresh = try await client.readLab()
            guard !Task.isCancelled else { return }
            withAnimation(reading != nil && !reduceMotion ? .smooth(duration: 0.25) : nil) {
                reading = fresh
                message = nil
            }
        } catch HerdFetcher.Failure.status(404) {
            message = "Update Little Herd on your watcher Mac to see VM Lab here."
        } catch {
            guard !Task.isCancelled else { return }
            message = "Make sure your watcher can reach VM Lab on the Mini."
        }
    }

    private func overview(_ reading: LabSnapshot) -> some View {
        let open = reading.lanes.reduce(0) { $0 + $1.open }
        let total = reading.lanes.reduce(0) { $0 + $1.limit }
        let mini = client.snapshot?.machines.first {
            $0.id == "macMini" || ["mini", "mac mini"].contains($0.name.lowercased())
        }
        return labRow {
            HStack(spacing: 12) {
                Image("calf-mini")
                    .resizable().scaledToFit().frame(width: 40, height: 40)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Mac mini").font(.headline)
                    Text("\(open) of \(total) lanes open")
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }
        } detail: {
            if message == nil, let mini, mini.state == "live",
               let cpu = mini.cpuPercent, cpu.isFinite {
                HStack(spacing: 6) {
                    VStack(alignment: .trailing) {
                        Text(cpu / 100, format: .percent.precision(.fractionLength(0)))
                            .monospacedDigit()
                        Text("CPU").foregroundStyle(.secondary)
                    }
                    SegmentedThermometer(value: cpu, blockWidth: 15, blockHeight: 2.4, spacing: 1)
                        .accessibilityHidden(true)
                }
                .font(.caption)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func laneSection(_ lane: LabSnapshot.Lane, reading: LabSnapshot) -> some View {
        let guests = reading.guests.filter { $0.provider == lane.provider }
        let starting = reading.admitting.filter { $0.provider == lane.provider }
        return Section {
            ForEach(starting) { request in
                requestRow(request, status: "Admitting", at: reading.at)
            }
            ForEach(guests) { guest in
                guestRow(guest, at: reading.at)
            }
            if guests.isEmpty && starting.isEmpty {
                Label("Available", systemImage: "macwindow").foregroundStyle(.secondary)
            }
        } header: {
            labRow {
                Label(lane.name, systemImage: lane.provider == "parallels" ? "macwindow.on.rectangle" : "macwindow")
            } detail: {
                Text("\(lane.open) open").monospacedDigit()
            }
        }
    }

    private func guestRow(_ guest: LabSnapshot.Guest, at sample: Double) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            labRow {
                Text(title(guest.tenant, macOS: guest.macOS)).font(.headline)
            } detail: {
                if let requester = requesterName(guest.requester) {
                    Text(requester).font(.caption).foregroundStyle(.secondary)
                }
            }
            Label(guest.stateTitle(at: sample), systemImage: guest.state == "ready" ? "checkmark.circle.fill" : "circle.dotted")
                .font(.subheadline)
                .foregroundStyle(guest.state == "ready" ? Color.green : Color.secondary)
            if let check = guest.reportedCheck, let phase = check.phase {
                Label(check.title, systemImage: phase.symbol)
                    .font(.subheadline.weight(.semibold))
                Text([phase.title, check.confirmation].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                if phase == .running {
                    timing(check.startedAt, at: sample, typical: check.typical)
                }
            } else if let setup = guest.setup {
                Label(setup.title, systemImage: "clock")
                    .font(.subheadline.weight(.semibold))
                timing(setup.startedAt, at: sample, typical: setup.typical)
            } else if ["provisioning", "created", "settling"].contains(guest.state) {
                timing(guest.createdAt, at: sample)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    private func requestRow(_ request: LabSnapshot.Request, status: String, at sample: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            labRow {
                Text(title(request.tenant, macOS: request.macOS)).font(.headline)
            } detail: {
                if let requester = requesterName(request.requester) {
                    Text(requester).font(.caption).foregroundStyle(.secondary)
                }
            }
            Label(status, systemImage: "clock").font(.subheadline).foregroundStyle(.secondary)
            timing(request.since, at: sample)
        }
        .accessibilityElement(children: .combine)
    }

    private func labRow<Title: View, Detail: View>(
        @ViewBuilder title: () -> Title,
        @ViewBuilder detail: () -> Detail
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                title().fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 8)
                detail().fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: 4) {
                title()
                detail()
            }
        }
    }

    private func timing(_ startedAt: Double?, at sample: Double, typical: LabSnapshot.Typical? = nil) -> some View {
        let parts = [LabSnapshot.elapsed(since: startedAt, at: sample), typical?.label].compactMap { $0 }
        return Group {
            if !parts.isEmpty {
                Text(parts.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }

    private func healthDetails(_ health: LabSnapshot.Health) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let free = health.diskFreeGiB {
                Label("\(free) GiB free · \(health.diskReserveGiB) GiB reserved", systemImage: "internaldrive")
                    .foregroundStyle(health.diskReady == true ? Color.secondary : Color.orange)
            } else {
                Label("Disk reading unavailable", systemImage: "internaldrive").foregroundStyle(.secondary)
            }
            if !health.parallelsSession {
                Label("Parallels needs the Mini’s login session", systemImage: "person.crop.circle.badge.exclamationmark")
            }
            if health.overdue > 0 || health.cleanupFailed > 0 {
                Label("\(health.overdue) expired · \(health.cleanupFailed) cleanup failures", systemImage: "exclamationmark.circle")
            }
        }
        .font(.caption)
    }

    private func title(_ tenant: String?, macOS: String?) -> String {
        let name = tenant == "keypath" ? "KeyPath" : tenant == "little-herd" ? "Little Herd" : tenant?.capitalized
        return [name ?? "Lab guest", macOS.map { "macOS \($0)" }].compactMap { $0 }.joined(separator: " · ")
    }

    private func requesterName(_ requester: String?) -> String? {
        switch requester {
        case "codex": "Codex"
        case "claude": "Claude Code"
        case "manual": "Manual"
        default: nil
        }
    }

    private func providerName(_ provider: String) -> String {
        provider == "tart" ? "Tart" : "Parallels"
    }
}
