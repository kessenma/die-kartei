//
//  CelebrationOverlay+Platform.swift
//  german-ai-flashcards
//
//  iOS's confetti for the celebration card (CelebrationOverlay.swift). The Android app has its
//  own file of this name.
//

import SwiftUI

/// Falling Bauhaus confetti: squares, circles and triangles in the celebration accent plus the
/// app's orange/teal/charcoal, one Canvas pass driven by a TimelineView. Purely decorative.
struct ConfettiRain: View {
    let accent: Color

    private struct Piece {
        var x: Double          // 0…1 across the screen
        var delay: Double      // seconds before it enters
        var fall: Double       // seconds for the full drop
        var size: CGFloat
        var color: Color
        var shape: Int         // 0 square · 1 circle · 2 triangle
        var spin: Double
        var drift: Double
    }

    @State private var pieces: [Piece] = []
    @State private var startedAt = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(startedAt)
                for piece in pieces {
                    let local = t - piece.delay
                    guard local > 0 else { continue }
                    let p = local / piece.fall
                    guard p < 1 else { continue }
                    let x = (piece.x + sin(local * 2.1) * 0.03 + piece.drift * p) * size.width
                    let y = -20 + p * (size.height + 40)
                    let fade = p > 0.85 ? max(0, (1 - p) / 0.15) : 1

                    var ctx = context
                    ctx.opacity = fade
                    ctx.translateBy(x: x, y: y)
                    ctx.rotate(by: .radians(piece.spin * local))

                    let rect = CGRect(x: -piece.size / 2, y: -piece.size / 2, width: piece.size, height: piece.size)
                    switch piece.shape {
                    case 1:
                        ctx.fill(Circle().path(in: rect), with: .color(piece.color))
                    case 2:
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: -piece.size / 2))
                        path.addLine(to: CGPoint(x: piece.size / 2, y: piece.size / 2))
                        path.addLine(to: CGPoint(x: -piece.size / 2, y: piece.size / 2))
                        path.closeSubpath()
                        ctx.fill(path, with: .color(piece.color))
                    default:
                        ctx.fill(Rectangle().path(in: rect), with: .color(piece.color))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            startedAt = Date()
            pieces = (0..<72).map { i in
                Piece(
                    x: Double.random(in: 0...1),
                    delay: Double.random(in: 0...0.7),
                    fall: Double.random(in: 1.8...3.0),
                    size: CGFloat.random(in: 6...12),
                    color: palette[i % palette.count],
                    shape: i % 3,
                    spin: Double.random(in: 2...5) * (i.isMultiple(of: 2) ? 1 : -1),
                    drift: Double.random(in: -0.06...0.06)
                )
            }
        }
    }

    /// The celebration accent woven through the app's own orange/teal/charcoal — the same three
    /// notes the preposition scenes play.
    private var palette: [Color] {
        [accent, .orange, .teal, Color(light: 0x3A362C, dark: 0xC9C3B2), accent.opacity(0.7)]
    }
}
