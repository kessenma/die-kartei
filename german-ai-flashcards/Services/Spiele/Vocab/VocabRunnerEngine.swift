//
//  VocabRunnerEngine.swift
//  german-ai-flashcards
//
//  Ported from Google AI Edge Gallery (https://github.com/google-ai-edge/gallery),
//  XrLanguageTeacherVocabRunnerEngine.kt, Copyright 2026 Google LLC, Licensed under the Apache
//  License, Version 2.0; modified for Die Kartei.
//
//  Runner: the runner keeps running while picture stickers scroll toward it. Speak: say the next
//  sticker's word to clear it; a bump knocks the track back so the word can be tried again, and
//  the third bump breaks the sticker for no points. Tap: four word buttons under the track; a wrong
//  tap, or a sticker reaching the runner, costs one of three lives. Rounds last 60 s. Pure and
//  deterministic (seeded, `step(milliseconds:)`), shared by both apps.
//
//  Changes from Gallery: German matching with the article toggle (Tap's choices then carry the
//  article, with the same noun under a wrong article as one distractor), recorded outcomes, a
//  calm pace for Reduce Motion, and the runner's pose in points rather than dp.
//

import Foundation

nonisolated struct VocabRunnerObstacle: Identifiable, Equatable, Sendable {
    let id: Int
    let item: VocabGameItem
    /// Track position: the runner stands at `VocabRunnerEngine.runnerX`, 1 is the right edge.
    var x: Float
    var bumpCount = 0
    /// nil while in the way; the pop (or break) out of the path, 0…1.
    var clearProgress: Float?
    /// Broke after the third bump (Speak) or on a miss (Tap), for no points.
    var didBreak = false

    var isClearing: Bool { clearProgress != nil }
}

nonisolated struct VocabRunnerState: Sendable {
    var phase: VocabGamePhase = .playing
    var endReason: VocabGameEndReason = .timeExpired
    var remainingMilliseconds = VocabRunnerEngine.roundMilliseconds
    var score = 0
    var highScore = 0
    var isNewHighScore = false
    var lives = VocabRunnerEngine.initialLives
    var maxLives = VocabRunnerEngine.initialLives
    var correctCount = 0
    var uniqueWordCount = 0
    var streak = 0
    var bestStreak = 0
    var streakMultiplier = 1
    var scrollSpeed = VocabRunnerEngine.initialScrollSpeed
    /// Distance run so far, for the track's dashes and the runner's stride.
    var trackDistance: Float = 0
    /// The runner's recoil (negative, track units) while the track knocks back after a bump.
    var recoilOffset: Float = 0
    var isStumbled = false
    var obstacles: [VocabRunnerObstacle] = []
    /// Tap: the four word buttons under the track.
    var choices: [VocabGameItem] = []
}

nonisolated struct VocabRunnerStepEvents: Equatable, Sendable {
    var didCollide = false
    /// The word of a sticker that broke this frame.
    var missedWord: String?
    var didFinishRound = false
}

nonisolated struct VocabRunnerClearEvent: Sendable {
    var matchedWord: String
    var pointsAwarded: Int
    var multiplier: Int
    var streak: Int
    var newScore: Int
}

nonisolated struct VocabRunnerChoiceOutcome: Sendable {
    var selectedItem: VocabGameItem
    var correctItem: VocabGameItem
    var isCorrect: Bool
    var pointsAwarded: Int
    var multiplier: Int
    var streak: Int
    var newScore: Int
    var remainingLives: Int
    var didFinishRound: Bool
}

/// How to draw the runner for a state, in points.
nonisolated struct VocabRunnerPose: Equatable, Sendable {
    var bob: Float
    var tiltDegrees: Float
    var showsOpenMouth: Bool

    init(_ state: VocabRunnerState, calm: Bool) {
        if calm {
            bob = 0
            tiltDegrees = state.isStumbled ? -8 : 0
        } else {
            let stride = sin(Double(state.trackDistance * 28))
            bob = Float(abs(stride)) * 5
            tiltDegrees = state.isStumbled ? -18 : Float(stride) * 4
        }
        showsOpenMouth = state.isStumbled
    }
}

nonisolated struct VocabRunnerEngine: Sendable {
    static let initialLives = 3
    static let choiceButtonCount = 4
    static let roundMilliseconds = 60_000
    static let maxBumpsPerObstacle = 3
    static let runnerX: Float = 0.20
    static let initialScrollSpeed: Float = 0.27
    static let maxScrollSpeed: Float = 0.48
    static let maxTapScrollSpeed: Float = 0.52
    static let speedPerObstacleCleared: Float = 0.012
    static let collisionHalfWidth: Float = 0.055
    static let initialMinSpacing: Float = 0.64
    static let initialMaxSpacing: Float = 0.84
    static let floorMinSpacing: Float = 0.36
    static let floorMaxSpacing: Float = 0.48
    static let tapInitialMinSpacing: Float = 0.68
    static let tapInitialMaxSpacing: Float = 0.86
    static let tapFloorMinSpacing: Float = 0.34
    static let tapFloorMaxSpacing: Float = 0.46
    static let spacingReductionPerClear: Float = 0.016
    static let spawnHorizonX: Float = 1.25

    private static let maxStepMs = 100
    private static let stumbleSeconds: Float = 0.45
    private static let maxActiveObstacles = 8
    private static let maxMatchableX: Float = 1.08
    private static let firstObstacleX: Float = 1.05
    private static let tapFirstObstacleX: Float = 0.86
    private static let pullInThresholdX: Float = 1.14
    private static let pullInTargetX: Float = 0.98
    private static let despawnX: Float = -0.18
    private static let clearAnimationSeconds: Float = 0.22
    private static let initialKnockbackSpeed: Float = 1.95
    private static let knockbackDecayPerSecond: Float = 5.2
    private static let maxRecoilOffset: Float = 0.035
    /// Reduce Motion: the whole track runs at this share of its speed.
    private static let calmSpeedFactor: Float = 0.75

    let deck: [VocabGameItem]
    let mode: VocabGameMode
    let calm: Bool

    private(set) var state: VocabRunnerState
    private(set) var outcomes = VocabGameOutcomes()

    private var random: VocabGameRandom
    private var bag: [VocabGameItem] = []
    private var nextObstacleID = 1
    private var stumbleTimer: Float = 0
    private var knockbackVelocity: Float = 0
    private var choicesObstacleID: Int?
    private var cursor = VocabTranscriptCursor()
    private var scoreTracker = VocabGameScoreTracker()

    init(deck: [VocabGameItem], mode: VocabGameMode, calm: Bool = false, highScore: Int = 0,
         seed: UInt64) {
        self.deck = deck
        self.mode = mode
        self.calm = calm
        random = VocabGameRandom(seed: seed)
        state = VocabRunnerState(highScore: highScore)
        state.obstacles = withUpcomingObstacles(state.obstacles, correctCount: 0)
        if mode == .tap { refreshChoicesIfNeeded() }
    }

    /// The nearest sticker still in the runner's way.
    var currentTargetObstacle: VocabRunnerObstacle? {
        currentTargetIndex.map { state.obstacles[$0] }
    }

    private var currentTargetIndex: Int? {
        state.obstacles.firstIndex { !$0.isClearing && $0.x >= Self.runnerX - Self.collisionHalfWidth }
    }

    private var tapDifficultyProgress: Float {
        let elapsed = max(0, Self.roundMilliseconds - state.remainingMilliseconds)
        let elapsedFraction = Float(elapsed) / Float(Self.roundMilliseconds)
        let streakFraction = min(1, Float(state.correctCount) / 18)
        return min(1, elapsedFraction * 0.45 + streakFraction * 0.70)
    }

    private var currentTapScrollSpeed: Float {
        Self.initialScrollSpeed + tapDifficultyProgress * (Self.maxTapScrollSpeed - Self.initialScrollSpeed)
    }

    // MARK: - Stepping

    @discardableResult
    mutating func step(milliseconds: Int) -> VocabRunnerStepEvents {
        guard state.phase == .playing, milliseconds > 0 else { return VocabRunnerStepEvents() }
        let clampedMs = min(milliseconds, Self.maxStepMs)
        let dt = Float(clampedMs) / 1000

        let remainingMs = max(0, state.remainingMilliseconds - clampedMs)
        if remainingMs <= 0 {
            finishRound(.timeExpired, remainingMilliseconds: 0)
            return VocabRunnerStepEvents(didFinishRound: true)
        }

        let scrollSpeed = mode == .tap ? currentTapScrollSpeed : state.scrollSpeed
        var isStumbled = state.isStumbled
        if stumbleTimer > 0 {
            stumbleTimer = max(0, stumbleTimer - dt)
            isStumbled = stumbleTimer > 0
        }
        if knockbackVelocity > 0 {
            knockbackVelocity = max(0, knockbackVelocity - Self.knockbackDecayPerSecond * dt)
        }
        var recoil = -Self.maxRecoilOffset * (knockbackVelocity / Self.initialKnockbackSpeed)

        // A knockback scrolls the whole track back, keeping the spacing.
        let effectiveSpeed = (scrollSpeed - knockbackVelocity) * (calm ? Self.calmSpeedFactor : 1)
        let trackDistance = max(0, state.trackDistance + effectiveSpeed * dt)

        var lives = state.lives
        var events = VocabRunnerStepEvents()
        var didTriggerKnockback = false
        var didTriggerTapCollision = false
        var remaining: [VocabRunnerObstacle] = []
        for original in state.obstacles {
            var obstacle = original
            obstacle.x -= effectiveSpeed * dt

            if let progress = obstacle.clearProgress {
                let next = progress + dt / Self.clearAnimationSeconds
                if next < 1, obstacle.x >= Self.despawnX {
                    obstacle.clearProgress = next
                    remaining.append(obstacle)
                }
                continue
            }

            switch mode {
            case .speak:
                if knockbackVelocity <= 0, !didTriggerKnockback,
                   obstacle.x <= Self.runnerX + Self.collisionHalfWidth {
                    let bumps = obstacle.bumpCount + 1
                    stumbleTimer = Self.stumbleSeconds
                    isStumbled = true
                    events.didCollide = true
                    cursor.consumePending()
                    obstacle.bumpCount = bumps
                    if bumps >= Self.maxBumpsPerObstacle {
                        events.missedWord = obstacle.item.display
                        outcomes.miss(obstacle.item)
                        obstacle.didBreak = true
                        obstacle.clearProgress = 0
                    } else {
                        didTriggerKnockback = true
                    }
                }
            case .tap:
                if !didTriggerTapCollision, obstacle.x <= Self.runnerX + Self.collisionHalfWidth {
                    didTriggerTapCollision = true
                    lives = max(0, lives - 1)
                    stumbleTimer = Self.stumbleSeconds
                    isStumbled = true
                    events.didCollide = true
                    events.missedWord = obstacle.item.display
                    outcomes.miss(obstacle.item)
                    obstacle.bumpCount += 1
                    obstacle.didBreak = true
                    obstacle.clearProgress = 0
                }
            }
            if obstacle.x >= Self.despawnX { remaining.append(obstacle) }
        }

        state.remainingMilliseconds = remainingMs
        state.trackDistance = trackDistance
        state.isStumbled = isStumbled

        if mode == .tap {
            if didTriggerTapCollision {
                scoreTracker.resetStreak()
                state.streak = 0
                state.streakMultiplier = 1
            }
            state.lives = lives
            state.scrollSpeed = scrollSpeed
            state.recoilOffset = recoil
            state.obstacles = remaining
            if lives == 0 {
                finishRound(.outOfLives)
                events.didFinishRound = true
                return events
            }
            if didTriggerTapCollision {
                knockbackVelocity = Self.initialKnockbackSpeed * 0.45
                state.recoilOffset = -Self.maxRecoilOffset * 0.45
                pullInNextTapObstacleIfOffscreen()
            }
            state.obstacles = withUpcomingObstacles(state.obstacles, correctCount: state.correctCount)
            refreshChoicesIfNeeded()
            return events
        }

        if didTriggerKnockback {
            knockbackVelocity = Self.initialKnockbackSpeed
            recoil = -Self.maxRecoilOffset
        }
        if events.didCollide {
            scoreTracker.resetStreak()
            state.streak = 0
            state.streakMultiplier = 1
        }
        state.recoilOffset = recoil
        state.obstacles = withUpcomingObstacles(remaining, correctCount: state.correctCount)
        return events
    }

    // MARK: - Tap

    /// A tap on one of the four word buttons (by its item key).
    mutating func selectChoice(_ key: String) -> VocabRunnerChoiceOutcome? {
        guard mode == .tap, state.phase == .playing,
              let index = currentTargetIndex,
              let selected = state.choices.first(where: { $0.key == key }) else { return nil }
        let correct = state.obstacles[index].item

        if selected.key == correct.key {
            state.obstacles[index].clearProgress = 0
            let award = scoreTracker.recordCorrectAnswer(key: correct.key)
            apply(award)
            outcomes.clear(correct)
            state.scrollSpeed = currentTapScrollSpeed
            pullInNextTapObstacleIfOffscreen()
            state.obstacles = withUpcomingObstacles(state.obstacles, correctCount: state.correctCount)
            refreshChoicesIfNeeded()
            return VocabRunnerChoiceOutcome(selectedItem: selected, correctItem: correct, isCorrect: true,
                                            pointsAwarded: award.pointsAwarded, multiplier: award.multiplier,
                                            streak: award.streak, newScore: state.score,
                                            remainingLives: state.lives, didFinishRound: false)
        }

        scoreTracker.resetStreak()
        outcomes.miss(correct)
        let lives = max(0, state.lives - 1)
        stumbleTimer = Self.stumbleSeconds
        state.obstacles[index].didBreak = true
        state.obstacles[index].clearProgress = 0
        state.lives = lives
        state.streak = 0
        state.streakMultiplier = 1
        state.isStumbled = true
        if lives == 0 {
            finishRound(.outOfLives)
            return VocabRunnerChoiceOutcome(selectedItem: selected, correctItem: correct, isCorrect: false,
                                            pointsAwarded: 0, multiplier: 1, streak: 0, newScore: state.score,
                                            remainingLives: 0, didFinishRound: true)
        }
        pullInNextTapObstacleIfOffscreen()
        state.obstacles = withUpcomingObstacles(state.obstacles, correctCount: state.correctCount)
        refreshChoicesIfNeeded()
        return VocabRunnerChoiceOutcome(selectedItem: selected, correctItem: correct, isCorrect: false,
                                        pointsAwarded: 0, multiplier: 1, streak: 0, newScore: state.score,
                                        remainingLives: lives, didFinishRound: false)
    }

    // MARK: - Speak

    mutating func resetTranscript() { cursor.reset() }
    mutating func consumePendingTranscript() { cursor.consumePending() }

    /// Clears the nearest visible sticker when its word is in the unused part of the transcript.
    mutating func processTranscript(_ transcript: String) -> VocabRunnerClearEvent? {
        guard mode == .speak, state.phase == .playing else { return nil }
        let fresh = cursor.takeUnconsumed(transcript)
        guard !fresh.isEmpty,
              let index = state.obstacles.firstIndex(where: {
                  !$0.isClearing && $0.x >= Self.runnerX - Self.collisionHalfWidth && $0.x <= Self.maxMatchableX
              }) else { return nil }
        let obstacle = state.obstacles[index]
        guard VocabSpeechMatcher.match(fresh, obstacle.item.target) != .none else { return nil }

        cursor.consumeSeen()
        state.obstacles[index].clearProgress = 0
        let award = scoreTracker.recordCorrectAnswer(key: obstacle.item.key)
        apply(award)
        outcomes.clear(obstacle.item)
        state.scrollSpeed = min(Self.maxScrollSpeed,
                                Self.initialScrollSpeed + Float(award.correctCount) * Self.speedPerObstacleCleared)
        return VocabRunnerClearEvent(matchedWord: obstacle.item.display, pointsAwarded: award.pointsAwarded,
                                     multiplier: award.multiplier, streak: award.streak, newScore: award.totalScore)
    }

    private mutating func apply(_ award: VocabGameScoreAward) {
        state.score = award.totalScore
        if award.totalScore > state.highScore {
            state.highScore = award.totalScore
            state.isNewHighScore = true
        }
        state.correctCount = award.correctCount
        state.uniqueWordCount = award.uniqueWordCount
        state.streak = award.streak
        state.bestStreak = award.bestStreak
        state.streakMultiplier = award.multiplier
    }

    private mutating func finishRound(_ reason: VocabGameEndReason, remainingMilliseconds: Int? = nil) {
        stumbleTimer = 0
        knockbackVelocity = 0
        choicesObstacleID = nil
        state.phase = .finished
        state.endReason = reason
        if let remainingMilliseconds { state.remainingMilliseconds = remainingMilliseconds }
        state.obstacles = []
        state.choices = []
        state.isStumbled = false
        state.recoilOffset = 0
    }

    /// After a fast answer, pulls the next sticker in from off screen so there's no dead air.
    private mutating func pullInNextTapObstacleIfOffscreen() {
        guard let next = currentTargetIndex else { return }
        let nextX = state.obstacles[next].x
        let maxClearingX = state.obstacles.filter(\.isClearing).map(\.x).max() ?? -1
        let target = max(Self.pullInTargetX, maxClearingX + 0.34)
        guard nextX > max(Self.pullInThresholdX, target) else { return }
        let shift = nextX - target
        for i in state.obstacles.indices where !state.obstacles[i].isClearing {
            state.obstacles[i].x -= shift
        }
    }

    private mutating func refreshChoicesIfNeeded() {
        guard mode == .tap, state.phase == .playing, let obstacle = currentTargetObstacle else {
            choicesObstacleID = nil
            if !state.choices.isEmpty { state.choices = [] }
            return
        }
        guard choicesObstacleID != obstacle.id else { return }
        choicesObstacleID = obstacle.id

        let target = obstacle.item
        let needed = Self.choiceButtonCount - 1
        var distractors: [VocabGameItem] = []
        var usedWords: Set<String> = [target.target.joined]
        // With the article on, the same noun under a wrong article is one of the choices.
        if let twin = target.wrongArticleTwin(seed: random.nextInt(2)) { distractors.append(twin) }
        for candidate in random.shuffled(deck) {
            guard distractors.count < needed else { break }
            guard candidate.key != target.key, usedWords.insert(candidate.target.joined).inserted else { continue }
            distractors.append(candidate)
        }
        state.choices = random.shuffled([target] + distractors)
    }

    /// Tops the track up with stickers to the off-screen horizon, closer together as clears mount.
    private mutating func withUpcomingObstacles(_ obstacles: [VocabRunnerObstacle],
                                                correctCount: Int) -> [VocabRunnerObstacle] {
        guard !deck.isEmpty else { return obstacles }
        let minSpacing: Float
        let maxSpacing: Float
        switch mode {
        case .speak:
            let reduction = Float(correctCount) * Self.spacingReductionPerClear
            minSpacing = max(Self.floorMinSpacing, Self.initialMinSpacing - reduction)
            maxSpacing = max(Self.floorMaxSpacing, Self.initialMaxSpacing - reduction)
        case .tap:
            let progress = tapDifficultyProgress
            minSpacing = Self.tapInitialMinSpacing - progress * (Self.tapInitialMinSpacing - Self.tapFloorMinSpacing)
            maxSpacing = Self.tapInitialMaxSpacing - progress * (Self.tapInitialMaxSpacing - Self.tapFloorMaxSpacing)
        }
        let firstX = mode == .tap ? Self.tapFirstObstacleX : Self.firstObstacleX
        var result = obstacles
        while result.count < Self.maxActiveObstacles {
            let lastX = result.last?.x
            if let lastX, lastX >= Self.spawnHorizonX { break }
            let nextX = lastX.map { $0 + random.nextFloat(minSpacing, maxSpacing) } ?? firstX
            guard let item = drawNextDeckItem(recentKey: result.last?.item.key) else { break }
            result.append(VocabRunnerObstacle(id: nextObstacleID, item: item, x: nextX))
            nextObstacleID += 1
        }
        return result
    }

    private mutating func drawNextDeckItem(recentKey: String?) -> VocabGameItem? {
        guard !deck.isEmpty else { return nil }
        if bag.isEmpty { bag = random.shuffled(deck) }
        if deck.count > 1, let recentKey, let index = bag.firstIndex(where: { $0.key != recentKey }) {
            return bag.remove(at: index)
        }
        return bag.removeFirst()
    }
}
