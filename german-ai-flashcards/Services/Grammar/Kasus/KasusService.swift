//
//  KasusService.swift
//  german-ai-flashcards
//
//  Everything between a validated Kasus story and the screens that play it, mirroring
//  `PrepositionService`'s shape (a stateless enum over the caller's `ModelContext`):
//
//    sessions      what `.kasusStory` launches: a story, its unit, gemischt or not, where to start
//    Markieren     the round's result for recording (the round itself is KasusMarking.swift)
//    Endungen      the gaps, ending buttons and grading live in KasusEndings.swift
//    blanks        the old whole-article Einsetzen's blanks and buttons, until its view is gone
//    grading       first pick only; the right case for another gender is a gender slip
//    recording     `recordRound`: streak + time, one `KasusRound`, and the coach's case skills;
//                  `markAnswersShown` flags a recorded round when Lösung zeigen is tapped
//    progress      which steps are done, keyed on (storyID, unit, step), never on a display string
//    the path      `KasusPath.next`: the hub's "Weiter" row
//
//  The value types (hint level, steps, sessions, blanks, picks, results) are in KasusTypes.swift,
//  the rules in KasusService+Rules.swift, and progress and the path in KasusPath.swift, all
//  Foundation only and shared with Android. This file writes rounds into SwiftData.
//
//  The coach only hears about answers that were the learner's own work. Markieren (and the old
//  Finden) is recognition and never moves a skill; Lernhilfe and Viel Hilfe never do; at
//  Genus-Hilfe only masculine targets count (the f/n/pl Akkusativ forms equal the tag); at Ohne
//  Hilfe everything counts unless the Tipp showed the case or the answer, or showed the gender
//  of an f/n/pl Akkusativ. An answer Lösung zeigen showed, or a gap left empty, never counts.
//  The Schnellrunde names each noun with its article, so its f/n/pl Akkusativ answers are left
//  out the same way. Slips (right case, wrong gender or number) say nothing about the case, so
//  they're left out, and a case needs `minItemsPerCase` such answers before its skill moves at
//  all. Nominativ has no skill, so it only ever counts for the streak. The same precedent as
//  `PrepositionAnswerOutcome.scaffolded`.
//

import Foundation
import SwiftData

// MARK: - Service

enum KasusService {

    // The rules (preparing a story, Finden, Markieren, Einsetzen, grading, explanations, which
    // answers count and the skill moves they earn) are in KasusService+Rules.swift, Foundation
    // only and shared with Android. Here: writing rounds into SwiftData, and the DEBUG checks.

    // MARK: Recording

    /// Fold one finished step in: the streak, time and XP (every answer is practice, however much
    /// help was on screen; Markieren counts its words to find, the old Finden its painted phrases,
    /// and a gap nobody answered isn't practice), one `KasusRound` for
    /// the calendar, the step marks and Verlauf, and the coach's case skills from the answers that
    /// count. Returns the skill moves it made.
    @discardableResult
    static func recordRound(_ result: KasusRoundResult, in context: ModelContext) -> [KasusSkillMove] {
        guard !result.isEmpty else { return [] }

        StudyLogService.record(.grammar(result.answeredCount), seconds: result.durationSeconds, in: context)

        context.insert(round(for: result))

        let moves = skillMoves(for: result)
        for move in moves {
            LearnerMemoryService.applyDrillResult(focus: move.focus, correct: move.correct,
                                                  total: move.total, in: context)
        }

        try? context.save()
        return moves
    }

    /// The `KasusRound` a result is stored as, with each answer's history row and whether it
    /// counted toward the coach. Not inserted.
    static func round(for result: KasusRoundResult, date: Date = Date()) -> KasusRound {
        let items = result.items.compactMap { item -> KasusRoundItem? in
            guard var record = item.record else { return nil }
            record.countsTowardSkill = countsTowardSkill(item, step: result.step, hint: result.hintLevel)
            return record
        }
        return KasusRound(
            storyID: result.storyID,
            unitRaw: result.topic.key,
            stepRaw: result.step.rawValue,
            hintLevelRaw: result.hintLevel?.rawValue ?? "",
            askedCount: result.askedCount,
            firstTryCount: result.firstTryCount,
            durationSeconds: result.durationSeconds,
            perCase: result.perCase,
            items: items,
            date: date,
            feedbackModeRaw: result.feedbackMode?.rawValue ?? "",
            markCaseRaw: result.markCase?.rawValue ?? "",
            wrongCount: result.wrongCount,
            revealedAnswers: result.revealedAnswers,
            roundKey: result.id.uuidString
        )
    }

    /// Lösung zeigen after the round was recorded: finds the stored round by the result's id and
    /// flags it (`KasusRound.applyAnswersShown()`). Nothing else moves: the streak and the coach
    /// already heard only what was answered before. Returns false when no round has that id
    /// (a DEBUG prefill, a retry that was never recorded).
    @discardableResult
    static func markAnswersShown(roundID: UUID, in context: ModelContext) -> Bool {
        let key = roundID.uuidString
        guard let round = try? context.fetch(FetchDescriptor<KasusRound>(
            predicate: #Predicate<KasusRound> { $0.roundKey == key }
        )).first else { return false }
        round.applyAnswersShown()
        try? context.save()
        return true
    }

    // MARK: Progress

    static func progress(in context: ModelContext) -> KasusProgress {
        KasusProgress(rounds: (try? context.fetch(FetchDescriptor<KasusRound>())) ?? [])
    }

    // MARK: DEBUG

    #if DEBUG
    /// `-kasus.debugVerify 1`, after the validator's report: the service rules on the bundled
    /// Dativ story (blanks per hint level, options, grading) and `KasusPath.next` over synthetic
    /// history. Nothing is written; the rounds and the profile are never inserted.
    static func debugServiceReport() -> [String] {
        var lines: [String] = []
        var failures = 0
        func check(_ label: String, _ actual: String, _ expected: String) {
            let ok = actual == expected
            if !ok { failures += 1 }
            lines.append("  \(ok ? "PASS" : "FAIL")  \(label): \(actual)\(ok ? "" : " (expected \(expected))")")
        }
        func tally(_ cases: [GrammarCase]) -> String {
            let counts = cases.reduce(into: [GrammarCase: Int]()) { $0[$1, default: 0] += 1 }
            return GrammarCase.allCases.compactMap { kasus in counts[kasus].map { "\(kasus.short) \($0)" } }
                .joined(separator: " · ")
        }
        func tally(_ blanks: [KasusBlank]) -> String { tally(blanks.map(\.kasus)) }

        // The KasusPath expectations below were written for this one story; the Phase 2 stories
        // would move them, so the checks run on a bank of just this story.
        let bank = KasusStoryBank.bundled.only(["ks-dat-a2-schluessel"])
        guard let story = bank.story(id: "ks-dat-a2-schluessel") else {
            return ["Service: the bundled Dativ story is missing", "1 FAILED"]
        }
        let playable = prepare(story)
        lines.append("Service · \(story.id)")

        check("blanks Viel Hilfe", tally(blanks(in: playable, unit: .dativ, mixed: false, hint: .viel)), "Dat 9")
        check("blanks Genus-Hilfe", tally(blanks(in: playable, unit: .dativ, mixed: false, hint: .genus)), "Dat 9")
        check("blanks Ohne Hilfe", tally(blanks(in: playable, unit: .dativ, mixed: false, hint: .ohne)), "Dat 9")
        check("blanks gemischt, Genus-Hilfe", tally(blanks(in: playable, unit: .dativ, mixed: true, hint: .genus)), "Akk 11 · Dat 9")
        check("blanks gemischt, Ohne Hilfe", tally(blanks(in: playable, unit: .dativ, mixed: true, hint: .ohne)), "Nom 6 · Akk 11 · Dat 9")
        check("Nominativ unit's hint levels", availableHintLevels(unit: .nominativ, mixed: false).map(\.rawValue).joined(separator: ", "), "ohne")

        let ohne = blanks(in: playable, unit: .dativ, mixed: true, hint: .ohne)
        lines.append("  sg/pl tags at Ohne Hilfe: " + ohne.filter(\.showsNumberTag).map { "\($0.target.surface) (\($0.numberTag))" }.joined(separator: ", "))
        func graded(_ pick: String, _ blank: KasusBlank) -> String {
            switch grade(pick, for: blank) {
            case .right:                 "right"
            case .genderSlip(let other): "gender slip (\(other?.columnLabel ?? "?"))"
            case .numberSlip:            "number slip"
            case .caseMiss:              "case miss"
            }
        }
        if let boden = ohne.first(where: { $0.target.noun == "Boden" }) {
            for hint in KasusHintLevel.allCases {
                let options = self.options(for: boden.target, hint: hint, includeGenitive: false)
                lines.append("  options „\(boden.target.surface)“ \(hint.germanLabel): \(options.joined(separator: " · "))")
            }
            check("grade „dem“ on „dem Boden“", graded("dem", boden), "right")
            check("grade „Dem“ on „dem Boden“", graded("Dem", boden), "right")
            // The Nominativ left unchanged is a case miss, even though „der“ is also feminine Dativ.
            check("grade „der“ on „dem Boden“", graded("der", boden), "case miss")
            check("grade „den“ on „dem Boden“", graded("den", boden), "case miss")
            // Böden: the plural differs, and a Dativ plural would add -n anyway.
            check("sg/pl tag on „dem Boden“", boden.showsNumberTag ? "shown" : "none", "none")
        } else {
            failures += 1
            lines.append("  FAIL  no „dem Boden“ blank")
        }
        if let tasche = ohne.first(where: { $0.target.surface == "der Tasche" }) {
            check("grade „dem“ on „der Tasche“", graded("dem", tasche), "gender slip (m)")
            check("grade „die“ on „der Tasche“", graded("die", tasche), "case miss")
            lines.append("  gender slip note: " + (feedback(for: grade("dem", for: tasche), pick: "dem", target: tasche.target, in: story) ?? ""))
        } else {
            failures += 1
            lines.append("  FAIL  no „der Tasche“ blank")
        }
        if let key = ohne.first(where: { $0.target.surface == "den Schlüssel" }) {
            check("sg/pl tag on „den Schlüssel“", key.showsNumberTag ? "shown" : "none", "shown")
            check("grade „die“ on „den Schlüssel“", graded("die", key), "number slip")
            check("grade „der“ on „den Schlüssel“", graded("der", key), "case miss")
            check("grade „das“ on „den Schlüssel“", graded("das", key), "gender slip (n)")
            lines.append("  number slip note: " + (feedback(for: grade("die", for: key), pick: "die", target: key.target, in: story) ?? ""))
        } else {
            failures += 1
            lines.append("  FAIL  no „den Schlüssel“ blank")
        }
        if let key = ohne.first(where: { $0.target.surface == "dem Schlüssel" }) {
            check("sg/pl tag on „dem Schlüssel“ (Dativ plural adds -n)", key.showsNumberTag ? "shown" : "none", "none")
        }
        if let first = ohne.first(where: { $0.target.determiner.first?.isUppercase == true }) {
            lines.append("  capitalised „\(first.target.surface)“: \(first.options.joined(separator: " · "))")
        }

        // Markieren: the numbered sentences, the word roles and the class sheet's score.
        let numbered = playable.numbered
        check("numbered sentences", "\(numbered.sentences.count), first „\(numbered.sentences.first?.text ?? "")“",
              "19, first „Es ist Montag, und Jonas hat um acht Uhr einen Termin.“")
        check("words to mark per case", GrammarCase.allCases.compactMap { kasus in
            let count = numbered.caseWords(kasus).count
            return count > 0 ? "\(kasus.short) \(count)" : nil
        }.joined(separator: " · "), "Nom 12 · Akk 22 · Dat 18")
        check("Markieren rounds, Dativ unit", markCases(in: playable, unit: .dativ).map(\.short).joined(separator: " → "),
              "Dat → Akk → Nom")
        let firstLine = numbered.sentences.first?.words.map { word -> String in
            switch word.role {
            case .target(_, let kasus, let part): "\(word.text)[\(kasus.short) \(part.rawValue)]"
            case .ungraded(let reason, _):         "\(word.text)(\(reason.rawValue))"
            case .plain:                           word.text
            }
        }.joined(separator: " ") ?? ""
        lines.append("  1. " + firstLine)
        var mark = markRound(.dativ, in: playable, mode: .amEnde)
        let dative = numbered.caseWords(.dativ)
        for word in dative.dropLast(2) { mark.tap(word.id) }
        for word in numbered.caseWords(.akkusativ).prefix(2) { mark.tap(word.id) }
        mark.check()
        check("Markieren Dativ, 2 words missed + 2 Akk words marked",
              "\(mark.score.scoreLabel) · \(mark.score.countsLabel)", "14 / 18 · 16 richtig · 2 falsch · 2 übersehen")
        var allMarked = markRound(.dativ, in: playable, mode: .amEnde)
        for word in numbered.words { allMarked.tap(word.id) }
        allMarked.check()
        check("Markieren, every word marked", allMarked.score.scoreLabel, "0 / 18")
        var sofort = markRound(.dativ, in: playable, mode: .sofort)
        let sofortRight = dative.first.flatMap { sofort.tap($0.id) }
        let sofortWrong = numbered.caseWords(.nominativ).first.flatMap { sofort.tap($0.id) }
        func verdictName(_ verdict: KasusMarkVerdict?) -> String {
            switch verdict {
            case .right?: "right"
            case .wrong?: "wrong"
            case nil:     "nothing"
            default:      "other"
            }
        }
        check("Markieren Sofort judges each tap", "\(verdictName(sofortRight)) · \(verdictName(sofortWrong))", "right · wrong")

        // Endungen: definite and ein articles only, the endings as buttons.
        check("Endungen gaps, Dativ", tally(endingGaps(in: playable, unit: .dativ, mixed: false, hint: .genus).map(\.kasus)), "Dat 8")
        let gaps = endingGaps(in: playable, unit: .dativ, mixed: true, hint: .ohne)
        check("Endungen gaps gemischt, Ohne Hilfe (possessives stay written)", tally(gaps.map(\.kasus)), "Nom 6 · Akk 8 · Dat 8")
        if let boden = gaps.first(where: { $0.target.noun == "Boden" }),
           let tasche = gaps.first(where: { $0.target.surface == "der Tasche" }),
           let key = gaps.first(where: { $0.target.surface == "den Schlüssel" }),
           let termin = gaps.first(where: { $0.target.surface == "einen Termin" }),
           let capital = gaps.first(where: { $0.target.surface == "Der Schlüssel" }) {
            func buttons(_ endings: [String]) -> String { endings.map(KasusEndingGap.label).joined(separator: " ") }
            check("„dem Boden“ as a gap", "\(boden.gapText) · \(buttons(boden.options))", "d__ · -er -ie -as -en -em")
            check("„Der Schlüssel“ keeps its capital", capital.gapText, "D__")
            check("„einen Termin“ as a gap", "\(termin.gapText) · \(buttons(termin.options))", "ein__ · – -e -en -em -er")
            check("Viel Hilfe buttons „dem Boden“", buttons(endingOptions(for: boden.target, hint: .viel, includeGenitive: false)), "-er -en -em")
            check("Lernhilfe buttons „einen Termin“", buttons(endingOptions(for: termin.target, hint: .lern, includeGenitive: false)), "– -en -em")
            check("Genitiv in play adds -es", buttons(endingOptions(for: termin.target, hint: .ohne, includeGenitive: true)), "– -e -en -em -er -es")
            func gradedEnding(_ ending: String, _ gap: KasusEndingGap) -> String {
                switch grade(ending: ending, for: gap) {
                case .right:                 "right"
                case .genderSlip(let other): "gender slip (\(other?.columnLabel ?? "?"))"
                case .numberSlip:            "number slip"
                case .caseMiss:              "case miss"
                }
            }
            check("-em on „d__ Boden“", gradedEnding("em", boden), "right")
            check("-er on „d__ Boden“", gradedEnding("er", boden), "case miss")
            check("-em on „d__ Tasche“", gradedEnding("em", tasche), "gender slip (m)")
            check("-ie on „d__ Schlüssel“", gradedEnding("ie", key), "number slip")
            check("– on „ein__ Termin“", gradedEnding("", termin), "case miss")
            let lern = endingGap(for: boden.target, hint: .lern, includeGenitive: false)
            check("Lernhilfe on „d__ Boden“: table, highlighted cell, chips",
                  lern.map { "\($0.showsCaseTable) · \($0.cell.kasus.short) × \($0.cell.genus.columnLabel) · \($0.highlightsCell) · \($0.genderChip)" } ?? "",
                  "true · Dat × m · true · Boden · m")
        } else {
            failures += 1
            lines.append("  FAIL  a gap the Endungen checks need is missing")
        }

        check("hint default A1", KasusHintLevel.defaultLevel(for: .a1).rawValue, "genus")
        check("hint default A2", KasusHintLevel.defaultLevel(for: .a2).rawValue, "genus")
        check("hint default B1", KasusHintLevel.defaultLevel(for: .b1).rawValue, "ohne")

        // KasusPath over synthetic, never-inserted history.
        func played(_ steps: [(String, KasusUnit, KasusRoundStep)], daysAgo: Double = 1) -> [KasusRound] {
            steps.map { KasusRound(storyID: $0.0, unitRaw: $0.1.rawValue, stepRaw: $0.2.rawValue,
                                   askedCount: 1, firstTryCount: 1, durationSeconds: 0,
                                   date: Date().addingTimeInterval(-daysAgo * 86_400)) }
        }
        func describe(_ hero: KasusHero) -> String { "\(hero.unit.rawValue) · \(hero.subtitle)" }
        let none: [KasusRound] = []
        check("hero A1, nothing played", describe(KasusPath.next(profile: nil, level: .a1, rounds: none, bank: bank)),
              "dativ · „\(story.title)“ · Lesen")
        let findOnly = played([(story.id, .dativ, .find)])
        check("hero B1, Markieren played", describe(KasusPath.next(profile: nil, level: .b1, rounds: findOnly, bank: bank)),
              "dativ · „\(story.title)“ · Endungen")
        // Akkusativ has no story yet, so its Schnellrunde is the first unfinished step from A2.
        check("hero A2, Markieren played", describe(KasusPath.next(profile: nil, level: .a2, rounds: findOnly, bank: bank)),
              "akkusativ · Schnellrunde · Nom + Akk")
        let storyDone = played([(story.id, .dativ, .find), (story.id, .dativ, .fill)])
        check("hero A2, story done", describe(KasusPath.next(profile: nil, level: .a2, rounds: storyDone, bank: bank)),
              "akkusativ · Schnellrunde · Nom + Akk")
        check("hero B1, story done", describe(KasusPath.next(profile: nil, level: .b1, rounds: storyDone, bank: bank)),
              "dativ · Schnellrunde · Nom + Akk + Dat")
        let everything = storyDone + played(KasusUnit.allCases.map { (quickRoundID(for: $0), $0, .quick) })
        check("hero B1, all done", describe(KasusPath.next(profile: nil, level: .b1, rounds: everything, bank: bank)),
              "dativ · Wiederholen · „\(story.title)“")
        let shaky = LearnerProfile()
        shaky.grammar = [GrammarFocus.dativ.rawValue: GrammarSkill(struggle: 0.6, lastSeen: Date(), samples: [])]
        check("hero, Dativ shaky, all done", describe(KasusPath.next(profile: shaky, level: .b1, rounds: everything, bank: bank)),
              "dativ · „\(story.title)“ · Endungen")
        // Verstehen (1b): the lesson, then Rollen, then the story, on the bundled items.
        let concepts = KasusConceptBank.bundledUnchecked
        check("hero A1, nothing played, with Verstehen",
              describe(KasusPath.next(profile: nil, level: .a1, rounds: none, bank: bank, concepts: concepts)),
              "dativ · Lektion · Verstehen")
        let lessonRead = played([(lessonRoundID(.dativ), .dativ, .lesson)])
        check("hero A1, lesson read, with Verstehen",
              describe(KasusPath.next(profile: nil, level: .a1, rounds: lessonRead, bank: bank, concepts: concepts)),
              "dativ · Rollen · Who does what?")
        let rolesPlayed = lessonRead + played([(conceptRoundID(.dativ, .roles), .dativ, .roles)])
        check("hero A1, Rollen played, with Verstehen",
              describe(KasusPath.next(profile: nil, level: .a1, rounds: rolesPlayed, bank: bank, concepts: concepts)),
              "dativ · „\(story.title)“ · Lesen")

        lines.append(failures == 0 ? "Service ALL OK" : "Service \(failures) FAILED")
        return lines
    }

    /// The storyID the record check files its rounds under. No real story or unit key, so a kept
    /// run never marks a step done or changes the hub's pick.
    static let debugVerifyStoryID = "debug-verify-record"

    /// `-kasus.debugVerifyRecord 1`: runs `recordRound` on synthetic rounds in the live store and
    /// checks each one against the rules: every round adds its answered items to today's
    /// `grammarExercises` and one `KasusRound`, and only the rounds that say so may move a skill
    /// (two case rounds, two reflexive rounds pooled into `reflexivverben`, a Dativ-Verben round;
    /// never the Blitzrunde or a confusion pair). The
    /// Markieren round is also read back: its asked case, wrong marks and class score.
    /// Afterwards the coach's skills, the rounds and the day's count are put back, unless the
    /// argument is `keep`. Returns printable lines; the caller adds the prefix.
    static func debugVerifyRecord(in context: ModelContext, keep: Bool) -> [String] {
        let profile = LearnerMemoryService.profile(in: context)
        let savedGrammar = profile.grammar
        let dayStart = Calendar.current.startOfDay(for: Date())
        let watched: [GrammarFocus] = [.akkusativ, .dativ, .genitiv, .reflexivverben]

        func grammarExercises() -> Int {
            let day = (try? context.fetch(FetchDescriptor<StudyDay>(
                predicate: #Predicate<StudyDay> { $0.dayStart == dayStart }
            )))?.first
            return day?.grammarExercises ?? 0
        }
        func roundCount() -> Int { (try? context.fetchCount(FetchDescriptor<KasusRound>())) ?? 0 }
        func struggle(_ focus: GrammarFocus) -> Double? { profile.grammar[focus.rawValue]?.struggle }
        func show(_ value: Double?) -> String { value.map { String(format: "%.2f", $0) } ?? "–" }
        func item(_ kasus: GrammarCase, _ genus: Gender, _ right: Bool,
                  slip: Bool = false, tipp: KasusTipp = .none, revealed: Bool = false) -> KasusItemResult {
            KasusItemResult(kasus: kasus, genus: genus, firstTry: right, slip: slip, tipp: tipp, revealed: revealed)
        }
        func round(_ step: KasusRoundStep, _ unit: KasusUnit, _ hint: KasusHintLevel?,
                   _ items: [KasusItemResult], painted: Int? = nil) -> KasusRoundResult {
            KasusRoundResult(storyID: debugVerifyStoryID, unit: unit, step: step, hintLevel: hint,
                             items: items, durationSeconds: 0, paintedCount: painted)
        }
        func topicRound(_ step: KasusRoundStep, _ topic: GrammarTopic, _ items: [KasusItemResult]) -> KasusRoundResult {
            KasusRoundResult(storyID: debugVerifyStoryID, topic: topic, step: step, items: items, durationSeconds: 0)
        }
        // Markieren counts words: 10 Dativ words, 8 marked, 2 other words marked → „6 / 10“.
        let marking = KasusRoundResult(storyID: debugVerifyStoryID, unit: .dativ, step: .find, items: [],
                                       durationSeconds: 0, feedbackMode: .amEnde, markCase: .dativ,
                                       markScore: KasusMarkScore(caseWords: 10, right: 8, wrong: 2))
        // The two rounds that should move a skill push it whichever way it has room to go, so the
        // change always shows: all wrong raises struggle, all right lowers it.
        let datRight = (struggle(.dativ) ?? 0) >= 0.8
        let akkRight = (struggle(.akkusativ) ?? 0) >= 0.8
        let reflexRight = (struggle(.reflexivverben) ?? 0) >= 0.8

        let scenarios: [(name: String, result: KasusRoundResult, moves: Set<GrammarFocus>)] = [
            ("Viel Hilfe · 5 Akk m, all wrong (scaffolded)",
             round(.fill, .akkusativ, .viel, Array(repeating: item(.akkusativ, .der, false), count: 5)), []),
            ("Ohne Hilfe · 2 Dat, both wrong (under 3)",
             round(.fill, .dativ, .ohne, Array(repeating: item(.dativ, .die, false), count: 2)), []),
            ("Genus-Hilfe · 5 Akk f/n/pl, all wrong (the tag gives them away)",
             round(.fill, .akkusativ, .genus, [.die, .das, .plural, .die, .das].map { item(.akkusativ, $0, false) }), []),
            ("Ohne Hilfe · 4 Akk m, Tipp showed the case or answer, all wrong",
             round(.fill, .akkusativ, .ohne, [KasusTipp.kasus, .answer, .kasus, .answer].map {
                 item(.akkusativ, .der, false, tipp: $0)
             }), []),
            ("Ohne Hilfe · 4 Dat gender slips",
             round(.fill, .dativ, .ohne, Array(repeating: item(.dativ, .die, false, slip: true), count: 4)), []),
            ("Ohne Hilfe · 4 Akk f/n/pl, Tipp showed the gender, all wrong (the tag gives them away)",
             round(.fill, .akkusativ, .ohne, [.die, .das, .plural, .die].map {
                 item(.akkusativ, $0, false, tipp: .gender)
             }), []),
            ("Schnellrunde · 6 Nom, all wrong (Nominativ has no skill)",
             round(.quick, .nominativ, nil, Array(repeating: item(.nominativ, .der, false), count: 6)), []),
            ("Schnellrunde · 4 Akk f/n/pl, all wrong (the header names the article)",
             round(.quick, .akkusativ, nil, [.die, .das, .plural, .die].map { item(.akkusativ, $0, false) }), []),
            ("Schnellrunde · 4 Dat gender slips",
             round(.quick, .dativ, nil, Array(repeating: item(.dativ, .die, false, slip: true), count: 4)), []),
            ("Finden · 6 Akk + 6 Dat marked, 5 painted, all wrong (recognition only; 5 answered)",
             round(.find, .dativ, nil, Array(repeating: item(.akkusativ, .der, false), count: 6)
                   + Array(repeating: item(.dativ, .der, false), count: 6), painted: 5), []),
            ("Lernhilfe · 5 Akk m, all wrong (the table shows the answer; never counts)",
             round(.fill, .akkusativ, .lern, Array(repeating: item(.akkusativ, .der, false), count: 5)), []),
            ("Ohne Hilfe · 2 Dat wrong + 4 Dat Lösung zeigen filled (2 answered, under 3)",
             round(.fill, .dativ, .ohne, Array(repeating: item(.dativ, .die, false), count: 2)
                   + Array(repeating: item(.dativ, .die, false, revealed: true), count: 4)), []),
            ("Markieren · Dativ, 10 words: 8 marked + 2 wrong marks (recognition only; 10 answered)",
             marking, []),
            ("Ohne Hilfe · 4 Dat \(datRight ? "right" : "wrong") + 2 Nom → moves Dativ",
             round(.fill, .dativ, .ohne, Array(repeating: item(.dativ, .die, datRight), count: 4)
                   + Array(repeating: item(.nominativ, .die, false), count: 2)), [.dativ]),
            ("Genus-Hilfe · 3 Akk m \(akkRight ? "right" : "wrong") + 3 Akk f → moves Akkusativ (m only, exactly 3)",
             round(.fill, .akkusativ, .genus, Array(repeating: item(.akkusativ, .der, akkRight), count: 3)
                   + Array(repeating: item(.akkusativ, .die, !akkRight), count: 3)), [.akkusativ]),
            ("Akkusativ oder Dativ? · 3 Akk + 2 Dat, all wrong (under 6 pooled)",
             topicRound(.reflexCase, .reflexiv, Array(repeating: item(.akkusativ, .der, false), count: 3)
                        + Array(repeating: item(.dativ, .der, false), count: 2)), []),
            ("Akkusativ oder Dativ? · 4 inline chips wrong (practice only, scaffolded)",
             topicRound(.reflexCase, .reflexiv, (0..<4).map { _ in
                 var row = item(.dativ, .der, false); row.scaffolded = true; return row
             }), []),
            ("Akkusativ oder Dativ? · 4 Akk + 3 Dat \(reflexRight ? "right" : "wrong") → moves Reflexivverben (pooled 7)",
             topicRound(.reflexCase, .reflexiv, Array(repeating: item(.akkusativ, .der, reflexRight), count: 4)
                        + Array(repeating: item(.dativ, .der, reflexRight), count: 3)), [.reflexivverben]),
            ("Die richtige Person · 6 Dat \(reflexRight ? "right" : "wrong") (one case) → moves Reflexivverben",
             topicRound(.reflexPerson, .reflexiv, Array(repeating: item(.dativ, .der, reflexRight), count: 6)), [.reflexivverben]),
            ("Blitzrunde · 8 Dat m wrong (a speed round never counts)",
             round(.blitz, .dativ, nil, Array(repeating: item(.dativ, .der, false), count: 8)), []),
            ("Dativ-Verben · 4 Dat m \(datRight ? "right" : "wrong") + 2 Akk f → moves Dativ",
             round(.dativVerbs, .dativ, nil, Array(repeating: item(.dativ, .der, datRight), count: 4)
                   + Array(repeating: item(.akkusativ, .die, true), count: 2)), [.dativ]),
            ("Verwechslungs-Paar · 10 Dat m wrong (practice, never counts)",
             round(.pair, .dativ, nil, Array(repeating: item(.dativ, .der, false), count: 10)), []),
            ("Finde den Fehler · 4 Dat m found and fixed \(datRight ? "right" : "wrong") → moves Dativ",
             round(.fehler, .dativ, nil, Array(repeating: item(.dativ, .der, datRight), count: 4)), [.dativ]),
            ("Finde den Fehler · 4 Dat m fixed after a missed find (scaffolded, never counts)",
             round(.fehler, .dativ, nil, (0..<4).map { _ in var row = item(.dativ, .der, true); row.scaffolded = true; return row }), []),
            ("Pronomen-Brücke · 8 Akk m wrong (recognition, never counts)",
             round(.bridge, .akkusativ, nil, Array(repeating: item(.akkusativ, .der, false), count: 8)), []),
            ("Die Tabelle · 8 Dat m wrong (a closed set of tiles, never counts)",
             round(.tabelle, .alleFaelle, nil, Array(repeating: item(.dativ, .der, false), count: 8)), []),
        ]

        var lines: [String] = []
        var failures = 0
        var asked = 0
        for (i, scenario) in scenarios.enumerated() {
            let exercisesBefore = grammarExercises(), roundsBefore = roundCount()
            let before: [GrammarFocus: Double] = watched.reduce(into: [:]) { $0[$1] = struggle($1) }

            let moves = recordRound(scenario.result, in: context)
            asked += scenario.result.answeredCount

            let exercisesDelta = grammarExercises() - exercisesBefore
            let roundsDelta = roundCount() - roundsBefore
            var problems: [String] = []
            if exercisesDelta != scenario.result.answeredCount {
                problems.append("grammarExercises +\(exercisesDelta), expected +\(scenario.result.answeredCount)")
            }
            if roundsDelta != 1 { problems.append("KasusRound +\(roundsDelta), expected +1") }
            let called = Set(moves.map(\.focus))
            if called != scenario.moves {
                problems.append("applyDrillResult for [\(called.map(\.rawValue).sorted().joined(separator: ", "))]")
            }
            var skills: [String] = []
            for focus in watched {
                let after = struggle(focus)
                let moved = after != before[focus]
                skills.append("\(focus.rawValue.prefix(3)) \(show(before[focus]))→\(show(after))")
                if moved != scenario.moves.contains(focus) {
                    problems.append("\(focus.rawValue) \(moved ? "moved" : "didn't move")")
                }
            }
            if profile.grammar.keys.contains(GrammarCase.nominativ.rawValue) {
                problems.append("a nominativ skill key exists")
            }
            if scenario.result.markScore != nil {
                let debugID = debugVerifyStoryID
                var newest = FetchDescriptor<KasusRound>(predicate: #Predicate<KasusRound> { $0.storyID == debugID },
                                                         sortBy: [SortDescriptor(\.date, order: .reverse)])
                newest.fetchLimit = 1
                let stored = (try? context.fetch(newest))?.first
                let read = stored.map { "\($0.stepLabel) · \($0.markScore?.scoreLabel ?? "no score") · \($0.wrongCount) wrong" } ?? "not stored"
                skills.append(read)
                if read != "Markieren · Dativ · 6 / 10 · 2 wrong" { problems.append("stored as \(read)") }
            }
            failures += problems.isEmpty ? 0 : 1
            lines.append("#\(i + 1) \(scenario.name)")
            lines.append("   grammarExercises +\(exercisesDelta) · KasusRound +\(roundsDelta) · "
                         + skills.joined(separator: " · ") + " · "
                         + (problems.isEmpty ? "PASS" : "FAIL: " + problems.joined(separator: "; ")))
        }
        lines.append(failures == 0 ? "ALL OK · \(scenarios.count) rounds" : "\(failures) of \(scenarios.count) FAILED")

        if keep {
            lines.append("kept: \(scenarios.count) rounds under \(debugVerifyStoryID), +\(asked) grammarExercises, the skill changes")
        } else {
            profile.grammar = savedGrammar
            let debugID = debugVerifyStoryID
            let rounds = (try? context.fetch(FetchDescriptor<KasusRound>(
                predicate: #Predicate<KasusRound> { $0.storyID == debugID }
            ))) ?? []
            for row in rounds { context.delete(row) }
            if let day = (try? context.fetch(FetchDescriptor<StudyDay>(
                predicate: #Predicate<StudyDay> { $0.dayStart == dayStart }
            )))?.first {
                day.grammarExercises = max(0, day.grammarExercises - asked)
            }
            try? context.save()
            lines.append("restored: coach skills, \(rounds.count) rounds removed, grammarExercises −\(asked)")
        }
        return lines
    }
    #endif
}

// MARK: - Lesson reads

extension KasusService {
    /// The lesson was read through: one `lesson` round per unit (asked 0, answered 0), banking
    /// the reading time and nothing else. Returns false when the unit already has one.
    @discardableResult
    static func recordLessonRead(unit: KasusUnit, seconds: Int, in context: ModelContext) -> Bool {
        recordLessonRead(topicKey: unit.rawValue, seconds: seconds, in: context)
    }

    /// The same for any topic, filed under `concept-<topicKey>-lesson`.
    @discardableResult
    static func recordLessonRead(topicKey: String, seconds: Int, in context: ModelContext) -> Bool {
        let id = KasusRoundStep.lesson.roundID(topicKey: topicKey)
        if progress(in: context).lessonRead(topicKey: topicKey) { return false }
        context.insert(KasusRound(storyID: id, unitRaw: topicKey, stepRaw: KasusRoundStep.lesson.rawValue,
                                  askedCount: 0, firstTryCount: 0, durationSeconds: max(0, seconds),
                                  roundKey: UUID().uuidString))
        if seconds > 0 {
            StudyLogService.recordTime(StudyActivity.grammar(0).timeBucket, seconds: seconds, in: context)
        }
        try? context.save()
        return true
    }
}

// MARK: - The path

extension KasusPath {
    /// `next(shaky:…)` (KasusPath.swift) with the shaky cases read from the coach's profile.
    static func next(profile: LearnerProfile?, level: CEFRLevel, rounds: [KasusRound],
                     bank: KasusStoryBank, concepts: KasusConceptBank? = nil) -> KasusHero {
        next(shaky: LearnerMemoryService.shakyFocuses(profile), level: level, rounds: rounds,
             bank: bank, concepts: concepts)
    }
}
