#if DEBUG
//
//  ScorerDebug.swift
//  german-ai-flashcards
//
//  `-scorer.debugOpen passtAuch|passtAuchNo|passtAuchChecking|gap|options`: the tutor as a scorer
//  on a seeded deck, with canned scores standing in for the tutor (MLX doesn't run in the
//  simulator), so each state can be screenshotted (docs/ON_DEVICE_AI.md ▸ 1 ▸ Debug).
//  `-scorer.debugCanned 1` turns on the canned scorer alone (any deck). Add `-scorer.showScores 1`
//  for the numbers readout.
//

import Foundation
import SwiftData

enum ScorerDebug {
    /// Stands in for a loaded tutor (`CardDeckView.activeScorer`) when set.
    static var canned: (any TutorScoring)?

    /// Canned scores: the seeded deck's sentences, near what E2B gives such sentences. „anfangen“
    /// lands 0.5 below „beginnen“ (Passt auch), „Tisch“ far below; „in“ and „bei“ score close
    /// to „mit“ in „Erfahrung mit Git“ (swapped), everything else clearly lower.
    static func cannedScore(user: String, sentence: String) -> Double {
        let table: [(String, Double)] = [
            ("um neun Uhr beginnen", -11.8), ("um neun Uhr anfangen", -12.3), ("um neun Uhr starten", -12.1),
            ("Erfahrung mit Git", -6.2), ("Erfahrung in Git", -7.0), ("Erfahrung bei Git", -8.4),
            ("eine Störung beheben", -5.1), ("sich bewerben um", -4.0),
        ]
        if let hit = table.first(where: { sentence.contains($0.0) }) { return hit.1 }
        // Anything else: clearly worse, the same number every run.
        let spread = Double(sentence.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 6)
        return -18 - spread
    }

    static func makeCanned(delay: Double = 0) -> any TutorScoring {
        let scripted = ScriptedTutorScorer(score: cannedScore)
        return delay > 0 ? DelayedScorer(inner: scripted, delay: delay) : scripted
    }

    /// `-scorer.debugReal 1`: no canned scores; the deck loads the real tutor at Start (Mac, device).
    static var usesRealTutor: Bool { UserDefaults.standard.bool(forKey: "scorer.debugReal") }

    /// Turns the canned scorer on for `-scorer.debugCanned 1`.
    static func applyLaunchArguments() {
        if UserDefaults.standard.bool(forKey: "scorer.debugCanned"), canned == nil { canned = makeCanned() }
    }
}

/// A canned scorer that takes its time: the face's "Prüfe …" can be screenshotted.
@MainActor
final class DelayedScorer: TutorScoring {
    let inner: any TutorScoring
    let delay: Double
    init(inner: any TutorScoring, delay: Double) { self.inner = inner; self.delay = delay }

    func scoreCandidates(user: String, candidates: [String], model: MLXModel) async throws -> [Double] {
        try await Task.sleep(for: .seconds(delay))
        return try await inner.scoreCandidates(user: user, candidates: candidates, model: model)
    }
}

enum ScorerDebugOpen: String, CaseIterable {
    /// Schreiben face, a teacher's gap sentence, „anfangen“ typed for „beginnen“: Passt auch.
    case passtAuch
    /// The same with „Tisch“: the tutor doesn't agree, today's "Not the card's word".
    case passtAuchNo
    /// „anfangen“ revealed while the (slow, canned) tutor is still scoring: "Prüfe …".
    case passtAuchChecking
    /// The phrase gap face on „Erfahrung mit Git“, its choices vetted.
    case gap
    /// The deck's start screen with the Passt auch prüfen switch (Schreiben on).
    case options

    init?(argument: String) {
        let trimmed = argument.trimmingCharacters(in: .whitespaces).lowercased()
        guard let match = Self.allCases.first(where: { $0.rawValue.lowercased() == trimmed }) else { return nil }
        self = match
    }

    var usesWriteFace: Bool { self != .gap }
    var showsSetup: Bool { self == .options }
    var firstCard: String { self == .gap ? "Erfahrung mit Git" : "beginnen" }

    var script: WriteFaceDebugScript? {
        // `-scorer.debugReal 1` (Mac): the real tutor loads at Start, so the reveal waits for it.
        let delay = ScorerDebug.usesRealTutor ? max(1.5, UserDefaults.standard.double(forKey: "scorer.debugRevealDelay")) : 1.5
        switch self {
        case .passtAuch, .passtAuchChecking: return WriteFaceDebugScript(typed: "anfangen", reveal: true, revealDelay: delay)
        case .passtAuchNo: return WriteFaceDebugScript(typed: "Tisch", reveal: true, revealDelay: delay)
        case .gap, .options: return nil
        }
    }

    /// Sets the canned scorer and the settings this screen needs.
    func apply(_ defaults: UserDefaults) {
        ScorerDebug.canned = ScorerDebug.usesRealTutor ? nil : ScorerDebug.makeCanned(delay: self == .passtAuchChecking ? 45 : 0)
        defaults.set(usesWriteFace, forKey: CardStudyPrefs.writeFaceKey)
        defaults.set(true, forKey: CardStudyPrefs.phraseGapsKey)
        defaults.set(true, forKey: TutorScorerPrefs.key)
        defaults.set(WriteFaceLayout.oneCard.rawValue, forKey: WriteFaceLayout.key)
        defaults.removeObject(forKey: CardStudyPrefs.writeFaceCardsKey)
        defaults.set(false, forKey: CardStudyPrefs.writeFaceLookFirstKey)
    }
}

enum ScorerDebugSeeder {
    /// Its seed deals „bei“ among the first three choices for „Erfahrung mit Git“, so the gap
    /// screen shows a swap („Erfahrung bei SAP“ is German: bei may be right).
    static let topic = "[debug] Bewerbung"

    private typealias Row = (de: String, en: String, article: String?, type: String, example: String?)

    private static let rows: [Row] = [
        ("beginnen", "to begin, to start", nil, "verb", "Der Kurs soll um neun Uhr beginnen."),
        ("Erfahrung mit Git", "experience with Git", nil, CardKind.phrase, nil),
        ("eine Störung beheben", "to fix a fault", nil, CardKind.phrase, nil),
        ("Lebenslauf", "CV, résumé", "der", "noun", nil),
        ("sich bewerben um", "to apply for", nil, CardKind.phrase, nil),
        ("Bewerbung", "application", "die", "noun", "Ich schicke die Bewerbung heute ab."),
    ]

    /// Re-seeds the deck (a document deck: the teacher's sentences, scored) with the screen's card first.
    @MainActor
    static func seed(_ open: ScorerDebugOpen, in context: ModelContext) -> SavedDeck? {
        if SyncManager.shared.isRunning { return nil }
        let existing = (try? context.fetch(FetchDescriptor<SavedDeck>())) ?? []
        for deck in existing where deck.topic == topic { context.delete(deck) }
        let ordered = rows.filter { $0.de == open.firstCard } + rows.filter { $0.de != open.firstCard }
        let cards = ordered.enumerated().map { index, row in
            SavedCard(germanWord: row.de, englishTranslation: row.en, wordType: row.type,
                      article: row.article, exampleSentence: row.example, sortOrder: index)
        }
        let deck = SavedDeck(topic: topic, wordCount: cards.count, includeExamples: true, cards: cards)
        deck.generatorRaw = "document"
        context.insert(deck)
        try? context.save()
        return deck
    }
}
#endif
