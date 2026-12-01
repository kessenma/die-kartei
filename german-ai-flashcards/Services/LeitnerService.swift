import Foundation
import SwiftUI

/// Implements the Leitner box system for spaced repetition.
///
/// Cards live in boxes 0–5:
/// - Box 0: New / unseen cards.
/// - Box 1: Reviewed once or failed from a higher box.
/// - Box 2–5: Progressively longer review intervals.
///
/// Rules:
/// - **Correct** → card moves up one box (max 5).
/// - **Wrong** → card drops back to Box 1.
enum LeitnerService {

    static let maxBox = LeitnerRules.maxBox

    /// Promote a card after a correct answer.
    ///
    /// Leitner study counts as learned the same way Anki study does: a run of correct answers
    /// bumps `repetitions` (the bar `PyramidService.provenRepetitions` reads), and the box's own
    /// spacing stands in for an interval, so a word drilled only in Leitner can reach "bekannt".
    static func markCorrect(_ card: SavedCard) {
        SRSScheduling.leitnerCorrect(card)
    }

    /// Demote a card after a wrong answer (back to Box 1). The correct-run resets with it.
    static func markWrong(_ card: SavedCard) {
        SRSScheduling.leitnerWrong(card)
    }

    /// Returns cards that should be reviewed this session.
    ///
    /// The Leitner schedule: Box *n* is reviewed every 2^(n-1) sessions.
    /// We approximate this by looking at the deck's total quiz count as
    /// the "session number", and include a box when
    /// `sessionNumber % interval == 0`.
    ///
    /// Box 0 cards (new) are always included.
    static func dueCards(in cards: [SavedCard], sessionNumber: Int) -> [SavedCard] {
        cards.filter { card in
            isDue(box: card.leitnerBox, sessionNumber: sessionNumber)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    /// Check if a given box should be reviewed this session (shared with Android, `LeitnerRules`).
    static func isDue(box: Int, sessionNumber: Int) -> Bool {
        LeitnerRules.isDue(box: box, sessionNumber: sessionNumber)
    }

    /// Human-readable label for a box number.
    static func boxLabel(_ box: Int) -> String { LeitnerRules.boxLabel(box) }

    /// Color name for a box (used for tinting).
    static func boxColor(_ box: Int) -> String { LeitnerRules.boxColor(box) }

    /// The box's tint, shared by the player's box badge and the Wortschatz chart.
    static func boxSwiftUIColor(_ box: Int) -> Color {
        switch box {
        case 0: .gray
        case 1: .red
        case 2: .orange
        case 3: .yellow
        case 4: .green
        case 5: .blue
        default: .gray
        }
    }

    /// Returns the distribution of cards across boxes for display.
    static func boxDistribution(_ cards: [SavedCard]) -> [(box: Int, count: Int)] {
        LeitnerRules.boxDistribution(cards.map(\.leitnerBox))
    }
}
