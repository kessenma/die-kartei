#if DEBUG
//
//  WriteFaceDebug.swift
//  german-ai-flashcards
//
//  `-cards.debugOpen writeFace|writeGap|writeUnchecked|writeRevealed|writeGapRevealed|writeRight|
//  writeUncheckedRevealed|writeTyping|writeFullscreen|writeFullscreenRevealed|writeOptions|
//  writeOptionsEmpty|writeLowercase|writeSpelling|writeRetry|writeInk|writeList|writeListWriting|
//  writeListRevealed|writeListEnd|writeListUnrated`:
//  the Schreiben face on a seeded deck, straight from launch, so each of its states can be
//  screenshotted on a simulator that can't tap or write (docs/WRITING_RECALL.md ▸ Debug).
//  Turns `cards.writeFace` on (it stays on) and re-seeds two small decks every launch:
//  "[debug] Schreiben" (a document deck: teacher examples, scored) and "[debug] Schreiben KI"
//  (an AI deck: ungeprüft examples, self-check).
//

import Foundation
import SwiftData

/// What the first face on screen does by itself (`WriteAnswerFace.debugScript`).
struct WriteFaceDebugScript {
    var typed: String
    var reveal: Bool
    /// Drawn on the pad as glyph-outline strokes instead of typed (iPad set to the Pencil).
    var ink: String? = nil
    /// After the reveal, Nochmal schreiben with this typed and checked.
    var rewrite: String? = nil
    /// Seconds before the typed answer is revealed (the scorer's real-tutor run waits for the load).
    var revealDelay: Double = 1.5
}

enum WriteFaceDebugOpen: String, CaseIterable {
    /// The English cue for a noun, asking for its article.
    case writeFace
    /// A scored gap in a teacher's sentence.
    case writeGap
    /// A gap in an AI deck's sentence, labelled ungeprüft.
    case writeUnchecked
    /// The cue answered "der Berechtigung" and revealed: article wrong, Didn't know pre-selected.
    case writeRevealed
    /// The gap answered "Bereitstelung" and revealed: a letter off.
    case writeGapRevealed
    /// The cue answered right and revealed: Good pre-selected.
    case writeRight
    /// The ungeprüft gap answered with another word and revealed: no rating chosen.
    case writeUncheckedRevealed
    /// The cue half typed, the field focused: the face above the keyboard.
    case writeTyping
    /// The player's full screen on the unanswered cue: the face, not the flip card.
    case writeFullscreen
    /// The cue answered "der Berechtigung" and revealed inside full screen.
    case writeFullscreenRevealed
    /// The deck's start screen with "Schreiben options" open (no session started).
    case writeOptions
    /// The AI deck's start screen, options open, "Nur Phrasen" chosen: it has no phrase cards.
    case writeOptionsEmpty
    /// The cue answered "die berechtigung": right, with the capital-letter reminder.
    case writeLowercase
    /// The cue answered "die Berechtigumg": a small slip, letters marked, Hard chosen (mild rule).
    case writeSpelling
    /// The cue answered "der Berechtigung", revealed, then Nochmal schreiben typed right.
    case writeRetry
    /// iPad, Pencil: "die Berechtigung" drawn on the pad and revealed: what the device read.
    case writeInk
    /// iPad, the list layout (`WriteFaceLayout.list`) on "[debug] Schreiben Liste": nothing written.
    case writeList
    /// Three rows written, shown and rated (folded), the fourth written, not shown.
    case writeListWriting
    /// The same, the fourth shown with its rating chips.
    case writeListRevealed
    /// Every row rated, two missed came back and were written again: the summary.
    case writeListEnd
    /// Every row shown, two without a rating: "2 not rated yet" at the end.
    case writeListUnrated

    /// Set at launch for the full-screen cases: the player opens full screen once it shows the
    /// card and hands the face there its script (`CardDeckView.runWriteFaceDebug`).
    static var pendingFullscreen: WriteFaceDebugOpen?

    var opensFullscreen: Bool { self == .writeFullscreen || self == .writeFullscreenRevealed }

    /// The list layout on its own seeded deck.
    var isList: Bool {
        [.writeList, .writeListWriting, .writeListRevealed, .writeListEnd, .writeListUnrated].contains(self)
    }

    /// Opens the start screen instead of starting the session.
    var showsSetup: Bool { self == .writeOptions || self == .writeOptionsEmpty }

    /// Settings this screen needs (they stay until the next debug open; launch arguments win).
    func applyDefaults(_ defaults: UserDefaults) {
        // The list for the list screens, one card for every other (a launch argument still wins).
        defaults.set((isList ? WriteFaceLayout.list : .oneCard).rawValue, forKey: WriteFaceLayout.key)
        if showsSetup { defaults.set(true, forKey: CardStudyPrefs.writeFaceOptionsOpenKey) }
        // Every other screen asks all cards (a `-cards.writeFaceCards` argument still wins).
        if self == .writeOptionsEmpty {
            defaults.set(WriteCardFilter.phrases.rawValue, forKey: CardStudyPrefs.writeFaceCardsKey)
        } else {
            defaults.removeObject(forKey: CardStudyPrefs.writeFaceCardsKey)
        }
    }

    init?(argument: String) {
        let trimmed = argument.trimmingCharacters(in: .whitespaces).lowercased()
        guard let match = Self.allCases.first(where: { $0.rawValue.lowercased() == trimmed }) else { return nil }
        self = match
    }

    /// The German of the card the session opens on.
    var firstCard: String {
        switch self {
        case .writeFace, .writeRevealed, .writeRight, .writeTyping, .writeFullscreen, .writeFullscreenRevealed,
             .writeOptions, .writeLowercase, .writeSpelling, .writeRetry, .writeInk:
            "Berechtigung"
        case .writeGap, .writeGapRevealed, .writeUnchecked, .writeUncheckedRevealed, .writeOptionsEmpty: "Bereitstellung"
        case .writeList, .writeListWriting, .writeListRevealed, .writeListEnd, .writeListUnrated: "Berechtigung"
        }
    }

    var usesAIDeck: Bool { self == .writeUnchecked || self == .writeUncheckedRevealed || self == .writeOptionsEmpty }

    /// What the first face types, and whether it reveals by itself.
    var script: WriteFaceDebugScript? {
        switch self {
        case .writeRevealed, .writeFullscreenRevealed: WriteFaceDebugScript(typed: "der Berechtigung", reveal: true)
        case .writeGapRevealed: WriteFaceDebugScript(typed: "Bereitstelung", reveal: true)
        case .writeRight: WriteFaceDebugScript(typed: "die Berechtigung", reveal: true)
        case .writeUncheckedRevealed: WriteFaceDebugScript(typed: "Installation", reveal: true)
        case .writeTyping: WriteFaceDebugScript(typed: "die Berech", reveal: false)
        case .writeLowercase: WriteFaceDebugScript(typed: "die berechtigung", reveal: true)
        case .writeSpelling: WriteFaceDebugScript(typed: "die Berechtigumg", reveal: true)
        case .writeRetry: WriteFaceDebugScript(typed: "der Berechtigung", reveal: true, rewrite: "die Berechtigung")
        case .writeInk: WriteFaceDebugScript(typed: "", reveal: true, ink: "die Berechtigung")
        case .writeFace, .writeGap, .writeUnchecked, .writeFullscreen, .writeOptions, .writeOptionsEmpty,
             .writeList, .writeListWriting, .writeListRevealed, .writeListEnd, .writeListUnrated: nil
        }
    }

    /// What the list does by itself (`WriteListView.debugScript`). `"*"` writes the row's answer.
    var listScript: WriteListDebugScript? {
        typealias Step = WriteListDebugScript.Step
        let firstThree = [Step(text: "die Berechtigung", chip: .knew), Step(text: "Bereitstelung", chip: .missed),
                          Step(text: "installieren", chip: .knew)]
        switch self {
        case .writeListWriting:
            return WriteListDebugScript(steps: firstThree + [Step(text: "die Schnitstelle", reveal: false)])
        case .writeListRevealed:
            return WriteListDebugScript(steps: firstThree + [Step(text: "die Schnitstelle")])
        case .writeListEnd:
            let rest = [Step(text: "*", chip: .easy), Step(text: "*", chip: .knew), Step(text: "*", chip: .knew),
                        Step(text: "*", chip: .hard), Step(text: "*", chip: .knew), Step(text: "*", chip: .easy),
                        Step(text: "die Zuverlassigkeit", chip: .missed)]
            return WriteListDebugScript(steps: firstThree + rest, finish: true,
                                        returns: [Step(text: "*", chip: .knew), Step(text: "*", chip: .hard)],
                                        finishReturns: true)
        case .writeListUnrated:
            let rest = [Step(text: "*", chip: .knew), Step(text: nil), Step(text: "*", chip: .knew),
                        Step(text: "*"), Step(text: "*", chip: .knew), Step(text: "*", chip: .knew),
                        Step(text: "*", chip: .knew)]
            // No miss, so nothing comes back and the end asks the two unrated rows.
            let allKnown = [Step(text: "die Berechtigung", chip: .knew), Step(text: "*", chip: .knew),
                            Step(text: "installieren", chip: .knew)]
            return WriteListDebugScript(steps: allKnown + rest, scrollToEnd: true)
        default:
            return nil
        }
    }
}

enum WriteFaceDebugSeeder {
    static let teacherTopic = "[debug] Schreiben"
    static let aiTopic = "[debug] Schreiben KI"

    private typealias Row = (de: String, en: String, article: String?, type: String, example: String?)

    private static let teacherRows: [Row] = [
        ("Berechtigung", "permission, access right", "die", "noun", nil),
        ("Bereitstellung", "deployment", "die", "noun", "Die Bereitstellung der Software erfolgt automatisch."),
        ("beheben", "to fix, to resolve", nil, "verb", "Wir müssen die Störung schnell beheben."),
        ("eine Störung beheben", "to fix a fault", nil, CardKind.phrase, nil),
        ("Zugriff", "access", "der", "noun", "Ich habe keinen Zugriff auf den Server."),
        ("Schnittstelle", "interface", "die", "noun", nil),
    ]

    private static let aiRows: [Row] = [
        ("Bereitstellung", "deployment", "die", "noun", "Nach der Bereitstellung prüfen wir die Anwendung."),
        ("Anwendung", "application", "die", "noun", "Die Anwendung startet heute nicht."),
    ]

    static let listTopic = "[debug] Schreiben Liste"

    /// The list's deck (a document deck: the teacher's sentences, scored), in this order.
    private static let listRows: [Row] = [
        ("Berechtigung", "permission, access right", "die", "noun", nil),
        ("Bereitstellung", "provision, deployment", "die", "noun", "Die Bereitstellung der Software erfolgt automatisch."),
        ("installieren", "to install", nil, "verb", nil),
        ("Schnittstelle", "interface", "die", "noun", nil),
        ("teilnehmen an", "to take part in", nil, CardKind.phrase, nil),
        ("Anforderung", "requirement", "die", "noun", nil),
        ("sich bewerben um", "to apply for (a job)", nil, CardKind.phrase, nil),
        ("Weiterbildung", "further training", "die", "noun", nil),
        ("Erfahrung", "experience", "die", "noun", nil),
        ("Zuverlässigkeit", "reliability", "die", "noun", nil),
    ]

    /// Re-seeds the list's deck, every card new, and returns it.
    @MainActor
    static func seedList(in context: ModelContext) -> SavedDeck? {
        if SyncManager.shared.isRunning { return nil }
        let existing = (try? context.fetch(FetchDescriptor<SavedDeck>())) ?? []
        for deck in existing where deck.topic == listTopic { context.delete(deck) }
        let cards = listRows.enumerated().map { index, row in
            SavedCard(germanWord: row.de, englishTranslation: row.en, wordType: row.type,
                      article: row.article, exampleSentence: row.example, sortOrder: index)
        }
        let deck = SavedDeck(topic: listTopic, wordCount: cards.count, includeExamples: true, cards: cards)
        deck.generatorRaw = "document"
        context.insert(deck)
        try? context.save()
        return deck
    }

    /// Re-seeds both decks with `open.firstCard` first and returns the deck to open.
    @MainActor
    static func seed(_ open: WriteFaceDebugOpen, in context: ModelContext) -> SavedDeck? {
        if SyncManager.shared.isRunning { return nil }
        let existing = (try? context.fetch(FetchDescriptor<SavedDeck>())) ?? []
        for deck in existing where deck.topic == teacherTopic || deck.topic == aiTopic { context.delete(deck) }

        func make(_ topic: String, generator: String, rows: [Row]) -> SavedDeck {
            let ordered = rows.filter { $0.de == open.firstCard } + rows.filter { $0.de != open.firstCard }
            let cards = ordered.enumerated().map { index, row in
                SavedCard(germanWord: row.de, englishTranslation: row.en, wordType: row.type,
                          article: row.article, exampleSentence: row.example, sortOrder: index)
            }
            let deck = SavedDeck(topic: topic, wordCount: cards.count, includeExamples: true, cards: cards)
            deck.generatorRaw = generator
            context.insert(deck)
            return deck
        }
        let teacher = make(teacherTopic, generator: "document", rows: teacherRows)
        let ai = make(aiTopic, generator: "", rows: aiRows)
        try? context.save()
        return open.usesAIDeck ? ai : teacher
    }
}
#endif
