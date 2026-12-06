//
//  KasusDrillGrading.swift
//  german-ai-flashcards
//
//  The grading half of a drill module (`KasusDrillModule`): its items, how a tap on one is
//  graded, and what a graded step holds. Foundation only, so the round (`KasusDrillRound`) and
//  the grading compile on Android too (DieKarteiCore); the views a module adds are in
//  Features/Grammar/Drill/KasusDrillModule.swift.
//

import Foundation

// MARK: - Outcomes

/// One graded step, as the shell, the summary and `KasusService.recordRound` need it.
nonisolated struct KasusGradedAnswer: Hashable {
    let outcome: KasusItemOutcome
    /// The case the answer revealed: the header's colour, the progress dot, the summary's row.
    let kasus: GrammarCase
    /// Why, in the `KasusRich` markup; the summary's line under a miss.
    let explanation: String
    /// What the feedback card shows instead of the explanation (a walk's last line). Nil: the
    /// explanation.
    var cardLine: String? = nil
    /// The card's verdict when it isn't the answer's: a walk's last step was right although an
    /// earlier step cost the phrase. Nil: the answer's own.
    var cardRight: Bool? = nil
    /// What `recordRound` sees. The shell marks it scaffolded when the table was pinned.
    var result: KasusItemResult

    var isRight: Bool { outcome.isRight }
    var isSlip: Bool { outcome == .genderSlip || outcome == .numberSlip }
}

/// What one tap did.
nonisolated enum KasusDrillOutcome<Partial: Hashable>: Hashable {
    case graded(KasusGradedAnswer)
    /// The step stays open: a walk's next question, Finde den Fehler's "found, now fix it". The
    /// line is shown on the feedback card until Weiter.
    case partial(Partial, line: String, right: Bool)
    /// A pick the module doesn't take.
    case ignored
}

/// A step's answer with the pick that made it, as the shell keeps them.
nonisolated struct KasusDrillAnswer<Pick: Hashable>: Hashable {
    let pick: Pick
    let graded: KasusGradedAnswer
}

/// What the DEBUG prefill asks a module for.
nonisolated enum KasusDebugWant: Hashable {
    case right, wrong, slip
}

// MARK: - Grading

@MainActor
protocol KasusDrillGrading {
    /// One question. Identifiable so the shell can key panels and misses on it.
    associatedtype Item: Identifiable
    /// What the learner tapped.
    associatedtype Pick: Hashable
    /// Scratch state between the taps of one step. `Never` for a one-tap module, whose `answer`
    /// then spells `inout Never?`.
    associatedtype Partial: Hashable = Never

    /// The kind this module plays; its step is what the round records as.
    var kind: KasusDrillKind { get }
    /// No feedback card mid-round: a graded step moves straight on, and the misses wait for the
    /// summary (the Blitzrunde).
    var defersFeedback: Bool { get }

    /// The round's steps in play order. Nil when the topic can't offer the kind (no items, or a
    /// variant that would turn single-case).
    func compose(_ session: GrammarDrillSession, rng: inout KasusSeededRandom) -> [Item]?
    /// Grades a tap on `item`, the step at `step`, reading and writing the step's scratch state.
    func answer(_ pick: Pick, for item: Item, step: Int, partial: inout Partial?) -> KasusDrillOutcome<Partial>
    /// The pick the DEBUG prefill and the seeder make for `want`. Nil when the item has none
    /// (no gender slip on a plural question).
    func debugPick(for item: Item, partial: Partial?, want: KasusDebugWant) -> Pick?
}

extension KasusDrillGrading {
    var meta: KasusDrillMeta { kind.meta }

    nonisolated var defersFeedback: Bool { false }
}
