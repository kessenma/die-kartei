//
//  JobPrepRows.swift
//  german-ai-flashcards
//
//  The Job prep hub's rows: the front doors and one posting. Moved out of JobPrepHubView.swift
//  so the Android app links this file (its hub reads records, not SwiftData); a posting is read
//  through `JobPostingFacts`.
//

import SwiftUI

// MARK: - Hero row

/// One of the two front doors: the `TodayHeroRow` look, without the Start pill (the row itself is
/// the button).
struct JobPrepHeroRow: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let accent: Color
    /// Off inside a `NavigationLink`, which draws its own.
    var showsChevron = true

    @Environment(\.appTheme) var theme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(accent, in: RoundedRectangle(cornerRadius: theme.innerRadius(12), style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .themedLabel(.headline, size: 18)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .accessibilityHidden(true)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

// MARK: - Posting row

/// One posting in a list: title, employer, where it came from, and how far the learner got.
struct JobPostingRow: View {
    /// The SwiftData model on iOS, the record on Android.
    let posting: any JobPostingFacts
    /// The cards in the posting's own deck, when it has one.
    var deckCardCount: Int? = nil

    @Environment(\.appTheme) var appTheme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: posting.sourceKind.systemImage)
                .accessibilityHidden(true)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 32, height: 32)
                .background(Color.accentColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: appTheme.innerRadius(8)))
            VStack(alignment: .leading, spacing: 2) {
                Text(posting.title)
                    .font(.body)
                    .lineLimit(1)
                if !posting.detailLine.isEmpty {
                    Text(posting.detailLine)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                HStack(spacing: 8) {
                    Text(posting.createdAt.formatted(date: .abbreviated, time: .omitted))
                    Text("\(posting.wordCount) Wörter")
                    let lookups = posting.lookups.count
                    if lookups > 0 {
                        Label("\(lookups)", decorativeSystemImage: "character.book.closed.fill")
                            .labelStyle(.titleAndIcon)
                    }
                    if let deckCardCount {
                        Label("\(deckCardCount)", decorativeSystemImage: "rectangle.stack.fill")
                            .labelStyle(.titleAndIcon)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 2)
    }
}
