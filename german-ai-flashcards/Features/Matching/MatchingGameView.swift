//
//  MatchingGameView.swift
//  german-ai-flashcards
//
//  The card-matching recognition game: a two-column grid of German ↔ English tiles the learner
//  pairs off against the clock. It's the recognition-based counterpart to the flashcard player —
//  many quick form↔meaning retrievals per minute, with immediate clear/flash feedback.
//
//  Presented immersively via `ActivityRouter` (`.matching`), exactly like `.cardDeck`. On round
//  complete it hands a per-pair `MatchingRoundResult` up so `ContentView` can persist it (deck
//  stats + streak via `DeckStore.saveQuizResult`, pair history via `MatchingStatsService`) and
//  gets `MatchingRoundFeedback` back — the summary uses it for "missed again" and personal-best
//  callouts without touching storage itself.
//

import SwiftUI

struct MatchingGameView: View {
    let session: MatchingSession
    /// Gates the right/wrong vibrations (Settings ▸ Cards ▸ Haptics).
    var hapticMode: HapticFeedbackMode = .all
    /// Called once per completed round; returns history-aware feedback for the summary.
    var onComplete: (MatchingRoundResult) -> MatchingRoundFeedback
    var onDismiss: () -> Void

    @Environment(\.appTheme) var appTheme

    // Tiles for each column, shuffled independently so the two sides never line up.
    @State var germanTiles: [MatchTile] = []
    @State var englishTiles: [MatchTile] = []

    // Play state.
    @State var matched: Set<Int> = []          // pairIDs cleared from the board
    @State var taintedPairs: Set<Int> = []      // pairIDs involved in a wrong attempt
    @State var selectedGerman: MatchTile?
    @State var selectedEnglish: MatchTile?
    @State var wrongPair: (UUID, UUID)?         // the two tiles briefly flashing red
    @State var firstTryMatches = 0
    @State var wrongCount = 0                   // drives the error haptic
    @State var confusionLog: [Int: [String]] = [:] // pairID → wrong English picks this round
    @State var feedback: MatchingRoundFeedback = .empty

    // Timing. The clock runs from the moment the board appears, not from the first tap — the
    // thinking time before that first tap is part of the round.
    @State var sessionStart: Date?
    @State var finishedAt: Date?
    @State var displaySeconds = 0
    @State var showSummary = false
    #if os(Android)
    /// The pair just matched, shrinking and fading where it stands before it leaves the column:
    /// SkipUI runs no removal transition on `ForEach` children, so it vanished in one frame.
    @State var leavingPairs: Set<Int> = []
    #endif
    /// Swaps the "how to play" hint for the match counter once the learner is under way.
    @State var hasTapped = false

    /// The generating model's accent, or the app accent for bundled decks with no model.
    private var brandAccent: Color { session.generatorModel?.theme.accent ?? .accentColor }

    var body: some View {
        ZStack {
            // Klar keeps the exact system ground; the identity themes paint their own.
            if appTheme == .klar {
                ThemeSystemColor.groupedBackground.ignoresSafeArea()
            } else {
                ThemedBackground().ignoresSafeArea()
            }

            if session.cards.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    topBar
                    progressHeader
                    board
                }
            }

            // Its own slot with an `.id`, so the summary fades in on Android too (`transitionSlot`).
            Group {
                if showSummary {
                    summaryOverlay
                        .id("summary")
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                }
            }
            .transitionSlot()
        }
        .tint(brandAccent)
        .onAppear { if germanTiles.isEmpty { startRound() } }
        // The round's clock (`onEverySecond`: a once-a-second timer held as state, so a re-render
        // of the cover doesn't restart its interval).
        .onEverySecond {
            guard let start = sessionStart, finishedAt == nil else { return }
            displaySeconds = Int(Date().timeIntervalSince(start))
        }
        .sensoryFeedback(.success, trigger: matched.count) { old, new in
            // `new > old` keeps the reset to 0 on "Play again" from buzzing.
            new > old && hapticMode.playsSuccess
        }
        .sensoryFeedback(.error, trigger: wrongCount) { old, new in
            new > old && hapticMode.playsError
        }
    }

    // MARK: - Chrome

    private var topBar: some View {
        HStack {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(.thinMaterial, in: Circle())
                    .spokenAs("Close")
            }
            Spacer()
            Text(session.topic)
                .font(.headline)
                .lineLimit(1)
            Spacer()
            Label(timeString(displaySeconds), decorativeSystemImage: "timer")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 36, alignment: .trailing)
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var progressHeader: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(ThemeSystemColor.gray5)
                    Capsule()
                        .fill(brandAccent)
                        .frame(width: geo.size.width * progressFraction)
                }
            }
            .frame(height: 6)

            Text(hasTapped
                 ? "\(matched.count) / \(session.pairCount) matched"
                 : "Tap a German word, then its English match.")
                .font(.caption)
                .foregroundStyle(.secondary)

            if !session.tintLegend.isEmpty {
                tintLegend
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    /// What the German tiles' colors mean, when the session color-codes them.
    private var tintLegend: some View {
        HStack(spacing: 10) {
            ForEach(session.tintLegend) { item in
                HStack(spacing: 4) {
                    Circle()
                        .fill(item.group.color)
                        .frame(width: 7, height: 7)
                    Text(item.label)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .padding(.top, 2)
    }

    private var progressFraction: CGFloat {
        guard session.pairCount > 0 else { return 0 }
        return CGFloat(matched.count) / CGFloat(session.pairCount)
    }

    // MARK: - Board

    private var board: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 12) {
                column(germanTiles)
                column(englishTiles)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private func column(_ tiles: [MatchTile]) -> some View {
        VStack(spacing: 10) {
            ForEach(tiles.filter { !matched.contains($0.pairID) }) { tile in
                tileButton(tile)
                    #if os(Android)
                    .scaleEffect(leavingPairs.contains(tile.pairID) ? 0.85 : 1)
                    .opacity(leavingPairs.contains(tile.pairID) ? 0 : 1)
                    #endif
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private func tileButton(_ tile: MatchTile) -> some View {
        let visual = visual(for: tile)
        return Button {
            handleTap(tile)
        } label: {
            tileLabel(tile)
                .font(.callout.weight(.medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(visual.foreground)
                .frame(maxWidth: .infinity, minHeight: 54)
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: appTheme.innerRadius(14), style: .continuous)
                        .fill(visual.fill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: appTheme.innerRadius(14), style: .continuous)
                        .strokeBorder(visual.stroke, lineWidth: visual.strokeWidth)
                )
        }
        .buttonStyle(.plain)
    }

    /// German tiles color their article by gender (der blue / die red / das green) via `Text.gendered`
    /// — the noun still follows the tile's state foreground. English tiles stay plain.
    private func tileLabel(_ tile: MatchTile) -> Text {
        tile.side == .german ? Text.gendered(tile.text, article: tile.article) : Text(tile.text)
    }

    struct TileVisual {
        var fill: Color
        var stroke: Color
        var strokeWidth: CGFloat
        var foreground: Color
    }

    private func visual(for tile: MatchTile) -> TileVisual {
        if let wrong = wrongPair, wrong.0 == tile.id || wrong.1 == tile.id {
            return TileVisual(fill: .red.opacity(0.18), stroke: .red, strokeWidth: 2, foreground: .red)
        }
        if selectedGerman?.id == tile.id || selectedEnglish?.id == tile.id {
            return TileVisual(fill: brandAccent.opacity(0.18), stroke: brandAccent, strokeWidth: 2, foreground: brandAccent)
        }
        if let tint = tint(for: tile) {
            return TileVisual(
                fill: tint.opacity(0.14),
                stroke: tint.opacity(0.55),
                strokeWidth: 1.5,
                foreground: .primary
            )
        }
        return TileVisual(
            fill: ThemeSystemColor.secondaryGroupedBackground,
            stroke: ThemeSystemColor.gray4,
            strokeWidth: 1,
            foreground: .primary
        )
    }

    /// The session's color coding for this tile, if any. German column only — see
    /// `MatchingSession.germanTileTints`.
    private func tint(for tile: MatchTile) -> Color? {
        guard tile.side == .german else { return nil }
        return session.germanTileTints[tile.text.lowercased()]?.color
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 16) {
            ContentUnavailableView(
                "Not enough cards",
                systemImage: "square.grid.2x2",
                description: Text("This deck needs a few more word pairs to play a matching round.")
            )
            Button("Done", action: onDismiss)
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    // MARK: - Summary

    private var summaryOverlay: some View {
        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()
            VStack(spacing: 20) {
                Text("Round complete")
                    .font(.title2.bold())

                if feedback.isPersonalBest {
                    Label("New personal best for this deck!", decorativeSystemImage: "trophy.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.orange)
                }

                VStack(spacing: 12) {
                    summaryStat("Time", timeString(displaySeconds), "timer")
                    summaryStat("First-try accuracy", "\(accuracyPercent)%", "checkmark.seal")
                    summaryStat("Pairs", "\(session.pairCount)", "square.grid.2x2")
                }

                if !feedback.misses.isEmpty {
                    missRecap
                }

                VStack(spacing: 10) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) { showSummary = false }
                        startRound()
                    } label: {
                        Text("Play again")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Done", action: onDismiss)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(24)
            .readableWidth(340)
            .background(ThemeSystemColor.overlayCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(40)
        }
    }

    /// The pairs that cost a first-try this round, with lifetime context: a "missed ×N" badge
    /// once a pair is a repeat offender and the wrong meaning it keeps being paired with.
    private var missRecap: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Worth another look")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            ForEach(feedback.misses.prefix(4)) { miss in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("\(miss.displayGerman) — \(miss.english)")
                            .font(.callout.weight(.medium))
                            .lineLimit(1)
                        if miss.timesMissed >= 2 {
                            Text("missed ×\(miss.timesMissed)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.red)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.red.opacity(0.12), in: Capsule())
                        }
                    }
                    if let confusion = miss.repeatedConfusion {
                        Text("You keep pairing it with “\(confusion)”.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if feedback.misses.count > 4 {
                Text("+ \(feedback.misses.count - 4) more")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(ThemeSystemColor.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func summaryStat(_ title: String, _ value: String, _ icon: String) -> some View {
        HStack {
            Label(title, decorativeSystemImage: icon)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.body.weight(.semibold).monospacedDigit())
        }
    }

    private var accuracyPercent: Int {
        guard session.pairCount > 0 else { return 0 }
        return Int((Double(firstTryMatches) / Double(session.pairCount) * 100).rounded())
    }

    // MARK: - Game logic

    private func startRound() {
        let pairs = session.cards.enumerated().map { ($0.offset, $0.element) }
        germanTiles = pairs.map { MatchTile(pairID: $0.0, text: germanText($0.1), side: .german, article: $0.1.article) }.shuffled()
        englishTiles = pairs.map { MatchTile(pairID: $0.0, text: $0.1.englishTranslation, side: .english) }.shuffled()
        matched = []
        #if os(Android)
        leavingPairs = []
        #endif
        taintedPairs = []
        selectedGerman = nil
        selectedEnglish = nil
        wrongPair = nil
        firstTryMatches = 0
        confusionLog = [:]
        feedback = .empty
        hasTapped = false
        sessionStart = Date()
        finishedAt = nil
        displaySeconds = 0
        showSummary = false
    }

    private func handleTap(_ tile: MatchTile) {
        // Ignore taps on cleared tiles or while a wrong pair is still flashing.
        guard !matched.contains(tile.pairID), wrongPair == nil else { return }
        #if os(Android)
        guard !leavingPairs.contains(tile.pairID) else { return }
        #endif
        hasTapped = true

        switch tile.side {
        case .german:
            selectedGerman = (selectedGerman?.id == tile.id) ? nil : tile
        case .english:
            selectedEnglish = (selectedEnglish?.id == tile.id) ? nil : tile
        }

        guard let g = selectedGerman, let e = selectedEnglish else { return }

        if g.pairID == e.pairID {
            if !taintedPairs.contains(g.pairID) { firstTryMatches += 1 }
            selectedGerman = nil
            selectedEnglish = nil
            #if os(Android)
            // Fade and shrink in place (easing in, as things leave), then close the column.
            let pair = g.pairID
            withAnimation(.easeIn(duration: 0.2)) { _ = leavingPairs.insert(pair) }
            Task {
                try? await Task.sleep(for: .milliseconds(200))
                guard leavingPairs.contains(pair) else { return }
                leavingPairs.remove(pair)
                _ = matched.insert(pair)
                if matched.count == session.cards.count { finish() }
            }
            #else
            withAnimation(Motion.spring(response: 0.35, dampingFraction: 0.7)) {
                _ = matched.insert(g.pairID)
            }
            if matched.count == session.cards.count { finish() }
            #endif
        } else {
            taintedPairs.insert(g.pairID)
            taintedPairs.insert(e.pairID)
            // The mistake by name: this German word was paired with that wrong English meaning.
            confusionLog[g.pairID, default: []].append(e.text)
            wrongCount += 1
            let flashing = (g.id, e.id)
            wrongPair = flashing
            Task {
                try? await Task.sleep(for: .milliseconds(550))
                // Only clear if this is still the pair we flashed (guards against a fast restart).
                if let current = wrongPair, current == flashing {
                    wrongPair = nil
                    selectedGerman = nil
                    selectedEnglish = nil
                }
            }
        }
    }

    private func finish() {
        finishedAt = Date()
        let duration = sessionStart.map { Int(finishedAt!.timeIntervalSince($0)) } ?? 0
        displaySeconds = duration

        let outcomes = session.cards.enumerated().map { index, card in
            MatchingPairOutcome(
                german: card.germanWord,
                article: card.article,
                english: card.englishTranslation,
                firstTry: !taintedPairs.contains(index),
                wrongEnglishPicks: confusionLog[index] ?? []
            )
        }
        feedback = onComplete(MatchingRoundResult(outcomes: outcomes, durationSeconds: duration))
        withAnimation(Motion.spring(response: 0.4, dampingFraction: 0.8)) { showSummary = true }
    }

    private func germanText(_ card: VocabCard) -> String {
        card.germanWord.withArticle(card.article)
    }

    private func timeString(_ seconds: Int) -> String {
        seconds >= 60 ? "\(seconds / 60)m \(seconds % 60)s" : "\(seconds)s"
    }
}

/// One tile on the matching board. The German and English tiles of a pair share a `pairID`.
struct MatchTile: Identifiable, Equatable {
    let id = UUID()
    let pairID: Int
    let text: String
    let side: Side
    /// The noun's article on a german tile, so the board can color der/die/das. `nil` on english
    /// tiles and on german words that aren't articled nouns.
    var article: String? = nil

    enum Side { case german, english }
}

#if !os(Android)
#Preview("Matching game · 4 themes") {
    let cards = [
        VocabCard(germanWord: "Hund", englishTranslation: "dog", wordType: "noun", article: "der"),
        VocabCard(germanWord: "Blume", englishTranslation: "flower", wordType: "noun", article: "die"),
        VocabCard(germanWord: "Haus", englishTranslation: "house", wordType: "noun", article: "das"),
        VocabCard(germanWord: "Katze", englishTranslation: "cat", wordType: "noun", article: "die"),
    ]
    let session = MatchingSession(cards: cards, topic: "Preview Deck")
    return ForEach(AppTheme.allCases) { theme in
        MatchingGameView(session: session, onComplete: { _ in .empty }, onDismiss: {})
            .environment(\.appTheme, theme)
    }
}
#endif
