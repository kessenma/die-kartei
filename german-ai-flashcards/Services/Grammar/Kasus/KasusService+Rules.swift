//
//  KasusService+Rules.swift
//  german-ai-flashcards
//
//  KasusService's rules, apart from the SwiftData writes in KasusService.swift: preparing a story,
//  Finden, Markieren, Einsetzen's blanks and buttons, grading, explanations, which answers count
//  toward the coach and the skill moves a round earns (the header of KasusService.swift has the
//  rules in words). Foundation only, so the Android app runs the same rules (DieKarteiCore).
//

import Foundation

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

extension KasusService {

    /// A case needs at least this many answers that count before its coach skill moves, so one
    /// lucky or unlucky Genitiv can't swing it.
    static let minItemsPerCase = 3

    /// Ergebnis offers "Noch mal · eine Stufe schwerer" at or above this first-try share.
    static let harderThreshold = 0.8

    /// Finden's note for a tap on a word that isn't a target. Always true, whatever was tapped.
    static let nonTargetNote = "Only article + noun phrases count here: der, ein, mein, kein … with their noun."

    /// The storyID a Schnellrunde is filed under: "quick-dativ" (`KasusRoundStep.roundID`).
    static func quickRoundID(for unit: KasusUnit) -> String {
        KasusRoundStep.quick.roundID(topicKey: unit.rawValue)
    }

    /// The storyID a Bau das Wort round is filed under: "build-dativ".
    static func buildRoundID(for unit: KasusUnit) -> String {
        KasusRoundStep.build.roundID(topicKey: unit.rawValue)
    }

    // MARK: Preparing a story

    /// Validates the story once for a session. A few milliseconds; the Goethe map is built on
    /// first use.
    static func prepare(_ story: KasusStory) -> KasusPlayableStory {
        prepare(story, lexicon: AppKasusLexicon())
    }

    static func prepare(_ story: KasusStory, lexicon: some KasusLexicon) -> KasusPlayableStory {
        KasusPlayableStory(story: story,
                           report: KasusValidator.validate(story, source: story.source, lexicon: lexicon),
                           lexicon: lexicon)
    }

    static func prepare(_ session: KasusSession) -> KasusPlayableStory? {
        session.story.map { prepare($0) }
    }

    // MARK: Finden (the old brush sorting, until its view is gone)

    /// How many targets each brush has to find: the instruction's count per brush.
    static func findCounts(in playable: KasusPlayableStory, unit: KasusUnit) -> [GrammarCase: Int] {
        let brushes = Set(unit.findenBrushes)
        return playable.gradable.reduce(into: [:]) { counts, target in
            if brushes.contains(target.kasus) { counts[target.kasus, default: 0] += 1 }
        }
    }

    /// Prüfen. `paint` maps a target index to the brush it was painted with. Targets whose case
    /// has no brush and weren't painted aren't part of the check, so they get no mark.
    static func gradeFind(paint: [Int: GrammarCase], in playable: KasusPlayableStory,
                          unit: KasusUnit) -> [Int: KasusFindMark] {
        let brushes = Set(unit.findenBrushes)
        var marks: [Int: KasusFindMark] = [:]
        for target in playable.gradable {
            let painted = paint[target.index]
            if brushes.contains(target.kasus) {
                if let painted {
                    marks[target.index] = painted == target.kasus ? .right : .wrongPick(painted: painted)
                } else {
                    marks[target.index] = .missed
                }
            } else if let painted {
                marks[target.index] = .wrongPick(painted: painted)
            }
        }
        return marks
    }

    /// Finden's round, for `recordRound`. Every marked target is one item under its true case;
    /// only the painted ones count as answered.
    static func findResult(storyID: String, unit: KasusUnit, marks: [Int: KasusFindMark],
                           in playable: KasusPlayableStory, durationSeconds: Int) -> KasusRoundResult {
        let items = playable.gradable.compactMap { target -> KasusItemResult? in
            guard let mark = marks[target.index] else { return nil }
            let record: KasusRoundItem
            switch mark {
            case .right:
                record = .story(target, in: playable.story, pick: target.kasus.rawValue, outcome: .right,
                                explanation: explanation(for: target, in: playable.story))
            case .wrongPick(let painted):
                record = .story(target, in: playable.story, pick: painted.rawValue, outcome: .wrongPick,
                                explanation: explanation(for: target, in: playable.story))
            case .missed:
                record = .story(target, in: playable.story, pick: nil, outcome: .missed,
                                explanation: explanation(for: target, in: playable.story))
            }
            return KasusItemResult(kasus: target.kasus, genus: target.genus, firstTry: mark == .right,
                                   targetIndex: target.index, record: record)
        }
        return KasusRoundResult(storyID: storyID, unit: unit, step: .find, items: items,
                                durationSeconds: durationSeconds,
                                paintedCount: marks.values.filter { $0 != .missed }.count)
    }

    // MARK: Markieren

    /// The cases Markieren asks in this story, in the unit's order: the first round's case, then
    /// each „Nächster Fall · Next case“ (`KasusUnit.markCases`, minus cases with no words here).
    static func markCases(in playable: KasusPlayableStory, unit: KasusUnit) -> [GrammarCase] {
        KasusMarking.cases(for: unit, in: playable.numbered)
    }

    /// A fresh Markieren round for one case.
    static func markRound(_ kasus: GrammarCase, in playable: KasusPlayableStory,
                          mode: KasusFeedbackMode) -> KasusMarkRound {
        KasusMarkRound(kasus: kasus, text: playable.numbered, mode: mode)
    }

    /// What a tap on a word says after Prüfen (Fertig in Sofort): a target word's explanation,
    /// led by its real case when the round asked another; why an ungraded word isn't counted; or
    /// why a plain word isn't part of a phrase in the asked case. In the `KasusRich` markup.
    static func markNote(for wordID: Int, in round: KasusMarkRound, playable: KasusPlayableStory) -> String? {
        guard let word = playable.numbered.word(wordID) else { return nil }
        return KasusMarking.note(for: word, asked: round.kasus, in: playable.numbered,
                                 targets: playable.targets, story: playable.story)
    }

    /// Markieren's round, for `recordRound`: at the first attempt's Prüfen (Am Ende) or Fertig
    /// (Sofort). The counts are words (`markScore`: the words to find, marked right, marked
    /// wrong); the items are the history, one per phrase in reading order: every target of the
    /// asked case (right, partly marked or missed, with how many of its words were marked), every
    /// other case's target with a word marked (`wrongPick`, the pick being the asked case), and
    /// every plain word marked (`wrongMark`). Ungraded words leave no trace.
    static func markResult(_ round: KasusMarkRound, storyID: String, unit: KasusUnit,
                           in playable: KasusPlayableStory, durationSeconds: Int) -> KasusRoundResult {
        let story = playable.story
        var items: [KasusItemResult] = []
        var seen = Set<Int>()
        for word in playable.numbered.words {
            switch word.role {
            case .target(let index, let kasus, _):
                guard seen.insert(index).inserted, let target = playable.target(index) else { continue }
                let words = playable.numbered.words(ofTarget: index)
                let marked = words.filter { round.marked.contains($0.id) }
                let outcome: KasusItemOutcome
                if kasus == round.kasus {
                    outcome = marked.count == words.count ? .right : marked.isEmpty ? .missed : .partial
                } else {
                    guard !marked.isEmpty else { continue }
                    outcome = .wrongPick
                }
                var record = KasusRoundItem.story(
                    target, in: story,
                    pick: kasus == round.kasus ? marked.map(\.text).joined(separator: " ").nilIfEmpty : round.kasus.rawValue,
                    outcome: outcome, explanation: explanation(for: target, in: story))
                record.markedWords = marked.count
                record.wordCount = words.count
                if round.answersShown, outcome == .missed || outcome == .partial { record.revealed = true }
                items.append(KasusItemResult(kasus: kasus, genus: target.genus, firstTry: outcome == .right,
                                             targetIndex: index, record: record))
            case .plain:
                guard round.marked.contains(word.id), let sentence = playable.numbered.sentence(word.sentenceNumber) else { continue }
                let note = KasusMarking.note(for: word, asked: round.kasus, in: playable.numbered,
                                             targets: playable.targets, story: story)
                items.append(KasusItemResult(kasus: round.kasus, genus: .der, firstTry: false,
                                             record: .markedWord(word, in: sentence, asked: round.kasus, explanation: note)))
            case .ungraded:
                continue
            }
        }
        return KasusRoundResult(storyID: storyID, unit: unit, step: .find, items: items,
                                durationSeconds: durationSeconds, feedbackMode: round.mode,
                                markCase: round.kasus, markScore: round.score,
                                revealedAnswers: round.answersShown, id: round.id)
    }

    // MARK: Einsetzen

    /// The cases Einsetzen blanks. The unit's own case, or every case in play when gemischt (and
    /// for Alle Fälle, which has no single case). Nominativ only at Ohne Hilfe: with a gender tag
    /// showing, the Nominativ form *is* the tag.
    static func blankCases(unit: KasusUnit, mixed: Bool, hint: KasusHintLevel) -> Set<GrammarCase> {
        var cases: Set<GrammarCase>
        if !mixed, let focus = unit.focusCase {
            cases = [focus]
        } else {
            cases = Set(unit.casesInPlay)
        }
        if hint != .ohne { cases.remove(.nominativ) }
        return cases
    }

    /// The hint level Einsetzen actually runs at. Only the Nominativ unit (not gemischt) changes
    /// it: its blanks are all Nominativ, which only Ohne Hilfe may ask, so it runs there.
    static func effectiveHintLevel(_ preferred: KasusHintLevel, unit: KasusUnit, mixed: Bool) -> KasusHintLevel {
        blankCases(unit: unit, mixed: mixed, hint: preferred).isEmpty ? .ohne : preferred
    }

    /// The levels worth offering in the segmented control for this unit.
    static func availableHintLevels(unit: KasusUnit, mixed: Bool) -> [KasusHintLevel] {
        KasusHintLevel.allCases.filter { !blankCases(unit: unit, mixed: mixed, hint: $0).isEmpty }
    }

    /// Einsetzen's blanks, in reading order. Every other article stays visible as a model.
    /// Only blankable targets with a parsed determiner: pronouns and contractions never.
    static func blanks(in playable: KasusPlayableStory, unit: KasusUnit, mixed: Bool,
                       hint: KasusHintLevel) -> [KasusBlank] {
        let cases = blankCases(unit: unit, mixed: mixed, hint: hint)
        let includeGenitive = unit.casesInPlay.contains(.genitiv)
        return playable.targets
            .filter { $0.blankable && $0.parsed != nil && cases.contains($0.kasus) }
            .map { target in
                KasusBlank(target: target, hintLevel: hint,
                           options: options(for: target, hint: hint, includeGenitive: includeGenitive))
            }
    }

    static func blanks(in playable: KasusPlayableStory, session: KasusSession,
                       hint: KasusHintLevel) -> [KasusBlank] {
        blanks(in: playable, unit: session.unit, mixed: session.mixed, hint: hint)
    }

    /// The buttons for one blank. Viel Hilfe: the noun's own gender through the cases in play,
    /// plus one other-gender form when that leaves fewer than three. Genus-Hilfe and Ohne Hilfe:
    /// the whole family, des/eines only once Genitiv is in play. Always in table order, so the
    /// answer's place never gives it away.
    static func options(for target: KasusLocatedTarget, hint: KasusHintLevel, includeGenitive: Bool) -> [String] {
        guard let parsed = target.parsed else { return [] }
        let full = KasusForms.fullFamilyOptions(family: parsed.family, stem: parsed.stem,
                                                includeGenitive: includeGenitive)
        var forms: [String]
        switch hint {
        case .lern, .viel:
            let viel = KasusForms.vielHilfeOptions(answer: target.answer, family: parsed.family,
                                                   stem: parsed.stem, genus: target.genus,
                                                   includeGenitive: includeGenitive)
            forms = full.filter(viel.contains) + viel.filter { !full.contains($0) }
        case .genus, .ohne:
            forms = full
        }
        let answer = target.answer.lowercased()
        if !forms.contains(answer) { forms.append(answer) }
        return forms.map { KasusForms.matchingCapitalization($0, like: target.determiner) }
    }

    // MARK: Grading

    /// First pick only, ignoring case. A wrong pick that is the right case for another singular
    /// gender is a gender slip, and the other number in the right case on a noun that reads the
    /// same in both (Schlüssel, Nachbarn) is a number slip; neither is a case miss. Anything the
    /// noun's own gender takes in another case is a case miss.
    static func grade(_ pick: String, for target: KasusLocatedTarget) -> KasusPickOutcome {
        if pick.caseInsensitiveCompare(target.answer) == .orderedSame { return .right }
        guard let parsed = target.parsed else { return .caseMiss }
        // A plural answer's singular comes from the lemma's own gender.
        var singularGenus: Gender?
        if case .verified(let gender) = target.genderVerdict, gender != .plural { singularGenus = gender }
        if target.numberAmbiguous,
           KasusForms.isRightCaseWrongNumber(pick: pick, answerCase: target.kasus, genus: target.genus,
                                             singularGenus: singularGenus,
                                             family: parsed.family, stem: parsed.stem) {
            return .numberSlip
        }
        if KasusForms.isRightCaseWrongGender(pick: pick, answerCase: target.kasus, genus: target.genus,
                                             family: parsed.family, stem: parsed.stem) {
            return .genderSlip(KasusForms.genderOfSlip(pick: pick, kasus: target.kasus, genus: target.genus,
                                                       family: parsed.family, stem: parsed.stem))
        }
        return .caseMiss
    }

    static func grade(_ pick: String, for blank: KasusBlank) -> KasusPickOutcome {
        grade(pick, for: blank.target)
    }

    /// Einsetzen's round, for `recordRound`. `picks` holds each blank's first pick; a blank with
    /// no pick is left out. `tipps` is how far the Tipp went on each (Ohne Hilfe). `story` gives
    /// each answer its sentence for the round history; nil looks the id up in the bundled bank.
    static func fillResult(storyID: String, unit: KasusUnit, hint: KasusHintLevel, blanks: [KasusBlank],
                           picks: [Int: String], tipps: [Int: KasusTipp] = [:],
                           durationSeconds: Int, story: KasusStory? = nil) -> KasusRoundResult {
        let story = story ?? KasusStoryBank.bundled.story(id: storyID)
        let items = blanks.compactMap { blank -> KasusItemResult? in
            guard let pick = picks[blank.id] else { return nil }
            let outcome = grade(pick, for: blank)
            let record = story.map { story in
                KasusRoundItem.story(blank.target, in: story, pick: pick, outcome: outcome.itemOutcome,
                                     explanation: feedback(for: outcome, pick: pick, target: blank.target, in: story)
                                        ?? explanation(for: blank.target, in: story))
            }
            return KasusItemResult(kasus: blank.kasus, genus: blank.genus, firstTry: outcome.isRight,
                                   slip: outcome.isSlip, tipp: tipps[blank.id] ?? .none,
                                   targetIndex: blank.id, record: record)
        }
        return KasusRoundResult(storyID: storyID, unit: unit, step: .fill, hintLevel: hint, items: items,
                                durationSeconds: durationSeconds)
    }

    /// A Schnellrunde, for `recordRound`. The drill never shows the case, but it names the noun
    /// with its article, so `countsTowardSkill` leaves its f/n/pl Akkusativ answers out.
    /// Bau das Wort (`step: .build`) is graded the same way and filed under `buildRoundID`.
    static func quickResult(unit: KasusUnit, items: [KasusItemResult], durationSeconds: Int,
                            step: KasusRoundStep = .quick) -> KasusRoundResult {
        drillResult(step: step, topic: .kasus(unit), items: items, durationSeconds: durationSeconds)
    }

    /// A round with no story (a unit drill or a Verstehen exercise), for `recordRound`: filed
    /// under the step's own id in the topic (`KasusRoundStep.roundID(topicKey:)`), so no step can
    /// land under another step's id.
    static func drillResult(step: KasusRoundStep, topic: GrammarTopic, items: [KasusItemResult],
                            durationSeconds: Int, id: UUID = UUID()) -> KasusRoundResult {
        precondition(step.meta.filing != .story, "a story step files under its story")
        return KasusRoundResult(storyID: step.roundID(topicKey: topic.key), topic: topic, step: step,
                                items: items, durationSeconds: durationSeconds, id: id)
    }

    /// Whether Ergebnis offers "eine Stufe schwerer".
    static func offersHarder(_ result: KasusRoundResult) -> Bool {
        result.step == .fill && result.hintLevel?.harder != nil && result.score >= harderThreshold
    }

    // MARK: Explanations

    /// The why behind a target's case, in Kasus-Check order, ending on the code-word letter.
    static func explanation(for target: KasusLocatedTarget, in story: KasusStory) -> String {
        KasusExplanation.explanation(for: target, in: story)
    }

    /// What Einsetzen says after a wrong first pick: the slip note for a gender or number slip,
    /// the full explanation for a case miss.
    static func feedback(for outcome: KasusPickOutcome, pick: String, target: KasusLocatedTarget,
                         in story: KasusStory) -> String? {
        switch outcome {
        case .right:
            return nil
        case .genderSlip:
            return KasusExplanation.genderSlipNote(pick: pick, answer: target.answer, genus: target.genus,
                                                   kasus: target.kasus)
        case .numberSlip:
            return KasusExplanation.numberSlipNote(pick: pick, answer: target.answer, kasus: target.kasus,
                                                   noun: target.noun, answerIsPlural: target.genus == .plural)
        case .caseMiss:
            return explanation(for: target, in: story)
        }
    }

    /// Finden's note for a target only its role decides („By its form, seine could be …“).
    static func ambiguityNote(for target: KasusLocatedTarget) -> String? {
        KasusExplanation.ambiguityNote(for: target)
    }

    // MARK: What counts toward the coach

    /// Whether one answer may move the coach's case skill. See the header for the rules.
    static func countsTowardSkill(_ item: KasusItemResult, step: KasusRoundStep, hint: KasusHintLevel?) -> Bool {
        // A gap Lösung zeigen filled, or one left empty, was never the learner's answer.
        guard item.kasus.focus != nil, !item.slip, item.isAnswered, !item.scaffolded else { return false }
        // The f/n/pl Akkusativ is the dictionary form (die Katze · die Katze), so once the gender
        // is on screen, so is the answer.
        let genderGivesItAway = item.kasus == .akkusativ && item.genus != .der
        switch step.meta.coachPolicy {
        // Recognition (Markieren, Rollen, Wer macht was?, a lesson, a timed round): never.
        case .never:
            return false
        // Production whose screen shows nothing of the answer (Die Probe's test noun): even an
        // f/n/pl Akkusativ phrase is the learner's own answer.
        case .production:
            return true
        // The drill names the noun with its article („Noun: die Katze“).
        case .productionUnlessGenderShown:
            return !genderGivesItAway
        // Endungen, by help level.
        case .hintLadder:
            switch hint {
            case .lern?, .viel?, nil: return false
            case .genus?:             return item.genus == .der
            case .ohne?:              return !item.tipp.revealsCase && !(item.tipp >= .gender && genderGivesItAway)
            }
        }
    }

    /// A result's answers as the round history keeps them (`KasusRound.items`), each with
    /// whether it counted toward the coach. iOS's `KasusService.round(for:)` and Android's
    /// `KasusRoundRecord(result:)` store the same list.
    static func roundItems(for result: KasusRoundResult) -> [KasusRoundItem] {
        result.items.compactMap { item -> KasusRoundItem? in
            guard var record = item.record else { return nil }
            record.countsTowardSkill = countsTowardSkill(item, step: result.step, hint: result.hintLevel)
            return record
        }
    }

    /// The `applyDrillResult` calls a result earns: one per case, over the answers that count,
    /// only for a case with at least `minItemsPerCase` of them. In table order.
    static func skillMoves(for result: KasusRoundResult) -> [KasusSkillMove] {
        let counting = result.items.filter { countsTowardSkill($0, step: result.step, hint: result.hintLevel) }
        // A topic that isn't a case pools every counting answer into its one focus, with the
        // kind's own floor (six for a drill whose buttons are few enough to guess).
        if result.topic.unit == nil {
            guard let focus = result.topic.focus, counting.count >= result.step.meta.minItemsPerFocus else { return [] }
            return [KasusSkillMove(focus: focus, correct: counting.filter(\.firstTry).count, total: counting.count)]
        }
        return GrammarCase.allCases.compactMap { kasus in
            guard let focus = kasus.focus else { return nil }
            let rows = counting.filter { $0.kasus == kasus }
            guard rows.count >= minItemsPerCase else { return nil }
            return KasusSkillMove(focus: focus, correct: rows.filter(\.firstTry).count, total: rows.count)
        }
    }

    // MARK: DEBUG picks

    #if DEBUG
    /// First picks for `-kasus.debugAnswers`: all right, or about one in three wrong (a gender
    /// slip where the form has one, otherwise a case miss).
    static func debugPicks(for blanks: [KasusBlank], answers: KasusPrefill.Answers) -> [Int: String] {
        var picks: [Int: String] = [:]
        for (i, blank) in blanks.enumerated() {
            guard answers == .mixed, i % 3 == 1 else {
                picks[blank.id] = blank.answer
                continue
            }
            let wrong = blank.options.filter { grade($0, for: blank) != .right }
            let slip = wrong.first { grade($0, for: blank).isSlip }
            let miss = wrong.first { grade($0, for: blank) == .caseMiss }
            picks[blank.id] = (i % 2 == 1 ? slip ?? miss : miss ?? slip) ?? blank.answer
        }
        return picks
    }

    /// Marks for `-kasus.debugAnswers` in Markieren, as word ids to `tap`: every word of the
    /// asked case, or (mixed) every fourth phrase of it left unmarked and the first plain word of
    /// every fifth sentence marked wrongly.
    static func debugMarks(for round: KasusMarkRound, answers: KasusPrefill.Answers) -> [Int] {
        var ids: [Int] = []
        var phrases = 0
        var lastTarget: Int?
        for word in round.text.words {
            guard case .target(let index, let kasus, _) = word.role, kasus == round.kasus else { continue }
            if index != lastTarget {
                phrases += 1
                lastTarget = index
            }
            if answers == .mixed, phrases % 4 == 0 { continue }
            ids.append(word.id)
        }
        if answers == .mixed {
            for sentence in round.text.sentences where sentence.number % 5 == 0 {
                if let plain = sentence.words.first(where: { $0.role == .plain }) { ids.append(plain.id) }
            }
        }
        return ids
    }

    /// Endings for `-kasus.debugAnswers` in Endungen: all right, or about one in three wrong (a
    /// gender or number slip where the gap has one, otherwise a case miss).
    static func debugEndingPicks(for gaps: [KasusEndingGap], answers: KasusPrefill.Answers) -> [Int: String] {
        var picks: [Int: String] = [:]
        for (i, gap) in gaps.enumerated() {
            guard answers == .mixed, i % 3 == 1 else {
                picks[gap.id] = gap.answer
                continue
            }
            let wrong = gap.options.filter { grade(ending: $0, for: gap) != .right }
            let slip = wrong.first { grade(ending: $0, for: gap).isSlip }
            let miss = wrong.first { grade(ending: $0, for: gap) == .caseMiss }
            picks[gap.id] = (i % 2 == 1 ? slip ?? miss : miss ?? slip) ?? gap.answer
        }
        return picks
    }

    /// Paint for `-kasus.debugAnswers` in the old Finden: every brush-case target right, or with
    /// one in four missed and one in five on the wrong brush.
    static func debugPaint(in playable: KasusPlayableStory, unit: KasusUnit,
                           answers: KasusPrefill.Answers) -> [Int: GrammarCase] {
        let brushes = unit.findenBrushes
        var paint: [Int: GrammarCase] = [:]
        for (i, target) in playable.gradable.filter({ brushes.contains($0.kasus) }).enumerated() {
            if answers == .mixed, i % 4 == 3 { continue }
            if answers == .mixed, i % 5 == 2, let other = brushes.first(where: { $0 != target.kasus }) {
                paint[target.index] = other
            } else {
                paint[target.index] = target.kasus
            }
        }
        return paint
    }
    #endif
}
