import Foundation

/// Whether a move would carry a session into another Claude account.
///
/// A moved session continues under whatever account the destination is signed
/// in to, so work begun under one organisation could finish, and be billed and
/// stored, under another with nobody choosing it.
///
/// Only organisation ids are read and compared. The names beside them often
/// contain an email address, so the probe never sends them.
nonisolated enum AccountCrossing: Equatable, Sendable {
    case same
    case crosses
    /// One side could not be read. **Never treated as a match**: the move goes
    /// ahead, and whoever started it is told it was not checked.
    case unknown
    /// Codex: nothing here reads its account, so nothing is claimed about it.
    case notChecked

    static func between(
        _ session: AgentSession,
        and destination: DestinationReport?
    ) -> AccountCrossing {
        guard session.provider == .claude else { return .notChecked }
        guard let ours = session.accountOrganization,
              let theirs = destination?.claudeOrganization
        else { return .unknown }
        return ours == theirs ? .same : .crosses
    }

    static func between(
        _ session: AgentSession,
        and destination: MachineID,
        in herd: [DestinationAccount]
    ) -> AccountCrossing {
        between(session, and: herd.first { $0.machine == destination }?.report)
    }

    /// The few words a menu row or a destination has room for.
    var shortNote: String? {
        switch self {
        case .crosses: "different Claude account"
        case .unknown: "account not checked"
        case .same, .notChecked: nil
        }
    }

    func explanation(destination: String) -> String? {
        switch self {
        case .crosses:
            "\(destination) is signed in to a different Claude account than this "
                + "session uses. Moving it would continue the work under that account."
        case .unknown:
            "Little Herd couldn’t check that \(destination) uses the same Claude "
                + "account as this session. It will continue under \(destination)’s."
        case .same, .notChecked:
            nil
        }
    }
}

/// `claude_account=<organisation id>`, from the account's own `~/.claude.json`.
nonisolated enum ClaudeAccountOutputParser {
    static func parse(_ output: String) -> String? {
        output.split(whereSeparator: \.isNewline)
            .first { $0.hasPrefix("claude_account=") }
            .flatMap { organization($0.dropFirst("claude_account=".count)) }
    }

    /// An id and nothing else, so a malformed value reads as unknown instead
    /// of as an account that matches nothing.
    static func organization(_ value: Substring) -> String? {
        UUID(uuidString: String(value))?.uuidString.lowercased()
    }
}

/// A move waiting for a person to agree to the change of account.
struct PendingAccountChange: Equatable, Identifiable {
    /// Which window asked, so two open windows do not both raise the question.
    enum Surface { case dashboard, live }

    let session: AgentSession
    let origin: MachineID
    let destination: MachineID
    let destinationName: String
    let surface: Surface
    var id: String { "\(session.id)→\(destination.rawValue)" }
}
