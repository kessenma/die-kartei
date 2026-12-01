//
//  DueWordReview.swift
//  german-ai-flashcards
//
//  Spaced re-encounter in a chat, shared with Android (DieKarteiCore): the due cards a
//  conversation steers toward, and the turns that use them correctly, which then count as a
//  review (rated Good on the card's own schedule). iOS's `ConversationReviewTracker` holds
//  SwiftData cards in one; Android holds its `CardRecord`s. Each app saves the advanced cards.
//

import Foundation

/// A flashcard a chat can review: the scheduler's state plus the word it shows.
protocol ReviewableCard: SRSCardState {
    var germanWord: String { get }
    var article: String? { get }
}

@MainActor
final class DueWordReview<Card: ReviewableCard>: ConversationReviewing {
    /// Cap on how many due words a chat steers toward / tracks; keeps the prompt focused.
    nonisolated static var wordCap: Int { 8 }

    /// Due cards still waiting for a correct re-encounter this session, most overdue first.
    private var pending: [Card]
    /// Words advanced this session (bare `germanWord`), in the order they were reviewed.
    private(set) var reviewedWords: [String] = []
    /// Called once per turn with the cards that turn advanced, so the app can save them.
    private let onAdvanced: ([Card]) -> Void

    init(pending: [Card], onAdvanced: @escaping ([Card]) -> Void) {
        self.pending = pending
        self.onAdvanced = onAdvanced
    }

    /// The cards a chat should review, or [] when nothing is due: a deck chat's own cards first,
    /// topped up from the whole library when allowed. Only cards already scheduled and past their
    /// date count, so a fresh deck's backlog doesn't flood the chat. Most overdue first.
    nonisolated static func pick(deckCards: [Card], libraryCards: [Card], topUp: Bool, now: Date,
                                 limit: Int = wordCap) -> [Card] {
        var cards = dueSorted(deckCards, now: now)
        if topUp, cards.count < limit {
            let seen = Set(cards.map { ObjectIdentifier($0) })
            cards += dueSorted(libraryCards, now: now).filter { !seen.contains(ObjectIdentifier($0)) }
        }
        return Array(cards.prefix(limit))
    }

    nonisolated static func isDueForReview(nextReviewDate: Date?, now: Date) -> Bool {
        guard let next = nextReviewDate else { return false }
        return next <= now
    }

    nonisolated private static func dueSorted(_ cards: [Card], now: Date) -> [Card] {
        cards.filter { isDueForReview(nextReviewDate: $0.nextReviewDate, now: now) }
            .sorted { ($0.nextReviewDate ?? .distantFuture) < ($1.nextReviewDate ?? .distantFuture) }
    }

    var hasDueWords: Bool { !pending.isEmpty }

    /// Article-prefixed forms for the prompt (nicer than the bare noun).
    var dueDisplayWords: [String] {
        pending.map { card in
            guard let article = card.article, !article.isEmpty,
                  !card.germanWord.lowercased().hasPrefix(article.lowercased() + " ") else { return card.germanWord }
            return "\(article) \(card.germanWord)"
        }
    }

    /// Evaluate one finished user turn. Advances (rating `.good`) every pending due card the learner
    /// used correctly: the word appears in their turn and, if the turn was corrected, still appears
    /// in the corrected sentence (so a word the fix rewrote isn't credited). Returns the words newly
    /// reviewed this turn, for the message chip.
    @discardableResult
    func registerTurn(text: String, correctedText: String?) -> [String] {
        guard !pending.isEmpty else { return [] }

        let targets = pending.map(\.germanWord)
        let used = ConversationPrompts.matchedWords(in: text, targetWords: targets)
        guard !used.isEmpty else { return [] }

        // If the turn was corrected, only credit words the correction left intact.
        let credited: Set<String>
        if let fixed = correctedText, !fixed.isEmpty {
            credited = Set(ConversationPrompts.matchedWords(in: fixed, targetWords: used))
        } else {
            credited = Set(used)
        }
        guard !credited.isEmpty else { return [] }

        var advanced: [Card] = []
        pending.removeAll { card in
            guard credited.contains(card.germanWord) else { return false }
            SRSScheduling.apply(rating: .good, to: card)
            advanced.append(card)
            return true
        }
        if !advanced.isEmpty {
            reviewedWords.append(contentsOf: advanced.map(\.germanWord))
            onAdvanced(advanced)
        }
        return advanced.map(\.germanWord)
    }
}
