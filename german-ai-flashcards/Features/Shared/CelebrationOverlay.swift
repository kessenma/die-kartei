//
//  CelebrationOverlay.swift
//  german-ai-flashcards
//
//  The confetti moment. `CelebrationOverlayHost` sits in `ContentView`'s overlay above every
//  tab, reads `CelebrationCenter.shared.current`, and shows the celebration: a dimmed scrim, a
//  Bauhaus-flavored confetti rain (squares, circles, triangles — the preposition scenes' shape
//  vocabulary), and a card with the German headline. Auto-dismisses; tap anywhere dismisses.
//  Reduce Motion keeps the card and skips the rain.
//
//  Both apps compile this file (the card and the moment's colour). The host is
//  CelebrationOverlayHost.swift on each side; the rain is `ConfettiRain` in
//  CelebrationOverlay+Platform.swift (Android has none yet: no Canvas animation there).
//

import SwiftUI

extension Celebration {
    var accent: Color {
        switch self {
        case .dailyGoal:                    .green
        case .levelUp(_, let rank):         rank.tint
        case .streak:                       .orange
        case .achievement(let a):           a.accent
        case .pyramidLayer(let layer):      layer.tint
        }
    }
}

struct CelebrationOverlay: View {
    let celebration: Celebration
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.appTheme) var theme

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()

            if !reduceMotion {
                ConfettiRain(accent: celebration.accent)
                    .ignoresSafeArea()
            }

            card
        }
        .contentShape(Rectangle())
        .onTapGesture { onDismiss() }
        .task {
            try? await Task.sleep(for: .seconds(3.2))
            onDismiss()
        }
    }

    private var card: some View {
        VStack(spacing: 14) {
            Image(systemName: celebration.systemImage)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 72, height: 72)
                .background(celebration.accent, in: Circle())
                .shadow(color: celebration.accent.opacity(0.4), radius: 12, y: 4)
                .accessibilityHidden(true)

            Text(celebration.title)
                .themedLabel(.title2.weight(.bold), size: 24)
                .multilineTextAlignment(.center)

            Text(celebration.subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 26)
        .frame(maxWidth: 320)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: theme.cornerRadius + 6, style: .continuous))
        #if os(Android)
        // Android's Klar surface is a tint of the text colour, see-through over the scrim: lay it
        // on the opaque ground.
        .background(ThemeSystemColor.overlayCard, in: RoundedRectangle(cornerRadius: theme.cornerRadius + 6, style: .continuous))
        #endif
        .overlay(
            RoundedRectangle(cornerRadius: theme.cornerRadius + 6, style: .continuous)
                .strokeBorder(theme.cardBorderColor, lineWidth: theme.cardBorderWidth)
        )
        .shadow(color: .black.opacity(0.18), radius: 24, y: 10)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
    }
}

#if !os(Android)
#Preview("Level up") {
    CelebrationOverlay(celebration: .levelUp(level: 7, rank: .entdecker)) {}
}

#Preview("Streak") {
    CelebrationOverlay(celebration: .streak(days: 30)) {}
        .preferredColorScheme(.dark)
}
#endif
