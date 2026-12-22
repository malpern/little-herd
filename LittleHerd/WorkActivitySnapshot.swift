import Foundation

/// The paired phone's view of the placement feed. Commands, checkout paths,
/// and session identifiers do not belong in check records.
nonisolated struct WorkActivitySnapshot: Codable, Equatable, Sendable {
    static let path = "/work-activity"
    static let currentVersion = 1

    let version: Int
    let at: Double
    let unavailable: [String]
    let checks: [Check]

    enum Host: String, Codable, CaseIterable, Identifiable, Sendable {
        case air, mini, linux

        var id: Self { self }
        var title: String { self == .linux ? "Linux" : rawValue.capitalized }
        var avatar: String {
            switch self {
            case .air: "chick-laptop"
            case .mini: "calf-mini"
            case .linux: "rabbit-nuc"
            }
        }
    }

    enum Status: String, Codable, Sendable {
        case suggested, planned, queued, preparing, running, verifying
        case waiting, blocked, unconfirmed, passed, failed, stopped

        var isFinished: Bool {
            self == .passed || self == .failed || self == .stopped
        }

        var title: String { rawValue.capitalized }
    }

    struct Check: Codable, Identifiable, Equatable, Sendable {
        let id: String
        let at: Double
        let source: Host
        let provider: String
        let project: String
        let title: String
        let status: Status
        let suggested: Host?
        let waitSuggested: Bool
        let planned: Host?
        let started: Host?
        let observed: Host?
        let reason: String?
        let evidence: String?
        let verifiedCount: Int?
        let attempts: [Attempt]
        let earlierFailure: Bool

        var machine: Host { started ?? source }

        /// A cold load, agent report, timing match or replayed completed
        /// receipt cannot play the remote-start transition.
        func justStartedRemotely(after previous: Self?) -> Bool {
            guard let previous, id == previous.id, previous.started == nil,
                  let started, started != source,
                  status == .running || status == .verifying else { return false }
            return true
        }
    }

    struct Attempt: Codable, Identifiable, Equatable, Sendable {
        let id: String
        let host: Host
        let at: Double
        let passed: Bool
    }
}
