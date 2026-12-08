//
//  ActivityCategoryTile.swift
//  german-ai-flashcards
//
//  The Home hub's categories, their tiles and the tool row a category page lists. Moved out of
//  ActivityCategoryView.swift (whose destinations need SwiftData) so the Android app shows the
//  same tiles and rows (it links this file).
//

import SwiftUI

// MARK: - Category

/// The six language-skill groupings the Home hub offers, in the order they appear in the grid.
///
/// Colors are the app's existing activity language (blue = cards, purple = grammar, pink = reading,
/// green = conversation, orange = listening, indigo = batch — the same assignments `DayDetailSheet`
/// uses for its timeline), so a category reads the same wherever the learner meets it. They're
/// *content*, not chrome: the theme reshapes a tile without recoloring it.
enum ActivityCategory: String, CaseIterable, Identifiable {
    case vocabulary, grammar, reading, speaking, listening, spiele, batch

    var id: String { rawValue }

    var title: String {
        switch self {
        case .vocabulary: "Vocabulary"
        case .grammar:    "Grammar"
        case .reading:    "Reading"
        case .speaking:   "Speaking"
        // The phrase library. It was "Listening" before the Hören room existed; the case name stays
        // so nothing stored or routed changes.
        case .listening:  "Phrasen"
        case .spiele:     "Spiele"
        case .batch:      "Batch"
        }
    }

    /// What's inside — deliberately a description rather than a tool count, which would drift the
    /// moment a tool is added.
    var subtitle: String {
        switch self {
        case .vocabulary: "Flashcards, Wortschatz, matching"
        case .grammar:    "Die vier Fälle · der · die · das · Präpositionen"
        case .reading:    "Stories, papers, scans"
        case .speaking:   "Conversation practice"
        case .listening:  "Your phrase library: hear and save useful phrases"
        case .spiele:     "Galgenmännchen · Popper · Runner · Card Matching"
        case .batch:      "Queue jobs, run together"
        }
    }

    var systemImage: String {
        switch self {
        case .vocabulary: "rectangle.stack.fill"
        case .grammar:    "checklist"
        case .reading:    "book.pages"
        case .speaking:   "bubble.left.and.bubble.right.fill"
        case .listening:  "ear.badge.waveform"
        case .spiele:     "gamecontroller.fill"
        case .batch:      "moon.stars.fill"
        }
    }

    /// Grundform states each category as a geometric mark instead of a symbol — square, triangle,
    /// circle, half-circle, quarter-circle, half-filled square, diamond. The Bauhaus vocabulary, and the one place the
    /// theme changes *what* is drawn rather than how.
    var glyph: String {
        switch self {
        case .vocabulary: "■"
        case .grammar:    "▲"
        case .reading:    "●"
        case .speaking:   "◐"
        case .listening:  "◔"
        case .spiele:     "◧"
        case .batch:      "◆"
        }
    }

    var tint: Color {
        switch self {
        case .vocabulary: .blue
        case .grammar:    .purple
        case .reading:    .pink
        case .speaking:   .green
        case .listening:  .orange
        case .spiele:     .teal
        case .batch:      .indigo
        }
    }
}

// MARK: - Row

/// One tool inside a category — the old `HomeHubView.hubRow`, unchanged apart from living here now.
struct ActivityRow: View {
    let title: String
    let subtitle: String
    let icon: String

    @Environment(\.appTheme) var theme

    init(_ title: String, _ subtitle: String, _ icon: String) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .accessibilityHidden(true)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 34, height: 34)
                // `.tint` rather than a fixed accent, so the chip follows the theme (and, on Klar,
                // the loaded model) the same way the glyph on top of it already does.
                .background(.tint.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: theme.innerRadius(8), style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Tile

/// One category on the hub grid. `LazyVGrid` already equalizes heights within a row, so the minimum
/// only has to stop a one-line tile from collapsing — it's kept low on purpose so all six tiles fit
/// above the tab bar without scrolling, which was the whole point of replacing the list.
struct ActivityCategoryTile: View {
    let category: ActivityCategory

    @Environment(\.appTheme) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            emblem
            VStack(alignment: .leading, spacing: 2) {
                Text(category.title)
                    .themedLabel(.headline, size: 19)
                    .textCase(theme.uppercaseSectionHeaders ? .uppercase : nil)
                    .tracking(theme.uppercaseSectionHeaders ? 0.8 : 0)
                    .foregroundStyle(.primary)
                Text(category.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .padding(13)
        .themedCard()
        .contentShape(Rectangle())
    }

    /// Grundform gets the geometric mark on a solid block; every other theme keeps the SF Symbol on
    /// a tinted chip, which is what the row it replaced already looked like.
    @ViewBuilder
    private var emblem: some View {
        if theme == .grundform {
            Text(category.glyph)
                .font(.system(size: 22))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(category.tint)
        } else {
            Image(systemName: category.systemImage)
                .accessibilityHidden(true)
                .font(.title3)
                .foregroundStyle(category.tint)
                .frame(width: 40, height: 40)
                .background(category.tint.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: theme.innerRadius(10), style: .continuous))
        }
    }
}

// MARK: - Previews

#if !os(Android)
/// The hub grid itself. `HomeHubView` picks its mode from `@AppStorage`, which a preview can't
/// force, so the grid is previewed here from the same tile view the hub renders.
@MainActor
private func tileGridPreview(_ theme: AppTheme) -> some View {
    ScrollView {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
            spacing: 14
        ) {
            ForEach(ActivityCategory.allCases) { ActivityCategoryTile(category: $0) }
        }
        .padding(20)
    }
    .themedScreen()
    .environment(\.appTheme, theme)
}

#Preview("Hub grid · System")   { tileGridPreview(.klar) }
#Preview("Hub grid · Soft")     { tileGridPreview(.sanft) }
#Preview("Hub grid · Notebook") { tileGridPreview(.kritzel) }
#Preview("Hub grid · Bauhaus")  { tileGridPreview(.grundform) }
#Preview("Hub grid · Bauhaus dark") { tileGridPreview(.grundform).preferredColorScheme(.dark) }
#endif
