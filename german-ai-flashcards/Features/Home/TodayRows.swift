//
//  TodayRows.swift
//  german-ai-flashcards
//
//  The Today plan's rows: the compact one and the For You "Up Next" hero with its Start pill.
//  Moved out of TodayView.swift so the Android app shows the same rows (it links this file);
//  the plan itself is `TodayPlanner` (DieKarteiCore).
//

import SwiftUI

extension TodayAccent {
    var color: Color {
        switch self {
        case .blue:      .blue
        case .orange:    .orange
        case .brown:     .brown
        case .green:     .green
        case .indigo:    .indigo
        case .purple:    .purple
        case .pink:      .pink
        case .teal:      .teal
        case .mint:      .mint
        case .hoeren:    HoerenTile.tint
        case .schreiben: SchreibenTile.tint
        }
    }
}

// MARK: - Row

struct TodayRow: View {
    let rec: TodayRecommendation
    /// Button-driven rows draw their own chevron; `NavigationLink` rows get the system one.
    var showsChevron: Bool = false

    @Environment(\.appTheme) var theme

    var body: some View {
        HStack(spacing: 12) {
            // `rec.accent` is content, not chrome — it's how the plan tells one kind of exercise
            // from another — so the theme reshapes the chip without recoloring it.
            Image(systemName: rec.systemImage)
                .accessibilityHidden(true)
                .font(.title3)
                .foregroundStyle(rec.accent.color)
                .frame(width: 38, height: 38)
                .background(rec.accent.color.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: theme.innerRadius(9), style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(rec.title)
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text(rec.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .accessibilityHidden(true)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

// MARK: - Hero row

/// The single emphasized "up next" pick shown in the Home hub's For You mode: the plan's top
/// recommendation as one card with an unmistakable Start affordance.
struct TodayHeroRow: View {
    let rec: TodayRecommendation

    @Environment(\.appTheme) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: rec.systemImage)
                    .accessibilityHidden(true)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(rec.accent.color,
                                in: RoundedRectangle(cornerRadius: theme.innerRadius(12), style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(rec.title)
                        .themedLabel(.headline, size: 18)
                        .foregroundStyle(.primary)
                    Text(rec.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            // The Start affordance: a pill everywhere but Grundform, which squares it off. Uppercase
            // there too, so the app's loudest button carries the loudest part of that theme.
            HStack(spacing: 6) {
                Text("Start")
                Image(systemName: "arrow.right")
                    .accessibilityHidden(true)
            }
            .themedLabel(.subheadline.weight(.semibold), size: 16)
            .textCase(theme.uppercaseSectionHeaders ? .uppercase : nil)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(rec.accent.color, in: theme.pillShape)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
