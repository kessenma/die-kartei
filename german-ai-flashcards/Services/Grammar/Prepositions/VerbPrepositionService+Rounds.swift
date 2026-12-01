//
//  VerbPrepositionService+Rounds.swift
//  german-ai-flashcards
//
//  The Verb + Präposition rounds and the review box's rules, apart from the SwiftData reads and
//  writes in `VerbPrepositionService.swift`, so the Android app builds the same rounds and queue
//  (DieKarteiCore):
//    - the case drill's round (the pair on top, Akkusativ or Dativ below);
//    - the Lückentext and „Die Falle“ as `GrammarCategory`s for the fill-in player;
//    - the review box: which pairs are new, due or learned, and what a session holds;
//    - `VerbReviewBox`, what the Wiederholen screen asks of each app's store.
//

import Foundation

extension VerbPrepositionService {

    // MARK: - Case drill

    /// A case round over the pairs: the pair on top, Akkusativ or Dativ below, its scene above.
    /// Both buttons always, because the pool is always both cases: a pairs round can't be a
    /// single-case round. With `trickyKeys` (stat keys, `statKey(for:)`), up to half the round is
    /// pairs the learner keeps missing.
    static func caseSession(count: Int, trickyKeys: Set<String>?) -> PrepositionCaseSession? {
        let pool = all()
        guard pool.count >= PrepositionService.minQuestions else { return nil }
        var picked: [VerbPreposition]
        if let trickyKeys {
            let tricky = pool.filter { trickyKeys.contains(statKey(for: $0)) }.shuffled()
            let trickyTake = Array(tricky.prefix(count / 2))
            let taken = Set(trickyTake.map(\.verb))
            let rest = pool.filter { !taken.contains($0.verb) }.shuffled()
            picked = trickyTake + rest.prefix(count - trickyTake.count)
        } else {
            picked = Array(pool.shuffled().prefix(count))
        }
        picked.shuffle()
        return PrepositionCaseSession(
            questions: picked.map(PrepositionQuestion.init),
            topic: "\(topicPrefix): Akkusativ oder Dativ",
            answerCases: [.akkusativ, .dativ],
            focusRaw: GrammarFocus.verbenPraepositionen.rawValue,
            statKeyPrefix: statKeyPrefix
        )
    }

    static func statKey(for verb: VerbPreposition) -> String {
        statKeyPrefix + PrepositionService.key(for: verb.verb)
    }

    // MARK: - Fill-in rounds

    /// The Lückentext: every pair's sentence with its preposition + article blanked, four
    /// choices. Records against `verbenPraepositionen` through `grammaticalCase`.
    static func lueckentextCategory() -> GrammarCategory {
        let exercises = all().compactMap { pair -> GrammarExercise? in
            guard let example = pair.example else { return nil }
            return GrammarExercise(
                id: "verb-\(pair.scene)-\(PrepositionService.key(for: pair.verb))",
                sentence: example.blanked,
                correctAnswer: example.gap,
                noun: example.noun,
                gender: example.gender,
                verb: pair.verb,
                options: ([example.gap] + example.wrong).shuffled(),
                verbForm: nil,
                english: example.english,
                why: "\(pair.verb) always takes \(pair.preposition) + \(pair.governs.germanLabel)"
            )
        }
        return GrammarCategory(
            id: "verben-lueckentext",
            title: "Lückentext",
            subtitle: "Preposition and article in one",
            grammaticalCase: GrammarFocus.verbenPraepositionen.rawValue,
            articleType: "verbPreposition",
            ruleNote: "The verb decides both the preposition and the case. Learn them as one piece: warten auf + Akkusativ.",
            options: [],
            exercises: exercises
        )
    }

    /// „Die Falle“: the same prepositions as places and as parts of verb pairs, mixed. Only the
    /// article is blank, so every pick is Akkusativ against Dativ, and the feedback names
    /// which rule decided it.
    static func falleCategory() -> GrammarCategory {
        let exercises = falle().map { item in
            GrammarExercise(
                id: item.id,
                sentence: item.sentence,
                correctAnswer: item.answer,
                noun: item.noun,
                gender: item.gender,
                verb: item.preposition,
                options: item.options,
                verbForm: nil,
                english: item.english,
                why: item.why
            )
        }
        return GrammarCategory(
            id: "verben-falle",
            title: "Die Falle",
            subtitle: "Place or verb pair?",
            grammaticalCase: GrammarFocus.verbenPraepositionen.rawValue,
            articleType: "definite",
            ruleNote: "Ask what decides the case. A place or a direction: Wo? Dativ, Wohin? Akkusativ. A verb pair: the verb fixes it, moving or not.",
            options: [],
            exercises: exercises
        )
    }
}

// MARK: - Review box (spaced repetition)
//
// One synced SRS deck holding every pair (iOS: a `SavedDeck` of `SavedCard`s, Android: a
// `DeckRecord` of `CardRecord`s, the same ids), studied on the verb card with the app's SM-2
// scheduler. The rules below read a card through `WortschatzCard`, which both card types adopt.

extension VerbPrepositionService {

    /// `SavedDeck.generatorRaw` for the review box. Nonisolated so `SavedDeck.kind` and the sync
    /// tables can read it off the main actor.
    nonisolated static let deckGenerator = "verb-prep-srs"
    nonisolated static let deckTopic = "Verben mit Präpositionen"

    /// New pairs a review session may introduce. A session is due cards first, then this many
    /// new ones, so the 42 arrive in steady handfuls rather than all at once.
    static let newPerSession = 10
    /// The most cards one session holds, re-shown misses aside.
    static let sessionCap = 25

    /// A never-reviewed card: new, not due.
    static func isNew(_ card: some WortschatzCard) -> Bool {
        card.nextReviewDate == nil && card.totalReviews == 0
    }

    static func isDue(_ card: some WortschatzCard, now: Date = .now) -> Bool {
        guard let next = card.nextReviewDate else { return false }
        return next <= now
    }

    /// Learned by the app's one rule (the pyramid's and the Wortschatz box's): three good
    /// reviews in a row, or an interval of three weeks.
    static func isLearned(_ card: some WortschatzCard) -> Bool {
        card.interval >= 21 || card.repetitions >= 3
    }

    /// What a session would hold: every due card, soonest first, then new ones in the class
    /// sheet's order up to `newPerSession`, capped at `sessionCap`.
    static func reviewQueue<C: WortschatzCard>(
        _ cards: [C],
        newBudget: Int = newPerSession,
        cap: Int = sessionCap,
        now: Date = .now
    ) -> [C] {
        let due = cards.filter { isDue($0, now: now) }
            .sorted { ($0.nextReviewDate ?? now) < ($1.nextReviewDate ?? now) }
        let new = cards.filter { isNew($0) }.sorted { $0.sortOrder < $1.sortOrder }.prefix(newBudget)
        return Array((due + new).prefix(cap))
    }

    struct BoxCounts: Equatable {
        var due: Int
        var new: Int
        var learned: Int
    }

    /// The hub row's numbers. A box not created yet (no cards) is all new.
    static func boxCounts<C: WortschatzCard>(_ cards: [C], now: Date = .now) -> BoxCounts {
        guard !cards.isEmpty else {
            return BoxCounts(due: 0, new: all().count, learned: 0)
        }
        return BoxCounts(due: cards.filter { isDue($0, now: now) }.count,
                         new: cards.filter { isNew($0) }.count,
                         learned: cards.filter { isLearned($0) }.count)
    }
}

// MARK: - The box as records (Android)

extension VerbPrepositionService {
    /// The box's deck id, the same on every device (`SyncSingletonDecks`).
    static var deckID: UUID {
        SyncSingletonDecks.deckID(generatorRaw: deckGenerator, topic: deckTopic)
    }

    /// The box's deck as iOS's `fetchOrCreateDeck` makes it (examples on, no gender).
    static func deckRecord(wordCount: Int, createdAt: Date = Date()) -> DeckRecord {
        var deck = DeckRecord(id: deckID, topic: deckTopic, generatorRaw: deckGenerator, createdAt: createdAt)
        deck.wordCount = wordCount
        deck.includeExamples = true
        deck.includeGender = false
        return deck
    }

    /// One pair's card as iOS's `fetchOrCreateDeck` makes it: `sortOrder` is the pair's place in
    /// the class sheet (`all()`), the id comes from (deck, verb).
    static func cardRecord(_ pair: VerbPreposition, sortOrder: Int) -> CardRecord {
        var card = CardRecord(id: SyncSingletonDecks.cardID(deckID: deckID, germanWord: pair.verb), deck: deckID,
                              germanWord: pair.verb, englishTranslation: pair.english, sortOrder: sortOrder)
        card.wordType = "verb"
        card.exampleSentence = pair.example?.german
        return card
    }
}

/// What the Wiederholen screen (`VerbPrepositionReviewView`) asks of the app's store of the review
/// box: iOS's reads and writes the SwiftData deck, Android's the record store.
protocol VerbReviewBox: AnyObject {
    /// Creates the box if needed (topped up with any pair the bundle has gained) and returns the
    /// next session's pairs (`reviewQueue`), by verb.
    func openSession() -> [String]
    /// The four ratings' next intervals for a pair, as the card player's Anki mode shows them.
    func previewIntervals(for verb: String) -> [(rating: AnkiRating, label: String)]
    /// Schedules a pair with the app's SM-2 code and saves it.
    func rate(_ verb: String, _ rating: AnkiRating)
    /// Logs a finished session's reviews and time as card study.
    func logSession(ratings: Int, seconds: Int)
    /// The soonest review still ahead.
    var nextDue: Date? { get }
    /// Pairs never reviewed.
    var newLeft: Int { get }
}

extension PrepositionQuestion {
    /// A verb pair as a case-drill question: the pair on top, its English below, its scene above.
    nonisolated init(_ pair: VerbPreposition) {
        self.init(word: pair.verb, governs: pair.governs, meaning: pair.english, note: pair.note,
                  examples: pair.example.map {
                      [PrepositionExample(german: $0.german, english: $0.english, caseUsed: pair.governs)]
                  } ?? [],
                  sceneKey: pair.sceneKey)
    }
}
