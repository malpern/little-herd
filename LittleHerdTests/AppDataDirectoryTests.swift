import Foundation
import Testing
@testable import LittleHerd

/// Two copies of Little Herd running at once, which is ordinary on a Mac where
/// it is also being built.
@MainActor
struct AppDataDirectoryTests {
    private static let release = AppDataDirectory.releaseBundleIdentifier
    private static let debug = "com.malpern.LittleHerd.dev"

    private func withFolder(
        _ body: @MainActor (URL) async throws -> Void
    ) async throws {
        let parent = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("lh-data-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: parent, withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: parent) }
        try await body(parent)
    }

    /// Moving it would look like losing a month of history.
    @Test
    func theInstalledAppKeepsItsFolder() async throws {
        try await withFolder { parent in
            let folder = try #require(
                AppDataDirectory.url(for: Self.release, in: parent)
            )
            #expect(folder.lastPathComponent == "LittleHerd")
            #expect(FileManager.default.fileExists(atPath: folder.path))
        }
    }

    @Test
    func everyOtherCopyGetsItsOwn() {
        let names = [
            Self.release, Self.debug, "com.malpern.LittleHerd.ChecksQA", nil,
        ].map(AppDataDirectory.folderName(for:))
        #expect(Set(names).count == names.count)
    }

    /// The suite runs inside the debug app, so its own folder must not be the
    /// installed app's either.
    @Test
    func theseTestsDoNotRunInTheInstalledAppsFolder() {
        #expect(
            AppDataDirectory.folderName(for: Bundle.main.bundleIdentifier)
                != "LittleHerd"
        )
    }

    /// What happened on 21 December: a test copy that knew only its own Mac
    /// saved last, and the installed app then opened to a history with three
    /// days of every other machine missing.
    @Test
    func aTestCopySavingLastLeavesTheInstalledAppsHistoryAlone() async throws {
        try await withFolder { parent in
            let start = Date.now.addingTimeInterval(-6 * 3_600)
            let mac = MachineID("local"), linux = MachineID("linux")
            func record(
                _ range: Range<Int>, _ machines: [MachineID],
                in store: MetricHistoryStore
            ) async {
                for index in range {
                    for machine in machines {
                        await store.record(
                            machine: machine, series: .metric(.cpu), value: 1,
                            at: start.addingTimeInterval(
                                Double(index) * MetricHistoryStore.bucketDuration
                            )
                        )
                    }
                }
            }

            let installed = MetricHistoryStore.makeDefault(
                in: AppDataDirectory.url(for: Self.release, in: parent)
            )
            await record(0..<10, [mac, linux], in: installed)
            await installed.flush()

            // Opened beside it, exactly as the app opens its own store.
            let testCopy = MetricHistoryStore.makeDefault(
                in: AppDataDirectory.url(for: Self.debug, in: parent)
            )
            await record(10..<20, [mac, linux], in: installed)
            await record(10..<20, [mac], in: testCopy)
            await installed.flush()
            await testCopy.flush()

            let reopened = MetricHistoryStore.makeDefault(
                in: AppDataDirectory.url(for: Self.release, in: parent)
            )
            #expect(
                await reopened.samples(
                    machine: linux, series: .metric(.cpu)
                ).count == 20
            )
            let testCopyReopened = MetricHistoryStore.makeDefault(
                in: AppDataDirectory.url(for: Self.debug, in: parent)
            )
            #expect(
                await testCopyReopened.samples(
                    machine: mac, series: .metric(.cpu)
                ).count == 10
            )
        }
    }

    /// The same mistake in the other file each copy rewrites whole.
    @Test
    func aTestCopySavingLastLeavesTheInstalledAppsFolderSizesAlone() async throws {
        try await withFolder { parent in
            @MainActor func open(_ identifier: String) -> FolderSizeStore {
                FolderSizeStore(fileURL: FolderSizeStore.defaultFileURL(
                    in: AppDataDirectory.url(for: identifier, in: parent)
                ))
            }
            let mac = MachineID("local")
            let installed = open(Self.release)
            let testCopy = open(Self.debug)
            installed.record([], machine: mac, path: "/Users")
            testCopy.record([], machine: mac, path: "/tmp")

            #expect(open(Self.release).scan(machine: mac, path: "/Users") != nil)
            #expect(open(Self.release).scan(machine: mac, path: "/tmp") == nil)
        }
    }
}
