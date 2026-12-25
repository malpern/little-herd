import SwiftUI

extension View {
    /// Asks before a move changes which Claude account the work runs under.
    func accountChangeAlert(
        for monitor: MonitorModel?,
        on surface: PendingAccountChange.Surface
    ) -> some View {
        let pending = monitor?.pendingAccountChange.flatMap { $0.surface == surface ? $0 : nil }
        return alert(
            "Move to a different Claude account?",
            isPresented: Binding(
                get: { pending != nil },
                set: { if !$0 { monitor?.pendingAccountChange = nil } }
            ),
            presenting: pending
        ) { change in
            Button("Move Anyway") { monitor?.confirmAccountChange(change) }
            Button("Cancel", role: .cancel) {}
        } message: { change in
            Text(AccountCrossing.crosses.explanation(destination: change.destinationName) ?? "")
        }
    }
}
