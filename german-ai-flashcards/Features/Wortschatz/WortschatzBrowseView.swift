//
//  WortschatzBrowseView.swift
//  german-ai-flashcards
//
//  Every Goethe word with its status. Search German or English, narrow by level, word class, and
//  what the box knows about the word (new, due, difficult, known), and tap one for its history.
//  The list is `WortschatzBrowseList` (shared with Android); this view joins it to the store.
//

import SwiftUI
import SwiftData

struct WortschatzBrowseView: View {
    /// The hub's scope on arrival; the word-class chips start from it, the level chips from "all".
    let initialScope: WortschatzScope
    let style: FlashcardStyle
    /// The status chip to start on (the hub's "See all from today" link).
    var initialStatus: StatusFilter? = nil

    typealias StatusFilter = WortschatzStatusFilter

    @Query(filter: #Predicate<SavedDeck> { $0.generatorRaw == "goethe-srs" }) private var srsDecks: [SavedDeck]
    @Query private var articleStats: [ArticleWordStat]
    @Query private var pairStats: [MatchingPairStat]

    @State private var selectedWord: GoetheWord? = nil

    private var deck: SavedDeck? { srsDecks.first { $0.topic == DeckStore.wortschatzTopic } }

    var body: some View {
        let lookup = Lookup(deck: deck, articleStats: articleStats, pairStats: pairStats)
        let leitnerSession = deck?.quizResults.count ?? 0

        // The list itself is shared with Android (WortschatzBrowseList.swift).
        WortschatzBrowseList(
            initialScope: initialScope,
            style: style,
            initialStatus: initialStatus,
            leitnerSession: leitnerSession,
            lookup: WortschatzBrowseLookup(
                card: { lookup.card(for: $0) },
                articleTricky: { lookup.articleStat(for: $0)?.isTricky ?? false },
                matchingTricky: { lookup.matchingStat(for: $0)?.isTricky ?? false }
            ),
            onSelect: { selectedWord = $0 }
        )
        .sheet(item: $selectedWord) { word in
            WortschatzWordSheet(
                word: word,
                card: lookup.card(for: word),
                articleStat: lookup.articleStat(for: word),
                matchingStat: lookup.matchingStat(for: word),
                style: style,
                leitnerSession: leitnerSession
            )
        }
    }

    /// The per-word joins, built once per body pass rather than once per row.
    private struct Lookup {
        let cards: [String: SavedCard]
        let articles: [String: ArticleWordStat]
        /// Several pair rows can share a headword (one per translation); the trickiest wins.
        let pairs: [String: MatchingPairStat]

        init(deck: SavedDeck?, articleStats: [ArticleWordStat], pairStats: [MatchingPairStat]) {
            cards = Dictionary((deck?.cards ?? []).map { ($0.germanWord, $0) }, uniquingKeysWith: { first, _ in first })
            articles = Dictionary(articleStats.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
            pairs = Dictionary(pairStats.map { (ArticleGameService.key(for: $0.german), $0) }) { a, b in
                if a.isTricky != b.isTricky { return a.isTricky ? a : b }
                return a.timesMissed >= b.timesMissed ? a : b
            }
        }

        func card(for word: GoetheWord) -> SavedCard? { cards[word.word] }
        func articleStat(for word: GoetheWord) -> ArticleWordStat? { articles[ArticleGameService.key(for: word.word)] }
        func matchingStat(for word: GoetheWord) -> MatchingPairStat? { pairs[ArticleGameService.key(for: word.word)] }
    }
}

#Preview("Browse · 4 themes") {
    ForEach(AppTheme.allCases) { theme in
        NavigationStack {
            WortschatzBrowseView(initialScope: .all, style: .anki)
        }
        .environment(\.appTheme, theme)
    }
    .inMemoryModelContainer(for: [SavedDeck.self, SavedCard.self, ArticleWordStat.self, MatchingPairStat.self])
}
