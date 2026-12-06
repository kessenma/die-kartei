//
//  DiktatWordSource.swift
//  german-ai-flashcards
//
//  Diktat ▸ Wörter (docs/HOEREN.md ▸ Wörter aus einem Deck): a deck's cards dictated one at a
//  time. The card's German, with its article for a noun, is both what the voice reads and what
//  the learner must write; `DiktatScorer` grades it like a sentence. A phrase is read whole and
//  never gets an article (`CardKind`, docs/PHRASES.md).
//
//  Which cards: due and weak ones first (`pick`), so a round spends its time where the schedule
//  and the misses say it should. Picking reads the schedule; nothing here writes it. A Diktat
//  never moves a card's SRS fields or `profile.grammar` (Hören invariant).
//
//  Foundation only, shared with Android (DieKarteiCore). Each app reads its decks into
//  `DiktatWordCandidate`s in `DiktatSetupView+Platform.swift`.
//

import Foundation

/// A deck offered as Diktat's word source.
nonisolated struct DiktatDeckChoice: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    /// Cards that can be dictated (`DiktatWordSource.spoken` is not nil).
    var wordCount: Int
    /// Of those, due now or weak.
    var dueOrWeakCount: Int

    /// Below this a deck can't fill a round.
    static let minimum = 3
}

/// One card as the picker needs it: its German and the schedule's signals.
nonisolated struct DiktatWordCandidate: Hashable, Sendable {
    var germanWord: String
    var article: String?
    var wordType: String?
    var english: String
    var nextReviewDate: Date? = nil
    var totalReviews: Int = 0
    var lapses: Int = 0
    var lastReviewWasCorrect: Bool? = nil
}

nonisolated enum DiktatWordSource {

    /// `DiktatConfig.sourceRaw` for a deck round: "deck:<id>".
    static let tag = "deck"

    static func sourceRaw(deck id: UUID) -> String { tag + ":" + id.uuidString }

    static func isDeckRound(_ sourceRaw: String) -> Bool { sourceRaw.hasPrefix(tag + ":") }

    /// What the voice reads and the learner writes: the noun with its article, a verb or other
    /// word as it is, a phrase whole. Nil for a card a dictation can't fairly ask: placeholders
    /// (jdm., etw., sth.), brackets, slashes, digits, or more than six words.
    static func spoken(germanWord: String, article: String?, wordType: String?) -> String? {
        let isPhrase = CardKind.isPhrase(germanWord: germanWord, article: article, wordType: wordType)
        var text: String
        if isPhrase {
            text = germanWord
        } else {
            // A sheet's plural notation and listed forms are not part of the word.
            let split = CardKind.split(CardKind.joined(germanWord, article: article))
            var word = split.word
            if let comma = word.firstIndex(of: ",") { word = String(word[..<comma]) }
            word = word.replacingOccurrences(of: #"\s+[—–-]$"#, with: "", options: .regularExpression)
            text = split.article.map { "\($0) \(word)" } ?? word
        }
        text = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !text.isEmpty else { return nil }
        guard !text.contains(where: { $0.isNumber || "()[]/…_;=+".contains($0) }) else { return nil }
        let lower = text.lowercased()
        for placeholder in ["jdm", "jdn", "jmd", "etw.", "sth", "sb.", "o.ä", "usw", "z.b", "z. b"]
            where lower.contains(placeholder) { return nil }
        let words = text.split(separator: " ").count
        guard words <= 6 else { return nil }
        // A lone article or a trailing full stop reads oddly as a word to write.
        if text.hasSuffix(".") { text.removeLast() }
        return text.isEmpty ? nil : text
    }

    /// The card as one item of a round.
    static func sentence(for card: DiktatWordCandidate, level: CEFRLevel) -> DiktatSentence? {
        guard let text = spoken(germanWord: card.germanWord, article: card.article, wordType: card.wordType)
        else { return nil }
        return DiktatSentence(text: text, english: card.english.isEmpty ? nil : card.english,
                              levelRaw: level.rawValue, source: .deck,
                              headword: text, headwordEnglish: card.english)
    }

    /// Lower comes first: due and weak, due, weak, never reviewed, the rest.
    static func tier(_ card: DiktatWordCandidate, now: Date) -> Int {
        let reviewed = card.totalReviews > 0 || card.nextReviewDate != nil
        let due = reviewed && (card.nextReviewDate.map { $0 <= now } ?? true)
        let weak = card.lapses > 0 || card.lastReviewWasCorrect == false
        switch (due, weak) {
        case (true, true): return 0
        case (true, false): return 1
        case (false, true): return 2
        default: return reviewed ? 4 : 3
        }
    }

    static func isDueOrWeak(_ card: DiktatWordCandidate, now: Date) -> Bool { tier(card, now: now) <= 2 }

    /// The deck as offered in the setup screen.
    static func choice(id: UUID, name: String, cards: [DiktatWordCandidate], now: Date = Date()) -> DiktatDeckChoice {
        let usable = cards.filter { spoken(germanWord: $0.germanWord, article: $0.article, wordType: $0.wordType) != nil }
        return DiktatDeckChoice(id: id, name: name, wordCount: usable.count,
                                dueOrWeakCount: usable.filter { isDueOrWeak($0, now: now) }.count)
    }

    /// A round of `count` words: the lowest tiers first (shuffled within a tier), each German once,
    /// then shuffled so the order doesn't give the tier away.
    static func pick<R: RandomNumberGenerator>(_ cards: [DiktatWordCandidate], count: Int, level: CEFRLevel,
                                               now: Date = Date(), rng: inout R) -> [DiktatSentence] {
        var byTier: [Int: [DiktatSentence]] = [:]
        var seen = Set<String>()
        for card in cards {
            guard let item = sentence(for: card, level: level),
                  seen.insert(item.text.lowercased()).inserted else { continue }
            byTier[tier(card, now: now), default: []].append(item)
        }
        var out: [DiktatSentence] = []
        for t in byTier.keys.sorted() where out.count < count {
            out += byTier[t, default: []].shuffled(using: &rng).prefix(count - out.count)
        }
        return out.shuffled(using: &rng)
    }
}

/// Which words of a revealed sentence to set in bold: the word the sentence was chosen for (a
/// Goethe headword, a Perfekt participle, a Kasus target), so the learner sees it at a glance.
nonisolated enum DiktatHighlight {

    /// The words to look for: the headword without its article ("der Bahnhof" → "Bahnhof").
    static func target(fromHeadword headword: String?) -> String? {
        guard let headword, !headword.isEmpty else { return nil }
        let words = headword.split(separator: " ").map(String.init)
        if words.count == 2, ["der", "die", "das"].contains(words[0].lowercased()) { return words[1] }
        return headword
    }

    /// The ids of the reference tokens that are the target: the same word (folded), or for a word
    /// of 4+ letters the same stem with an ending ("Bahnhof" → "Bahnhofs").
    static func tokenIDs(target: String?, in result: DiktatResult) -> Set<Int> {
        guard let target, !target.isEmpty else { return [] }
        let wanted = DiktatScorer.words(target).map { DiktatScorer.foldKey($0.core) }.filter { !$0.isEmpty }
        guard !wanted.isEmpty else { return [] }
        var out = Set<Int>()
        for token in result.tokens {
            guard let ref = token.reference else { continue }
            let key = DiktatScorer.foldKey(ref)
            for w in wanted {
                if key == w { out.insert(token.id); break }
                if w.count >= 4 {
                    let stem = String(w.prefix(max(3, w.count - 2)))
                    if key.hasPrefix(stem), key.count <= w.count + 3 { out.insert(token.id); break }
                }
            }
        }
        return out
    }
}
