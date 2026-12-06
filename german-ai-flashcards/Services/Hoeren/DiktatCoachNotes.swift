//
//  DiktatCoachNotes.swift
//  german-ai-flashcards
//
//  What a finished Diktat hands the coach (docs/HOEREN.md ▸ Diktat): ending misses as cloze-ready
//  slips tagged with their grammar point (`MemorySource.diktat`, at most two a round, so the
//  20-slip LRU keeps the learner's own conversation slips), and missed headwords as vocabulary
//  touches. Nothing here moves `profile.grammar`. iOS's `HoerenScoringService.noteDiktat` and
//  Android's `HoerenHistory` both write these. Foundation only (DieKarteiCore).
//

import Foundation

enum DiktatCoachNotes {

    static let maxSlipsPerRound = 2
    static let maxVocabPerRound = 3

    /// The slips and words a round's items give the coach.
    static func notes(_ items: [HoerenItem], now: Date = Date())
        -> (slips: [LexicalSlip], vocab: [(german: String, english: String)]) {
        var slips: [LexicalSlip] = []
        var vocab: [(german: String, english: String)] = []
        for item in items {
            guard let result = item.diktat else { continue }
            let referenceTokens = result.tokens.filter { $0.reference != nil }
            for (index, token) in referenceTokens.enumerated() where token.cls == .ending {
                guard slips.count < maxSlipsPerRound, let focus = token.focus,
                      let right = token.reference, let wrong = token.typed else { continue }
                slips.append(LexicalSlip(
                    wrong: wrong, right: right,
                    note: "Diktat · Endung (\(focus.germanLabel))",
                    lastSeen: now, timesSeen: 1,
                    sentence: item.expected, blankIndex: index,
                    source: MemorySource.diktat
                ))
            }
            if vocab.count < maxVocabPerRound, let head = item.headword,
               let missed = headwordMissed(head, in: result) {
                vocab.append((german: missed, english: item.headwordEnglish ?? ""))
            }
        }
        return (slips, vocab)
    }

    /// The headword ("der Bahnhof", "abfahren"), when the sentence's matching word was missed.
    static func headwordMissed(_ headword: String, in result: DiktatResult) -> String? {
        let bare = headword.split(separator: " ").last.map(String.init) ?? headword
        let stem = DiktatScorer.foldKey(bare).prefix(max(3, bare.count - 2))
        let hit = result.tokens.contains { token in
            guard let ref = token.reference, !token.cls.countsRight, token.cls != .extra else { return false }
            return DiktatScorer.foldKey(ref).hasPrefix(stem)
        }
        return hit ? headword : nil
    }
}
