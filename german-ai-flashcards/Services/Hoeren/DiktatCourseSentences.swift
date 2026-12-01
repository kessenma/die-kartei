//
//  DiktatCourseSentences.swift
//  german-ai-flashcards
//
//  Diktat's course source (docs/HOEREN.md ▸ Diktat), the part both apps share: which entries count
//  as recent, and the German sentences in their handouts and on the course deck's cards. Each app
//  gathers the texts from its own store (iOS `DiktatCourseSource`, Android's course records).
//  Foundation only (DieKarteiCore).
//

import Foundation

enum DiktatCourseSentences {

    /// The entries from the last 14 days, else the last three, newest first.
    static func recentEntries<E: ClassEntryFacts>(_ entries: [E], now: Date = .now) -> [E] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -14, to: now) ?? .distantPast
        let sorted = entries.sorted { $0.date > $1.date }
        let recent = sorted.filter { $0.date >= cutoff }
        return recent.isEmpty ? Array(sorted.prefix(3)) : recent
    }

    /// The handouts' sentences (texts in the recent entries' order), then the example sentences on
    /// the course deck's cards. German sentences only, each once.
    static func sentences(handoutTexts: [String], deckCards: [(word: String, english: String, example: String?)],
                          level: CEFRLevel) -> [DiktatSentence] {
        var seen = Set<String>()
        var out: [DiktatSentence] = []
        func add(_ text: String, headword: String? = nil, english: String? = nil) {
            guard WritingSentences.guessLanguage(text) == .german,
                  seen.insert(text.lowercased()).inserted else { return }
            out.append(DiktatSentence(text: text, english: nil, levelRaw: level.rawValue, source: .course,
                                      headword: headword, headwordEnglish: english))
        }

        for text in handoutTexts {
            for sentence in DiktatSentenceFilter.sentences(in: text, level: level) { add(sentence) }
        }
        for card in deckCards {
            guard let example = card.example else { continue }
            for sentence in DiktatSentenceFilter.sentences(in: example, level: level) {
                add(sentence, headword: card.word, english: card.english)
            }
        }
        return out
    }
}
