import Foundation

nonisolated struct LabSnapshot: Codable, Hashable, Sendable {
    nonisolated struct Lane: Codable, Hashable, Identifiable, Sendable {
        let provider: String
        let limit, occupied: Int
        var id: String { provider }
        var open: Int { max(0, limit - occupied) }
        var name: String { provider == "tart" ? "Tart" : "Parallels" }
    }

    nonisolated struct Guest: Codable, Hashable, Identifiable, Sendable {
        let id, provider, state: String
        let requestID, macOS, lane, tenant, requester: String?
        let expiresAt, createdAt: Double?
        let countsTowardCapacity, cleanupFailed: Bool
        let check: Check?
        let setup: Setup?

        func stateTitle(at sample: Double) -> String {
            if cleanupFailed { return "Cleanup needs attention" }
            if !countsTowardCapacity, let expiresAt, expiresAt <= sample {
                return "Expired · awaiting cleanup"
            }
            switch state {
            case "created", "provisioning": return "Provisioning"
            case "settling": return "Waiting for the desktop"
            case "ready": return "Ready"
            case "provisioning-failed", "settling-failed", "verification-failed", "managed-policy-failed":
                return "Setup failed"
            case "destroyed": return "Cleaning up"
            default: return "State unavailable"
            }
        }

        var reportedCheck: Check? {
            guard countsTowardCapacity, !cleanupFailed, state == "ready",
                  check?.kind == "keypath-virtual-remap", check?.phase != nil
            else { return nil }
            return check
        }
    }

    nonisolated struct Check: Codable, Hashable, Sendable {
        enum Phase: String, Sendable {
            case running, passed, failed, interrupted

            var title: String {
                switch self {
                case .running: "Running"
                case .passed: "Passed"
                case .failed: "Failed"
                case .interrupted: "Interrupted"
                }
            }

            var symbol: String {
                switch self {
                case .running: "play.circle.fill"
                case .passed: "checkmark.circle.fill"
                case .failed: "xmark.circle.fill"
                case .interrupted: "pause.circle.fill"
                }
            }

        }

        let kind, status: String
        let milestone: String?
        let confirmedAt: Double?
        let startedAt: Double?
        let typical: Typical?

        var phase: Phase? { Phase(rawValue: status) }
        var title: String { "Virtual remap" }

        var confirmation: String? {
            switch milestone {
            case "signed-app-verified": "Signed app verified"
            case "baseline-verified": "Baseline verified"
            case "remap-verified": "Remap verified"
            case "relaunch-verified": "Remap verified after reopening"
            default: nil
            }
        }
    }

    nonisolated struct Typical: Codable, Hashable, Sendable {
        let lowSeconds, highSeconds, sampleCount: Int
        let source: String

        var label: String? {
            guard 0 < lowSeconds, lowSeconds < highSeconds, highSeconds <= 7_200 else { return nil }
            if lowSeconds >= 60, lowSeconds.isMultiple(of: 60), highSeconds.isMultiple(of: 60) {
                return "Usually \(lowSeconds / 60)–\(highSeconds / 60) min total"
            }
            return "Usually \(lowSeconds)–\(highSeconds) s total"
        }
    }

    nonisolated struct Setup: Codable, Hashable, Sendable {
        let stage: String
        let startedAt: Double
        let typical: Typical

        var title: String {
            switch stage {
            case "account": "Setting up the guest account"
            case "desktop": "Checking the desktop"
            case "install": "Preparing KeyPath installation"
            case "observer": "Preparing the keyboard check"
            case "calibrate": "Calibrating the keyboard"
            case "onboarding": "Setting up KeyPath"
            case "consent": "Verifying KeyPath permissions"
            case "verify": "Checking the KeyPath runtime"
            default: "Preparing KeyPath"
            }
        }
    }

    static func elapsed(since started: Double?, at sample: Double) -> String? {
        guard let started, started > 0, sample.isFinite, started <= sample else { return nil }
        let seconds = Int(min(sample - started, 86_400))
        return seconds < 60 ? "\(seconds) s elapsed" : "\(seconds / 60) min elapsed"
    }

    nonisolated struct Request: Codable, Hashable, Identifiable, Sendable {
        let id, provider: String
        let macOS, lane, tenant, requester: String?
        let since: Double
    }

    nonisolated struct Health: Codable, Hashable, Sendable {
        let diskFreeGiB: Int?
        let diskReserveGiB, overdue, cleanupFailed: Int
        let parallelsSession: Bool

        var diskReady: Bool? { diskFreeGiB.map { $0 >= diskReserveGiB } }
        var needsAttention: Bool {
            diskReady == false || !parallelsSession || overdue > 0 || cleanupFailed > 0
        }
    }

    let version: Int
    let at: Double
    let lanes: [Lane]
    let guests: [Guest]
    let waiting, admitting: [Request]
    let health: Health
}
