//
//  DiktatCourseSource.swift
//  german-ai-flashcards
//
//  Diktat's course source (docs/HOEREN.md ▸ Diktat): a course's recent handouts and its deck's
//  example sentences. Moved out of DiktatSentenceBank.swift, which is shared with Android; courses
//  are SwiftData and stay on iOS.
//

import Foundation
import SwiftData

/// A course as the source: the ear practises this week's class words.
@MainActor
enum DiktatCourseSource {

    /// Handouts from the last 14 days' entries (else the last three entries), then the example
    /// sentences on the course deck's cards. German sentences only.
    static func sentences(for course: ClassCourse, level: CEFRLevel, context: ModelContext) -> [DiktatSentence] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -14, to: .now) ?? .distantPast
        let entries = course.entries.sorted { $0.date > $1.date }
        var recent = entries.filter { $0.date >= cutoff }
        if recent.isEmpty { recent = Array(entries.prefix(3)) }

        var seen = Set<String>()
        var out: [DiktatSentence] = []
        func add(_ text: String, headword: String? = nil, english: String? = nil) {
            guard WritingSentences.guessLanguage(text) == .german,
                  seen.insert(text.lowercased()).inserted else { return }
            out.append(DiktatSentence(text: text, english: nil, levelRaw: level.rawValue, source: .course,
                                      headword: headword, headwordEnglish: english))
        }

        for entry in recent {
            for material in entry.materials {
                for sentence in DiktatSentenceFilter.sentences(in: material.text, level: level) { add(sentence) }
            }
        }
        if let deck = ClassDeckStore.deck(for: course, context: context) {
            for card in deck.cards {
                guard let example = card.exampleSentence else { continue }
                for sentence in DiktatSentenceFilter.sentences(in: example, level: level) {
                    add(sentence, headword: card.germanWord, english: card.englishTranslation)
                }
            }
        }
        return out
    }

    /// Below this a course cannot fill a round, and the picker says why.
    static let minimum = DiktatCourseChoice.minimum
}
