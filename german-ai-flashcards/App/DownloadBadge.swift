import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

// MARK: - Badge shapes

struct PieProgress: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        path.move(to: center)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + 360 * progress),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

/// The circular download/loading badge used on the Settings nav item and, mirrored, on the
/// Settings → Model segment. A determinate pie while downloading, a spinning arc while
/// indeterminate (connecting / loading into memory).
struct DownloadBadge: View {
    let progress: Double?
    @State var spin = false

    var body: some View {
        ZStack {
            Circle().fill(Color.secondary.opacity(0.35))
            if let p = progress {
                // Determinate download — pie fill that tracks progress. Drawn in the ambient tint
                // (rather than a hard-coded accent) so it picks up the app theme and the loaded
                // model's color wherever the badge is shown.
                PieProgress(progress: max(p, 0.06))
                    .fill(.tint)
                    .animation(.easeInOut, value: p)
            } else {
                // Indeterminate (connecting / loading into memory) — a spinning arc.
                Circle()
                    .trim(from: 0, to: 0.3)
                    .stroke(.tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .padding(1.5)
                    .rotationEffect(.degrees(spin ? 360 : 0))
            }
        }
        .frame(width: 13, height: 13)
        .shadow(radius: 1)
        .onAppear {
            withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) { spin = true }
        }
    }
}
