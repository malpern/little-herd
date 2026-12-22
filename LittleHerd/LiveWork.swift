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

    struct MachineActivity: Decodable, Sendable {
        let runners, guests, simulators, compilers: Int

        var labels: [String] {
            var values: [String] = []
            if runners > 0 { values.append("CI running") }
            if guests > 0 { values.append(guests == 1 ? "1 VM open" : "\(guests) VMs open") }
            if simulators > 0 { values.append(simulators == 1 ? "Simulator open" : "Simulators open") }
            if compilers > 0 { values.append("Build tools active") }
            return values
        }
    }

    let at: Double
    let missing: [String]
    let events: [Event]
    let machineActivity: [String: MachineActivity]?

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
        let waitReasons: [String: [String]]?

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
        if target != nil && job == nil && project != "capacity" {
            switch lane {
            case "full", "focused": return "\(title) macOS check"
            case "portable": return "\(title) portable check"
            case "simulator": return "\(title) simulator check"
            default: return "\(title) check"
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

extension LiveWork.Event {
    nonisolated var waitSummary: String? {
        guard target == "wait", let waitReasons else { return nil }
        let names = [("air", "Air"), ("mini", "Mini"), ("linux", "Linux")]
        let labels = [
            ("memory pressure", "memory pressure"),
            ("VM and CI overlap", "CI + VM"),
            ("high normalized load", "busy"),
            ("low CPU idle", "CPU busy"),
            ("no confirmed free slot", "slots full"),
            ("two or more CI workers", "CI busy"),
            ("recent swap outs", "memory pressure"),
            ("disk reserve", "disk low"),
            ("specify --runtime", "needs a simulator"),
            ("simulator processes present", "simulator open"),
            ("stale or clock skew", "data stale")
        ]
        let parts = names.compactMap { host, name -> String? in
            guard let reasons = waitReasons[host], !reasons.isEmpty else { return nil }
            let label = labels.first(where: { reasons.contains($0.0) })?.1 ?? "unavailable"
            return "\(name) \(label)"
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
