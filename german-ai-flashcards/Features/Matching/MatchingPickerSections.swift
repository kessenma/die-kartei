//
//  MatchingPickerSections.swift
//  german-ai-flashcards
//
//  The Card Matching picker's sections and the Tricky Pairs list, shared with the Android app
//  (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews). Each app's
//  `MatchingDeckPickerView` / `TrickyPairsView` reads its own store and owns the launch; both
//  apps define `TrickyPairsView()` with no arguments, which the progress section pushes.
//

import SwiftUI

/// Your Progress: rounds played, first-try accuracy over the last ten, tricky pairs, and the
/// Tricky Pairs list.
struct MatchingProgressSection: View {
    let rounds: Int
    let accuracy: Int?
    let trickyCount: Int

    var body: some View {
        Section {
            HStack(spacing: 0) {
                progressStat("\(rounds)", rounds == 1 ? "round" : "rounds")
                if let accuracy {
                    Divider().padding(.vertical, 6)
                    progressStat("\(accuracy)%", "first-try, last 10")
                }
                Divider().padding(.vertical, 6)
                progressStat("\(trickyCount)", trickyCount == 1 ? "tricky pair" : "tricky pairs")
            }

            NavigationLink {
                TrickyPairsView()
            } label: {
                Label(
                    trickyCount == 0 ? "Tricky pairs" : "Review your tricky pairs",
                    decorativeSystemImage: "exclamationmark.arrow.trianglehead.2.clockwise.rotate.90"
                )
                .font(.subheadline)
            }
        } header: {
            Text("Your Progress").themedSectionHeader()
        }
        .themedListRow()
    }

    func progressStat(_ value: String, _ caption: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline.monospacedDigit())
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// The bundled Goethe levels, always playable.
struct MatchingGoetheSection: View {
    var onPick: (GoetheLevel) -> Void

    var body: some View {
        Section {
            ForEach(GoetheLevel.allCases) { level in
                Button {
                    onPick(level)
                } label: {
                    MatchingPickerRow(title: "Goethe \(level.rawValue) Vocabulary", subtitle: level.examName,
                                      icon: "text.book.closed")
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Goethe Vocabulary").themedSectionHeader()
        } footer: {
            Text("A quick recognition warm-up — match each German word to its English meaning against the clock.")
        }
        .themedListRow()
    }
}

/// One saved deck with enough pairs for a round.
struct MatchingDeckChoice: Identifiable {
    let id: UUID
    let topic: String
    let cardCount: Int
}

/// The learner's own decks with enough pairs.
struct MatchingDecksSection: View {
    let decks: [MatchingDeckChoice]
    var onPick: (MatchingDeckChoice) -> Void

    var body: some View {
        Section {
            ForEach(decks) { deck in
                Button {
                    onPick(deck)
                } label: {
                    MatchingPickerRow(title: deck.topic, subtitle: "\(deck.cardCount) cards", icon: "rectangle.stack")
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Your Decks").themedSectionHeader()
        }
        .themedListRow()
    }
}

/// A picker row: tinted icon tile, title and subtitle, chevron.
struct MatchingPickerRow: View {
    let title: String
    let subtitle: String
    let icon: String
    @Environment(\.appTheme) var appTheme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 34, height: 34)
                .background(iconFill, in: RoundedRectangle(cornerRadius: appTheme.innerRadius(8), style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    /// The icon tile's wash: the tint on iOS; Android draws no `.tint` background, so the accent.
    var iconFill: some ShapeStyle {
        #if os(Android)
        Color.accentColor.opacity(0.12)
        #else
        TintShapeStyle.tint.opacity(0.12)
        #endif
    }
}

// MARK: - Tricky Pairs

/// The pairs the learner keeps missing, with the wrong meaning each one keeps being paired with.
/// Pairs graduate off the list on their own after `MatchingStatsService.graduationStreak`
/// first-try rounds in a row; swipe removes one, the menu resets the whole history.
struct TrickyPairsList: View {
    let rows: [MatchingTrickyRow]
    var onForget: (MatchingTrickyRow) -> Void
    var onReset: () -> Void

    @State var showResetConfirm = false

    var body: some View {
        List {
            if rows.isEmpty {
                ContentUnavailableView(
                    "No tricky pairs right now",
                    systemImage: "checkmark.seal",
                    description: Text("Pairs you miss in more than one round land here — and leave again once you match them first-try \(MatchingStatsService.graduationStreak) rounds in a row.")
                )
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(rows) { stat in
                        row(stat)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    onForget(stat)
                                } label: {
                                    Label("Remove", decorativeSystemImage: "trash")
                                }
                            }
                    }
                } footer: {
                    Text("Match a pair first-try \(MatchingStatsService.graduationStreak) rounds in a row and it graduates off this list. Swipe to remove one yourself.")
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Tricky Pairs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        Label("Reset matching history", decorativeSystemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .spokenAs("More")
                }
            }
        }
        .alert("Reset matching history?", isPresented: $showResetConfirm) {
            Button("Reset", role: .destructive) {
                onReset()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Clears every pair's miss history and all round records. Words already shared with the coach stay in its memory.")
        }
    }

    @ViewBuilder
    func row(_ stat: MatchingTrickyRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                // Article colored by gender (der blue / die red / das green); the rest stays default.
                // Two Texts in an HStack rather than `Text + Text` (deprecated on iOS 26).
                HStack(spacing: 4) {
                    Text.gendered(stat.german, article: stat.article)
                    Text("— \(stat.english)")
                }
                .font(.subheadline.weight(.medium))
                Spacer()
                Text("missed ×\(stat.timesMissed)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.red.opacity(0.12), in: Capsule())
            }
            if let confusion = stat.repeatedConfusion {
                Text("You keep pairing it with “\(confusion)”.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let lastMissed = stat.lastMissedAt {
                Text("Seen in \(stat.timesSeen) round\(stat.timesSeen == 1 ? "" : "s") · last missed \(Self.relative(lastMissed))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    /// "yesterday", "3 days ago".
    static func relative(_ date: Date) -> String {
        #if os(Android)
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: date),
                                                   to: Calendar.current.startOfDay(for: Date())).day ?? 0
        switch days {
        case ..<1: return "today"
        case 1: return "yesterday"
        default: return "\(days) days ago"
        }
        #else
        return date.formatted(.relative(presentation: .named))
        #endif
    }
}
