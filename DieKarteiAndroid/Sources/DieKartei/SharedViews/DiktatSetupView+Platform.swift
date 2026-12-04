// Android's side of the shared `DiktatSetupView` (iOS's file, linked): the learner's active
// Deutschkurs courses (`ClassNotesLibrary`) and their sentences, by the core's
// `DiktatCourseSentences` as iOS's `DiktatCourseSource` reads them; the Library's decks for
// Diktat ▸ Wörter (`DeckLibrary`).

@testable import DieKarteiCore
import SwiftUI

extension DiktatSetupView {
    /// One word at a time: the table (iOS `DiktatTableView`) is for an iPad with the Pencil.
    func roundView(_ config: DiktatConfig) -> some View {
        DiktatView(config: config)
    }

    /// The active courses by name, each with its sentence count at `level`.
    func courseChoices(at level: CEFRLevel) -> [DiktatCourseChoice] {
        let library = ClassNotesLibrary.shared
        return library.activeCourses.sorted { $0.courseName < $1.courseName }.map { c in
            DiktatCourseChoice(id: c.id, name: c.courseName,
                               sentenceCount: library.diktatSentences(courseID: c.id, level: level).count)
        }
    }

    /// A course's sentences at `level`.
    func courseSentences(_ id: UUID, at level: CEFRLevel) -> [DiktatSentence] {
        ClassNotesLibrary.shared.diktatSentences(courseID: id, level: level)
    }

    /// The Library's decks, newest first, as word sources (Diktat ▸ Wörter).
    func deckChoices() -> [DiktatDeckChoice] {
        let library = DeckLibrary.shared
        library.reload()
        return library.decks.map { deck in
            DiktatWordSource.choice(id: deck.id, name: deck.topic, cards: library.cards(of: deck).map(Self.candidate))
        }
    }

    /// One deck's cards with their schedule, for `DiktatWordSource.pick`.
    func deckWords(_ id: UUID) -> [DiktatWordCandidate] {
        let library = DeckLibrary.shared
        guard let deck = library.decks.first(where: { $0.id == id }) else { return [] }
        return library.cards(of: deck).map(Self.candidate)
    }

    static func candidate(_ card: CardRecord) -> DiktatWordCandidate {
        DiktatWordCandidate(germanWord: card.germanWord, article: card.article, wordType: card.wordType,
                            english: card.englishTranslation, nextReviewDate: card.nextReviewDate,
                            totalReviews: card.totalReviews, lapses: card.lapses,
                            lastReviewWasCorrect: card.lastReviewWasCorrect)
    }
}
