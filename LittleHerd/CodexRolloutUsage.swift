import Foundation

/// Codex's own account limits, read out of the files it already writes.
///
/// Every rollout carries the rate limits the API returned, per turn, in the
/// same `token_count` entry that records the context size:
///
///     "primary":{"used_percent":100.0,"window_minutes":10080,
///                "resets_at":1786388138}
///
/// That is the figure CodexBar exists to supply, first-party and on disk —
/// found populated in 216 rollouts on this Mac. Reading it here removes the
/// app's most fragile dependency for one of its two providers: CodexBar is
/// another developer's application, it scrapes an `NSURLCache`, and it has to
/// be *running* — the day it was not, this Mac showed no Codex limit at all
/// while the weekly window sat at 100% with two hours to go.
///
/// Claude has no equivalent. `rateLimits` appears in its transcripts and is
/// `null` in all 1,083 occurrences here, so CodexBar remains the only source
/// for that half.
///
/// A file also travels where a running GUI app cannot: this is readable over
/// ssh, which is what would finally make usage a herd-wide reading rather than
/// something known only about the Mac you are sitting at.
nonisolated struct CodexRolloutUsage: Sendable {
    /// The blocks the API returns. Both may be present, neither may be, and
    /// which of them is called "primary" is Codex's business rather than a
    /// statement about which one is about to stop you.
    struct Window: Equatable, Sendable {
        let usedPercent: Double
        let windowMinutes: Int
        let resetsAt: Date?
    }

    struct Reading: Equatable, Sendable {
        let windows: [Window]
        let observedAt: Date

        /// The one that will stop you first: the fullest, and on an exact tie
        /// the shorter window.
        ///
        /// The tie-break is copied from `AIUsageLimitsParser.blockingWindow`
        /// rather than reasoned out again, and a test caught them disagreeing
        /// when it was. Which window deserves the tie is genuinely arguable —
        /// a weekly cap at 90% is worse news, a five-hourly one bites sooner —
        /// and exact ties are rare enough that being *consistent* between the
        /// two sources matters more than the answer. One provider reading
        /// differently depending on which file it came from would be a bug
        /// nobody could reproduce.
        var blocking: Window? {
            windows.max {
                $0.usedPercent == $1.usedPercent
                    ? $0.windowMinutes > $1.windowMinutes
                    : $0.usedPercent < $1.usedPercent
            }
        }
    }

    static var defaultDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: ".codex/sessions")
    }

    /// The most recent reading across the newest rollouts.
    ///
    /// Newest few only. Limits are an account-wide fact, so any session's copy
    /// is as good as another's — what matters is which was written last, and
    /// reading every rollout on the disk to learn one number would cost what
    /// the seeding scan costs, every time.
    static func latest(
        directory: URL = defaultDirectory,
        fileLimit: Int = 6
    ) async -> Reading? {
        var best: Reading?
        for file in newestRollouts(in: directory, limit: fileLimit) {
            guard let reading = read(file) else { continue }
            if best == nil || reading.observedAt > best!.observedAt {
                best = reading
            }
        }
        return best
    }

    static func newestRollouts(in directory: URL, limit: Int) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else {
            return []
        }
        let files = enumerator.compactMap { $0 as? URL }
            .filter { $0.pathExtension == "jsonl" }
        return files
            .map { url -> (URL, Date) in
                let modified = (try? url.resourceValues(
                    forKeys: [.contentModificationDateKey]
                ).contentModificationDate) ?? .distantPast
                return (url, modified)
            }
            .sorted { $0.1 > $1.1 }
            .prefix(max(limit, 0))
            .map(\.0)
    }

    /// The last populated block in one rollout.
    ///
    /// Read backwards from the end, because limits are appended and only the
    /// newest one describes now. This comment said "from the end" for four
    /// months while the code read every line from the start, once a minute.
    /// With a 170 MB and a 325 MB rollout among the newest six, that was 94% of
    /// what the whole app cost: 41% of a core, to find an entry 8 KB from the
    /// end of the file.
    ///
    /// Nothing caps how far back it looks. A rollout with no limits in it is
    /// still read whole, so the answer does not depend on where the entry is.
    ///
    /// - Parameters:
    ///   - chunkSize: how much is read at a time. A parameter so a test can make
    ///     an entry straddle two reads.
    ///   - didRead: told the size of each read, so a test can hold this to
    ///     stopping early. The answer is the same either way, which is how
    ///     reading the whole file went unnoticed.
    static func read(
        _ url: URL,
        chunkSize: Int = 256 * 1024,
        didRead: (Int) -> Void = { _ in }
    ) -> Reading? {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return nil
        }
        defer { try? handle.close() }
        guard var offset = try? handle.seekToEnd() else { return nil }

        // The pieces of the line that began before the chunk just read, last
        // piece first. Joined only once its start is found: single entries run
        // to megabytes, and joining at every chunk would copy them repeatedly.
        var unfinished: [Data] = []

        while offset > 0, !Task.isCancelled {
            let count = min(UInt64(max(chunkSize, 1)), offset)
            offset -= count
            // Drained each time, or a rollout that is read whole is also held
            // whole.
            guard let chunk = autoreleasepool(invoking: { () -> Data? in
                guard (try? handle.seek(toOffset: offset)) != nil else { return nil }
                return try? handle.read(upToCount: Int(count))
            }), chunk.count == Int(count) else {
                return nil
            }
            didRead(chunk.count)

            var end = chunk.endIndex
            while let newline = chunk[..<end].lastIndex(of: 0x0A) {
                unfinished.append(chunk[chunk.index(after: newline) ..< end])
                if let found = reading(joining: unfinished) { return found }
                unfinished.removeAll(keepingCapacity: true)
                end = newline
            }
            unfinished.append(chunk[..<end])
        }
        return Task.isCancelled ? nil : reading(joining: unfinished)
    }

    /// One line's reading, from the pieces it was read in, last piece first.
    ///
    /// Filtered by a byte search before any JSON is parsed: a rollout is mostly
    /// messages and reasoning, and parsing all of it to find a handful of
    /// entries would be the whole cost. A line still being written does not
    /// parse, and the search moves on to the one before it.
    private static func reading(joining pieces: [Data]) -> Reading? {
        let line = pieces.count == 1
            ? pieces[0]
            : pieces.reversed().reduce(into: Data()) { $0.append($1) }
        guard line.range(of: marker) != nil,
              let entry = try? JSONSerialization.jsonObject(with: line)
                as? [String: Any],
              let payload = entry["payload"] as? [String: Any],
              let limits = payload["rate_limits"] as? [String: Any]
        else {
            return nil
        }

        let windows = ["primary", "secondary"].compactMap { window(limits[$0]) }
        guard !windows.isEmpty else { return nil }
        return Reading(
            windows: windows,
            observedAt: timestamp(entry) ?? .distantPast
        )
    }

    private static let marker = Data("\"rate_limits\"".utf8)

    private static func window(_ raw: Any?) -> Window? {
        guard let block = raw as? [String: Any],
              let used = block["used_percent"] as? Double,
              let minutes = block["window_minutes"] as? Int
        else {
            return nil
        }
        return Window(
            usedPercent: used,
            windowMinutes: minutes,
            resetsAt: (block["resets_at"] as? Double).map {
                Date(timeIntervalSince1970: $0)
            }
        )
    }

    private static func timestamp(_ entry: [String: Any]) -> Date? {
        guard let raw = entry["timestamp"] as? String else { return nil }
        // Built here rather than shared: a formatter is not Sendable, and this
        // runs off the main actor. Codex stamps entries with fractional
        // seconds, which the default options refuse outright.
        let formatter = ISO8601DateFormatter()
        if let plain = formatter.date(from: raw) { return plain }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: raw)
    }
}

/// The same reading, when it arrives from a probe rather than from local files.
///
/// A remote machine cannot run the reader above — it runs a shell script over
/// ssh — so the extraction happens there and the interpretation happens here.
/// One line, the newest reading that machine has, in the order the probe found
/// it: timestamp, then each window's used percent, minutes and reset.
nonisolated enum AgentUsageOutputParser {
    static func parse(_ output: String) -> AIUsageLimit? {
        output.split(whereSeparator: \.isNewline)
            .compactMap(parseLine)
            .max { $0.updatedAt < $1.updatedAt }
    }

    private static func parseLine(_ line: Substring) -> AIUsageLimit? {
        let fields = line.split(
            separator: "\t",
            maxSplits: 7,
            omittingEmptySubsequences: false
        )
        guard fields.count == 8,
              fields[0] == "agent_usage=codex",
              let observed = timestamp(String(fields[1]))
        else {
            return nil
        }

        let windows = [
            window(fields[2], fields[3], fields[4]),
            window(fields[5], fields[6], fields[7]),
        ].compactMap(\.self)
        guard let blocking = CodexRolloutUsage.Reading(
            windows: windows,
            observedAt: observed
        ).blocking else {
            return nil
        }

        return AIUsageLimit(
            provider: .codex,
            remainingPercent: min(max(100 - blocking.usedPercent, 0), 100),
            windowMinutes: blocking.windowMinutes,
            resetsAt: blocking.resetsAt,
            updatedAt: observed
        )
    }

    /// The probe writes -1 for a window the API did not report, because an
    /// absent limit and a limit at zero percent are not the same thing and an
    /// empty field would not tell them apart.
    private static func window(
        _ used: Substring,
        _ minutes: Substring,
        _ resets: Substring
    ) -> CodexRolloutUsage.Window? {
        guard let usedPercent = Double(used), usedPercent >= 0,
              let windowMinutes = Int(minutes), windowMinutes > 0
        else {
            return nil
        }
        return CodexRolloutUsage.Window(
            usedPercent: usedPercent,
            windowMinutes: windowMinutes,
            resetsAt: Double(resets).flatMap {
                $0 > 0 ? Date(timeIntervalSince1970: $0) : nil
            }
        )
    }

    private static func timestamp(_ raw: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        if let plain = formatter.date(from: raw) { return plain }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: raw)
    }
}
