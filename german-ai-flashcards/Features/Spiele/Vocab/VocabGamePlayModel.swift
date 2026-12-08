//
//  VocabGamePlayModel.swift
//  german-ai-flashcards
//
//  One Popper or Runner round in play, for both apps' play screens: the engine, the ear, the
//  countdown, the read-aloud voice, the „Gehört“ line, and the result when the round ends. The
//  screen only draws `popper` / `runner` and calls `advance(seconds:)` every frame, `tap` and
//  `choose`. Shared with the Android app (DieKarteiCore), so a round runs the same on both.
//

import Foundation
import Observation
#if os(Android)
import SkipFuse   // Android: @Observable through Skip's registrar, so Compose sees the changes
#endif

@MainActor
@Observable
final class VocabGamePlayModel {
    enum Phase: Equatable {
        /// „3 · 2 · 1“ before the round; the microphone starts meanwhile.
        case countdown(Double)
        case playing
        case finished
    }

    let session: VocabGameSession
    private(set) var phase = Phase.countdown(3)
    /// The mode actually played: Speak falls back to Tap when the microphone can't be used.
    private(set) var mode: VocabGameMode
    private(set) var popper: VocabPopperEngine?
    private(set) var runner: VocabRunnerEngine?
    /// Why Speak became Tap, shown over the round.
    private(set) var fallbackMessage: String?
    /// „Gehört: Apfel“, briefly, after a word was heard and counted.
    private(set) var heardLine: String?
    /// What the recognizer hears right now (small, under the arena), so a miss can be understood.
    private(set) var liveTranscript = ""
    /// A wrong tap, for a short shake/flash.
    private(set) var wrongFlash = 0
    private(set) var result: SpieleRoundResult?
    /// The best score before this round (per game and mode).
    private(set) var previousBest = 0

    @ObservationIgnored private let items: [VocabGameItem]
    @ObservationIgnored private var ear: (any VocabGameEar)?
    @ObservationIgnored private let voice: (any SpeechPlayer)?
    @ObservationIgnored private var listening = VocabGameListening()
    @ObservationIgnored private var heardSeconds = 0.0
    @ObservationIgnored private var playedSeconds = 0.0
    @ObservationIgnored private var started = false
    @ObservationIgnored private let onFinish: (SpieleRoundResult) -> Void
    /// DEBUG: taps the right answer by itself (screenshots, the emulator).
    @ObservationIgnored var autoplay = false
    @ObservationIgnored private var autoplayClock = 0.0

    init(session: VocabGameSession, ear: (any VocabGameEar)?, voice: (any SpeechPlayer)?,
         onFinish: @escaping (SpieleRoundResult) -> Void) {
        self.session = session
        self.items = session.items()
        self.ear = ear
        self.voice = voice
        self.onFinish = onFinish
        mode = session.options.mode
    }

    var isCalm: Bool { session.options.calm }

    // MARK: - Starting

    /// Starts the microphone (Speak) and builds the engine. Call once, from the screen's task.
    func prepare(countdown: Double = 3) async {
        guard !started else { return }
        started = true
        if mode == .speak {
            if let ear {
                await ear.start(hints: Array(Set(items.flatMap(\.hintPhrases))).sorted())
                if ear.micState.isBlocked {
                    fallbackMessage = ear.message ?? VocabGameCopy.micUnavailable
                    ear.stop()
                    self.ear = nil
                    mode = .tap
                }
            } else {
                fallbackMessage = VocabGameCopy.micUnavailable
                mode = .tap
            }
        }
        if let canned = ear as? CannedVocabGameEar {
            canned.nextWord = { [weak self] in self?.wordToSay }
        }
        previousBest = Self.best(session.kind, mode)
        buildEngine()
        phase = countdown > 0 ? .countdown(countdown) : .playing
        if countdown <= 0 { roundStarted() }
    }

    private func buildEngine() {
        let options = session.options
        switch session.kind {
        case .runner:
            runner = VocabRunnerEngine(deck: items, mode: mode, calm: options.calm,
                                       highScore: previousBest, seed: session.seed)
        default:
            popper = VocabPopperEngine(deck: items, mode: mode, duration: options.duration,
                                       difficulty: options.difficulty, calm: options.calm,
                                       highScore: previousBest, seed: session.seed)
        }
    }

    private func roundStarted() {
        if mode == .tap, session.kind == .popper { readPrompt() }
    }

    // MARK: - The frame

    /// Moves the round on by `seconds` (the screen's frame time).
    func advance(seconds: Double) {
        switch phase {
        case .countdown(let left):
            let next = left - seconds
            if next <= 0 {
                phase = .playing
                roundStarted()
            } else {
                phase = .countdown(next)
            }
            return
        case .finished:
            return
        case .playing:
            break
        }

        let milliseconds = max(1, Int((seconds * 1000).rounded()))
        playedSeconds += seconds
        if heardLine != nil {
            heardSeconds += seconds
            if heardSeconds > 1.4 { heardLine = nil }
        }

        if var engine = popper {
            let events = engine.step(milliseconds: milliseconds)
            popper = engine
            if events.didStartNewWave { readPrompt() }
            if events.didFinishRound { finish(); return }
        }
        if var engine = runner {
            let events = engine.step(milliseconds: milliseconds)
            runner = engine
            if events.didFinishRound { finish(); return }
        }

        listen(seconds: seconds)
        if autoplay { autoplayTick(seconds) }
    }

    private func listen(seconds: Double) {
        guard mode == .speak, let ear else { return }
        ear.tick(seconds: seconds)
        liveTranscript = ear.transcript
        switch listening.update(segment: ear.segment, transcript: ear.transcript, seconds: seconds) {
        case .none:
            break
        case .newSegment(let text):
            popper?.resetTranscript()
            runner?.resetTranscript()
            if !text.isEmpty { match(text) }
        case .transcript(let text):
            match(text)
        case .pause:
            popper?.consumePendingTranscript()
            runner?.consumePendingTranscript()
        }
    }

    private func match(_ text: String) {
        if var engine = popper {
            let event = engine.processTranscript(text)
            popper = engine
            if let event { showHeard(event.poppedWords) }
        }
        if var engine = runner {
            let event = engine.processTranscript(text)
            runner = engine
            if let event { showHeard([event.matchedWord]) }
        }
    }

    private func showHeard(_ words: [String]) {
        heardLine = "Gehört: " + words.joined(separator: ", ")
        heardSeconds = 0
    }

    // MARK: - Taps

    /// Tap mode, Popper: a sticker was tapped.
    func tap(targetID: Int) {
        guard phase == .playing, var engine = popper else { return }
        let outcome = engine.tap(targetID: targetID)
        popper = engine
        guard let outcome else { return }
        if !outcome.isCorrect { wrongFlash += 1 }
        if outcome.didFinishRound { finish() }
    }

    /// Tap mode, Runner: a word button was tapped.
    func choose(_ key: String) {
        guard phase == .playing, var engine = runner else { return }
        let outcome = engine.selectChoice(key)
        runner = engine
        guard let outcome else { return }
        if outcome.isCorrect {
            if session.options.readAloud { voice?.speak(outcome.correctItem.display, slow: false, onWord: { _ in }, onFinish: {}) }
        } else {
            wrongFlash += 1
        }
        if outcome.didFinishRound { finish() }
    }

    /// Popper Tap: read the asked-for word aloud (Gallery's „listen and tap“).
    func readPrompt() {
        guard session.options.readAloud, let word = popper?.state.currentTarget?.display else { return }
        voice?.speak(word, slow: false, onWord: { _ in }, onFinish: {})
    }

    // MARK: - Ending

    /// Ends the round now (the learner left): what was played still counts.
    func stop() {
        guard phase != .finished else { return }
        finish()
    }

    private func finish() {
        guard phase != .finished else { return }
        phase = .finished
        ear?.stop()
        voice?.stop()
        let outcomes = popper?.outcomes ?? runner?.outcomes ?? VocabGameOutcomes()
        let roundSeconds = Double(session.kind == .runner ? VocabRunnerEngine.roundMilliseconds / 1000
                                                          : session.options.duration.rawValue)
        let result = outcomes.result(session, durationSeconds: Int(min(playedSeconds, roundSeconds).rounded()))
        self.result = result
        if score > previousBest { Self.setBest(score, session.kind, mode) }
        onFinish(result)
    }

    // MARK: - Reading the round

    var score: Int { popper?.state.score ?? runner?.state.score ?? 0 }
    var streakMultiplier: Int { popper?.state.streakMultiplier ?? runner?.state.streakMultiplier ?? 1 }
    var lives: Int { popper?.state.lives ?? runner?.state.lives ?? 0 }
    var remainingSeconds: Int {
        let ms = popper?.state.remainingMilliseconds ?? runner?.state.remainingMilliseconds ?? 0
        return Int((Double(ms) / 1000).rounded(.up))
    }
    var uniqueWords: Int { popper?.state.uniqueWordCount ?? runner?.state.uniqueWordCount ?? 0 }
    var bestStreak: Int { popper?.state.bestStreak ?? runner?.state.bestStreak ?? 0 }
    var endReason: VocabGameEndReason { popper?.state.endReason ?? runner?.state.endReason ?? .timeExpired }
    var isNewBest: Bool { phase == .finished && score > previousBest && previousBest > 0 }

    /// The word the game most needs said (canned ears; autoplay).
    var wordToSay: String? {
        if let runner {
            // Once the sticker is well on screen, as a person would see it coming.
            guard let next = runner.currentTargetObstacle, next.x < 0.7 else { return nil }
            return next.item.display
        }
        guard let popper else { return nil }
        // The flying sticker nearest the bottom of the screen: the one about to get away.
        return popper.state.targets.filter(\.isInteractive).max { $0.y < $1.y }?.item.display
    }

    // MARK: - Best scores (per game and mode, through the shared settings store)

    static func bestKey(_ kind: SpielKind, _ mode: VocabGameMode) -> String {
        "spiele.\(kind.rawValue).best.\(mode.rawValue)"
    }

    static func best(_ kind: SpielKind, _ mode: VocabGameMode) -> Int {
        SharedDefaults.store.integer(forKey: bestKey(kind, mode))
    }

    static func setBest(_ score: Int, _ kind: SpielKind, _ mode: VocabGameMode) {
        SharedDefaults.store.set(score, forKey: bestKey(kind, mode))
    }

    // MARK: - Autoplay (DEBUG screenshots and the emulator)

    private func autoplayTick(_ seconds: Double) {
        guard mode == .tap else { return }
        autoplayClock += seconds
        guard autoplayClock >= 1.2 else { return }
        if let popper, let wanted = popper.state.currentTarget,
           let sticker = popper.state.targets.first(where: { $0.isInteractive && $0.item.key == wanted.key }),
           sticker.y < 0.6 {
            autoplayClock = 0
            tap(targetID: sticker.id)
        } else if let runner, let obstacle = runner.currentTargetObstacle, obstacle.x < 0.75 {
            autoplayClock = 0
            choose(obstacle.item.key)
        }
    }

    /// Plays `seconds` of the round at once in frames of `frame` (tests; the debug end screen).
    func fastForward(_ seconds: Double, frame: Double = 1.0 / 30) {
        var left = seconds
        while left > 0, phase != .finished {
            advance(seconds: min(frame, left))
            left -= frame
        }
    }
}
