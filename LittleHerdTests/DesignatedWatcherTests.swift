import Foundation
import Testing

@testable import LittleHerd

/// The install that stays on duty, and how its alerts reach a person.
///
/// **The app could already say a machine was in trouble; it could not say it when
/// nobody was looking.** Alerts fire from whichever install is open, so the moment that
/// matters most — you are away and a disk fills — is the moment nothing is running.
@Suite("The designated watcher")
struct DesignatedWatcherTests {
    @Test @MainActor
    func watcherDeliversAnAlertAndRecoveryAfterTheDashboardCloses() async throws {
        let suite = "LittleHerdWatcherTests-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.set(true, forKey: LittleHerdPreferences.alertsEnabledKey)
        defaults.set(true, forKey: LittleHerdPreferences.watchesHerdKey)
        defer { defaults.removePersistentDomain(forName: suite) }

        var delivered: [String] = []
        var delays: [Duration] = []
        let sampler = WatcherTestSampler()
        let model = MonitorModel(
            configurations: [.local(computerName: "Watcher Test")],
            defaults: defaults,
            alerts: MachineAlertCenter { title, _ in delivered.append(title) },
            history: MetricHistoryStore(fileURL: nil),
            monitorAgentActivity: false,
            localPause: { delay in
                delays.append(delay)
                // Release exactly two readings, then end the sampling loop.
                if delays.count > 2 { throw CancellationError() }
            },
            makeLocalSampler: { sampler }
        )
        model.activate(.dashboard)
        model.updateWatcherFromPreferences()
        model.deactivate(.dashboard)
        defer {
            defaults.set(false, forKey: LittleHerdPreferences.watchesHerdKey)
            model.updateWatcherFromPreferences()
        }

        let expected = ["Watcher Test is under memory pressure", "Watcher Test memory recovered"]
        try await awaitCondition { delays.count >= 3 }
        #expect(delays == [.milliseconds(450), .seconds(5), .seconds(5)])
        #expect(delivered == expected)

        defaults.set(false, forKey: LittleHerdPreferences.alertsEnabledKey)
        model.updateWatcherFromPreferences()
        #expect(model.machines.first?.state == .stopped)
    }

    // These tests check argument boundaries. Starting a shell and its
    // atomic rename can take longer than five seconds under build load.
    // Return as soon as the complete file appears, and fail on a lost launch.
    private func publishedArguments(at file: URL) throws -> [String] {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(20))
        while !FileManager.default.fileExists(atPath: file.path), clock.now < deadline {
            usleep(50_000)
        }
        try #require(FileManager.default.fileExists(atPath: file.path), "No alert stub output")
        return try String(contentsOf: file, encoding: .utf8)
            .split(separator: "\n").map(String.init)
    }

    /// **A machine name is user text and it reaches the command.** "Micah's MacBook Air"
    /// already carries an apostrophe; a name carrying `; rm -rf ~` would too. Passing
    /// arguments rather than building a shell string is what makes that a title instead
    /// of a command.
    @Test
    func thetitleAndBodyAreArgumentsNotAshellString() throws {
        let seen = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("watcher-args-\(UUID().uuidString).txt")
        let script = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("watcher-\(UUID().uuidString).sh")
        // Only publish the file after the command has written every argument.
        try "#!/bin/sh\nprintf '%s\\n' \"$@\" > \(seen.path).tmp && mv \(seen.path).tmp \(seen.path)\n"
            .write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: script.path)
        defer {
            try? FileManager.default.removeItem(at: script)
            try? FileManager.default.removeItem(at: seen)
            try? FileManager.default.removeItem(atPath: seen.path + ".tmp")
        }

        let hostile = "Micah’s Mac; rm -rf ~"
        MachineAlertCenter.runAlertCommand(
            script.path, title: "\(hostile) is almost out of space", body: "Disk 98% full.")

        let lines = try publishedArguments(at: seen)
        #expect(lines.count == 2, "exactly two arguments, however hostile the name")
        #expect(lines.first == "\(hostile) is almost out of space")
        #expect(lines.last == "Disk 98% full.")
    }

    /// A command that is not there must not become a second problem. The local
    /// notification has already gone out; a failed hand-off is not worth an alert.
    @Test
    func amissingCommandFailsQuietly() {
        MachineAlertCenter.runAlertCommand(
            "/nonexistent/notify", title: "t", body: "b")
        MachineAlertCenter.runAlertCommand("", title: "t", body: "b")
    }

    /// A command may carry one argument of its own — `notify-push --urgent`, say — and
    /// the title and body still arrive after it.
    @Test(arguments: ["B", ""])
    func acommandMayCarryItsOwnArgument(body: String) throws {
        let seen = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("watcher-flag-\(UUID().uuidString).txt")
        let script = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("watcher-\(UUID().uuidString).sh")
        try "#!/bin/sh\nprintf '%s\\n' \"$@\" > \(seen.path).tmp && mv \(seen.path).tmp \(seen.path)\n"
            .write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: script.path)
        defer {
            try? FileManager.default.removeItem(at: script)
            try? FileManager.default.removeItem(at: seen)
            try? FileManager.default.removeItem(atPath: seen.path + ".tmp")
        }

        MachineAlertCenter.runAlertCommand("\(script.path) --urgent", title: "T", body: body)
        let lines = try publishedArguments(at: seen)
        #expect(lines == ["--urgent", "T", body.isEmpty ? "T" : body])
    }

    /// **The three switches are separate keys**, so being the watcher, being quiet, and
    /// alerting at all cannot be conflated — a laptop you are sitting at may reasonably
    /// want to alert even though the mini is on duty.
    @Test
    func thepreferencesAreDistinct() {
        let keys = Set([
            LittleHerdPreferences.alertsEnabledKey,
            LittleHerdPreferences.watchesHerdKey,
            LittleHerdPreferences.alertsSuppressedKey,
            LittleHerdPreferences.alertCommandKey,
        ])
        #expect(keys.count == 4)
    }
}

private actor WatcherTestSampler: LocalMetricsSampling {
    private var samples = 0

    func prime() {}

    func sample() -> SystemSnapshot {
        samples += 1
        return SystemSnapshot(
            timestamp: .now, readings: [:],
            memoryPressure: samples == 1 ? .critical : nil
        )
    }
}
