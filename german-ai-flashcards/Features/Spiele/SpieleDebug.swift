//
//  SpieleDebug.swift
//  german-ai-flashcards
//
//  Launch arguments for the Spiele room. The simulator can neither drag nor run a tutor, so every
//  screen in here needs a way in that isn't a gesture.
//
//  `-spiele.debugOpen hangman|hangmanPlay|hangmanWin|hangmanLose`
//  `-spiele.debugOpen room|sources|popper|runner|popperTap|popperSpeak|runnerTap|runnerSpeak|popperEnd|runnerEnd`
//  (+ `-spiele.debugEar`, `-spiele.debugAutoplay`, `-spiele.debugNoCountdown`, `-spiele.debugArticle`;
//  docs/SPRECHSPIELE.md ▸ A)
//

import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

enum SpieleDebugOpen: String, Identifiable, CaseIterable {
    /// The setup screen, with its source rows.
    case hangman
    /// Straight into a round on bundled Goethe words.
    case hangmanPlay
    /// A round seeded to be one correct letter from a win.
    case hangmanWin
    /// A round seeded to be one miss from a loss.
    case hangmanLose
    /// The Spiele room's list (Galgenmännchen, Popper, Runner, …).
    case room
    /// Settings ▸ Sources & Credits, for the Google AI Edge Gallery entry (idb can't tap there).
    case sources
    /// Popper's / Runner's setup screen, with a seeded picture deck among the sources.
    case popper
    case runner
    /// Straight into a round on the picture deck (Speak needs `-spiele.debugEar`).
    case popperTap
    case popperSpeak
    case runnerTap
    case runnerSpeak
    /// A Speak round played to its end at once (canned ear), on the score screen.
    case popperEnd
    case runnerEnd

    var id: String { rawValue }

    init?(argument: String) {
        let trimmed = argument.trimmingCharacters(in: .whitespaces)
        // Accept the lowercased spelling too, so the argument is forgiving to type.
        guard let match = Self.allCases.first(where: {
            $0.rawValue.lowercased() == trimmed.lowercased()
        }) else { return nil }
        self = match
    }

    var startsRound: Bool { [.hangmanPlay, .hangmanWin, .hangmanLose].contains(self) }

    /// The setup screen this opens, for Popper and Runner.
    var vocabKind: SpielKind? {
        switch self {
        case .popper: .popper
        case .runner: .runner
        default: nil
        }
    }

    /// The round this starts, for Popper and Runner.
    var vocabMode: (kind: SpielKind, mode: VocabGameMode)? {
        switch self {
        case .popperTap:   (.popper, .tap)
        case .popperSpeak, .popperEnd: (.popper, .speak)
        case .runnerTap:   (.runner, .tap)
        case .runnerSpeak, .runnerEnd: (.runner, .speak)
        default: nil
        }
    }

    /// Played to the end before the first frame.
    var fastForwards: Bool { self == .popperEnd || self == .runnerEnd }

    /// Letters pressed before the round is shown, to park it in an interesting state.
    var openingGuesses: [Character] {
        switch self {
        case .hangmanLose: ["X", "Y", "Q", "J", "V"]   // five misses: one from the end
        default:           []
        }
    }
}

/// A fixed word list for the debug rounds, so a screenshot is the same every time.
enum SpieleDebugWords {
    static let words: [GameWord] = [
        "Blume", "Tisch", "Fenster", "Mädchen", "Straße", "Brot", "Wasser", "Stuhl",
    ].compactMap { GameWord(german: $0, english: english[$0] ?? "word") }

    private static let english: [String: String] = [
        "Blume": "flower", "Tisch": "table", "Fenster": "window", "Mädchen": "girl",
        "Straße": "street", "Brot": "bread", "Wasser": "water", "Stuhl": "chair",
    ]

    static func session(_ open: SpieleDebugOpen, motif: HangmanMotif = .turm) -> HangmanSession {
        HangmanSession(words: words, topic: "Debug · \(open.rawValue)", deckID: nil,
                       generatorRaw: "", motif: motif, clueMode: .englishOnly,
                       allowsHint: false, seed: 42)
    }
}

// MARK: - Popper and Runner

extension SpieleDebugWords {
    static let vocabDeckTopic = "Bilder · Obst und Tiere"

    /// Eight nouns with pictures (emoji on a soft ground, so Vision finds a subject to cut out)
    /// and two without, as a learner's deck would have.
    private static let vocabWords: [(de: String, en: String, article: String, emoji: String?)] = [
        ("Apfel", "apple", "der", "🍎"), ("Hund", "dog", "der", "🐶"), ("Katze", "cat", "die", "🐱"),
        ("Haus", "house", "das", "🏠"), ("Fahrrad", "bicycle", "das", "🚲"), ("Blume", "flower", "die", "🌸"),
        ("Banane", "banana", "die", "🍌"), ("Auto", "car", "das", "🚗"),
        ("Stuhl", "chair", "der", nil), ("Fenster", "window", "das", nil),
    ]

    @MainActor
    static func vocabDeck(in context: ModelContext) -> SavedDeck? {
        (try? context.fetch(FetchDescriptor<SavedDeck>()))?.first { $0.topic == vocabDeckTopic }
    }

    @discardableResult
    @MainActor
    static func seedVocabDeck(in context: ModelContext) -> String {
        if vocabDeck(in: context) != nil { return "picture deck already there" }
        if SyncManager.shared.isRunning { return "skipped: sync is running" }
        let cards = vocabWords.enumerated().map { index, word in
            SavedCard(germanWord: word.de, englishTranslation: word.en, wordType: "noun",
                      article: word.article, exampleSentence: "", sortOrder: index)
        }
        let deck = SavedDeck(topic: vocabDeckTopic, wordCount: cards.count, includeExamples: false, cards: cards)
        context.insert(deck)
        #if canImport(UIKit)
        for (index, (card, word)) in zip(cards, vocabWords).enumerated() {
            guard let emoji = word.emoji, let png = picture(emoji, index: index) else { continue }
            let name = CardImageStore.newFileName(for: card.id)
            if (try? png.write(to: CardImageStore.url(fileName: name, deckID: deck.id), options: .atomic)) != nil {
                card.imageFileName = name
            }
        }
        #endif
        try? context.save()
        return "seeded the picture deck"
    }

    #if canImport(UIKit)
    private static func picture(_ emoji: String, index: Int) -> Data? {
        let grounds: [UIColor] = [
            UIColor(red: 0.93, green: 0.95, blue: 0.97, alpha: 1), UIColor(red: 0.97, green: 0.94, blue: 0.88, alpha: 1),
            UIColor(red: 0.90, green: 0.95, blue: 0.91, alpha: 1), UIColor(red: 0.95, green: 0.91, blue: 0.95, alpha: 1),
        ]
        let side: CGFloat = 512
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            grounds[index % grounds.count].setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            UIColor.black.withAlphaComponent(0.06).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 110, y: 400, width: 292, height: 50))
            let text = emoji as NSString
            let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 300)]
            let size = text.size(withAttributes: attributes)
            text.draw(at: CGPoint(x: (side - size.width) / 2, y: (side - size.height) / 2 - 10), withAttributes: attributes)
        }
        return image.pngData()
    }
    #endif

    /// The round a `-spiele.debugOpen popper…|runner…` starts, on the picture deck.
    /// `-spiele.debugArticle 1` turns the article toggle on.
    @MainActor
    static func vocabSession(_ open: SpieleDebugOpen, in context: ModelContext) -> VocabGameSession? {
        guard let (kind, mode) = open.vocabMode, let deck = vocabDeck(in: context) else { return nil }
        var options = VocabGameOptions(mode: mode)
        options.requiresArticle = UserDefaults.standard.bool(forKey: "spiele.debugArticle")
        options.readAloud = false
        return VocabGameSession(kind: kind, words: deck.gameWords, topic: deck.topic, deckID: nil,
                                options: options, seed: 42)
    }
}
