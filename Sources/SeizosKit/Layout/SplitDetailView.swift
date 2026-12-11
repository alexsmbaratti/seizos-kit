//
//  SplitDetailView.swift
//  SeizosKit
//
//  Created by Alex Baratti on 3/18/26.
//

import SwiftUI

#if os(iOS) || os(visionOS)
    import UIKit
#endif

/// A detail layout that shows a header above two content columns.
///
/// When the available width is at least `wideThreshold`, `leading` and
/// `trailing` sit side by side (leading takes `widthRatio` of the width).
/// Otherwise they stack. If either column has no content, the other fills
/// the full width. Pass `isSwapped: true` to exchange their positions
/// (trailing first when stacked, trailing on the leading side when wide);
/// each keeps its own width. On a hinged device (iOS and visionOS 27.1+) that
/// is partially folded, the columns split evenly (`foldedWidthRatio`) instead
/// of by `widthRatio`; fully open or closed, `widthRatio` applies. The switch is driven by the width the view is
/// actually given rather than the size class, so it behaves correctly in
/// Split View and Stage Manager. Both arrangements share the same subviews,
/// so content keeps its state and animates between them.
public struct SplitDetailView<
    HeaderContent: View,
    LeadingContent: View,
    TrailingContent: View
>: View {
    let headerContent: HeaderContent
    let leadingContent: LeadingContent
    let trailingContent: TrailingContent
    let widthRatio: CGFloat
    let foldedWidthRatio: CGFloat
    let wideThreshold: CGFloat
    let spacing: CGFloat
    let isSwapped: Bool

    @State private var isPartiallyFolded = false

    public init(
        widthRatio: CGFloat = 3 / 5,
        foldedWidthRatio: CGFloat = 1 / 2,
        wideThreshold: CGFloat = 700,
        spacing: CGFloat = 16,
        isSwapped: Bool = false,
        @ViewBuilder header: () -> HeaderContent,
        @ViewBuilder leading: () -> LeadingContent,
        @ViewBuilder trailing: () -> TrailingContent
    ) {
        self.widthRatio = widthRatio
        self.foldedWidthRatio = foldedWidthRatio
        self.wideThreshold = wideThreshold
        self.spacing = spacing
        self.isSwapped = isSwapped
        self.headerContent = header()
        self.leadingContent = leading()
        self.trailingContent = trailing()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            headerContent
            SplitColumnsLayout(
                widthRatio: isPartiallyFolded ? foldedWidthRatio : widthRatio,
                wideThreshold: wideThreshold,
                spacing: spacing,
                isSwapped: isSwapped
            ) {
                leadingContent
                trailingContent
            }
        }
        #if os(iOS) || os(visionOS)
            .background {
                if #available(iOS 27.1, visionOS 27.1, *) {
                    HingeObserver(isPartiallyOpen: $isPartiallyFolded)
                        .allowsHitTesting(false)
                }
            }
        #endif
    }
}

#if os(iOS) || os(visionOS)
    /// Reports whether the device's hinge is partially open, using
    /// `UIHingeInteraction` (UIKit has no SwiftUI counterpart yet).
    @available(iOS 27.1, visionOS 27.1, *)
    private struct HingeObserver: UIViewRepresentable {
        @Binding var isPartiallyOpen: Bool

        func makeUIView(context: Context) -> UIView {
            let view = UIView()
            let isPartiallyOpen = $isPartiallyOpen
            view.addInteraction(
                UIHingeInteraction { _, update in
                    isPartiallyOpen.wrappedValue =
                        update.hinge?.status == .partiallyOpen
                }
            )
            return view
        }

        func updateUIView(_ uiView: UIView, context: Context) {}
    }
#endif

/// Places exactly two subviews: side by side when wide, stacked when narrow.
///
/// A column that measures zero height (e.g. its content is all conditional and
/// currently absent) is treated as empty: the other column fills the full
/// width and no spacing is added.
private struct SplitColumnsLayout: Layout {
    var widthRatio: CGFloat
    var wideThreshold: CGFloat
    var spacing: CGFloat
    var isSwapped: Bool

    private struct Arrangement {
        var leading: CGRect
        var trailing: CGRect
        var height: CGFloat
        var isSideBySide = false

        /// Exchanges the two columns' positions; each keeps its own size.
        func swapped() -> Arrangement {
            var a = self
            if isSideBySide {
                a.leading.origin.x = trailing.maxX - leading.width
                a.trailing.origin.x = leading.minX
            } else {
                let gap = trailing.minY - leading.maxY
                a.trailing.origin.y = leading.minY
                let hasBoth = trailing.height > 0 && leading.height > 0
                a.leading.origin.y = trailing.height + (hasBoth ? gap : 0)
            }
            return a
        }
    }

    private func isEmpty(_ subview: LayoutSubview, width: CGFloat) -> Bool {
        subview.sizeThatFits(.init(width: width, height: nil)).height <= 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> Arrangement {
        let result = naturalArrangement(width: width, subviews: subviews)
        return isSwapped ? result.swapped() : result
    }

    private func naturalArrangement(width: CGFloat, subviews: Subviews)
        -> Arrangement
    {
        func height(_ index: Int, _ w: CGFloat) -> CGFloat {
            subviews[index].sizeThatFits(.init(width: w, height: nil)).height
        }

        let leadingEmpty = isEmpty(subviews[0], width: width)
        let trailingEmpty = isEmpty(subviews[1], width: width)

        // Single column: whichever side has content takes the full width.
        if leadingEmpty || trailingEmpty {
            let lh = leadingEmpty ? 0 : height(0, width)
            let th = trailingEmpty ? 0 : height(1, width)
            let gap = (lh > 0 && th > 0) ? spacing : 0
            return Arrangement(
                leading: CGRect(x: 0, y: 0, width: width, height: lh),
                trailing: CGRect(x: 0, y: lh + gap, width: width, height: th),
                height: lh + gap + th
            )
        }

        if width >= wideThreshold {
            let usable = width - spacing
            let lw = usable * widthRatio
            let tw = usable - lw
            let lh = height(0, lw)
            let th = height(1, tw)
            return Arrangement(
                leading: CGRect(x: 0, y: 0, width: lw, height: lh),
                trailing: CGRect(x: lw + spacing, y: 0, width: tw, height: th),
                height: max(lh, th),
                isSideBySide: true
            )
        }

        let lh = height(0, width)
        let th = height(1, width)
        return Arrangement(
            leading: CGRect(x: 0, y: 0, width: width, height: lh),
            trailing: CGRect(
                x: 0,
                y: lh + spacing,
                width: width,
                height: th
            ),
            height: lh + spacing + th
        )
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.width ?? wideThreshold
        return CGSize(
            width: width,
            height: arrange(width: width, subviews: subviews).height
        )
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        guard subviews.count == 2 else { return }
        let arrangement = arrange(width: bounds.width, subviews: subviews)
        for (index, rect) in [arrangement.leading, arrangement.trailing]
            .enumerated()
        {
            subviews[index].place(
                at: CGPoint(
                    x: bounds.minX + rect.minX,
                    y: bounds.minY + rect.minY
                ),
                anchor: .topLeading,
                proposal: .init(width: rect.width, height: nil)
            )
        }
    }
}

#Preview {
    ScrollView {
        SplitDetailView(
            header: {
                VStack {
                    LeadingText("Hello, World")
                        .font(.title)
                        .bold()
                    LeadingText("Hello, World")
                        .foregroundStyle(.secondary)
                        .font(.headline)
                    Divider()
                }
            },
            leading: {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.red.opacity(0.3))
                    .frame(height: 300)
                    .overlay(Text("Leading"))
            },
            trailing: {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.blue.opacity(0.3))
                    .frame(height: 200)
                    .overlay(Text("Trailing"))
            }
        )
        .padding([.leading, .bottom, .trailing])
    }
}
