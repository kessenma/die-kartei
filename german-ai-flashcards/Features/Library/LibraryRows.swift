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

/// What the three content badges on a deck row mean. One line when it fits, else one item per
/// line, so a word never breaks in the middle ("Ex-amples"). Left out at the accessibility text
/// sizes (iOS), where it would fill the screen before the first deck; the badges keep their spoken
/// names. Android's shim reports the default size, so there the stacked form takes over.
struct DeckIconLegend: View {
    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    var body: some View {
        if !dynamicTypeSize.isAccessibilitySize {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { items }
                VStack(alignment: .leading, spacing: 4) { items }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    var items: some View {
        Label("Examples", decorativeSystemImage: "text.quote")
            .lineLimit(1)
        Label("Verbs", decorativeSystemImage: "character.book.closed")
            .lineLimit(1)
        Label("Conjugations", decorativeSystemImage: "tablecells")
            .lineLimit(1)
    }
}

/// A deck row's trailing columns, after its tap-to-study button: the chevron, then ⓘ for the
/// deck's stats when it has results. A deck without results keeps an empty slot of the same
/// width (below the accessibility sizes), so chevrons and badges line up on every row. Stats are
/// also in the row's swipe and long-press actions (each shell).
struct DeckRowTrailing: View {
    let hasResults: Bool
    let showStats: () -> Void
    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    /// At the accessibility sizes (iOS; Android: font size 150 % and up) each row is a screen
    /// tall, so there's no column to keep: the title gets the empty slot back and ⓘ narrows to
    /// the minimum tap width.
    var isBigText: Bool {
        #if os(Android)
        BigText.isOn
        #else
        dynamicTypeSize.isAccessibilitySize
        #endif
    }
    /// ⓘ's column: 60, or the platform's minimum tap width at big text.
    var statsWidth: CGFloat {
        #if os(Android)
        isBigText ? 48 : 60
        #else
        isBigText ? 44 : 60
        #endif
    }

    /// The divider before ⓘ fills the row's height, except on Android at big text: there a
    /// row-high divider made the row measure its text at the wrong width, and the row's last
    /// line (the date, the generation time) was cut off (UI_POLISH.md Phase 5).
    var dividerHeight: CGFloat? {
        #if os(Android)
        isBigText ? 48 : nil
        #else
        nil
        #endif
    }

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .padding(.leading, 4)
                .padding(.trailing, 16)
                .accessibilityHidden(true)
            if hasResults {
                Rectangle()
                    .fill(ThemeSystemColor.separator)
                    .frame(width: 0.5, height: dividerHeight)
                    .padding(.vertical, 8)
                Button(action: showStats) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.tint)
                        .padding(.horizontal, 4)
                        .frame(minWidth: statsWidth)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                        .spokenAs("Stats")
                }
                .buttonStyle(.plain)
            } else if !isBigText {
                // The divider and ⓘ's width, nothing to see or hear.
                Color.clear
                    .frame(width: statsWidth + 0.5, height: 1)
                    .accessibilityHidden(true)
            }
        }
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
                // Whole words: at iOS's accessibility sizes one compound ("Aufbauwortschatz") is
                // wider than the row and broke before its last letter (UI_POLISH.md Phase 5).
                WholeWordsText(facts.topic)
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
                Label(cardCountText, decorativeSystemImage: "rectangle.stack")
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

            // The date and the generation time on one line, or the time under the date when they
            // don't fit (Android 200 % squeezed the date to "20").
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    createdText
                    if facts.generationTimeSeconds > 0 {
                        Text("·")
                        generationTimeLabel
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    createdText
                    if facts.generationTimeSeconds > 0 {
                        generationTimeLabel
                    }
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    var createdText: some View {
        Text(facts.createdAt.formatted(.dateTime.month(.abbreviated).day().year()))
    }

    var generationTimeLabel: some View {
        Label(facts.generationTimeLabel, decorativeSystemImage: "timer")
            .labelStyle(.titleAndIcon)
    }

    /// "1 card", "0 cards", "120 cards" (the app's plurals are spelled out, as in the session summary).
    var cardCountText: String {
        facts.cardCount == 1 ? "1 card" : "\(facts.cardCount) cards"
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
