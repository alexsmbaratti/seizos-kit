//
//  SplitDetailView.swift
//  SeizosKit
//
//  Created by Alex Baratti on 3/18/26.
//

import SwiftUI

/// A detail layout that shows a header above two content columns.
///
/// When the available width is at least `wideThreshold`, `leading` and
/// `trailing` sit side by side (leading takes `widthRatio` of the width).
/// Otherwise they stack. The switch is driven by the width the view is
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
    let wideThreshold: CGFloat
    let spacing: CGFloat

    public init(
        widthRatio: CGFloat = 3 / 5,
        wideThreshold: CGFloat = 700,
        spacing: CGFloat = 16,
        @ViewBuilder header: () -> HeaderContent,
        @ViewBuilder leading: () -> LeadingContent,
        @ViewBuilder trailing: () -> TrailingContent
    ) {
        self.widthRatio = widthRatio
        self.wideThreshold = wideThreshold
        self.spacing = spacing
        self.headerContent = header()
        self.leadingContent = leading()
        self.trailingContent = trailing()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            headerContent
            SplitColumnsLayout(
                widthRatio: widthRatio,
                wideThreshold: wideThreshold,
                spacing: spacing
            ) {
                leadingContent
                trailingContent
            }
        }
    }
}

/// Places exactly two subviews: side by side when wide, stacked when narrow.
private struct SplitColumnsLayout: Layout {
    var widthRatio: CGFloat
    var wideThreshold: CGFloat
    var spacing: CGFloat

    private func isWide(_ width: CGFloat) -> Bool { width >= wideThreshold }

    private func columnWidths(_ width: CGFloat) -> (CGFloat, CGFloat) {
        let usable = width - spacing
        let leading = usable * widthRatio
        return (leading, usable - leading)
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.width ?? wideThreshold
        if isWide(width) {
            let (lw, tw) = columnWidths(width)
            let lh = subviews[0].sizeThatFits(.init(width: lw, height: nil)).height
            let th = subviews[1].sizeThatFits(.init(width: tw, height: nil)).height
            return CGSize(width: width, height: max(lh, th))
        }
        let lh = subviews[0].sizeThatFits(.init(width: width, height: nil)).height
        let th = subviews[1].sizeThatFits(.init(width: width, height: nil)).height
        return CGSize(width: width, height: lh + spacing + th)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        guard subviews.count == 2 else { return }
        if isWide(bounds.width) {
            let (lw, tw) = columnWidths(bounds.width)
            subviews[0].place(
                at: bounds.origin,
                anchor: .topLeading,
                proposal: .init(width: lw, height: nil)
            )
            subviews[1].place(
                at: CGPoint(x: bounds.minX + lw + spacing, y: bounds.minY),
                anchor: .topLeading,
                proposal: .init(width: tw, height: nil)
            )
        } else {
            let lh = subviews[0]
                .sizeThatFits(.init(width: bounds.width, height: nil)).height
            subviews[0].place(
                at: bounds.origin,
                anchor: .topLeading,
                proposal: .init(width: bounds.width, height: nil)
            )
            subviews[1].place(
                at: CGPoint(x: bounds.minX, y: bounds.minY + lh + spacing),
                anchor: .topLeading,
                proposal: .init(width: bounds.width, height: nil)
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
