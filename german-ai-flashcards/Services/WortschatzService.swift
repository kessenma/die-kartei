//
//  WortschatzService.swift
//  german-ai-flashcards
//
//  The pure half of the Wortschatz screen: what the learner has chosen to study (`WortschatzScope`)
//  and what one Goethe card's SRS state means in words (`WortschatzService`). Nothing here touches
//  SwiftData; the hub, the browse list, the word sheet, and Today all read status through this one
//  place so "fällig", "bekannt" and the Karteikasten buckets can never disagree.
//
//  Foundation only and shared with the Android app (DieKarteiCore): a card is read through
//  `WortschatzCard`, which iOS's `SavedCard` and the sync layer's `CardRecord` both adopt. The
//  badge and bucket colours are in Features/Wortschatz/WortschatzService+Colors.swift.
//

import Foundation

// MARK: - Scope

extension GoetheVocabService {
    static func words(in scope: WortschatzScope) -> [GoetheWord] {
        orderedWords.filter { scope.contains($0) }
    }
}

// `WortschatzScope` lives in Models/WortschatzScope.swift (shared with Android).

// MARK: - The card

/// What the box reads of one Goethe card: its word, its schedule and its review history.
protocol WortschatzCard {
    var germanWord: String { get }
    var sortOrder: Int { get }
    var interval: Int { get }
    var repetitions: Int { get }
    var nextReviewDate: Date? { get }
    var totalReviews: Int { get }
    var lapses: Int { get }
    var leitnerBox: Int { get }
    var lastReviewedAt: Date? { get }
    var lastReviewWasCorrect: Bool? { get }
    var firstReviewedAt: Date? { get }
}

extension CardRecord: WortschatzCard {}

// MARK: - Status

/// One card's place in the box, in the order the badge decides it: never seen, due now, known,
/// or scheduled for later.
enum WortschatzStatus: Equatable {
    case new
    case due
    case known
    case scheduled(daysUntil: Int)
}

enum WortschatzService {

    /// "Bekannt" is the pyramid's own learned rule (`PyramidService.matureIntervalDays` and
    /// `provenRepetitions`, checked equal in StudyDayParityTests), so the hub and the
    /// Lernpyramide agree.
    static let knownIntervalDays = 21
    static let knownRepetitions = 3

    static func isNew(_ card: some WortschatzCard) -> Bool { card.totalReviews == 0 }

    static func isKnown(_ card: some WortschatzCard) -> Bool {
        card.interval >= knownIntervalDays || card.repetitions >= knownRepetitions
    }

    /// Due under the scheduler the learner studies with. Never-reviewed cards are new, not due.
    /// A card reviewed only under the other scheduler has no schedule here and counts as due, so
    /// switching styles never strands a word.
    static func isDue(_ card: some WortschatzCard, style: FlashcardStyle, leitnerSession: Int, now: Date = .now) -> Bool {
        guard !isNew(card) else { return false }
        switch style {
        case .leitner:
            return LeitnerRules.isDue(box: card.leitnerBox, sessionNumber: leitnerSession)
        default:
            guard let next = card.nextReviewDate else { return true }
            return next <= now
        }
    }

    static func status(_ card: some WortschatzCard, style: FlashcardStyle, leitnerSession: Int, now: Date = .now) -> WortschatzStatus {
        if isNew(card) { return .new }
        if isDue(card, style: style, leitnerSession: leitnerSession, now: now) { return .due }
        if isKnown(card) { return .known }
        if style != .leitner, let next = card.nextReviewDate {
            let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: now),
                                                       to: Calendar.current.startOfDay(for: next)).day ?? 0
            return .scheduled(daysUntil: max(0, days))
        }
        return .scheduled(daysUntil: 0)
    }

    /// Worth a second look: a word with a lapse that hasn't been proven since, or one the games
    /// keep catching.
    static func isDifficult(_ card: some WortschatzCard, articleTricky: Bool, matchingTricky: Bool) -> Bool {
        !isKnown(card) && (card.lapses > 0 || articleTricky || matchingTricky)
    }

    /// The trailing badge on a browse row.
    static func badgeText(_ card: some WortschatzCard, style: FlashcardStyle, leitnerSession: Int, now: Date = .now) -> String {
        switch status(card, style: style, leitnerSession: leitnerSession, now: now) {
        case .new: return "new"
        case .due: return "due"
        case .known: return "known"
        case .scheduled(let days):
            if style == .leitner { return "Box \(max(1, card.leitnerBox))" }
            if days <= 0 { return "today" }
            if days == 1 { return "tomorrow" }
            return "in \(days) days"
        }
    }

    // MARK: Der Karteikasten

    /// One compartment; its colour is `color` (`bucketColor(id)`, WortschatzService+Colors.swift).
    struct Bucket: Identifiable {
        let id: Int
        let label: String
        let count: Int
    }

    static let bucketCount = 7

    /// Seven compartments, zeros included, so the chart always shows the whole box. Under Anki the
    /// middle five are the next-review spacing; under Leitner they are the boxes themselves.
    static func karteikasten(_ cards: [some WortschatzCard], style: FlashcardStyle) -> [Bucket] {
        var counts = Array(repeating: 0, count: bucketCount)
        for card in cards {
            counts[bucketIndex(card, style: style)] += 1
        }
        let labels = style == .leitner
            ? ["New", "Box 1", "Box 2", "Box 3", "Box 4", "Box 5", "Known"]
            : ["New", "1 day", "3 days", "7 days", "14 days", "20 days", "Known"]
        return (0..<bucketCount).map { i in
            Bucket(id: i, label: labels[i], count: counts[i])
        }
    }

    static func bucketIndex(_ card: some WortschatzCard, style: FlashcardStyle) -> Int {
        if isNew(card) { return 0 }
        if isKnown(card) { return 6 }
        if style == .leitner { return min(max(card.leitnerBox, 1), 5) }
        switch card.interval {
        case ..<2: return 1
        case ..<4: return 2
        case ..<8: return 3
        case ..<15: return 4
        default: return 5
        }
    }

    // MARK: Today

    static func reviewedToday(_ card: some WortschatzCard, now: Date = .now) -> Bool {
        guard let at = card.lastReviewedAt else { return false }
        return at >= Calendar.current.startOfDay(for: now)
    }

    static func metToday(_ card: some WortschatzCard, now: Date = .now) -> Bool {
        guard let at = card.firstReviewedAt else { return false }
        return at >= Calendar.current.startOfDay(for: now)
    }

    struct TodaySummary: Equatable {
        var reviewed: Int
        var right: Int
        var met: Int
        var missed: Int { reviewed - right }
    }

    /// What happened in the box today, counted per distinct word (a re-queued card counts once,
    /// with the result of its last pass).
    static func today(_ cards: [some WortschatzCard], now: Date = .now) -> TodaySummary {
        var reviewed = 0, right = 0, met = 0
        for card in cards where reviewedToday(card, now: now) {
            reviewed += 1
            if card.lastReviewWasCorrect == true { right += 1 }
            if metToday(card, now: now) { met += 1 }
        }
        return TodaySummary(reviewed: reviewed, right: right, met: met)
    }

    /// Today's words, missed ones first, then most recent.
    static func todaysCards<Card: WortschatzCard>(_ cards: [Card], now: Date = .now) -> [Card] {
        cards.filter { reviewedToday($0, now: now) }.sorted {
            let a = $0.lastReviewWasCorrect ?? true, b = $1.lastReviewWasCorrect ?? true
            if a != b { return !a }
            return ($0.lastReviewedAt ?? .distantPast) > ($1.lastReviewedAt ?? .distantPast)
        }
    }

    // MARK: Counts

    static func inScope(_ card: some WortschatzCard, _ scope: WortschatzScope) -> Bool {
        GoetheVocabService.index[card.germanWord].map { scope.contains($0) } ?? false
    }

    struct Summary: Equatable {
        /// Reviews waiting now.
        var due: Int
        /// New words today's budget still allows.
        var new: Int
        /// Words in scope never seen at all, budget or not.
        var unseen: Int
        var known: Int
        var total: Int

        var todo: Int { due + new }
    }

    static func summary(
        cards: [some WortschatzCard], scope: WortschatzScope, style: FlashcardStyle,
        leitnerSession: Int, budgetRemaining: Int, now: Date = .now
    ) -> Summary {
        var due = 0, unseen = 0, known = 0, total = 0
        for card in cards where inScope(card, scope) {
            total += 1
            if isNew(card) { unseen += 1; continue }
            if isDue(card, style: style, leitnerSession: leitnerSession, now: now) { due += 1 }
            if isKnown(card) { known += 1 }
        }
        return Summary(due: due, new: min(unseen, max(0, budgetRemaining)), unseen: unseen, known: known, total: total)
    }
}
