//
//  CardStudyPrefs.swift
//  german-ai-flashcards
//
//  The UserDefaults keys behind the card-study settings that several screens share — the player,
//  Settings ▸ Cards, and the Wortschatz hub all bind to the same keys through `@AppStorage`, so a
//  change made in any of them shows up in the others without plumbing.
//

import Foundation

/// Settings that apply to every flashcard session.
enum CardStudyPrefs {
    /// Which side a card shows first. German by default; the player's own picker writes it too.
    static let germanFirstKey = "cards.germanFirst"
    /// Hide a noun's article on the German side until the flip, so every noun is a gender check.
    static let articleQuizKey = "cards.articleQuiz"
    /// A card rated Again comes back a few cards later in the same session.
    static let repeatMissedKey = AnkiSessionRules.repeatMissedKey
    /// Deal the cards in a fresh random order every time a session starts (off: the deck's order).
    static let shuffleKey = AnkiSessionRules.shuffleKey
    /// A phrase card shows with one word missing and four choices (`PhraseGapCardView`) instead of
    /// flipping. On by default.
    static let phraseGapsKey = "cards.phraseGaps"
    /// A missed card asks to be written out with the Apple Pencil (`WriteItSheet`). On by default,
    /// iPad only: the iPhone and the Mac never show the switch or the sheet.
    static let writeAfterMissKey = "cards.writeAfterMiss"
    /// Schreiben · Write the answer: a card asks for its German written (typed, or with the Pencil
    /// on an iPad) before it turns (`WriteAnswerFace`, docs/WRITING_RECALL.md). Off by default.
    static let writeFaceKey = "cards.writeFace"
    /// On an iPad, how the Schreiben face takes the answer: `pencil` (self-checked) or `keyboard`
    /// (checked, Scribble works there too). Elsewhere it is always the keyboard.
    static let writeFaceInputKey = "cards.writeFaceInput"
    /// Look–cover–write on the Schreiben face: a card never reviewed shows its word first, then is
    /// covered and written from memory; such an answer counts as assisted (`WriteFaceRules.afterLook`).
    /// Off by default.
    static let writeFaceLookFirstKey = "cards.writeFaceLookFirst"
    /// A small slip's rating on the Schreiben face (`WriteSlipRule`, default mild).
    static let writeFaceSlipKey = WriteSlipRule.key
    /// Which cards a session asks with the Schreiben face on (`WriteCardFilter`, default all).
    static let writeFaceCardsKey = WriteCardFilter.key
    /// iPad: after Aufdecken on ink, show what the device read ("Gelesen · Read: …"). Display
    /// only, never grades. On by default while Kyle tests the readers (2026-12-04).
    static let writeFaceShowReadingKey = "cards.writeFaceShowReading"
    /// iPad: where the Pencil pad sits on the face (`WritePadFrame`); empty = the default place.
    static let writeFacePadFrameKey = WritePadFrame.key
    /// The start screen's "Schreiben options" section is open.
    static let writeFaceOptionsOpenKey = "cards.writeFaceOptionsOpen"

    // `writeAfterMissAvailable` (an iPad, for the Pencil) lives in CardStudyPrefs+Device.swift,
    // so this file stays Foundation-only and shared with Android.

    static func germanFirst(_ defaults: UserDefaults = SharedDefaults.store) -> Bool {
        defaults.object(forKey: germanFirstKey) == nil ? true : defaults.bool(forKey: germanFirstKey)
    }

    static func articleQuiz(_ defaults: UserDefaults = SharedDefaults.store) -> Bool {
        defaults.object(forKey: articleQuizKey) == nil ? true : defaults.bool(forKey: articleQuizKey)
    }

    static func repeatMissed(_ defaults: UserDefaults = SharedDefaults.store) -> Bool {
        defaults.object(forKey: repeatMissedKey) == nil ? true : defaults.bool(forKey: repeatMissedKey)
    }

    static func writeFace(_ defaults: UserDefaults = SharedDefaults.store) -> Bool {
        defaults.bool(forKey: writeFaceKey)
    }

    static func writeFaceLookFirst(_ defaults: UserDefaults = SharedDefaults.store) -> Bool {
        defaults.bool(forKey: writeFaceLookFirstKey)
    }
}

/// The „der · die · das?“ quiz on a card's German side (Settings ▸ Cards ▸ Ask der / die / das
/// first): the article and its gender colour wait for the flip. Shared with Android.
nonisolated enum ArticleQuiz {
    /// The article is withheld right now: quiz on, German side up, not flipped yet on this card
    /// (and not flipped earlier: turning back shows the article just checked), and the card has
    /// a gender to withhold.
    static func withholds(quizOn: Bool, germanSideUp: Bool, flipped: Bool, revealed: Bool,
                          hasGender: Bool) -> Bool {
        quizOn && germanSideUp && !flipped && !revealed && hasGender
    }

    /// The noun without any article, including one baked into the word by an older deck
    /// ("der Absender" stored as the word), so the question never contains its own answer.
    static func bareNoun(_ word: String) -> String {
        let trimmed = word.trimmingCharacters(in: .whitespaces)
        for candidate in ["der ", "die ", "das "] where trimmed.lowercased().hasPrefix(candidate) {
            return String(trimmed.dropFirst(candidate.count))
        }
        return trimmed
    }
}

// `WortschatzPrefs` lives in WortschatzPrefs.swift, shared with Android.
