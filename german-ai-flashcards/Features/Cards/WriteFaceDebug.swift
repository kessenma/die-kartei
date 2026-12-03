#if DEBUG
//
//  WriteFaceDebug.swift
//  german-ai-flashcards
//
//  `-cards.debugOpen writeFace|writeGap|writeUnchecked|writeRevealed|writeGapRevealed|writeRight|
//  writeUncheckedRevealed|writeTyping|writeFullscreen|writeFullscreenRevealed`:
//  the Schreiben face on a seeded deck, straight from launch, so each of its states can be
//  screenshotted on a simulator that can't tap or write (docs/WRITING_RECALL.md ▸ Debug).
//  Turns `cards.writeFace` on (it stays on) and re-seeds two small decks every launch:
//  "[debug] Schreiben" (a document deck: teacher examples, scored) and "[debug] Schreiben KI"
//  (an AI deck: ungeprüft examples, self-check).
//

import Foundation
import SwiftData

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

    /// Set at launch for the full-screen cases: the player opens full screen once it shows the
    /// card and hands the face there its script (`CardDeckView.runWriteFaceDebug`).
    static var pendingFullscreen: WriteFaceDebugOpen?

    var opensFullscreen: Bool { self == .writeFullscreen || self == .writeFullscreenRevealed }

    init?(argument: String) {
        let trimmed = argument.trimmingCharacters(in: .whitespaces).lowercased()
        guard let match = Self.allCases.first(where: { $0.rawValue.lowercased() == trimmed }) else { return nil }
        self = match
    }

    /// The German of the card the session opens on.
    var firstCard: String {
        switch self {
        case .writeFace, .writeRevealed, .writeRight, .writeTyping, .writeFullscreen, .writeFullscreenRevealed:
            "Berechtigung"
        case .writeGap, .writeGapRevealed, .writeUnchecked, .writeUncheckedRevealed: "Bereitstellung"
        }
    }

    var usesAIDeck: Bool { self == .writeUnchecked || self == .writeUncheckedRevealed }

    /// What the first face types, and whether it reveals by itself.
    var script: (typed: String, reveal: Bool)? {
        switch self {
        case .writeRevealed, .writeFullscreenRevealed: ("der Berechtigung", true)
        case .writeGapRevealed: ("Bereitstelung", true)
        case .writeRight: ("die Berechtigung", true)
        case .writeUncheckedRevealed: ("Installation", true)
        case .writeTyping: ("die Berech", false)
        case .writeFace, .writeGap, .writeUnchecked, .writeFullscreen: nil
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
