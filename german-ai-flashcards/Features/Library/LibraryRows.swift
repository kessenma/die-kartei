//
//  LibraryRows.swift
//  german-ai-flashcards
//
//  The Library's deck row, its icon legend and a deck's stats list, drawn from `DeckRowFacts` /
//  `DeckResultFacts` (Models/LibraryRowFacts.swift). Shared with the Android app (linked into
//  DieKarteiAndroid/Sources/DieKartei/SharedViews): iOS's `UnifiedLibraryView` and Android's
//  Library show the same rows.
//

import SwiftUI

/// What the three content badges on a deck row mean.
struct DeckIconLegend: View {
    var body: some View {
        HStack(spacing: 16) {
            Label("Examples", decorativeSystemImage: "text.quote")
            Label("Verbs", decorativeSystemImage: "character.book.closed")
            Label("Conjugations", decorativeSystemImage: "tablecells")
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .padding(.vertical, 2)
    }
}

/// A picture run on the deck, drawn under its badges (iOS: `DeckIllustrationService`).
struct DeckRowProgress {
    let fraction: Double
    let label: String
}

/// One deck in the Library: topic and generator, course and source, card count and badges, the
/// last session ("Last: 12/17 — 70% — 1m 42s") and the date it was made.
struct LibraryDeckRow: View {
    let facts: DeckRowFacts
    var progress: DeckRowProgress? = nil
    /// The course label's colour (iOS: the Deutschkurs tile's).
    var courseTint: Color = .secondary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(facts.topic)
                    .font(.headline)
                Spacer()
                DeckGeneratorBadge(logoName: facts.logoName, symbol: facts.kindSymbol)
            }
            if facts.course != nil || facts.source != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { links }
                    VStack(alignment: .leading, spacing: 2) { links }
                }
                .font(.caption)
            }
            HStack(spacing: 10) {
                Label("\(facts.cardCount) cards", decorativeSystemImage: "rectangle.stack")
                if facts.includeExamples {
                    Label("Examples", decorativeSystemImage: "text.quote")
                        .labelStyle(.iconOnly)
                        .accessibilityLabel("Examples")
                }
                if facts.showsVerbs {
                    Label("Verbs", decorativeSystemImage: "character.book.closed")
                        .labelStyle(.iconOnly)
                        .accessibilityLabel("Verbs")
                }
                if facts.includeConjugations {
                    Label("Conjugations", decorativeSystemImage: "tablecells")
                        .labelStyle(.iconOnly)
                        .accessibilityLabel("Conjugations")
                }
                if facts.hasPausedSession {
                    Label("Paused", decorativeSystemImage: "pause.circle.fill")
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.orange)
                        .accessibilityLabel("Paused session")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if let progress {
                HStack(spacing: 6) {
                    ProgressView(value: progress.fraction)
                        .frame(width: 60)
                    Label(progress.label, decorativeSystemImage: "photo")
                        .labelStyle(.titleAndIcon)
                        .monospacedDigit()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if let latest = facts.latest {
                HStack(spacing: 4) {
                    DeckModeIcon(mode: latest.mode)
                    Text(latest.lastLine)
                        .fontWeight(.medium)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Text(facts.createdAt.formatted(.dateTime.month(.abbreviated).day().year()))
                if facts.generationTimeSeconds > 0 {
                    Text("·")
                    Label(facts.generationTimeLabel, decorativeSystemImage: "timer")
                        .labelStyle(.titleAndIcon)
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    var links: some View {
        if let course = facts.course {
            Label(course, decorativeSystemImage: "graduationcap.fill")
                .foregroundStyle(courseTint)
                .lineLimit(1)
        }
        if let source = facts.source {
            Label(source.text, decorativeSystemImage: source.symbol)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

/// The model logo that made a deck, or the document kind's symbol.
struct DeckGeneratorBadge: View {
    let logoName: String?
    let symbol: String?

    var body: some View {
        if let logoName {
            Image(logoName)  // a11y-ok: decorative, hidden below
                .resizable()
                .scaledToFit()
                .frame(height: 18)
                .accessibilityHidden(true)
        } else if let symbol {
            // Document decks (a story, a paper, a job posting) have no single generator to show.
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }
}

/// The card style a session was studied in.
struct DeckModeIcon: View {
    let mode: FlashcardStyle

    var body: some View {
        switch mode {
        case .default:
            Image(systemName: "rectangle.on.rectangle").accessibilityHidden(true)
        case .anki:
            Image(systemName: "brain").accessibilityHidden(true)
        case .leitner:
            Image(systemName: "tray.2").accessibilityHidden(true)
        }
    }
}

/// A deck's overview and quiz history (the ⓘ sheet's list).
struct DeckStatsList: View {
    let cardCount: Int
    /// Newest first.
    let results: [DeckResultFacts]

    var averageScore: Int? {
        guard !results.isEmpty else { return nil }
        return results.reduce(0) { $0 + $1.scorePercentage } / results.count
    }

    var bestScore: Int? {
        results.map(\.scorePercentage).max()
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Cards", value: "\(cardCount)")
                LabeledContent("Quizzes taken", value: "\(results.count)")
                if let avg = averageScore {
                    LabeledContent("Average score", value: "\(avg)%")
                }
                if let best = bestScore {
                    LabeledContent("Best score", value: "\(best)%")
                }
            } header: {
                Text("Overview").themedSectionHeader()
            }
            .themedListRow()

            Section {
                ForEach(results) { result in
                    HStack(spacing: 10) {
                        DeckModeIcon(mode: result.mode)
                            .frame(width: 16)
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(result.date.formatted(.dateTime.month(.abbreviated).day().year().hour().minute()))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if result.incorrectCount > 0 {
                                Text("\(result.incorrectCount) missed")
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(result.correctCount)/\(result.totalCards)")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Text("\(result.scorePercentage)%")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text("Quiz History").themedSectionHeader()
            }
            .themedListRow()
        }
        .themedListScreen()
    }
}
