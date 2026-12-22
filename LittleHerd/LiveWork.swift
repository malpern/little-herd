import Foundation

nonisolated struct LiveWork: Decodable, Sendable {
    struct Build: Decodable, Identifiable, Sendable {
        let id, host, operation, outcome: String
        let at: Double

        var title: String {
            if operation == "xcodebuild" { return "Xcode" }
            return operation.replacingOccurrences(of: "-", with: " ").capitalized
        }
    }

    let at: Double
    let missing: [String]
    let events: [Event]

    struct Event: Decodable, Identifiable, Sendable {
        let id, source, provider, project, choice: String
        let at: Double
        let target, job, host, state, lane, nextTarget: String?
        let matched, executed, consistent: Bool?
        let observation, observedHost, operation: String?
        let checkTitle, phase, route, routingReason: String?
        let sourceBlocker, remedy, revision, branch: String?
        let verifiedCount: Int?
        let builds: [Build]?
        let count: Int?

        var agent: String {
            switch provider {
            case "claude": "Claude Code"
            case "codex": "Codex"
            case "unknown": "Build"
            default: "Manual"
            }
        }

        var title: String {
            switch project {
            case "little-herd": "Little Herd"
            case "keypath": "KeyPath"
            case "known": "Known project"
            case "capacity": "Mac capacity"
            case "churn-tvos", "churn-ios": "Churn Home"
            default: project.capitalized
            }
        }

        var responseSymbol: String {
            switch choice {
            case "followed": "checkmark.bubble"
            case "declined": "xmark.bubble"
            case "bypassed": "arrow.turn.up.right"
            case "build": "person.crop.circle.dashed"
            case "detected": "hammer"
            case "check": "checklist"
            case "handoff": "arrow.right.arrow.left"
            default: "bubble.left"
            }
        }

        var response: String {
            switch choice {
            case "followed": "Reported followed"
            case "declined": "Declined"
            case "bypassed": "Bypassed"
            case "build": "Agent unknown"
            case "detected": "Build detected" + ((count ?? 1) > 1 ? " × \(count ?? 1)" : "")
            case "check": "Herd check"
            case "handoff": "Handoff · " + (state?.capitalized ?? "Unknown")
            default: "No agent report"
            }
        }
    }
}

extension LiveWork.Event {
    nonisolated var boardCheckTitle: String {
        if let checkTitle { return checkTitle }
        if let operation = operation ?? builds?.last?.operation {
            switch operation {
            case "swift-test": return "Swift tests"
            case "swift-build": return "Swift build"
            case "xcodebuild": return "Xcode build"
            default: break
            }
        }
        switch lane {
        case "suite": return "Full test suite"
        case "full": return "Full check"
        case "focused": return "Focused check"
        case "portable": return "Portable check"
        case "simulator": return "Simulator check"
        default: return "Check"
        }
    }
}
