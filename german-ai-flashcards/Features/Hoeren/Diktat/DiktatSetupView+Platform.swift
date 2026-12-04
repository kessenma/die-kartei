//
//  DiktatSetupView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared `DiktatSetupView`: the learner's active Deutschkurs courses (SwiftData)
//  and their sentences (`DiktatCourseSource`), and the decks for Diktat ▸ Wörter. Android's file of
//  the same name reads its record store. The round's screen too: the iPad's table or `DiktatView`.
//

import SwiftData
import SwiftUI

extension DiktatSetupView {
    /// The round's screen: the table for Diktat ▸ Wörter on an iPad (`DiktatTableView`), else the
    /// one-at-a-time `DiktatView`.
    @ViewBuilder
    func roundView(_ config: DiktatConfig) -> some View {
        if config.table && DiktatDevice.pencilAvailable {
            DiktatTableView(config: config)
        } else {
            DiktatView(config: config)
        }
    }

    /// The active courses by name, each with its sentence count at `level`.
    func courseChoices(at level: CEFRLevel) -> [DiktatCourseChoice] {
        let courses = (try? modelContext.fetch(FetchDescriptor<ClassCourse>(sortBy: [SortDescriptor(\.name)]))) ?? []
        return courses.filter { !$0.isArchived }.map { c in
            DiktatCourseChoice(id: c.id, name: c.name,
                               sentenceCount: DiktatCourseSource.sentences(for: c, level: level, context: modelContext).count)
        }
    }

    /// A course's sentences at `level`.
    func courseSentences(_ id: UUID, at level: CEFRLevel) -> [DiktatSentence] {
        var d = FetchDescriptor<ClassCourse>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        guard let course = (try? modelContext.fetch(d))?.first else { return [] }
        return DiktatCourseSource.sentences(for: course, level: level, context: modelContext)
    }

    /// The Library's decks (`isBrowsableContent`), newest first, as word sources.
    func deckChoices() -> [DiktatDeckChoice] {
        let decks = (try? modelContext.fetch(FetchDescriptor<SavedDeck>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
        return decks.filter(\.isBrowsableContent).map { deck in
            DiktatWordSource.choice(id: deck.id, name: deck.topic, cards: deck.cards.map(Self.candidate))
        }
    }

    /// One deck's cards with their schedule, for `DiktatWordSource.pick`.
    func deckWords(_ id: UUID) -> [DiktatWordCandidate] {
        var d = FetchDescriptor<SavedDeck>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return (try? modelContext.fetch(d))?.first?.cards.map(Self.candidate) ?? []
    }

    static func candidate(_ card: SavedCard) -> DiktatWordCandidate {
        DiktatWordCandidate(germanWord: card.germanWord, article: card.article, wordType: card.wordType,
                            english: card.englishTranslation, nextReviewDate: card.nextReviewDate,
                            totalReviews: card.totalReviews, lapses: card.lapses,
                            lastReviewWasCorrect: card.lastReviewWasCorrect)
    }
}
