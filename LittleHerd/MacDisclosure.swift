import AppKit
import SwiftUI

struct MacDisclosureButton: NSViewRepresentable {
    @Binding var isExpanded: Bool
    var accessibilityName: String?
    @Environment(\.isEnabled) private var isEnabled

    func makeCoordinator() -> Coordinator {
        Coordinator(isExpanded: $isExpanded)
    }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton()
        button.title = ""
        button.setButtonType(.pushOnPushOff)
        button.bezelStyle = .disclosure
        button.controlSize = .small
        button.target = context.coordinator
        button.action = #selector(Coordinator.changeState(_:))
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.isExpanded = $isExpanded
        let state: NSControl.StateValue = isExpanded ? .on : .off
        if button.state != state { button.state = state }
        button.isEnabled = isEnabled
        button.setAccessibilityLabel(accessibilityName)
    }

    final class Coordinator: NSObject {
        var isExpanded: Binding<Bool>

        init(isExpanded: Binding<Bool>) {
            self.isExpanded = isExpanded
        }

        @objc func changeState(_ button: NSButton) {
            isExpanded.wrappedValue = button.state == .on
        }
    }
}

struct MacDisclosureLabel<Label: View>: View {
    @Binding var isExpanded: Bool
    @ViewBuilder let label: () -> Label

    var body: some View {
        HStack(spacing: 4) {
            MacDisclosureButton(isExpanded: $isExpanded)
                .frame(width: 14, height: 14)
                .accessibilityHidden(true)
            Button {
                isExpanded.toggle()
            } label: {
                label().contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
        }
    }
}

struct MacDisclosureGroupStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            MacDisclosureLabel(isExpanded: configuration.$isExpanded) {
                configuration.label
            }
            if configuration.isExpanded {
                configuration.content.padding(.leading, 18)
            }
        }
    }
}
