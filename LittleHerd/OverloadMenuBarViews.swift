import SwiftUI

/// When Little Herd has an item in the menu bar.
///
/// Two stored switches rather than one stored choice, so an install that had
/// the item on keeps it and one that had it off gains only the warning.
nonisolated enum MenuBarVisibility: CaseIterable, Identifiable, Sendable {
    case always, whenOverloaded, never

    var id: Self { self }

    init(alwaysShown: Bool, showsOverload: Bool) {
        self = alwaysShown ? .always : showsOverload ? .whenOverloaded : .never
    }

    var alwaysShown: Bool { self == .always }
    var showsOverload: Bool { self != .never }

    func isInserted(isOverloaded: Bool) -> Bool {
        alwaysShown || (showsOverload && isOverloaded)
    }

    var title: LocalizedStringResource {
        switch self {
        case .always: "Always"
        case .whenOverloaded: "Only when this Mac is overloaded"
        case .never: "Never"
        }
    }
}

/// The red item. Drawn as a picture because the menu bar turns ordinary labels
/// into its own single colour, and red is the point.
struct OverloadMenuBarLabel: View {
    let overload: MacOverload
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        if let image {
            Image(nsImage: image)
                .accessibilityLabel(Text(overload.title))
        } else {
            Label(overload.label, systemImage: overload.symbolName)
        }
    }

    private var image: NSImage? {
        let renderer = ImageRenderer(content: OverloadPill(overload: overload))
        renderer.scale = max(displayScale, 2)
        let image = renderer.nsImage
        image?.isTemplate = false
        return image
    }
}

struct OverloadPill: View {
    let overload: MacOverload

    /// A shade deeper than the system red, so white stays readable at this size
    /// over a light or a dark menu bar.
    static let red = Color(red: 0.84, green: 0.11, blue: 0.13)

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: overload.symbolName)
                .font(.system(size: 10, weight: .bold))
            Text(overload.label)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 7)
        .frame(height: 18)
        .background(Self.red, in: RoundedRectangle(cornerRadius: 5))
        .fixedSize()
    }
}

/// The top of the panel while this Mac is overloaded: what is wrong, and the
/// way to what is causing it.
struct OverloadPanelHeader: View {
    let overload: MacOverload
    let showCause: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: overload.symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.red)
                    .frame(width: 28, height: 28)
                    .background(.red.opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(overload.title).font(.headline)
                    Text(overload.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            Button("See What’s Using It", action: showCause)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}
