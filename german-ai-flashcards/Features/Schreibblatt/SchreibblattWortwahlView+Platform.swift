//
//  SchreibblattWortwahlView+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of Wörter wählen (SchreibblattWortwahlView.swift, shared with Android): the cards,
//  the games' stats and the finished sheets, read once from SwiftData.
//

import SwiftData
import SwiftUI

extension SchreibblattWortwahlView {
    func readFacts() -> Facts {
        // Every deck, unfiltered, and the games' per-word stats.
        let decks = (try? modelContext.fetch(FetchDescriptor<SavedDeck>())) ?? []
        let articleStats = (try? modelContext.fetch(FetchDescriptor<ArticleWordStat>())) ?? []
        let pairStats = (try? modelContext.fetch(FetchDescriptor<MatchingPairStat>())) ?? []
        let cards = decks.flatMap { deck -> [SchreibblattPractice.CardFacts] in
            deck.cards.map { card in
                SchreibblattPractice.CardFacts(
                    id: card.id,
                    german: card.germanWord.withArticle(card.article),
                    english: card.englishTranslation,
                    deckID: deck.id,
                    deckTitle: deck.topic,
                    deckCreatedAt: deck.createdAt,
                    sortOrder: card.sortOrder,
                    lapses: card.lapses,
                    repetitions: card.repetitions,
                    interval: card.interval,
                    lastReviewWasCorrect: card.lastReviewWasCorrect,
                    lastReviewedAt: card.lastReviewedAt,
                    nextReviewDate: card.nextReviewDate
                )
            }
        }
        return Facts(
            cards: cards,
            articleStats: articleStats.map {
                .init(key: SchreibblattPractice.joinKey($0.key), timesMissed: $0.timesMissed,
                      lastMissedAt: $0.lastMissedAt, isTricky: $0.isTricky)
            },
            pairStats: pairStats.map {
                .init(key: SchreibblattPractice.joinKey($0.german), timesMissed: $0.timesMissed,
                      lastMissedAt: $0.lastMissedAt, isTricky: $0.isTricky)
            },
            writtenCounts: Self.writtenCounts(
                (try? modelContext.fetch(FetchDescriptor<SchreibblattSheet>(
                    predicate: #Predicate { $0.finishedAt != nil }))) ?? []),
            recallStats: SchreibblattRecall.missStats(sheets: (
                (try? modelContext.fetch(FetchDescriptor<SchreibblattSheet>(
                    predicate: #Predicate { $0.recallMarksData != nil }))) ?? []
            ).map { (words: $0.words, marks: $0.recallMarks, at: $0.updatedAt) })
        )
    }
}
