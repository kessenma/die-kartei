//
//  DeckSession.swift
//  german-ai-flashcards
//
//  How a flashcard session runs in each study style (Default, Anki, Leitner), as iOS's player
//  (`CardDeckView`) runs it: which cards are dealt, picking a rating and moving on with Next, a
//  missed card coming back, the "N / M" counter, Review Missed and Try Again, and the snapshot a
//  paused session is kept as. Foundation only and shared with the Android app (DieKarteiCore).
//  iOS's player keeps its own state and calls the rules here (`AnkiSessionRules`, `LeitnerRules`);
//  Android's player runs a whole session in `DeckSession`.
//

import Foundation

/// The Leitner box rules (iOS `LeitnerService` forwards here; it adds the SwiftData card and
/// the box colours).
nonisolated enum LeitnerRules {
    static let maxBox = SRSScheduling.leitnerMaxBox

    /// Box *n* is reviewed every 2^(n-1) sessions, counted by the deck's saved results; new cards
    /// (box 0) every time.
    static func isDue(box: Int, sessionNumber: Int) -> Bool {
        guard box > 0 else { return true }
        let interval = 1 << (box - 1)
        return sessionNumber % interval == 0
    }

    /// Where a card goes on Correct.
    static func nextBox(after box: Int) -> Int { min(box + 1, maxBox) }

    static func boxLabel(_ box: Int) -> String {
        switch box {
        case 0: "New"
        case 1: "Box 1"
        case 2: "Box 2"
        case 3: "Box 3"
        case 4: "Box 4"
        case 5: "Box 5 (Mastered)"
        default: "Box \(box)"
        }
    }

    /// The box's colour name (each app maps it to its own colour).
    static func boxColor(_ box: Int) -> String {
        switch box {
        case 0: "gray"
        case 1: "red"
        case 2: "orange"
        case 3: "yellow"
        case 4: "green"
        case 5: "blue"
        default: "gray"
        }
    }

    /// How many cards sit in each box, empty boxes left out.
    static func boxDistribution(_ boxes: [Int]) -> [(box: Int, count: Int)] {
        (0...maxBox).map { box in (box, boxes.filter { $0 == box }.count) }.filter { $0.count > 0 }
    }
}

extension AnkiSessionRules {
    /// A Leitner session's cards: the due ones in deck order, dealt at random when Shuffle is on.
    static func leitnerOrder(_ due: [Bool], shuffle: Bool) -> [Int] {
        var order = due.indices.filter { due[$0] }
        if shuffle { order.shuffle() }
        return order
    }

    /// Cards finished in an Anki or Leitner session: the set-out count less what is still ahead in
    /// the queue (a re-queued card counts once, however often it comes back).
    static func doneCount(order: [Int], position: Int, dueCount: Int) -> Int {
        guard order.indices.contains(position) else { return dueCount }
        let pending = Set(order[position...]).count
        return max(0, dueCount - pending)
    }

    /// The queue without its re-queued repeats, first occurrences kept: each card once.
    static func firstOccurrences(_ order: [Int]) -> [Int] {
        var seen: Set<Int> = []
        return order.filter { seen.insert($0).inserted }
    }

    /// "1:05": the session clock.
    static func clock(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// Moves on after each rating without Next (Settings ▸ Flashcards; off by default).
    static let autoAdvanceKey = "autoAdvance"
}

/// One flashcard session in any style, as iOS's player runs it. Indices are into the session's
/// card list in deck order. A rating (Anki) or a ✓/✗ (Default, Leitner) is picked first and can
/// be changed; Next applies it and moves on (`advance`), or the pick does both with auto-advance.
nonisolated struct DeckSession: Equatable {
    let style: FlashcardStyle
    let cardCount: Int
    /// The play order: the deck (Default) or the due queue (Anki, Leitner), which grows as missed
    /// cards come back.
    private(set) var order: [Int]
    private(set) var position = 0
    /// Distinct cards the session set out to play.
    private(set) var dueCount: Int
    /// Cards missed at least once (Anki, Leitner).
    private(set) var lapses: Set<Int> = []
    private(set) var requeueCounts: [Int: Int] = [:]
    /// ✓/✗ per card: Default's known / not known, Leitner's Correct / Wrong.
    private(set) var results: [Int: Bool] = [:]
    /// Anki's rating per card (a re-queued card's is cleared until it comes back).
    private(set) var ratings: [Int: AnkiRating] = [:]
    /// The summary's Review Missed round: practice, its score not saved.
    private(set) var isReviewingMissed = false
    /// The SRS session's distinct cards, kept while a review borrows `order`.
    private(set) var fullSessionOrder: [Int] = []
    /// Reached the end: the summary shows.
    private(set) var isFinished = false

    init(style: FlashcardStyle, cardCount: Int, order: [Int]) {
        self.style = style
        self.cardCount = cardCount
        self.order = order
        dueCount = order.count
    }

    /// A fresh session (iOS `beginSession`): every card for Default, the due ones for Anki
    /// (`nextReviewDates`) and Leitner (`leitnerBoxes` against `leitnerSession`, the deck's saved
    /// results count).
    static func start(style: FlashcardStyle, nextReviewDates: [Date?], leitnerBoxes: [Int],
                      leitnerSession: Int, now: Date = Date(), shuffle: Bool) -> DeckSession {
        let count = nextReviewDates.count
        let order: [Int]
        switch style {
        case .default:
            order = AnkiSessionRules.classicOrder(count: count, shuffle: shuffle)
        case .anki:
            order = AnkiSessionRules.dueOrder(nextReviewDates, now: now, shuffle: shuffle)
        case .leitner:
            let due = leitnerBoxes.map { LeitnerRules.isDue(box: $0, sessionNumber: leitnerSession) }
            order = AnkiSessionRules.leitnerOrder(due, shuffle: shuffle)
        }
        return DeckSession(style: style, cardCount: count, order: order)
    }

    var isSRS: Bool { style != .default }
    /// The card on screen.
    var current: Int? { isFinished || !order.indices.contains(position) ? nil : order[position] }
    /// Nothing to play (an SRS deck with nothing due).
    var isEmpty: Bool { order.isEmpty }

    /// The counter above the card, "2 / 40" (iOS `cardContent`).
    var counter: String {
        if isSRS {
            let done = AnkiSessionRules.doneCount(order: order, position: position, dueCount: dueCount)
            return "\(min(done + 1, dueCount)) / \(dueCount)"
        }
        return "\(position + 1) / \(order.count)"
    }

    // MARK: Picking and moving on

    /// The current card's pick: Anki's rating, or the ✓/✗.
    var pickedRating: AnkiRating? { current.flatMap { ratings[$0] } }
    var pickedResult: Bool? { current.flatMap { results[$0] } }
    /// Next is live once the card has its pick.
    var canAdvance: Bool { style == .anki ? pickedRating != nil : pickedResult != nil }
    /// The last card: Next shows a checkmark.
    var isLastPosition: Bool { position >= order.count - 1 }
    var canGoBack: Bool { position > 0 }

    /// True when this pick is a new miss (for the iPad's write-it sheet on iOS).
    @discardableResult
    mutating func pick(_ rating: AnkiRating) -> Bool {
        guard let index = current else { return false }
        let newMiss = rating == .again && ratings[index] != .again
        ratings[index] = rating
        return newMiss
    }

    @discardableResult
    mutating func mark(_ correct: Bool) -> Bool {
        guard let index = current else { return false }
        let newMiss = !correct && results[index] != false
        results[index] = correct
        return newMiss
    }

    /// What a step saved on a card: the caller applies it to the stored card.
    enum Applied: Equatable {
        case anki(index: Int, rating: AnkiRating)
        case leitner(index: Int, correct: Bool)
    }

    /// Next (iOS `ankiAdvance` / `leitnerAdvance` / `advanceOrFinish`): an SRS pick is applied
    /// and a miss comes back a few cards later; then the next card, or the end.
    mutating func advance(repeatMissed: Bool) -> Applied? {
        guard let index = current else { return nil }
        var applied: Applied?
        switch style {
        case .anki:
            if let rating = ratings[index] {
                applied = .anki(index: index, rating: rating)
                if rating == .again, requeue(index, repeatMissed: repeatMissed) { ratings[index] = nil }
            }
        case .leitner:
            if let correct = results[index] {
                applied = .leitner(index: index, correct: correct)
                if !correct, requeue(index, repeatMissed: repeatMissed) { results[index] = nil }
            }
        case .default:
            break
        }
        if position < order.count - 1 {
            position += 1
        } else {
            isFinished = true
        }
        return applied
    }

    mutating func previous() {
        guard position > 0 else { return }
        position -= 1
    }

    private mutating func requeue(_ index: Int, repeatMissed: Bool) -> Bool {
        AnkiSessionRules.requeue(index, into: &order, after: position, lapses: &lapses,
                                 counts: &requeueCounts, repeatMissed: repeatMissed)
    }

    // MARK: The summary

    /// The score (iOS `quizSummaryTally`): SRS counts lapses per distinct card, Default its ✓/✗.
    var tally: (correct: Int, total: Int, missed: [Int]) {
        isSRS ? AnkiSessionRules.tally(dueCount: dueCount, lapses: lapses)
              : AnkiSessionRules.classicTally(results: results, played: order.count)
    }

    /// Each card's first rating, for the Anki breakdown and the saved result.
    var firstRatings: [Int: AnkiRating] { AnkiSessionRules.firstRatings(ratings, lapses: lapses) }

    /// The Default-mode answers to stamp on the cards (iOS `stampDefaultModeAnswers`).
    var defaultAnswers: [Int: Bool] { style == .default ? results : [:] }

    /// "Review Missed Cards": the missed cards again, shuffled, in the same style.
    mutating func reviewMissed() {
        let missed = tally.missed.filter { $0 >= 0 && $0 < cardCount }
        guard !missed.isEmpty else { return }
        if isSRS, !isReviewingMissed { fullSessionOrder = AnkiSessionRules.firstOccurrences(order) }
        isReviewingMissed = true
        restart(order: missed.shuffled())
    }

    /// "Try Again": the whole session from the top in a fresh random order (from a review's
    /// summary too). SRS replays the same due set; the first pass already rescheduled it.
    mutating func tryAgain() {
        if isReviewingMissed {
            isReviewingMissed = false
            if isSRS { order = fullSessionOrder }
        }
        restart(order: isSRS ? AnkiSessionRules.firstOccurrences(order).shuffled()
                             : Array(0..<cardCount).shuffled())
    }

    private mutating func restart(order newOrder: [Int]) {
        results = [:]
        ratings = [:]
        order = newOrder
        position = 0
        isFinished = false
        if isSRS {
            dueCount = newOrder.count
            lapses = []
            requeueCounts = [:]
        }
    }

    // MARK: Pause

    /// The paused session as iOS saves it (`savePauseProgress`); nil during a Review Missed round,
    /// which would otherwise be replayed and scored as a full session.
    func progress(elapsedSeconds: Int, germanFirst: Bool, words: [String]) -> DeckSessionProgress? {
        guard !isReviewingMissed, !isFinished, let index = current else { return nil }
        return DeckSessionProgress(
            cardIndex: index,
            elapsedSeconds: elapsedSeconds,
            studyModeRaw: style.rawValue,
            cardResults: style == .default && !results.isEmpty ? results : nil,
            ankiRatingValues: ratings.isEmpty ? nil : ratings.mapValues(\.rawValue),
            leitnerResults: style == .leitner && !results.isEmpty ? results : nil,
            ankiDueIndices: isSRS && !order.isEmpty ? order : nil,
            ankiDuePosition: isSRS ? position : nil,
            cardGermanWords: words,
            sessionDueCount: isSRS ? dueCount : nil,
            sessionLapses: lapses.isEmpty ? nil : lapses.sorted(),
            cardPosition: isSRS ? nil : position,
            showGermanFirst: germanFirst,
            cardOrder: isSRS || order.count != cardCount ? nil : order
        )
    }

    /// A paused session picked up again (iOS `resumeFromSavedProgress`); nil when it no longer
    /// fits the deck.
    init?(resuming progress: DeckSessionProgress, cardCount: Int) {
        guard progress.cardIndex < cardCount else { return nil }
        let style = FlashcardStyle(rawValue: progress.studyModeRaw) ?? .default
        if style == .default {
            var order = Array(0..<cardCount)
            if let saved = progress.cardOrder, saved.count == cardCount, Set(saved) == Set(order) { order = saved }
            self.init(style: style, cardCount: cardCount, order: order)
            results = progress.cardResults ?? [:]
            position = progress.cardPosition ?? order.firstIndex(of: progress.cardIndex) ?? 0
        } else {
            let order = (progress.ankiDueIndices ?? []).filter { $0 >= 0 && $0 < cardCount }
            guard !order.isEmpty else { return nil }
            self.init(style: style, cardCount: cardCount, order: order)
            dueCount = progress.sessionDueCount ?? order.count
            lapses = Set(progress.sessionLapses ?? [])
            ratings = (progress.ankiRatingValues ?? [:]).compactMapValues { AnkiRating(rawValue: $0) }
            results = progress.leitnerResults ?? [:]
            position = min(progress.ankiDuePosition ?? 0, order.count - 1)
        }
    }
}

/// A paused card session, saved on its deck so the start screen (and Home ▸ Continue on iOS) can
/// offer to resume it. Device-local: it never syncs.
nonisolated struct DeckSessionProgress: Codable {
    var cardIndex: Int
    var elapsedSeconds: Int
    var studyModeRaw: String
    var cardResults: [Int: Bool]?
    var ankiRatingValues: [Int: Int]?
    var leitnerResults: [Int: Bool]?
    var ankiDueIndices: [Int]?
    var ankiDuePosition: Int?
    var cardGermanWords: [String]?
    // Added with the Again re-queue and the persisted direction; optional so older blobs decode.
    /// Distinct cards the SRS session set out to review (`ankiDueIndices` grows with re-queues).
    var sessionDueCount: Int?
    /// Card indices missed at least once this session.
    var sessionLapses: [Int]?
    /// Position in the plain/quiz play order, so a resume lands on the same card.
    var cardPosition: Int?
    var showGermanFirst: Bool?
    /// The plain/quiz play order itself (a shuffled deal), so a resume keeps the same sequence.
    var cardOrder: [Int]?
}
