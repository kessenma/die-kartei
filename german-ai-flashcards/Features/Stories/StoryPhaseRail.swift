import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews): the
// story and flashcard overlays and the recruiter warm-up draw it. Moved out of GeneratingStoryView.

/// One segment per generation step: filled behind, shimmering or partly filled at the current
/// step, dim ahead. Replaces the single progress bar, which said nothing about what was running.
struct StoryPhaseRail: View {
    struct Step: Identifiable {
        let icon: String
        var id: String { icon }
    }

    var steps: [Step]
    var currentIndex: Int
    var activeFill: Double?
    var accent: Color

    @State var shimmer = false

    private let segmentWidth: CGFloat = 44
    private let trackHeight: CGFloat = 5

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                VStack(spacing: 7) {
                    Image(systemName: step.icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tint(for: index))
                        .symbolEffect(.pulse, isActive: index == currentIndex)
                        .accessibilityHidden(true)

                    segment(at: index)
                }
                .frame(width: segmentWidth)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: currentIndex)
        .onAppear { shimmer = true }
    }

    private func segment(at index: Int) -> some View {
        Capsule()
            .fill(Color.secondary.opacity(0.18))
            .frame(width: segmentWidth, height: trackHeight)
            .overlay(alignment: .leading) {
                if index < currentIndex {
                    Capsule()
                        .fill(accent)
                        .frame(width: segmentWidth, height: trackHeight)
                } else if index == currentIndex {
                    if let fill = activeFill {
                        Capsule()
                            .fill(accent)
                            .frame(width: max(segmentWidth * fill, trackHeight), height: trackHeight)
                            .animation(.easeOut(duration: 0.4), value: fill)
                    } else {
                        // No measurable progress: a highlight travels the segment instead.
                        Capsule()
                            .fill(accent.opacity(0.9))
                            .frame(width: 16, height: trackHeight)
                            .offset(x: shimmer ? segmentWidth - 16 : 0)
                            .animation(
                                .easeInOut(duration: 1.1).repeatForever(autoreverses: true),
                                value: shimmer
                            )
                    }
                }
            }
            .clipShape(Capsule())
    }

    private func tint(for index: Int) -> Color {
        if index < currentIndex { return accent }
        if index == currentIndex { return accent }
        return .secondary.opacity(0.35)
    }
}
