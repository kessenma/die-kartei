//
//  KasusRoundFacts.swift
//  german-ai-flashcards
//
//  One recorded Kasus round as the shared code reads it: the raw values `KasusRound` stores and
//  what they mean (its unit, step, mark case, Markieren score, Verlauf label). `KasusRound` (the
//  SwiftData model) adopts it, and so can any other store of the same fields, so progress, the
//  path and Verwechslungs-Paare (`KasusProgress`, `KasusPath`, `KasusConfusion`) run on either.
//  Foundation only (DieKarteiCore).
//

import Foundation

/// Copy about a recorded round that both apps' screens show.
enum KasusRoundCopy {
    /// „Lösung angezeigt · Answers shown“, for a round whose answers Lösung zeigen showed.
    static var answersShown: String { BilingualLabel.text("Lösung angezeigt · Answers shown") }
}

protocol KasusRoundFacts {
    var date: Date { get }
    /// The story's id, or a drill's filing id (`KasusRoundStep.roundID(topicKey:)`).
    var storyID: String { get }
    /// A `GrammarTopic` key: a `KasusUnit` raw value, or a topic's own key.
    var unitRaw: String { get }
    /// A `KasusRoundStep` raw value.
    var stepRaw: String { get }
    /// A `KasusHintLevel` raw value for Endungen; empty otherwise.
    var hintLevelRaw: String { get }
    var askedCount: Int { get }
    var firstTryCount: Int { get }
    /// Markieren: words marked that weren't in the asked case.
    var wrongCount: Int { get }
    var durationSeconds: Int { get }
    /// A `KasusFeedbackMode` raw value; empty on the Schnellrunde and older rounds.
    var feedbackModeRaw: String { get }
    /// Markieren: the `GrammarCase` raw value asked. Empty otherwise.
    var markCaseRaw: String { get }
    /// The round really happened (not a DEBUG check's synthetic row).
    var countsAsStudy: Bool { get }
    /// The answers, in reading order. Empty for a round recorded before the history kept them.
    var items: [KasusRoundItem] { get }
    /// First tries per case.
    var perCase: [GrammarCase: KasusCaseTally] { get }
    /// Lösung zeigen showed this round's answers after it was recorded.
    var revealedAnswers: Bool { get }
}

extension KasusRoundFacts {
    /// The answers after Lösung zeigen on a recorded round: what was left open counts as shown,
    /// and every answer that wasn't right is flagged as shown too (Markieren's wrong picks and
    /// marks stay as they were: they were the learner's own).
    var itemsWithAnswersShown: [KasusRoundItem] {
        let marking = isMarkingRound
        return items.map { item in
            var item = item
            switch item.outcome {
            case .unanswered:
                item.outcomeRaw = KasusItemOutcome.revealed.rawValue
                item.revealed = true
            case .right, .revealed:
                break
            case .wrongPick where marking, .wrongMark where marking:
                break
            default:
                item.revealed = true
            }
            return item
        }
    }

    /// The coach's skills this round moved, read back from its stored answers the way
    /// `recordRound` counted them: per case for a round of the case path (a case needs
    /// `KasusService.minItemsPerCase` counting answers), pooled into the topic's focus for a topic
    /// that isn't a case (the step's `minItemsPerFocus`). Empty for a round without answers.
    var coachMoves: [GrammarFocus] {
        let counting = items.filter(\.countsTowardSkill)
        guard !counting.isEmpty, let step else { return [] }
        if let topic, topic.unit == nil {
            guard let focus = topic.focus, counting.count >= step.meta.minItemsPerFocus else { return [] }
            return [focus]
        }
        return GrammarCase.allCases.compactMap { kasus in
            guard let focus = kasus.focus,
                  counting.filter({ $0.kasus == kasus }).count >= KasusService.minItemsPerCase else { return nil }
            return focus
        }
    }

    var unit: KasusUnit? { KasusUnit(rawValue: unitRaw) }
    /// The topic the round files under: a unit of the case path, or a topic of its own.
    var topic: GrammarTopic? { GrammarTopic(key: unitRaw) }
    var step: KasusRoundStep? { KasusRoundStep(rawValue: stepRaw) }
    var hintLevel: KasusHintLevel? { KasusHintLevel(rawValue: hintLevelRaw) }
    /// A unit drill with no story: the Schnellrunde, or Bau das Wort on its sentences.
    var isQuickRound: Bool { step?.meta.filing == .topicDrill }
    /// A Verstehen round (Rollen, Wer macht was?, Die Probe) or a read lesson.
    var isConceptRound: Bool { step?.isConcept == true }
    /// A read lesson: no answers, never listed.
    var isLessonRound: Bool { step == .lesson }
    var feedbackMode: KasusFeedbackMode? { KasusFeedbackMode(rawValue: feedbackModeRaw) }
    /// Markieren's asked case. Nil on every other round, the old Finden's included.
    var markCase: GrammarCase? { GrammarCase(rawValue: markCaseRaw) }
    /// A Markieren round (one case, counted in words), not an old brush-sorting Finden.
    var isMarkingRound: Bool { step == .find && markCase != nil }
    /// Recorded before Markieren and Endungen replaced Finden and Einsetzen.
    var isLegacyStoryRound: Bool { (step == .find || step == .fill) && feedbackModeRaw.isEmpty }

    /// A row in Verlauf and in a topic's „Deine Runden“: a round that really happened and asked
    /// something. A read lesson answers nothing; the unit screen's ✓ is where it shows.
    var isListed: Bool { countsAsStudy && !isLessonRound }

    /// „Markieren · Dativ“, „Endungen“, „Schnellrunde“, or the old „Finden“ / „Einsetzen“ for a
    /// round recorded before those two exercises.
    var stepLabel: String {
        guard let step else { return "" }
        if isLegacyStoryRound { return step.legacyGermanLabel }
        if let markCase { return "\(step.germanLabel) · \(markCase.name)" }
        return step.germanLabel
    }

    /// First tries per case from the stored tally (`[GrammarCase raw value: tally]`). A Markieren
    /// round reads its one case from `markScore` (the class sheet's points), whatever was stored,
    /// so its bars always agree with its score.
    func perCaseTally(stored raw: [String: KasusCaseTally]?) -> [GrammarCase: KasusCaseTally] {
        if let markScore, let markCase {
            return [markCase: KasusCaseTally(asked: markScore.caseWords, firstTry: markScore.points)]
        }
        guard let raw else { return [:] }
        return Dictionary(uniqueKeysWithValues: raw.compactMap { key, tally in
            GrammarCase(rawValue: key).map { ($0, tally) }
        })
    }

    /// Markieren's score the class sheet's way: „6 / 10“, with the right, wrong and missed words.
    /// Nil for every other round.
    var markScore: KasusMarkScore? {
        guard isMarkingRound else { return nil }
        return KasusMarkScore(caseWords: askedCount, right: firstTryCount, wrong: wrongCount)
    }
}
