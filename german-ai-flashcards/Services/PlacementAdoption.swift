//
//  PlacementAdoption.swift
//  german-ai-flashcards
//
//  What a finished placement check, the beginner door and the hard-select door do to the
//  learner's level — one copy for both screens that run the check (`PlacementQuizView`,
//  `OnboardingWizardView`) and for the Android app, which keeps the level elsewhere.
//

import Foundation

/// The learner's level anchor: the level every picker opens at, and whether the learner chose it
/// themselves. iOS: `MLXModelManager`. Android: its `LevelAnchor` over the same defaults keys.
@MainActor
protocol GermanLevelAnchor: AnyObject {
    var germanLevel: CEFRLevel { get set }
    /// True when the learner chose the level themselves, false when a placement check set it.
    var germanLevelIsDeclared: Bool { get set }
}

extension PlacementService {

    /// Stores the estimate, records the run, and adopts the estimate as the content level.
    /// Returns the recorded attempt, so the result screen can link to this run's answers.
    ///
    /// Note what this does *not* do: it never writes to `LearnerProfile`. The coach's briefing has
    /// to stay measured-in-app-only, or an estimate would launder itself into the record the AI
    /// treats as fact. `PlacementAttemptStore` is a file the review screen reads and nothing else
    /// does; only the explicit hand-off button ever crosses into the profile.
    ///
    /// Callers guard against running it twice (an append store turns a double-tap into two
    /// recorded attempts).
    @discardableResult
    static func adopt(
        _ scored: PlacementResult,
        session: PlacementSession?,
        into anchor: GermanLevelAnchor
    ) -> PlacementAttempt? {
        save(scored)
        PlacementAttemptStore.record(
            result: scored,
            answers: session?.answers ?? [],
            cloze: session?.finishedCloze
        )
        // The level anchor follows the estimate — including for the beginner door, which used to be
        // skipped and so left a self-declared beginner reading A2 content. `.beginner()` credits
        // the pyramid nothing either way; that's what keeps it honest, not the level.
        anchor.germanLevel = scored.estimatedLevel
        anchor.germanLevelIsDeclared = scored.declaredBeginner
        return PlacementAttemptStore.attempts().first
    }

    /// The hard-select door. What is absent must stay absent: no `save`, no
    /// `PlacementAttemptStore.record`. A declaration is a preference, not a measurement — it
    /// credits no provisional fill and draws no Bauplan. `markOffered` only stops onboarding from
    /// asking again; the check itself stays available from Your Level.
    static func declare(_ level: CEFRLevel, into anchor: GermanLevelAnchor) {
        anchor.germanLevel = level
        anchor.germanLevelIsDeclared = true
        markOffered()
    }
}
