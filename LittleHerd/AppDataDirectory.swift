import Foundation

/// Where this copy of Little Herd keeps the files it rewrites whole.
///
/// **One folder per app, not one for all of them.** The history and the folder
/// sizes are each read once at launch and then written back whole from memory,
/// so two copies sharing a file do not merge: the last one to save wins. On 21
/// December a test copy that knew only its own Mac was left running beside the
/// installed app. Every minute it put back the other machines' history as it
/// stood when the copy opened, and when the installed app was next opened it
/// loaded that. Three days of the Air, Linux and the NAS were gone.
///
/// Preferences never had this problem, because macOS already keeps those apart
/// by bundle identifier. This does the same for the files.
nonisolated enum AppDataDirectory {
    /// The installed app, whose folder keeps the name it has always had.
    static let releaseBundleIdentifier = "com.malpern.LittleHerd"

    /// Anything that is not exactly the installed app gets its own folder,
    /// a build with no identifier included: the mistake worth making is a test
    /// build that starts with no history, never one that writes over the real
    /// one.
    static func folderName(for bundleIdentifier: String?) -> String {
        if bundleIdentifier == releaseBundleIdentifier { return "LittleHerd" }
        return "LittleHerd-\(bundleIdentifier ?? "unidentified")"
    }

    /// The folder, created if it is not there yet.
    static func url(
        for bundleIdentifier: String? = Bundle.main.bundleIdentifier,
        in parent: URL? = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first
    ) -> URL? {
        guard let directory = parent?.appendingPathComponent(
            folderName(for: bundleIdentifier),
            isDirectory: true
        ) else { return nil }
        try? FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        return directory
    }
}
