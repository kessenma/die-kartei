//
//  PlacementService+Debug.swift
//  german-ai-flashcards
//
//  The placement check's DEBUG seeders (launch arguments), apart from `PlacementService.swift` so
//  that file can be shared with the Android app: the attempts seeder resets the coach hand-off
//  (`PlacementCoachExport`, SwiftData), which only iOS has.
//

import Foundation

extension PlacementService {
#if DEBUG
    /// Seeds a synthetic estimate from a launch argument, so the ghost rendering can actually be
    /// checked on a simulator — which runs the app fine but can't tap through twenty-three
    /// questions. The values mirror what the calibration simulation produces for each profile, so
    /// what you see on screen is what a real learner at that level would get.
    ///
    ///     xcrun simctl launch <udid> <bundle-id> -placement.debugLevel B1
    ///
    /// Accepts `A1` / `A2` / `B1` / `B2` / `beginner`. DEBUG builds only — never ships. Note that
    /// seeding writes only the stored result: `germanLevel` is set by the quiz UI on a real run, so
    /// a seeded `B2` shows on the pyramid but does not move the content level. Its counterpart is
    /// `-level.debugDeclare` (in `ContentView`), which does exactly the opposite — moves the level
    /// and writes no result. Between them they prove the two channels are independent.
    static func applyDebugLaunchArgumentIfNeeded() {
        guard let raw = UserDefaults.standard.string(forKey: "placement.debugLevel") else { return }
        markOffered()

        if raw.lowercased() == "beginner" {
            save(.beginner())
            return
        }
        guard let level = CEFRLevel(rawValue: raw.uppercased()), grammarLadder.contains(level) else { return }

        // Straight from the simulation's mean output per profile (see the calibration harness).
        let vocab: [String: Double]
        let support: Double
        let grammarConstructs: [String: Double]
        switch level {
        case .a1:
            vocab = ["A1": 0.58, "A2": 0.21, "B1": 0.06]; support = 0.60
            grammarConstructs = ["artikel-definit": 0.6, "praesens-konjugation": 0.6]
        case .a2:
            vocab = ["A1": 0.64, "A2": 0.61, "B1": 0.19]; support = 0.72
            grammarConstructs = ["perfekt-aux": 0.7, "weil-order": 0.7]
        case .b1:
            vocab = ["A1": 0.71, "A2": 0.70, "B1": 0.52]; support = 0.85
            grammarConstructs = ["konjunktiv2": 0.8, "passiv-werden": 0.8]
        case .b2:
            vocab = ["A1": 0.72, "A2": 0.72, "B1": 0.67]; support = 0.90
            grammarConstructs = ["konjunktiv2-vergangenheit": 1.0, "passiversatz": 1.0]
        default:
            return   // the ladder guard above keeps C1 out; this is unreachable
        }

        save(PlacementResult(
            takenAt: Date(),
            estimatedLevelRaw: level.rawValue,
            vocabKnown: vocab,
            articleAccuracy: support,
            prepositionAccuracy: support,
            grammarAccuracy: grammarConstructs,
            itemsAnswered: anchorItems + vocabItems + genderItems + prepositionItems + grammarItems + clozeGaps,
            declaredBeginner: false,
            grammarLevelRaw: level.rawValue,
            clozeLevelRaw: level.rawValue,
            clozeCorrect: clozeGaps
        ))
    }

    /// Seeds N synthetic *attempts* — the review screen's only route onto a simulator, which runs
    /// the probe fine but can't be tapped through twenty-nine questions, let alone four times over
    /// to make a repeat offender appear.
    ///
    ///     xcrun simctl launch <udid> <bundle-id> -placement.debugAttempts 4 -placement.debugAccuracy 0.6
    ///
    /// Drives a **real** `PlacementSession`, so the questions, the staircases and the explanations
    /// are the real ones rather than a fixture that could drift from them.
    ///
    /// The seed governs the simulated *answers* only — which items get asked still comes from the
    /// session's own unseeded sampling, so two runs at the same accuracy produce similar but not
    /// identical histories. That's deliberate (a fixed item list would stop exercising the
    /// staircases), but it does mean counts wobble between runs.
    ///
    /// Repeat offenders are guaranteed regardless: the two anchors open every run, and the bank
    /// holds 10–12 items per level against 8 grammar questions, so grammar ids recur heavily across
    /// a few attempts. Vocabulary repeats stay rare — that block samples 585/1209/2358-word lists —
    /// and that asymmetry is real rather than a flaw in the seeder.
    static func seedDebugAttempts(count: Int, accuracy: Double) {
        var rng = SeededGenerator(seed: 42)
        let skipRate = 0.05

        for offset in 0..<count {
            let session = PlacementSession()
            while let item = session.current {
                let roll = Double.random(in: 0..<1, using: &rng)
                if roll < skipRate {
                    session.answer(nil)
                } else if roll < skipRate + accuracy {
                    session.answer(item.correctIndex)
                } else {
                    let wrong = (0..<item.choices.count).filter { $0 != item.correctIndex }
                    session.answer(wrong.randomElement(using: &rng))
                }
            }
            if let cloze = session.currentCloze {
                session.answerCloze(cloze.gaps.map { gap in
                    Double.random(in: 0..<1, using: &rng) < accuracy
                        ? gap.correctIndex
                        : (0..<gap.choices.count).filter { $0 != gap.correctIndex }.randomElement(using: &rng)
                })
            }
            // Backdated a week apart so the attempt list, the date pills and the calendar-style
            // ordering all have something real to sort.
            let takenAt = Date().addingTimeInterval(-Double(offset) * 7 * 24 * 3600)
            PlacementAttemptStore.record(
                result: session.result(at: takenAt),
                answers: session.answers,
                cloze: session.finishedCloze
            )
        }
    }

    static func applyDebugAttemptsLaunchArgumentIfNeeded() {
        let count = UserDefaults.standard.integer(forKey: "placement.debugAttempts")
        guard count > 0 else { return }
        let accuracy = UserDefaults.standard.object(forKey: "placement.debugAccuracy") as? Double ?? 0.6
        PlacementAttemptStore.deleteAll()
        PlacementCoachExport.resetHighWaterMark()
        seedDebugAttempts(count: min(count, attemptCapForDebug), accuracy: accuracy)

        // Adopt the newest seeded run, so the sim matches how a real device behaves: the live
        // estimate is always *some check's* result. Without this the stored estimate comes from
        // `-placement.debugLevel`'s synthetic blob, which equals no attempt, and the review screen
        // correctly shows nothing as "Now in use" — accurate, but it makes the badge untestable.
        if let newest = PlacementAttemptStore.attempts().first {
            save(newest.result)
        }
    }

    private static var attemptCapForDebug: Int { PlacementAttemptStore.cap }
#endif
}
