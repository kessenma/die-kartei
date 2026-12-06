import Foundation
import Testing
@testable import DieKarteiCore

/// The tutor as a scorer (docs/ON_DEVICE_AI.md ▸ 1): the decision rules on a scripted scorer, so
/// they run on the Mac with no model. Passt auch on the Schreiben face, vetted phrase-gap
/// choices, and the probe's items and summary.
@MainActor
@Suite struct TutorScorerTests {

    // MARK: Ranking

    @Test func theBestAndItsLead() {
        let ranking = TutorScorer.rank([-12, -3.5, -9])
        #expect(ranking?.best == 1)
        #expect(ranking.map { abs($0.lead - 5.5) < 1e-9 } == true)
        #expect(ranking?.isClear == true)
        #expect(TutorScorer.rank([-4, -5])?.isClear == false)
        #expect(TutorScorer.rank([]) == nil)
        #expect(TutorScorer.rank([-2])?.lead == 0)
        // A tie goes to the earlier candidate.
        #expect(TutorScorer.rank([-2, -2])?.best == 0)
    }

    @Test func theUserTurnCarriesTheEnglish() {
        #expect(TutorScorer.request(english: "The course starts at nine.") == "Übersetze ins Deutsche: The course starts at nine.")
        #expect(TutorScorer.request(english: "  ") == "Schreibe einen korrekten deutschen Satz.")
        #expect(TutorScorer.request(english: nil) == TutorScorer.neutralRequest)
    }

    // MARK: Passt auch

    private func gapPrompt(trust: ExampleTrust = .trusted, english: String = "The course starts at nine.") -> WriteRecallPrompt {
        WriteRecallPlanner.prompt(
            for: WriteRecallCard(german: "beginnen", english: english, article: nil, wordType: "verb",
                                 example: "Der Kurs soll um neun Uhr beginnen."),
            trust: trust)
    }

    private func revealed(_ typed: String, _ prompt: WriteRecallPrompt) -> (outcome: WriteFaceOutcome, result: WrittenAnswerResult?) {
        WriteFaceRules.revealTyped(typed, prompt: prompt, usedHint: false, slip: .mild)
    }

    @Test func onlyAnotherWordInAScoredSentenceAsks() throws {
        let prompt = gapPrompt()
        #expect(prompt.kind == .sentence)
        let other = try #require(revealed("anfangen", prompt).result)
        #expect(other.verdict == .differentWord)
        #expect(TutorScorer.alsoFitsWord(prompt: prompt, result: other) == "anfangen")
        // Right, or a slip the checker already names: no question for the tutor.
        #expect(TutorScorer.alsoFitsWord(prompt: prompt, result: try #require(revealed("beginnen", prompt).result)) == nil)
        #expect(TutorScorer.alsoFitsWord(prompt: prompt, result: try #require(revealed("beginen", prompt).result)) == nil)
        // An ungeprüft sentence never says wrong anyway; the cue has no sentence; no English, no ask.
        let unchecked = gapPrompt(trust: .ungeprueft)
        #expect(TutorScorer.alsoFitsWord(prompt: unchecked, result: try #require(revealed("anfangen", unchecked).result)) == nil)
        let noEnglish = gapPrompt(english: "")
        #expect(TutorScorer.alsoFitsWord(prompt: noEnglish, result: try #require(revealed("anfangen", noEnglish).result)) == nil)
        let cue = WriteRecallPlanner.prompt(
            for: WriteRecallCard(german: "beginnen", english: "to begin", article: nil, wordType: "verb", example: nil),
            trust: .trusted)
        #expect(TutorScorer.alsoFitsWord(prompt: cue, result: try #require(revealed("anfangen", cue).result)) == nil)
        // Two words or digits: not a word to score.
        #expect(TutorScorer.alsoFitsWord(prompt: prompt, result: try #require(revealed("los gehen", prompt).result)) == nil)
        #expect(TutorScorer.alsoFitsWord(prompt: prompt, result: try #require(revealed("9", prompt).result)) == nil)
    }

    @Test func theSentenceTakesTheWordAndItsCapital() throws {
        let gap = try #require(LueckenPlanner.gap(in: "Beginnen ist schwer.", for: "beginnen"))
        #expect(gap.opensSentence)
        #expect(TutorScorer.sentence(gap, with: "anfangen") == "Anfangen ist schwer.")
        let inner = try #require(gapPrompt().gap)
        #expect(TutorScorer.sentence(inner, with: "anfangen") == "Der Kurs soll um neun Uhr anfangen.")
    }

    @Test func itFitsWithinTheMarginAndOnlyAsARealWord() {
        let close = TutorScorer.alsoFits(word: "anfangen", learnerScore: -10.6, cardScore: -10, isGermanWord: true)
        #expect(close.fits)
        #expect(TutorScorer.alsoFits(word: "anfangen", learnerScore: -8, cardScore: -10, isGermanWord: true).fits)
        #expect(!TutorScorer.alsoFits(word: "anfangen", learnerScore: -11.2, cardScore: -10, isGermanWord: true).fits)
        #expect(!TutorScorer.alsoFits(word: "anfangn", learnerScore: -9, cardScore: -10, isGermanWord: false).fits)
        #expect(!TutorScorer.alsoFits(word: "x", learnerScore: .nan, cardScore: -10, isGermanWord: true).fits)
        #expect(close.readout.contains("anfangen") && close.readout.contains("−10.6"))
    }

    @Test func passtAuchPreselectsNothingAndSaysSo() throws {
        let prompt = gapPrompt()
        let typed = revealed("anfangen", prompt)
        #expect(WriteFaceRules.preselect(typed.outcome, twoButtons: false) == .didntKnow)  // today
        let fits = WriteFaceRules.alsoFits(typed.outcome)
        #expect(fits.alsoFits && fits.suggestion == .yourCall)
        #expect(WriteFaceRules.preselect(fits, twoButtons: false) == nil)
        #expect(WriteFaceRules.preselect(fits, twoButtons: true) == nil)
        // Not offered as a miss to write again (today's "not the card's word" is).
        #expect(WriteFaceRules.offersRewrite(typed.outcome, ink: false))
        #expect(!WriteFaceRules.offersRewrite(fits, ink: false))
        let line = WriteFaceRules.verdictLine(prompt: prompt, result: typed.result, usedHint: false, assisted: false,
                                              alsoFits: fits.alsoFits)
        #expect(line.title == "Passt auch · Also fits")
        #expect(line.detail?.contains("„anfangen“") == true && line.detail?.contains("beginnen") == true)
        #expect(line.cause == .alsoFits && line.good)
        // Without the flag the line is today's.
        let today = WriteFaceRules.verdictLine(prompt: prompt, result: typed.result, usedHint: false, assisted: false)
        #expect(today.title == "Not the card's word")
    }

    @Test func passtAuchNeverTouchesAnythingButAnotherWord() {
        let prompt = gapPrompt()
        for typed in ["beginnen", "beginen", ""] {
            let outcome = revealed(typed, prompt).outcome
            #expect(WriteFaceRules.alsoFits(outcome) == outcome)
        }
        let hinted = WriteFaceRules.revealTyped("anfangen", prompt: prompt, usedHint: true).outcome
        #expect(WriteFaceRules.alsoFits(hinted) == hinted)
    }

    // MARK: Vetted choices

    private func scripted(_ table: [String: Double]) -> ([String]) async throws -> [Double] {
        { words in words.map { table[$0] ?? -30 } }
    }

    @Test func aChoiceCloseToTheKeyIsSwapped() async throws {
        // The wireframe: Erfahrung ___ Git, key mit; „in“ scores close to it and makes way for „unter“.
        let table = ["mit": -8.0, "für": -14, "in": -9.5, "auf": -15, "unter": -18]
        let vetting = try await TutorScorer.vet(key: "mit", pool: ["für", "in", "auf", "unter", "bei"], score: scripted(table))
        #expect(vetting.kept == ["für", "auf", "unter"])
        #expect(vetting.swapped.map(\.word) == ["in"])
        #expect(vetting.complete)
        #expect(vetting.scores.count == 5)
        #expect(vetting.readout.contains("swapped in"))
    }

    @Test func aChoiceThatBeatsTheKeyIsSwappedToo() async throws {
        let table = ["mit": -8.0, "für": -6, "von": -20, "zu": -20, "bei": -20]
        let vetting = try await TutorScorer.vet(key: "mit", pool: ["für", "von", "zu", "bei"], score: scripted(table))
        #expect(vetting.kept == ["von", "zu", "bei"])
        #expect(vetting.swapped.map(\.word) == ["für"])
    }

    @Test func clearChoicesCostOneCall() async throws {
        var calls = 0
        let vetting = try await TutorScorer.vet(key: "mit", pool: ["für", "auf", "unter", "bei"]) { words in
            calls += 1
            return words.map { $0 == "mit" ? -5 : -20 }
        }
        #expect(calls == 1)
        #expect(vetting.kept == ["für", "auf", "unter"])
    }

    @Test func tooFewClearChoicesIsIncomplete() async throws {
        let vetting = try await TutorScorer.vet(key: "mit", pool: ["für", "in", "auf"], score: scripted(["mit": -8, "für": -20, "in": -9, "auf": -9]))
        #expect(!vetting.complete)
        #expect(vetting.kept == ["für"])
        #expect(vetting.readout.contains("too few"))
    }

    @Test func theScoredPoolIsCapped() async throws {
        let pool = (1...30).map { "w\($0)" }
        let vetting = try await TutorScorer.vet(key: "k", pool: pool, maxScored: 12, score: { words in words.map { _ in -1 } })
        #expect(vetting.scores.count == 13)  // the key and twelve
        #expect(!vetting.complete)
    }

    @Test func aDealGivesTodaysQuestionAndAVettedOneDeterministically() async throws {
        let cards = [PhraseGapPlanner.DeckWord(german: "Erfahrung mit Git", wordType: CardKind.phrase)]
        let deals = PhraseGapPlanner.deals(for: cards, isVerb: { _ in false }, seed: 7)
        let deal = try #require(deals[0])
        #expect(deal.gap.answer == "mit")
        // Today's deal is the first three of the pool, exactly as `questions` deals it.
        let today = try #require(PhraseGapPlanner.questions(for: cards, isVerb: { _ in false }, seed: 7)[0])
        #expect(deal.question() == today)
        #expect(Set(today.options) == Set(["mit"] + deal.pool.prefix(3)))

        // The scorer finds the second pool word too close: the fourth takes its place.
        let close = deal.pool[1]
        let scorer = ScriptedTutorScorer { _, sentence in
            sentence == "Erfahrung mit Git" ? -6 : sentence == "Erfahrung \(close) Git" ? -7 : -20
        }
        let english = "experience with Git"
        func vet() async throws -> PhraseGapQuestion {
            let vetting = try await TutorScorer.vet(key: deal.gap.answer, pool: deal.pool) { words in
                try await scorer.scoreCandidates(
                    user: TutorScorer.request(english: english),
                    candidates: words.map { TutorScorer.phrase(tokens: deal.gap.tokens, hiddenIndex: deal.gap.index,
                                                               answer: deal.gap.answer, with: $0) },
                    model: .gemma4_E2B_german)
            }
            #expect(vetting.complete)
            return deal.question(distractors: vetting.kept)
        }
        let first = try await vet()
        #expect(!first.options.contains(close))
        #expect(Set(first.options) == Set(["mit", deal.pool[0], deal.pool[2], deal.pool[3]]))
        #expect(try await vet() == first)  // same seed, same scores, same deal
        #expect(scorer.calls.first?.user == "Übersetze ins Deutsche: experience with Git")
    }

    @Test func thePhraseTakesTheCandidateWithItsCapitalAndPunctuation() {
        #expect(TutorScorer.phrase(tokens: ["Mit", "freundlichen", "Grüßen."], hiddenIndex: 0, answer: "Mit", with: "von")
                == "Von freundlichen Grüßen.")
        #expect(TutorScorer.phrase(tokens: ["sich", "freuen", "auf."], hiddenIndex: 2, answer: "auf", with: "über")
                == "sich freuen über.")
    }

    @Test func aFailingScorerThrows() async {
        let scorer = ScriptedTutorScorer { _, _ in 0 }
        scorer.failure = .busy
        await #expect(throws: TutorScoringError.busy) {
            _ = try await scorer.scoreCandidates(user: "x", candidates: ["a"], model: .gemma4_E2B_german)
        }
    }

    // MARK: The probe

    private var resources: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("german-ai-flashcards/Resources")
    }

    private func bundledItems() throws -> [ScorerProbeItem] {
        ScorerProbe.items(
            gapChoice: try Data(contentsOf: resources.appendingPathComponent("gap_choice_items.json")),
            placement: try Data(contentsOf: resources.appendingPathComponent("placement_grammar.json")),
            exercises: try Data(contentsOf: resources.appendingPathComponent("grammar_exercises.json")))
    }

    @Test func theProbeHasThePythonProbesItems() throws {
        let items = try bundledItems()
        #expect(items.count == 331)  // as scorer_probe.py: 229 reflexive, 54 placement, 48 exercises
        #expect(items.filter { $0.set.hasPrefix("reflexiv/") }.count == 229)
        #expect(items.filter { $0.set.hasPrefix("placement/") }.count == 54)
        #expect(items.filter { $0.set.hasPrefix("uebung/") }.count == 48)
        let first = try #require(items.first)
        #expect(first.id == "rx-h-case-waschen-1sg-haende")
        #expect(first.filled("mir") == "Ich wasche mir die Hände.")
        let wechsel = try #require(items.first { $0.id == "praep-wechsel-011" })
        #expect(wechsel.answer == "die")
        #expect(wechsel.english.contains("garage"))
        // The cloze texts: the other gaps filled with their keys, no English.
        let cloze = try #require(items.first { $0.set == "placement/cloze" })
        #expect(cloze.english.isEmpty && !cloze.before.contains("{") && !cloze.after.contains("{"))
    }

    @Test func aGapThatOpensTheSentenceIsCapitalised() {
        let item = ScorerProbeItem(id: "x", set: "s", before: "", after: " wasche mir die Hände.",
                                   options: ["ich", "du"], answer: "ich", english: "")
        #expect(item.filled("ich") == "Ich wasche mir die Hände.")
        #expect(item.marked("ich") == "[ich] wasche mir die Hände.")
    }

    @Test func aRunScoresEveryOptionAndSummarises() async throws {
        let items = Array(try bundledItems().prefix(6))
        // A scripted tutor that always likes the key, by 4 nats.
        let keys = Dictionary(items.map { ($0.filled($0.answer), true) }, uniquingKeysWith: { a, _ in a })
        let scorer = ScriptedTutorScorer { _, sentence in keys[sentence] == true ? -5 : -9 }
        var rows: [ScorerProbeRow] = []
        for item in items {
            rows.append(try await ScorerProbe.run(item, scorer: scorer, model: .gemma4_E2B_german))
        }
        #expect(rows.allSatisfy { $0.right && $0.margin == 4 && $0.key_margin == 4 })
        #expect(scorer.calls.first?.user == "Übersetze ins Deutsche: I wash my hands.")
        #expect(scorer.calls.first?.candidates.count == items.first?.options.count)
        let summary = ScorerProbe.summary(rows, label: "scripted")
        #expect(summary.contains("overall: 6/6 = 100.0%"))
        #expect(summary.contains("τ=3.0: answers 6/6, wrong 0"))
        // The rows encode with the Python probe's field names.
        let json = String(decoding: try JSONEncoder().encode(rows[0]), as: UTF8.self)
        #expect(json.contains("\"key_margin\"") && json.contains("\"pick\""))
    }
}
