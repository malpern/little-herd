import Foundation
import Testing

@testable import LittleHerd

/// A move must not change which Claude account the work runs under unless
/// somebody agreed to it.
@Suite("Moving between Claude accounts")
struct AccountCrossingTests {
    private static let personal = "11111111-1111-4111-8111-111111111111"
    private static let work = "22222222-2222-4222-8222-222222222222"

    private static let machines: [MachineConfiguration] = [
        .local(),
        MachineConfiguration(
            id: MachineID("linux"), name: "Linux", shortName: "Linux", hostname: "linux.invalid",
            hardwareSummary: "", platform: .linux, connection: .ssh,
            avatar: .calfMini, identityFile: nil, serverNames: [], supportsGPU: false
        ),
    ]

    private func session(_ organization: String?, provider: AgentTaskProvider = .claude) -> AgentSession {
        AgentSession(
            id: "\(provider.rawValue):s-1", provider: provider, projectName: "app",
            state: .waiting, updatedAt: .now, progress: nil,
            workingDirectory: "/work/app", accountOrganization: organization
        )
    }

    private func account(_ name: String, _ organization: String?) -> DestinationAccount {
        DestinationAccount(
            machine: MachineID(name), name: name, symbolName: "desktopcomputer",
            report: DestinationReport(
                installations: [
                    AgentInstallation(provider: .claude, version: "1", path: "/x/claude"),
                    AgentInstallation(provider: .codex, version: "1", path: "/x/codex"),
                ],
                checkouts: ["app": "/work/app"],
                claudeOrganization: organization
            ),
            mayHostSessions: true
        )
    }

    private func assemble(
        _ session: AgentSession, to organization: String?, allowing: Bool = false
    ) -> TransferAssembly.Refusal? {
        let result = TransferAssembly.request(
            session: session, from: MachineID("mini"), to: MachineID("linux"),
            in: [account("mini", Self.personal), account("linux", organization)],
            check: .xcode(scheme: "App"), allowsAccountChange: allowing
        )
        if case .failure(let refusal) = result { return refusal }
        return nil
    }

    @Test
    func aMoveIntoAnotherAccountIsRefusedUntilAgreed() {
        #expect(assemble(session(Self.work), to: Self.personal) == .crossesAccounts)
        #expect(assemble(session(Self.work), to: Self.personal, allowing: true) == nil)
        #expect(assemble(session(Self.personal), to: Self.personal) == nil)
    }

    /// The origin's own login is not the question: the desktop app can run a
    /// session under an account the machine's command line is not signed in to.
    @Test
    func theSessionsAccountDecidesRatherThanTheOriginMachines() {
        #expect(assemble(session(Self.work), to: Self.work) == nil)
    }

    @Test
    func anUnreadAccountIsAllowedAndSaidButNeverCalledTheSame() {
        for (ours, theirs) in [(nil, Self.personal), (Self.personal, nil), (nil, nil)] as [(String?, String?)] {
            #expect(assemble(session(ours), to: theirs) == nil)
            let crossing = AccountCrossing.between(session(ours), and: account("linux", theirs).report)
            #expect(crossing == .unknown)
            #expect(crossing.explanation(destination: "Linux")?.contains("couldn’t check") == true)
        }
    }

    @Test
    func codexIsNotJudgedByAClaudeAccount() {
        let codex = session(nil, provider: .codex)
        #expect(AccountCrossing.between(codex, and: account("linux", Self.work).report) == .notChecked)
        // Refused, but for its own reason and not for the account.
        #expect(assemble(codex, to: Self.work) == .sessionCannotBeMoved(.codexHandsOffItself))
    }

    @Test
    func thePlanNamesTheFlagOnlyForACrossing() {
        func plan(_ crossing: AccountCrossing) -> HerdCommand.Plan {
            HerdCommand.Plan(
                session: session(Self.work), origin: Self.machines[0],
                destination: Self.machines[1], branch: "transfer/x", crossing: crossing
            )
        }
        #expect(HerdCommand.plannedChange(plan(.crosses), json: false).contains("--allow-account-change"))
        #expect(HerdCommand.plannedChange(plan(.crosses), json: true).contains("different Claude account"))
        let unknown = HerdCommand.plannedChange(plan(.unknown), json: false)
        #expect(unknown.contains("couldn’t check"))
        #expect(!unknown.contains("--allow-account-change"))
        #expect(!HerdCommand.plannedChange(plan(.same), json: false).contains("account"))
    }

    @Test
    func theMoveMenuSaysSoAndStillLetsYouChoose() throws {
        let items = AgentMoveMenu.items(
            moving: session(Self.work), from: MachineID("mini"),
            in: [account("mini", Self.personal), account("linux", Self.personal)],
            requiresApproval: false, name: { $0.rawValue }, move: { _ in }
        )
        let item = try #require(items.first)
        #expect(item.title == "linux — different Claude account")
        #expect(item.isEnabled)
    }

    /// An older phone sends no answer about accounts, which must read as no.
    @Test
    func anOlderPhonesRequestStillDecodesAndHasNotAgreed() throws {
        let old = Data(#"{"session":"claude:x","from":"a","to":"b","dryRun":false}"#.utf8)
        let request = try HerdWire.decoder().decode(HerdWire.MoveRequest.self, from: old)
        #expect(request.allowsAccountChange == nil)
    }

    /// A drop stops and asks, on the app's own path, before anything starts.
    @Test @MainActor
    func aDropAcrossAccountsAsksAndStartsNothing() async {
        let configurations = Self.machines
        let model = MonitorModel(configurations: configurations)
        let moving = session(Self.work)
        for (machine, organization) in zip(model.machines, [Self.work, Self.personal]) {
            machine.apply(SystemSnapshot(
                timestamp: .now, readings: [:], agentSessions: [moving],
                destination: account("x", organization).report
            ))
        }
        let (origin, destination) = (model.machines[0], model.machines[1])
        model.beginTransfer(of: moving, from: origin.machine, to: destination.machine)
        #expect(model.pendingAccountChange?.destination == destination.machine)
        #expect(model.transfers.order.isEmpty)

        let answer = await model.remoteMove(HerdWire.MoveRequest(
            session: moving.id, from: origin.machine.rawValue,
            to: destination.machine.rawValue, dryRun: false
        ))
        #expect(!answer.applied)
        #expect(answer.needsAccountChange == true)
        #expect(model.transfers.order.isEmpty)
    }

    /// The real script, over real files.
    @Test
    func theProbeReadsBothAccountsAndNoNames() async throws {
        let home = try FixtureHome()
        let id = "session-account"
        try home.writeFinishedTurn(projectPath: "/work/app", sessionID: id, endedSecondsAgo: 60)
        let file = URL(fileURLWithPath: "\(home.path)/.claude/projects/fixture/\(id).jsonl")
        // The latest login wins. The bridge owner names somebody else, and text
        // that merely quotes a record is not one.
        let lines = [
            #"{"type":"attachment","attachment":{"type":"credential_org","organizationUuid":"\#(Self.personal)"}}"#,
            #"{"type":"attachment","attachment":{"type":"credential_org","organizationUuid":"\#(Self.work)"}}"#,
            #"{"type":"bridge-session","ownerOrganizationUuid":"\#(Self.personal)"}"#,
            #"{"type":"user","message":{"content":"{\"type\":\"credential_org\",\"organizationUuid\":\"\#(Self.personal)\"}"}}"#,
        ]
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data((lines.joined(separator: "\n") + "\n").utf8))
        try handle.close()
        try #"{"oauthAccount":{"organizationUuid":"\#(Self.personal)","organizationName":"someone@example.com"}}"#
            .write(toFile: "\(home.path)/.claude.json", atomically: true, encoding: .utf8)

        let snapshot = await AgentTaskProbe.readSnapshot(homeDirectory: home.path)
        #expect(snapshot.sessions.first?.accountOrganization == Self.work)
        #expect(snapshot.destination?.claudeOrganization == Self.personal)
    }
}
