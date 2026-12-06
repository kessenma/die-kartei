import Foundation
import SwiftData

/// Session-scoped coordinator for **spaced re-encounter** — surfacing SRS-due vocabulary inside a
/// live conversation and advancing a card's real interval when the learner uses the word correctly.
///
/// Built once per session by `ConversationEngine` (gated by the `chatSpacedReview` setting and its
/// `SpacedReviewScope`). It holds live `SavedCard` references, so a correct re-encounter advances
/// the very same card the flashcard decks schedule from — spaced repetition happening in dialogue.
/// The picking and crediting rules are shared with Android (`DueWordReview`, DieKarteiCore); this
/// type fetches the cards and saves the context.
@MainActor
final class ConversationReviewTracker {

    /// Cap on how many due words we steer toward / track — keeps the injected prompt focused.
    nonisolated static let wordCap = DueWordReview<SavedCard>.wordCap

    private let review: DueWordReview<SavedCard>
    /// Words advanced this session (bare `germanWord`), in the order they were reviewed.
    var reviewedWords: [String] { review.reviewedWords }

    private init(pending: [SavedCard], in context: ModelContext) {
        review = DueWordReview(pending: pending) { _ in try? context.save() }
    }

    /// Build a tracker for this session, or `nil` if spaced review doesn't apply to this mode (per
    /// `scope`) or nothing is currently due. Deck chats prioritize their own decks, then top up
    /// library-wide when the scope allows it.
    static func make(
        scope: SpacedReviewScope,
        mode: ConversationMode,
        deckIDs: [UUID],
        in context: ModelContext,
        limit: Int = wordCap
    ) -> ConversationReviewTracker? {
        guard scope.applies(to: mode) else { return nil }

        let idSet = Set(deckIDs)
        let deckCards = idSet.isEmpty ? [] : ((try? context.fetch(FetchDescriptor<SavedDeck>())) ?? [])
            .filter { idSet.contains($0.id) }.flatMap(\.cards)
        let topUp = scope.allowsLibraryWide(for: mode)
        let libraryCards = topUp ? ((try? context.fetch(FetchDescriptor<SavedCard>())) ?? []) : []
        let cards = DueWordReview<SavedCard>.pick(deckCards: deckCards, libraryCards: libraryCards,
                                                  topUp: topUp, now: .now, limit: limit)

        guard !cards.isEmpty else { return nil }
        return ConversationReviewTracker(pending: cards, in: context)
    }

    /// German words still due — injected (as `dueDisplayWords`) into the system prompt so the coach
    /// steers the learner toward re-using them.
    var hasDueWords: Bool { review.hasDueWords }

    /// Article-prefixed display forms for the prompt (nicer than the bare noun).
    var dueDisplayWords: [String] { review.dueDisplayWords }

    /// Evaluate one finished user turn. Advances (rating `.good`) every pending due card the learner
    /// used correctly — the word appears in their turn and, if the turn was corrected, still appears
    /// in the corrected sentence (so a word the fix rewrote isn't credited). Returns the words newly
    /// reviewed this turn, for the message chip.
    @discardableResult
    func registerTurn(text: String, correctedText: String?) -> [String] {
        review.registerTurn(text: text, correctedText: correctedText)
    }
}

extension SavedCard: ReviewableCard {}
