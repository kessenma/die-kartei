//
//  SongVocab.swift
//  german-ai-flashcards
//
//  How much of a song the learner already knows (docs/SONGS.md ▸ Wie viel verstehst du?): the
//  job-ad word count and coverage (`JobVocabAnalyzer`, `JobVocabCoverage`) run over the lyrics
//  with the spoken forms written out („hab'“ counts as „habe“) and the sung fillers („oh“,
//  „yeah“, „lalala“) left out. „Known“ is every card in the learner's decks plus every Goethe
//  word they have already studied in the Wortschatz box.
//

import Foundation
import SwiftData

nonisolated struct SongVocabReport: Equatable, Sendable {
    let coverage: JobVocabCoverage
    /// Content words in no deck yet, the most sung first: learning the chorus's words pays off
    /// every time it comes round.
    let unknown: [JobVocabTerm]
    /// Content words the learner's cards already cover.
    let knownCount: Int

    static let empty = SongVocabReport(coverage: JobVocabCoverage(share: 0, missing: 0, distinct: 0), unknown: [], knownCount: 0)
}

nonisolated enum SongVocab {
    /// Sung sounds, not words. Lowercased; a run of one repeated syllable („lalala“, „nanana“) is
    /// caught by `isFiller` too.
    static let fillers: Set<String> = [
        "oh", "ohh", "ohhh", "ooh", "oooh", "oho", "ah", "aah", "ahh", "aha", "uh", "uhh", "huh", "hey", "hei",
        "yeah", "yeh", "ye", "yea", "jeah", "ey", "eh", "äh", "öh", "mh", "mhm", "mmh", "hm", "hmm", "whoa", "woah",
        "wow", "uuh", "la", "doo", "dum", "shalala", "yo", "baby", "okay", "ok", "uhuh",
    ]

    /// Syllables that are a filler only when repeated: „nanana“, „dadada“, „lala“ — but „da“ and
    /// „Papa“'s „pa“ alone are words.
    static let repeatedFillers: Set<String> = ["la", "na", "da", "du", "ba", "pa", "ra", "ta", "di", "do", "dum", "oh", "ho", "ha", "he", "hu", "ye", "ah", "uh", "oo"]

    static func isFiller(_ word: String) -> Bool {
        let lower = word.lowercased()
        if fillers.contains(lower) { return true }
        // „lalala“, „nanana“, „ohoho“, „la-la-la“.
        let letters = lower.filter(\.isLetter)
        for size in 1...3 where letters.count >= size * 2 && letters.count % size == 0 {
            let unit = String(letters.prefix(size))
            guard String(repeating: unit, count: letters.count / size) == letters else { continue }
            // „Mama“ repeats „ma“ but is a word, and „Papa“ is one too: only a filler syllable
            // three times or more („papapa“), twice for „lala“, or one letter held („mmm“).
            let times = letters.count / size
            if size == 1 || fillers.contains(unit) && times >= 2 || repeatedFillers.contains(unit) && times >= 3
                || unit == "la" || unit == "na" { return true }
        }
        return false
    }

    /// The lyrics as the counter reads them: spoken forms written out.
    static func source(id: UUID, title: String, lyrics: String) -> JobVocabSource {
        JobVocabSource(id: id, title: title, text: SongSpeech.written(lyrics))
    }

    /// Content words of the song: no basic words, no fillers, no phrases.
    static func words(id: UUID, title: String, lyrics: String) -> [JobVocabTerm] {
        JobVocabAnalyzer.words(in: [source(id: id, title: title, lyrics: lyrics)])
            .filter { !$0.isPhrase && !$0.isBasic && !isFiller($0.display) }
    }

    /// `ignoring`: lowercased names to leave out (the artist, a title that is a name, like
    /// „Pocahontas“ sung ten times).
    static func report(id: UUID, title: String, lyrics: String, known: JobVocabDeckWords,
                       ignoring: Set<String> = []) -> SongVocabReport {
        let words = words(id: id, title: title, lyrics: lyrics)
            .filter { term in ignoring.isEmpty || !term.forms.keys.contains { ignoring.contains($0.lowercased()) } }
        let coverage = JobVocabCoverage.of(words, deckWords: known)
        let unknown = words.filter { !known.contains($0) }
            .sorted { $0.total != $1.total ? $0.total > $1.total : $0.display.localizedCompare($1.display) == .orderedAscending }
        return SongVocabReport(coverage: coverage, unknown: unknown, knownCount: words.count - unknown.count)
    }
}

extension SongVocab {
    /// Names not to count: the artist's words, and a one-word title that is capitalised and no
    /// word the Goethe lists know („Pocahontas“, not „Haltestelle“).
    static func names(title: String, artist: String, isListWord: (String) -> Bool) -> Set<String> {
        var names = Set(artist.split { !$0.isLetter }.map { $0.lowercased() })
        let titleWords = title.split { !$0.isLetter && $0 != "-" }
        if titleWords.count == 1, let word = titleWords.first, word.first?.isUppercase == true, !isListWord(String(word)) {
            names.insert(word.lowercased())
        }
        return names
    }

    /// What counts as known: every card of the learner's own decks, and each Goethe word studied
    /// at least once in the Wortschatz box (not the ones still waiting in it).
    @MainActor
    static func knownWords(in context: ModelContext) -> JobVocabDeckWords {
        let decks = (try? context.fetch(FetchDescriptor<SavedDeck>())) ?? []
        var words: [String] = []
        for deck in decks {
            if deck.isBrowsableContent {
                words.append(contentsOf: deck.cards.map(\.germanWord))
            } else if deck.kind == .goetheSRS {
                words.append(contentsOf: deck.cards.filter { $0.totalReviews > 0 }.map(\.germanWord))
            }
        }
        return JobVocabDeckWords(germanWords: words)
    }
}
