import SwiftUI

// Kritzel's notebook ruling, moved out of ThemeEnvironment.swift (shared with Android) because it
// draws with `Canvas`, which Android doesn't have. Android's `RuledPaperOverlay` is its own file.

/// Faint blue rules with a red margin — the notebook motif. Purely decorative, never interactive.
///
/// The rules are phased to the **screen**, not to this view's own frame, so the app shell's ground
/// and a screen's own ground land their lines on top of each other instead of doubling into a
/// darker, denser ruling wherever the two overlap.
struct RuledPaperOverlay: View {
    private let spacing: CGFloat = 32

    var body: some View {
        GeometryReader { geo in
            let originY = geo.frame(in: .global).minY
            Canvas { context, size in
                let ruleColor = Color(hex: 0x9CC0E6).opacity(0.35)
                // Where the screen-anchored ruling crosses this view's top edge.
                var y = spacing - originY.truncatingRemainder(dividingBy: spacing)
                if y >= spacing { y -= spacing }
                while y < size.height {
                    if y > 0 {
                        var line = Path()
                        line.move(to: CGPoint(x: 0, y: y))
                        line.addLine(to: CGPoint(x: size.width, y: y))
                        context.stroke(line, with: .color(ruleColor), lineWidth: 0.75)
                    }
                    y += spacing
                }
                var margin = Path()
                margin.move(to: CGPoint(x: 44, y: 0))
                margin.addLine(to: CGPoint(x: 44, y: size.height))
                context.stroke(margin, with: .color(Color(hex: 0xE7A6A0).opacity(0.5)), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
    }
}
