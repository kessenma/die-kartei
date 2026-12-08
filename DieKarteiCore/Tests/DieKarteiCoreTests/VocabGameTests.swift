import Foundation
import Testing
@testable import DieKarteiCore

/// Popper and Runner (docs/SPRECHSPIELE.md ▸ A): the German speech matcher with and without the
/// article toggle, the transcript watermark, the score tracker, and both engines under a seed.
@MainActor
@Suite struct VocabGameTests {

    static func word(_ german: String, _ english: String = "x", article: String? = nil,
                     picture: Bool = false) -> GameWord {
        GameWord(german: german, english: english, article: article,
                 imageFileName: picture ? "\(german).png" : nil,
                 imageDeckID: picture ? UUID() : nil)!
    }

    static let nouns: [(String, String, String)] = [
        ("Apfel", "apple", "der"), ("Hund", "dog", "der"), ("Katze", "cat", "die"),
        ("Fenster", "window", "das"), ("Mädchen", "girl", "das"), ("Straße", "street", "die"),
        ("Tisch", "table", "der"), ("Blume", "flower", "die"),
    ]

    static func items(article: Bool = false) -> [VocabGameItem] {
        nouns.map { VocabGameItem(word($0.0, $0.1, article: $0.2), requiresArticle: article) }
    }

    static func target(_ german: String, article: String? = nil, requires: Bool = false) -> VocabSpeechMatcher.Target {
        VocabSpeechMatcher.target(german: german, article: article, requiresArticle: requires)
    }

    // MARK: - Matcher

    @Test func normalizationKeepsUmlautsFoldsEszettAndAccents() {
        #expect(VocabSpeechMatcher.normalize("Straße") == "strasse")
        #expect(VocabSpeechMatcher.normalize("ÄPFEL!") == "äpfel")
        #expect(VocabSpeechMatcher.normalize("  Café, bitte.") == "cafe bitte")
        #expect(VocabSpeechMatcher.normalize("E-Mail") == "e mail")
    }

    @Test func articleToggleOffAcceptsTheBareNounAndAnyArticle() {
        let apfel = Self.target("Apfel", article: "der")
        #expect(VocabSpeechMatcher.match("Apfel", apfel) == .exact)
        #expect(VocabSpeechMatcher.match("der Apfel", apfel) == .exact)
        #expect(VocabSpeechMatcher.match("die Apfel", apfel) == .exact)
        #expect(VocabSpeechMatcher.match("Birne", apfel) == .none)
    }

    @Test func articleToggleOnWantsTheRightArticleRightBefore() {
        let apfel = Self.target("Apfel", article: "der", requires: true)
        #expect(VocabSpeechMatcher.match("Apfel", apfel) == .none)
        #expect(VocabSpeechMatcher.match("die Apfel", apfel) == .none)
        #expect(VocabSpeechMatcher.match("das ist der Apfel", apfel) == .exact)
        // The noun may be fuzzy, the article never.
        #expect(VocabSpeechMatcher.match("der Apfl", apfel) == .fuzzy)
        #expect(VocabSpeechMatcher.match("den Apfel", apfel) == .none)
        // A word without a known article doesn't ask for one.
        #expect(VocabSpeechMatcher.match("laufen", Self.target("laufen", requires: true)) == .exact)
    }

    @Test func aGermanSideWithItsOwnArticleIsSplit() {
        let target = Self.target("die Katze")
        #expect(target.tokens == ["katze"])
        #expect(target.article == "die")
        #expect(VocabSpeechMatcher.match("Katze", target) == .exact)
    }

    @Test func umlautIsNeverItsBaseLetterButEszettIsSS() {
        let maedchen = Self.target("Mädchen")
        #expect(VocabSpeechMatcher.match("Madchen", maedchen) == .none)
        #expect(VocabSpeechMatcher.match("Mätchen", maedchen) == .fuzzy)
        #expect(VocabSpeechMatcher.match("Äpfel", Self.target("Apfel")) == .none)
        #expect(VocabSpeechMatcher.match("Strasse", Self.target("Straße")) == .exact)
    }

    @Test func fuzzyIsScaledByLength() {
        #expect(VocabSpeechMatcher.allowedEdits(3) == 0)
        #expect(VocabSpeechMatcher.allowedEdits(4) == 1)
        #expect(VocabSpeechMatcher.allowedEdits(7) == 2)
        #expect(VocabSpeechMatcher.match("Tor", Self.target("Tür")) == .none)
        #expect(VocabSpeechMatcher.match("Hunt", Self.target("Hund")) == .fuzzy)
        #expect(VocabSpeechMatcher.match("Hundt", Self.target("Hund")) == .fuzzy)
        #expect(VocabSpeechMatcher.match("Hu", Self.target("Hund")) == .none)
        #expect(VocabSpeechMatcher.match("Fensta", Self.target("Fenster")) == .fuzzy)
        #expect(VocabSpeechMatcher.match("Fen", Self.target("Fenster")) == .none)
    }

    @Test func anExactHitBeatsFuzzyLookAlikes() {
        let targets = [Self.target("Hund"), Self.target("Mund")]
        #expect(VocabSpeechMatcher.heard(in: "Hund", among: targets) == [0])
        #expect(VocabSpeechMatcher.heard(in: "Hunt", among: targets) == [0])
        #expect(VocabSpeechMatcher.heard(in: "Katze", among: targets).isEmpty)
    }

    @Test func theWatermarkUsesAWordOnce() {
        var cursor = VocabTranscriptCursor()
        #expect(cursor.takeUnconsumed("Apfel") == "apfel")
        cursor.consumeSeen()
        #expect(cursor.takeUnconsumed("Apfel") == "")
        #expect(cursor.takeUnconsumed("Apfel Hund") == "hund")
        // Unmatched words said before a pause are spent too.
        cursor.consumePending()
        #expect(cursor.takeUnconsumed("Apfel Hund") == "")
        // The recognizer revised to fewer words: a new utterance, counted from zero.
        #expect(cursor.takeUnconsumed("Baum") == "baum")
        cursor.reset()
        #expect(cursor.takeUnconsumed("Katze") == "katze")
    }

    // MARK: - Score

    @Test func streakMultiplierAndUniqueBonus() {
        var tracker = VocabGameScoreTracker()
        #expect(tracker.recordCorrectAnswer(key: "a").pointsAwarded == 30)
        #expect(tracker.recordCorrectAnswer(key: "a").pointsAwarded == 10)      // repeat, 1×
        #expect(tracker.recordCorrectAnswer(key: "b").pointsAwarded == 60)      // streak 3: 2×
        tracker.resetStreak()
        #expect(tracker.recordCorrectAnswer(key: "c").pointsAwarded == 30)
        #expect(tracker.bestStreak == 3)
        #expect(tracker.uniqueWordCount == 3)
        #expect(VocabGameScoreTracker.multiplier(forStreak: 6) == 3)
        #expect(VocabGameScoreTracker.multiplier(forStreak: 10) == 4)
    }

    // MARK: - Popper

    @Test func popperIsDeterministicUnderASeed() {
        var a = VocabPopperEngine(deck: Self.items(), mode: .speak, seed: 7)
        var b = VocabPopperEngine(deck: Self.items(), mode: .speak, seed: 7)
        for _ in 0..<300 {
            a.step(milliseconds: 16)
            b.step(milliseconds: 16)
        }
        #expect(a.state.targets == b.state.targets)
        #expect(!a.state.targets.isEmpty)
        var c = VocabPopperEngine(deck: Self.items(), mode: .speak, seed: 8)
        for _ in 0..<300 { c.step(milliseconds: 16) }
        #expect(c.state.targets != a.state.targets)
    }

    @Test func popperSpeakPopsTheSaidWordOnce() {
        var engine = VocabPopperEngine(deck: Self.items(), mode: .speak, seed: 3)
        engine.step(milliseconds: 16)
        let flying = engine.state.targets.filter(\.isInteractive)
        #expect(!flying.isEmpty)
        let word = flying[0].item.word.german
        let event = engine.processTranscript(word)
        #expect(event?.poppedWords.count == 1)
        #expect(engine.state.score == 30)
        // The same transcript again pops nothing more.
        let again = engine.processTranscript(word)
        #expect(again == nil)
        #expect(engine.outcomes.clearedCount == 1)
    }

    @Test func popperTapLosesLivesAndEndsTheRound() {
        var engine = VocabPopperEngine(deck: Self.items(), mode: .tap, seed: 5)
        #expect(engine.state.currentTarget != nil)
        #expect(engine.state.targets.count == VocabPopperEngine.maxWaveStickers)
        var safety = 0
        while engine.state.phase == .playing, safety < 50 {
            safety += 1
            let wanted = engine.state.currentTarget?.key
            if let wrong = engine.state.targets.first(where: { $0.isInteractive && $0.item.key != wanted }) {
                _ = engine.tap(targetID: wrong.id)
            }
            for _ in 0..<40 { engine.step(milliseconds: 16) }
        }
        #expect(engine.state.phase == .finished)
        #expect(engine.state.endReason == .outOfLives)
        #expect(engine.state.lives == 0)
    }

    @Test func popperTapScoresTheRightSticker() {
        var engine = VocabPopperEngine(deck: Self.items(), mode: .tap, seed: 5)
        let wanted = engine.state.currentTarget!.key
        let sticker = engine.state.targets.first { $0.item.key == wanted }!
        let outcome = engine.tap(targetID: sticker.id)
        #expect(outcome?.isCorrect == true)
        #expect(engine.state.score == 30)
        #expect(engine.state.lives == 3)
        // A second tap on the same wave does nothing.
        let second = engine.tap(targetID: sticker.id)
        #expect(second == nil)
    }

    @Test func popperRoundEndsWhenTimeRunsOut() {
        var engine = VocabPopperEngine(deck: Self.items(), mode: .speak, duration: .s30, seed: 9)
        var finished = false
        for _ in 0..<400 where !finished {
            finished = engine.step(milliseconds: 100).didFinishRound
        }
        #expect(finished)
        #expect(engine.state.endReason == .timeExpired)
        #expect(engine.state.remainingMilliseconds == 0)
        // Speak never costs lives; stickers that fell away count as missed words.
        #expect(engine.state.lives == 3)
        #expect(!engine.outcomes.missed.isEmpty)
    }

    @Test func calmPopperDoesNotSpinOrBurst() {
        var engine = VocabPopperEngine(deck: Self.items(), mode: .tap, calm: true, seed: 5)
        #expect(engine.state.targets.allSatisfy { $0.angularVelocityDegrees == 0 && $0.rotationDegrees == 0 })
        let wanted = engine.state.currentTarget!.key
        let sticker = engine.state.targets.first { $0.item.key == wanted }!
        _ = engine.tap(targetID: sticker.id)
        #expect(engine.state.particles.isEmpty)
        #expect(engine.state.banners.count == 1)
    }

    // MARK: - Runner

    @Test func runnerIsDeterministicUnderASeed() {
        var a = VocabRunnerEngine(deck: Self.items(), mode: .speak, seed: 11)
        var b = VocabRunnerEngine(deck: Self.items(), mode: .speak, seed: 11)
        for _ in 0..<200 {
            a.step(milliseconds: 16)
            b.step(milliseconds: 16)
        }
        #expect(a.state.obstacles == b.state.obstacles)
        #expect(a.state.trackDistance == b.state.trackDistance)
    }

    @Test func runnerSpeakClearsTheNextStickerAndBreaksItOnTheThirdBump() {
        var engine = VocabRunnerEngine(deck: Self.items(), mode: .speak, seed: 2)
        // Let the first sticker reach the matchable window.
        while (engine.currentTargetObstacle?.x ?? 2) > 1.0 { engine.step(milliseconds: 16) }
        let first = engine.currentTargetObstacle!
        let event = engine.processTranscript(first.item.word.german)
        #expect(event?.matchedWord == first.item.display)
        #expect(engine.state.score == 30)

        // The next one: say nothing; three bumps break it for no points.
        let next = engine.currentTargetObstacle!
        var bumps = 0
        var missed: String?
        for _ in 0..<3000 where missed == nil {
            let events = engine.step(milliseconds: 16)
            if events.didCollide { bumps += 1 }
            missed = events.missedWord
        }
        #expect(bumps == 3)
        #expect(missed == next.item.display)
        #expect(engine.state.lives == 3)
        #expect(engine.outcomes.missed[next.item.word.id] != nil)
    }

    @Test func runnerTapChoicesAndLives() {
        var engine = VocabRunnerEngine(deck: Self.items(), mode: .tap, seed: 4)
        let target = engine.currentTargetObstacle!.item
        #expect(engine.state.choices.count == VocabRunnerEngine.choiceButtonCount)
        #expect(engine.state.choices.contains(target))
        let wrong = engine.state.choices.first { $0.key != target.key }!
        let outcome = engine.selectChoice(wrong.key)
        #expect(outcome?.isCorrect == false)
        #expect(engine.state.lives == 2)
        let nowTarget = engine.currentTargetObstacle!.item
        let right = engine.selectChoice(nowTarget.key)
        #expect(right?.isCorrect == true)
        #expect(engine.state.score == 30)
    }

    @Test func runnerTapWithTheArticleOffersAWrongArticleTwin() {
        let engine = VocabRunnerEngine(deck: Self.items(article: true), mode: .tap, seed: 4)
        let target = engine.currentTargetObstacle!.item
        let twins = engine.state.choices.filter { $0.word.id == target.word.id && $0.key != target.key }
        #expect(twins.count == 1)
        #expect(twins[0].display != target.display)
        #expect(target.display.hasPrefix(target.word.article!))
    }

    @Test func runnerEndsAfterSixtySeconds() {
        var engine = VocabRunnerEngine(deck: Self.items(), mode: .speak, seed: 1)
        var finished = false
        for _ in 0..<700 where !finished {
            finished = engine.step(milliseconds: 100).didFinishRound
        }
        #expect(finished)
        #expect(engine.state.endReason == .timeExpired)
    }

    // MARK: - Rounds and the play model

    @Test func roundWordsPutPicturedCardsFirst() {
        let words = ["Wolke", "Sonne", "Regen", "Abend", "Garten", "Lampe"].enumerated().map { Self.word($1, picture: $0 >= 4) }
        let requirements = VocabGameRules.requirements(mode: .tap, picturesOnly: false)
        let fit = GameWordFitter.fit(words, to: requirements)
        let round = VocabGameRules.roundWords(from: fit, requirements: requirements, seed: 1)!
        #expect(round.prefix(2).allSatisfy { $0.imageFileName != nil })
        let only = VocabGameRules.requirements(mode: .speak, picturesOnly: true)
        #expect(GameWordFitter.fit(words, to: only).usable.count == 2)
        #expect(!GameWordFitter.fit(words, to: only).isEnough)
        #expect(GameSources.subtitle(for: fit, requirements: requirements) == "6 Wörter · 2 mit Bild")
    }

    @Test func listeningSpotsSegmentsAndPauses() {
        var listening = VocabGameListening()
        #expect(listening.update(segment: 1, transcript: "Apfel", seconds: 0.016) == .newSegment("Apfel"))
        #expect(listening.update(segment: 1, transcript: "Apfel Hund", seconds: 0.016) == .transcript("Apfel Hund"))
        #expect(listening.update(segment: 1, transcript: "Apfel Hund", seconds: 0.5) == .none)
        #expect(listening.update(segment: 1, transcript: "Apfel Hund", seconds: 0.5) == .pause)
        #expect(listening.update(segment: 1, transcript: "Apfel Hund", seconds: 2) == .none)
    }

    @Test func aCannedSpeakRoundPlaysToTheEnd() async {
        var logged: SpieleRoundResult?
        let session = VocabGameSession(kind: .popper, words: Self.items().map(\.word), topic: "Test",
                                       options: VocabGameOptions(mode: .speak, duration: .s30), seed: 21)
        let model = VocabGamePlayModel(session: session, ear: CannedVocabGameEar(.auto(every: 1.0)),
                                       voice: nil) { logged = $0 }
        await model.prepare(countdown: 0)
        model.fastForward(31)
        #expect(model.phase == .finished)
        #expect(model.score > 0)
        #expect((logged?.solved ?? 0) > 0)
        #expect(logged?.kind == .popper)
        #expect(logged?.cleanWins.isEmpty == true)
    }

    @Test func aRefusedMicrophoneFallsBackToTap() async {
        let session = VocabGameSession(kind: .runner, words: Self.items().map(\.word), topic: "Test",
                                       options: VocabGameOptions(mode: .speak), seed: 21)
        let model = VocabGamePlayModel(session: session, ear: CannedVocabGameEar(.denied), voice: nil) { _ in }
        await model.prepare(countdown: 0)
        #expect(model.mode == .tap)
        #expect(model.fallbackMessage == VocabGameCopy.micDenied)
        #expect(model.runner?.state.choices.count == 4)
    }
}
