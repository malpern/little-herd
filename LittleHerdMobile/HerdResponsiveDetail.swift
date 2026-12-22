import SwiftUI

/// Continuous content stays in one scroll view on narrow displays. In a roomier
/// window, the system can give the overview and detail their own regions.
struct HerdResponsiveDetail<Primary: View, Secondary: View, Compact: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder let primary: () -> Primary
    @ViewBuilder let secondary: () -> Secondary
    @ViewBuilder let compact: () -> Compact

    var body: some View {
        GeometryReader { geometry in
            if #available(iOS 27.1, *), !typeSize.isAccessibilitySize,
               let axis = arrangementAxis(in: geometry) {
                ArrangementView { primary() } secondary: { secondary() }
                    .arrangementViewStyle(.split.axes(axis))
            } else {
                compact()
            }
        }
    }

    @available(iOS 27.1, *)
    private func arrangementAxis(in geometry: GeometryProxy) -> Axis.Set? {
        HerdDetailLayout.axis(in: geometry.size, fold: geometry.reservedRegions(kind: .division).first?.frame)
    }
}

enum HerdDetailLayout {
    static func axis(in size: CGSize, fold: CGRect?) -> Axis.Set? {
        if let fold {
            if fold.height > fold.width {
                return min(fold.minX, size.width - fold.maxX) >= 250 ? .horizontal : nil
            }
            return min(fold.minY, size.height - fold.maxY) >= 205 ? .vertical : nil
        }
        return size.width >= 680 && size.width > size.height ? .horizontal : nil
    }
}

extension GeometryProxy {
    /// A side-by-side fold can separate the machine cards. A tabletop fold
    /// leaves the dashboard as continuous vertical scrolling content.
    var verticalFold: CGRect? {
        guard #available(iOS 27.1, *) else { return nil }
        return reservedRegions(kind: .division).map(\.frame).first {
            $0.height > $0.width && $0.minX >= 140 && size.width - $0.maxX >= 140
        }
    }
}
