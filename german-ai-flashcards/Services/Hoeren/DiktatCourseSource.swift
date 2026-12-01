//
//  DiktatCourseSource.swift
//  german-ai-flashcards
//
//  Diktat's course source (docs/HOEREN.md ▸ Diktat): a course's recent handouts and its deck's
//  example sentences, gathered from SwiftData; the rules are the core's `DiktatCourseSentences`,
//  which Android runs over its course records.
//

import Foundation
import SwiftData

/// A course as the source: the ear practises this week's class words.
@MainActor
enum DiktatCourseSource {

    /// Handouts from the last 14 days' entries (else the last three entries), then the example
    /// sentences on the course deck's cards. German sentences only.
    static func sentences(for course: ClassCourse, level: CEFRLevel, context: ModelContext) -> [DiktatSentence] {
        let recent = DiktatCourseSentences.recentEntries(course.entries)
        let cards = ClassDeckStore.deck(for: course, context: context)?.cards ?? []
        return DiktatCourseSentences.sentences(
            handoutTexts: recent.flatMap { $0.materials.map(\.text) },
            deckCards: cards.map { (word: $0.germanWord, english: $0.englishTranslation, example: $0.exampleSentence) },
            level: level
        )
    }

    /// Below this a course cannot fill a round, and the picker says why.
    static let minimum = DiktatCourseChoice.minimum
}
