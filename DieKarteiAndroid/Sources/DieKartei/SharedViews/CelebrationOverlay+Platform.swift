import SwiftUI

// Android's confetti for the celebration card (iOS has its own file of this name, a Canvas drawn
// by a TimelineView, which SkipUI doesn't animate). Here: plain shapes that fall once, each with
// its own speed, delay, drift and spin, in the moment's colour and the app's orange and teal.

struct ConfettiPiece: Identifiable {
    let id: Int
    let x: Double        // 0…1 across the screen
    let drift: Double    // how far it slides sideways on the way down, in screen widths
    let delay: Double
    let fall: Double
    let size: CGFloat
    let shape: Int       // 0 square · 1 circle · 2 bar
    let spin: Double
}

struct ConfettiRain: View {
    let accent: Color

    @State var pieces: [ConfettiPiece] = []
    @State var falling = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ForEach(pieces) { piece in
                    shape(piece)
                        .rotationEffect(.degrees(falling ? piece.spin : 0))
                        .offset(x: (piece.x + (falling ? piece.drift : 0)) * geo.size.width,
                                y: falling ? geo.size.height + 40 : -30)
                        .animation(.linear(duration: piece.fall).delay(piece.delay), value: falling)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            pieces = (0..<48).map { i in
                ConfettiPiece(id: i, x: Double.random(in: 0...1), drift: Double.random(in: -0.08...0.08),
                              delay: Double.random(in: 0...0.7), fall: Double.random(in: 1.8...3.0),
                              size: CGFloat.random(in: 7...12), shape: i % 3,
                              spin: Double.random(in: 180...540) * (i.isMultiple(of: 2) ? 1 : -1))
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(60))
            falling = true
        }
    }

    @ViewBuilder
    func shape(_ piece: ConfettiPiece) -> some View {
        let color = palette[piece.id % palette.count]
        switch piece.shape {
        case 1:
            Circle().fill(color).frame(width: piece.size, height: piece.size)
        case 2:
            Rectangle().fill(color).frame(width: piece.size * 1.6, height: piece.size * 0.5)
        default:
            Rectangle().fill(color).frame(width: piece.size, height: piece.size)
        }
    }

    var palette: [Color] {
        [accent, .orange, .teal, Color(light: 0x3A362C, dark: 0xC9C3B2), accent.opacity(0.7)]
    }
}
