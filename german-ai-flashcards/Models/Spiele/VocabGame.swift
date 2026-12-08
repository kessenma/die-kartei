//
//  VocabGame.swift
//  german-ai-flashcards
//
//  What Popper and Runner share: the mode, the options the setup screen sets, the item a sticker
//  or obstacle carries, the payload that launches a round, the word limits, and what a finished
//  round hands to `SpieleScoringService`. Die Kartei's own (the engines next door are the ports).
//  Shared with the Android app (DieKarteiCore).
//
//  A round never touches the review schedule. It logs words into the Spiele bucket
//  (`StudyActivity.games`), like Galgenmännchen: the unique words cleared count as solved, the
//  words missed and never cleared go to Coach's Notes as encounters.
//

import Foundation

/// Tap (no microphone: read or listen, then tap) or Speak (say the word).
nonisolated enum VocabGameMode: String, CaseIterable, Identifiable, Sendable {
    case tap, speak

    var id: String { rawValue }

    var germanTitle: String {
        switch self {
        case .tap:   "Tippen"
        case .speak: "Sprechen"
        }
    }

    var englishTitle: String {
        switch self {
        case .tap:   "Tap"
        case .speak: "Speak"
        }
    }

    /// Words a round needs at least (Gallery: 3 to speak, 4 to tap, since a tap wave or a choice
    /// row needs distractors).
    var minimumWords: Int {
        switch self {
        case .tap:   4
        case .speak: 3
        }
    }
}

nonisolated enum VocabGameEndReason: String, Sendable {
    case timeExpired, outOfLives
}

/// Popper's round length.
nonisolated enum VocabPopperDuration: Int, CaseIterable, Identifiable, Sendable {
    case s30 = 30, s60 = 60, s90 = 90
    var id: Int { rawValue }
    var milliseconds: Int { rawValue * 1000 }
}

/// Popper's pace: how many stickers fly at once, how often, how fast they fall.
nonisolated enum VocabPopperDifficulty: String, CaseIterable, Identifiable, Sendable {
    case easy, normal, hard
    var id: String { rawValue }

    var germanTitle: String {
        switch self {
        case .easy:   "Leicht"
        case .normal: "Normal"
        case .hard:   "Schwer"
        }
    }

    var maxSimultaneousTargets: Int {
        switch self {
        case .easy: 2
        case .normal: 3
        case .hard: 4
        }
    }

    var spawnIntervalMilliseconds: Int {
        switch self {
        case .easy: 2000
        case .normal: 1550
        case .hard: 1150
        }
    }

    var gravityScale: Float {
        switch self {
        case .easy: 0.72
        case .normal: 0.88
        case .hard: 1.08
        }
    }
}

/// One word in play: a sticker in Popper, an obstacle or a choice in Runner.
nonisolated struct VocabGameItem: Identifiable, Hashable, Sendable {
    /// The word's identity (`GameWord.id`). A Runner wrong-article twin gets its own key.
    let key: String
    let word: GameWord
    /// What the learner has to say.
    let target: VocabSpeechMatcher.Target
    /// What a choice button or the Tap prompt shows: „der Apfel“ when the article counts, else „Apfel“.
    let display: String

    var id: String { key }
    var meaning: String { word.english }
    /// The card has a picture on file (it may still be gone from disk: the view falls back to the
    /// meaning, as Galgenmännchen's clue does).
    var hasPicture: Bool { word.imageFileName != nil }

    init(_ word: GameWord, requiresArticle: Bool) {
        key = word.id
        self.word = word
        target = VocabSpeechMatcher.target(german: word.german, article: word.article,
                                           requiresArticle: requiresArticle)
        display = requiresArticle ? word.display : word.german
    }

    private init(key: String, word: GameWord, target: VocabSpeechMatcher.Target, display: String) {
        self.key = key
        self.word = word
        self.target = target
        self.display = display
    }

    /// The same noun with a wrong article, for Runner's Tap choices when the article counts:
    /// „die Apfel“ next to „der Apfel“. Nil for a word without a known article.
    func wrongArticleTwin(seed: Int) -> VocabGameItem? {
        guard target.needsArticle, let article = target.article else { return nil }
        let others = ["der", "die", "das"].filter { $0 != article }
        let wrong = others[abs(seed) % others.count]
        return VocabGameItem(key: "\(key)#\(wrong)", word: word,
                             target: VocabSpeechMatcher.Target(tokens: target.tokens, article: wrong,
                                                                requiresArticle: true),
                             display: word.german.withArticle(wrong))
    }

    /// Words said aloud to bias the recognizer (iOS `contextualStrings`).
    var hintPhrases: [String] {
        target.needsArticle ? [word.german, display] : [word.german]
    }
}

/// The options on Popper's and Runner's setup screens (one `@AppStorage` key each, Settings bound
/// to the same keys).
nonisolated struct VocabGameOptions: Hashable, Sendable {
    var mode: VocabGameMode = .tap
    /// Off by default: „Apfel“ counts for „der Apfel“.
    var requiresArticle = false
    /// Tap: read the word aloud (Popper's prompt, Runner's cleared word) in the app's voice.
    var readAloud = true
    /// Reduce Motion's calm version: no spin, slower arcs, no bursts, a steady runner.
    var calm = false
    /// Play only the cards that have a picture.
    var picturesOnly = false
    var duration: VocabPopperDuration = .s60
    var difficulty: VocabPopperDifficulty = .normal
}

/// Launches a Popper or Runner round (`Activity.vocabGame`). The words are picked at setup.
struct VocabGameSession: Identifiable {
    let id = UUID()
    var kind: SpielKind
    var words: [GameWord]
    var topic: String
    var deckID: GameDeckID?
    var generatorRaw: String = ""
    var options = VocabGameOptions()
    /// Fixed per round, so a debug round is the same every time.
    var seed: UInt64 = UInt64.random(in: 1..<UInt64.max)
    var toppedUp: GameTopUp?

    func items() -> [VocabGameItem] {
        words.map { VocabGameItem($0, requiresArticle: options.requiresArticle) }
    }
}

/// The word limits and how a round's words are drawn.
nonisolated enum VocabGameRules {
    /// Words a round plays with at most (the engines draw from a bag and repeat after it's empty).
    static let maxWords = 30

    static func requirements(mode: VocabGameMode, picturesOnly: Bool) -> GameWordRequirements {
        GameWordRequirements(
            lengthRange: 2...20,
            wordCount: mode.minimumWords...maxWords,
            singleTokenOnly: true,
            eszett: .keep,
            needsEnglish: true,
            alphabet: GameLetters.alphabet,
            picturePolicy: picturesOnly ? .require : .count,
            blurb: picturesOnly
                ? "Needs at least \(mode.minimumWords) words with a picture."
                : "Needs at least \(mode.minimumWords) words.")
    }

    /// The round's words: pictured cards first (in a seeded order), then the rest, up to `maxWords`.
    static func roundWords(from fit: GameWordFitter.Fit, requirements: GameWordRequirements,
                           seed: UInt64) -> [GameWord]? {
        guard fit.usable.count >= requirements.wordCount.lowerBound else { return nil }
        var random = VocabGameRandom(seed: seed)
        let pictured = random.shuffled(fit.usable.filter { $0.imageFileName != nil })
        let plain = random.shuffled(fit.usable.filter { $0.imageFileName == nil })
        return Array((pictured + plain).prefix(requirements.wordCount.upperBound))
    }
}

/// What the round saw happen to its words, turned into the Spiele room's result.
nonisolated struct VocabGameOutcomes: Sendable {
    private(set) var cleared: [String: GameWord] = [:]
    private(set) var missed: [String: GameWord] = [:]
    private var order: [String] = []

    mutating func clear(_ item: VocabGameItem) { note(item.word, into: \.cleared) }
    mutating func miss(_ item: VocabGameItem) { note(item.word, into: \.missed) }

    private mutating func note(_ word: GameWord, into path: WritableKeyPath<VocabGameOutcomes, [String: GameWord]>) {
        if cleared[word.id] == nil, missed[word.id] == nil { order.append(word.id) }
        self[keyPath: path][word.id] = word
    }

    var clearedCount: Int { cleared.count }
}

@MainActor
extension VocabGameOutcomes {
    /// One outcome per word: solved when cleared at least once; missed only when never cleared.
    /// Never `clean`: a game here doesn't move the review schedule.
    var outcomes: [SpieleWordOutcome] {
        order.compactMap { id in
            if let word = cleared[id] {
                return SpieleWordOutcome(word: word, solved: true, clean: false, misses: missed[id] == nil ? 0 : 1)
            }
            if let word = missed[id] {
                return SpieleWordOutcome(word: word, solved: false, clean: false, misses: 1)
            }
            return nil
        }
    }

    func result(_ session: VocabGameSession, durationSeconds: Int) -> SpieleRoundResult {
        SpieleRoundResult(kind: session.kind, topic: session.topic, deckID: session.deckID,
                          outcomes: outcomes, durationSeconds: durationSeconds,
                          toppedUp: session.toppedUp)
    }
}
