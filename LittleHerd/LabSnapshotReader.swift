import Foundation

nonisolated enum LabSnapshotReader {
    static func read() -> LabSnapshot? {
        try? JSONDecoder().decode(LabSnapshot.self, from: WorkReader.read(["lab", "--json"]))
    }
}

/// The phone only asks while its Lab screen is open. Share one bounded probe
/// across simultaneous requests and reuse very recent results.
@MainActor
final class LabSnapshotSource {
    private var reading: LabSnapshot?
    private var attemptedAt: Date?
    private var inFlight: Task<LabSnapshot?, Never>?

    func snapshot() async -> LabSnapshot? {
        if let inFlight {
            return await inFlight.value
        }
        if let attemptedAt, Date.now.timeIntervalSince(attemptedAt) < 4 {
            return reading
        }
        let scan = Task.detached(priority: .utility) { () -> LabSnapshot? in
            guard let snapshot = LabSnapshotReader.read(), snapshot.version == 1,
                  abs(Date.now.timeIntervalSince1970 - snapshot.at) < 30
            else { return nil }
            return snapshot
        }
        inFlight = scan
        let result = await scan.value
        inFlight = nil
        attemptedAt = .now
        reading = result
        return result
    }
}
