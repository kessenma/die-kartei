//
//  VocabPopperEngine.swift
//  german-ai-flashcards
//
//  Ported from Google AI Edge Gallery (https://github.com/google-ai-edge/gallery),
//  XrLanguageTeacherVocabPopperEngine.kt, Copyright 2026 Google LLC, Licensed under the Apache
//  License, Version 2.0; modified for Die Kartei.
//
//  Popper: picture stickers fly up from below on arcs, bounce off the walls and each other, and
//  pop when the learner says their word (Speak) or taps the one the prompt names (Tap). Pure and
//  deterministic: seeded, driven by `step(milliseconds:)` (clamped to 100 ms), no clock, no UI. Both
//  apps draw `state` (normalized 0…1 arena, y down).
//
//  Changes from Gallery: German speech matching (`VocabSpeechMatcher`, the article toggle, exact
//  beats fuzzy), the round records which words were cleared and missed (`outcomes`), a `calm`
//  version for Reduce Motion (no spin, gentler arcs, no burst), and a tap by sticker id for
//  views that hit-test themselves.
//

import Foundation

nonisolated struct VocabPopperTarget: Identifiable, Equatable, Sendable {
    let id: Int
    let item: VocabGameItem
    var x: Float
    var y: Float
    var vx: Float
    var vy: Float
    var gravity: Float
    var rotationDegrees: Float
    var angularVelocityDegrees: Float
    var colorIndex: Int
    /// nil while flying; the pop's progress 0…1 once popped.
    var popProgress: Float?
    /// nil while active; the fade-out's progress 0…1 once its wave was resolved.
    var dismissProgress: Float?

    var isPopping: Bool { popProgress != nil }
    var isDismissing: Bool { dismissProgress != nil }
    var isInteractive: Bool { !isPopping && !isDismissing }
}

nonisolated struct VocabPopperParticle: Identifiable, Equatable, Sendable {
    let id: Int
    var x: Float
    var y: Float
    var vx: Float
    var vy: Float
    var radius: Float
    var colorIndex: Int
    var lifeProgress: Float
}

/// The floating „+30 Apfel“ over a popped sticker.
nonisolated struct VocabPopperBanner: Identifiable, Equatable, Sendable {
    let id: Int
    var word: String
    var pointsAwarded: Int
    var multiplier: Int
    var x: Float
    var y: Float
    var progress: Float
}

nonisolated enum VocabGamePhase: Sendable { case playing, finished }

nonisolated struct VocabPopperState: Sendable {
    var mode: VocabGameMode
    var phase: VocabGamePhase = .playing
    var endReason: VocabGameEndReason = .timeExpired
    var remainingMilliseconds: Int
    var score = 0
    var highScore = 0
    var isNewHighScore = false
    var lives = VocabPopperEngine.initialLives
    var maxLives = VocabPopperEngine.initialLives
    var correctCount = 0
    var uniqueWordCount = 0
    var streak = 0
    var bestStreak = 0
    var streakMultiplier = 1
    /// Tap: the word this wave asks for.
    var currentTarget: VocabGameItem?
    var targets: [VocabPopperTarget] = []
    var particles: [VocabPopperParticle] = []
    var banners: [VocabPopperBanner] = []
    var timeSinceLastSpawnMs = 0
}

nonisolated struct VocabPopperStepEvents: Equatable, Sendable {
    var didStartNewWave = false
    var didFinishRound = false
    /// Speak: stickers that fell away unpopped this frame.
    var missedWords: [String] = []
}

nonisolated struct VocabPopperTapOutcome: Sendable {
    var isCorrect: Bool
    var tappedItem: VocabGameItem
    var pointsAwarded: Int
    var multiplier: Int
    var streak: Int
    var newScore: Int
    var remainingLives: Int
    var didFinishRound: Bool
}

nonisolated struct VocabPopperPopEvent: Sendable {
    var poppedWords: [String]
    var pointsAwarded: Int
    var multiplier: Int
    var streak: Int
    var newScore: Int
}

nonisolated struct VocabPopperEngine: Sendable {
    static let initialLives = 3
    /// 1 target + up to 4 distractors a Tap wave.
    static let maxWaveStickers = 5
    static let spriteRadiusX: Float = 0.145
    static let tapHitRadiusX: Float = 0.155
    static let verticalToHorizontalScale: Float = 1.8
    static let collisionRestitution: Float = 0.80
    static let paletteColorCount = 6

    private static let maxStepMs = 100
    private static let baseGravity: Float = 0.42
    private static let launchY: Float = 1.06
    private static let despawnY: Float = 1.18
    private static let nearLaunchZoneY: Float = 0.78
    private static let minLaunchX: Float = 0.16
    private static let maxLaunchX: Float = 0.84
    private static let launchXCandidates = 6
    private static let popAnimationSeconds: Float = 0.24
    private static let dismissAnimationSeconds: Float = 0.20
    private static let particleLifetimeSeconds: Float = 0.48
    private static let particleGravity: Float = 0.55
    private static let bannerLifetimeSeconds: Float = 0.85
    private static let bannerRiseSpeed: Float = 0.12
    private static let particlesPerPop = 14
    /// Reduce Motion: gravity (and so the whole arc's speed) is scaled by this.
    private static let calmGravityScale: Float = 0.6

    let deck: [VocabGameItem]
    let mode: VocabGameMode
    let duration: VocabPopperDuration
    let difficulty: VocabPopperDifficulty
    let calm: Bool

    private(set) var state: VocabPopperState
    /// Which words were cleared and which got away, for the Spiele log.
    private(set) var outcomes = VocabGameOutcomes()

    private var random: VocabGameRandom
    private var bag: [VocabGameItem] = []
    private var nextEntityID = 1
    private var cursor = VocabTranscriptCursor()
    private var lastWaveTargetKey: String?
    private var waveCooldownRemainingMs = 0
    private var isCurrentTapWaveResolved = false
    private var scoreTracker = VocabGameScoreTracker()

    init(deck: [VocabGameItem], mode: VocabGameMode, duration: VocabPopperDuration = .s60,
         difficulty: VocabPopperDifficulty = .normal, calm: Bool = false, highScore: Int = 0,
         seed: UInt64) {
        self.deck = deck
        self.mode = mode
        self.duration = duration
        self.difficulty = difficulty
        self.calm = calm
        random = VocabGameRandom(seed: seed)
        state = VocabPopperState(mode: mode, remainingMilliseconds: duration.milliseconds,
                                 highScore: highScore,
                                 timeSinceLastSpawnMs: difficulty.spawnIntervalMilliseconds)
        if mode == .tap, !deck.isEmpty { spawnNextWave() }
    }

    // MARK: - Pace

    /// 0…1: how far the round has ramped up (time, clears, streak).
    var speedProgress: Float {
        let total = max(1, duration.milliseconds)
        let elapsed = max(0, total - state.remainingMilliseconds)
        let elapsedFraction = Float(elapsed) / Float(total)
        let correct = min(1, Float(state.correctCount) / 14)
        let streak = min(1, Float(state.streak) / 8)
        return min(1, max(0, 0.50 * elapsedFraction + 0.55 * correct + 0.20 * streak))
    }

    var currentTapGravityScale: Float { 0.85 + speedProgress * (2.45 - 0.85) }
    var currentInterWaveDelayMilliseconds: Int { Int((300.0 - Double(speedProgress) * 260.0).rounded()) }
    var currentSpeakGravityScale: Float { difficulty.gravityScale * (1.0 + 1.4 * speedProgress) }
    var currentSpeakSpawnIntervalMilliseconds: Int {
        max(500, Int((Float(difficulty.spawnIntervalMilliseconds) * (1.0 - 0.58 * speedProgress)).rounded()))
    }
    var currentSpeakMaxSimultaneousTargets: Int {
        let bonus = speedProgress >= 0.70 ? 2 : (speedProgress >= 0.35 ? 1 : 0)
        return difficulty.maxSimultaneousTargets + bonus
    }

    private var gravityCalmFactor: Float { calm ? Self.calmGravityScale : 1 }

    // MARK: - Stepping

    @discardableResult
    mutating func step(milliseconds: Int) -> VocabPopperStepEvents {
        guard state.phase == .playing, milliseconds > 0 else { return VocabPopperStepEvents() }
        let clampedMs = min(milliseconds, Self.maxStepMs)
        let dt = Float(clampedMs) / 1000

        let remaining = max(0, state.remainingMilliseconds - clampedMs)
        if remaining <= 0 {
            state.remainingMilliseconds = 0
            state.phase = .finished
            state.endReason = .timeExpired
            state.targets = []
            return VocabPopperStepEvents(didFinishRound: true)
        }

        // 1. Flying stickers, pops and dismissed distractors.
        let minX = Self.spriteRadiusX
        let maxX = 1 - Self.spriteRadiusX
        var missed: [VocabGameItem] = []
        var updated: [VocabPopperTarget] = []
        updated.reserveCapacity(state.targets.count)
        for target in state.targets {
            if let pop = target.popProgress {
                let next = pop + dt / Self.popAnimationSeconds
                if next < 1 {
                    var t = target
                    t.popProgress = next
                    updated.append(t)
                }
            } else if let dismiss = target.dismissProgress {
                let next = dismiss + dt / Self.dismissAnimationSeconds
                if next < 1 {
                    var t = target
                    t.x += t.vx * dt
                    t.y += max(t.vy, 0.35) * dt
                    t.dismissProgress = next
                    updated.append(t)
                }
            } else {
                var t = target
                var x = t.x + t.vx * dt
                let y = t.y + t.vy * dt
                let vy = t.vy + t.gravity * dt
                var vx = t.vx
                if x < minX {
                    x = minX
                    if vx < 0 { vx = -vx * Self.collisionRestitution }
                } else if x > maxX {
                    x = maxX
                    if vx > 0 { vx = -vx * Self.collisionRestitution }
                }
                if y > Self.despawnY, vy > 0 {
                    missed.append(t.item)
                } else {
                    t.x = x
                    t.y = y
                    t.vx = vx
                    t.vy = vy
                    t.rotationDegrees += t.angularVelocityDegrees * dt
                    updated.append(t)
                }
            }
        }
        resolveCollisions(&updated)

        // 2. Burst particles.
        state.particles = state.particles.compactMap { particle in
            let life = particle.lifeProgress + dt / Self.particleLifetimeSeconds
            guard life < 1 else { return nil }
            var p = particle
            p.x += p.vx * dt
            p.y += p.vy * dt
            p.vy += Self.particleGravity * dt
            p.lifeProgress = life
            return p
        }

        // 3. Floating banners.
        state.banners = state.banners.compactMap { banner in
            let progress = banner.progress + dt / Self.bannerLifetimeSeconds
            guard progress < 1 else { return nil }
            var b = banner
            if !calm { b.y -= Self.bannerRiseSpeed * dt }
            b.progress = progress
            return b
        }

        state.remainingMilliseconds = remaining
        state.targets = updated

        // 4. Spawning, per mode.
        var events = VocabPopperStepEvents()
        switch mode {
        case .speak:
            if !missed.isEmpty {
                scoreTracker.resetStreak()
                state.streak = 0
                state.streakMultiplier = 1
                for item in missed { outcomes.miss(item) }
                events.missedWords = missed.map(\.display)
            }
            var sinceSpawn = state.timeSinceLastSpawnMs + clampedMs
            let flying = state.targets.count { $0.isInteractive }
            if !deck.isEmpty, flying < currentSpeakMaxSimultaneousTargets,
               sinceSpawn >= currentSpeakSpawnIntervalMilliseconds || flying == 0 {
                sinceSpawn = 0
                var targets = state.targets
                if let spawned = spawnTarget(targets) { targets.append(spawned) }
                resolveCollisions(&targets)
                state.targets = targets
            }
            state.timeSinceLastSpawnMs = sinceSpawn

        case .tap:
            let active = state.targets.count { $0.isInteractive }
            if active == 0 {
                if !isCurrentTapWaveResolved, let current = state.currentTarget {
                    // The wave flew away untouched: the asked-for word got away.
                    scoreTracker.resetStreak()
                    state.streak = 0
                    state.streakMultiplier = 1
                    isCurrentTapWaveResolved = true
                    outcomes.miss(current)
                    events.missedWords = [current.display]
                }
                if !deck.isEmpty {
                    if waveCooldownRemainingMs > 0 {
                        waveCooldownRemainingMs = max(0, waveCooldownRemainingMs - clampedMs)
                    }
                    if waveCooldownRemainingMs <= 0 {
                        spawnNextWave()
                        events.didStartNewWave = state.currentTarget != nil
                    }
                }
            }
        }
        return events
    }

    // MARK: - Tap

    /// A touch at a normalized point (front-most sticker wins); nil for empty background.
    mutating func tap(x normalizedX: Float, y normalizedY: Float,
                      arenaAspectRatio: Float = verticalToHorizontalScale) -> VocabPopperTapOutcome? {
        guard mode == .tap, state.phase == .playing, !isCurrentTapWaveResolved,
              state.currentTarget != nil else { return nil }
        let scaleY = max(0.5, arenaAspectRatio)
        let hitRadiusSquared = Self.tapHitRadiusX * Self.tapHitRadiusX
        for index in state.targets.indices.reversed() {
            let target = state.targets[index]
            guard target.isInteractive else { continue }
            let dx = normalizedX - target.x
            let dy = (normalizedY - target.y) * scaleY
            if dx * dx + dy * dy <= hitRadiusSquared {
                return resolveTap(at: index)
            }
        }
        return nil
    }

    /// A tap on a sticker the view hit-tested itself.
    mutating func tap(targetID: Int) -> VocabPopperTapOutcome? {
        guard mode == .tap, state.phase == .playing, !isCurrentTapWaveResolved,
              state.currentTarget != nil,
              let index = state.targets.firstIndex(where: { $0.id == targetID && $0.isInteractive })
        else { return nil }
        return resolveTap(at: index)
    }

    private mutating func resolveTap(at index: Int) -> VocabPopperTapOutcome {
        let tapped = state.targets[index]
        let current = state.currentTarget!
        let isCorrect = tapped.item.key == current.key
        isCurrentTapWaveResolved = true

        if isCorrect {
            for i in state.targets.indices {
                if i == index {
                    state.targets[i].popProgress = 0
                } else if state.targets[i].isInteractive {
                    state.targets[i].dismissProgress = 0
                }
            }
            let award = scoreTracker.recordCorrectAnswer(key: tapped.item.key)
            apply(award)
            outcomes.clear(tapped.item)
            spawnPopEffects(tapped, award: award)
            waveCooldownRemainingMs = currentInterWaveDelayMilliseconds
            return VocabPopperTapOutcome(isCorrect: true, tappedItem: tapped.item,
                                         pointsAwarded: award.pointsAwarded, multiplier: award.multiplier,
                                         streak: award.streak, newScore: state.score,
                                         remainingLives: state.lives, didFinishRound: false)
        }

        scoreTracker.resetStreak()
        outcomes.miss(current)
        let lives = max(0, state.lives - 1)
        state.streak = 0
        state.streakMultiplier = 1
        state.lives = lives
        if lives <= 0 {
            state.phase = .finished
            state.endReason = .outOfLives
            state.targets = []
            return VocabPopperTapOutcome(isCorrect: false, tappedItem: tapped.item, pointsAwarded: 0,
                                         multiplier: 1, streak: 0, newScore: state.score,
                                         remainingLives: 0, didFinishRound: true)
        }
        for i in state.targets.indices where state.targets[i].isInteractive {
            state.targets[i].dismissProgress = 0
        }
        waveCooldownRemainingMs = currentInterWaveDelayMilliseconds
        return VocabPopperTapOutcome(isCorrect: false, tappedItem: tapped.item, pointsAwarded: 0,
                                     multiplier: 1, streak: 0, newScore: state.score,
                                     remainingLives: lives, didFinishRound: false)
    }

    // MARK: - Speak

    /// A new recognition segment started.
    mutating func resetTranscript() { cursor.reset() }

    /// The learner paused: what was said so far can't pop a sticker that arrives later.
    mutating func consumePendingTranscript() { cursor.consumePending() }

    /// Pops every flying sticker whose word is in the unused part of the running transcript.
    mutating func processTranscript(_ transcript: String) -> VocabPopperPopEvent? {
        guard mode == .speak, state.phase == .playing else { return nil }
        let fresh = cursor.takeUnconsumed(transcript)
        guard !fresh.isEmpty else { return nil }
        let flying = state.targets.indices.filter { state.targets[$0].isInteractive }
        guard !flying.isEmpty else { return nil }

        let hits = VocabSpeechMatcher.heard(in: fresh, among: flying.map { state.targets[$0].item.target })
        guard !hits.isEmpty else { return nil }

        var popped: [String] = []
        var points = 0
        var lastAward: VocabGameScoreAward?
        for hit in hits {
            let index = flying[hit]
            let target = state.targets[index]
            let award = scoreTracker.recordCorrectAnswer(key: target.item.key)
            lastAward = award
            points += award.pointsAwarded
            popped.append(target.item.display)
            outcomes.clear(target.item)
            spawnPopEffects(target, award: award)
            state.targets[index].popProgress = 0
        }
        cursor.consumeSeen()
        if let lastAward { apply(lastAward) }
        return VocabPopperPopEvent(poppedWords: popped, pointsAwarded: points,
                                   multiplier: state.streakMultiplier, streak: state.streak,
                                   newScore: state.score)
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

    // MARK: - Spawning

    private mutating func spawnNextWave() {
        guard let targetItem = drawNextWaveTargetItem() else { return }
        isCurrentTapWaveResolved = false
        lastWaveTargetKey = targetItem.key

        var seenKeys: Set<String> = [targetItem.target.joined]
        var distractors: [VocabGameItem] = []
        for candidate in random.shuffled(deck) {
            guard candidate.key != targetItem.key else { continue }
            // Two cards for one word („Bank“ twice) would make a right tap look wrong.
            guard seenKeys.insert(candidate.target.joined).inserted else { continue }
            distractors.append(candidate)
            if distractors.count >= Self.maxWaveStickers - 1 { break }
        }

        let waveItems = random.shuffled([targetItem] + distractors)
        let count = waveItems.count
        let progress = speedProgress
        let gravity = Self.baseGravity * currentTapGravityScale * gravityCalmFactor
        let staggerStepY = 0.025 - progress * (0.025 - 0.008)
        let maxSpin: Float = calm ? 0 : 24 + progress * (58 - 24)
        let maxCrossLane = 0.08 + progress * (0.24 - 0.08)
        let minApexY = 0.28 - progress * (0.28 - 0.22)
        let maxApexY = 0.46 - progress * (0.46 - 0.38)
        let staggeredOrder = random.shuffled(Array(0..<count))

        var targets = state.targets
        for (slot, item) in waveItems.enumerated() {
            let slotFraction: Float = count > 1 ? Float(slot) / Float(count - 1) : 0.5
            let baseSlotX = 0.16 + slotFraction * 0.68
            let startX = min(0.85, max(0.15, baseSlotX + random.nextFloat(-0.025, 0.025)))
            let apexX = min(0.86, max(0.14, baseSlotX + random.nextFloat(-maxCrossLane, maxCrossLane)))
            let apexY = random.nextFloat(minApexY, maxApexY)
            let startY = Self.launchY + Float(staggeredOrder[slot]) * staggerStepY
            let vy = -(max(0.05, 2 * gravity * (startY - apexY))).squareRoot()
            let timeToApex = max(0.22, -vy / gravity)
            let vx = (apexX - startX) / timeToApex
            let rotation = calm ? 0 : random.nextFloat(-12, 12)
            let spin = maxSpin > 0 ? random.nextFloat(-maxSpin, maxSpin) : 0
            let color = (random.nextInt(Self.paletteColorCount) + slot) % Self.paletteColorCount
            targets.append(VocabPopperTarget(id: allocateID(), item: item, x: startX, y: startY,
                                             vx: vx, vy: vy, gravity: gravity,
                                             rotationDegrees: rotation, angularVelocityDegrees: spin,
                                             colorIndex: color))
        }
        resolveCollisions(&targets)
        state.currentTarget = targetItem
        state.targets = targets
    }

    private mutating func drawNextWaveTargetItem() -> VocabGameItem? {
        guard !deck.isEmpty else { return nil }
        if bag.isEmpty { bag = random.shuffled(deck) }
        if let previous = lastWaveTargetKey, deck.count > 1,
           let index = bag.firstIndex(where: { $0.key != previous }) {
            return bag.remove(at: index)
        }
        return bag.removeFirst()
    }

    private mutating func spawnTarget(_ current: [VocabPopperTarget]) -> VocabPopperTarget? {
        guard let item = drawNextDeckItem(current) else { return nil }
        let id = allocateID()
        let progress = speedProgress
        let startX = pickLaunchX(current)
        let apexX = random.nextFloat(0.24, 0.76)
        let apexY = random.nextFloat(0.18, 0.36)
        let gravity = Self.baseGravity * currentSpeakGravityScale * gravityCalmFactor
        let vy = -(max(0.05, 2 * gravity * (Self.launchY - apexY))).squareRoot()
        let timeToApex = max(0.22, -vy / gravity)
        let vx = (apexX - startX) / timeToApex
        let maxSpin: Float = 28 + progress * (58 - 28)
        let rotation = random.nextFloat(-14, 14)
        let spin = random.nextFloat(-maxSpin, maxSpin)
        let color = random.nextInt(Self.paletteColorCount)
        return VocabPopperTarget(id: id, item: item, x: startX, y: Self.launchY, vx: vx, vy: vy,
                                 gravity: gravity, rotationDegrees: calm ? 0 : rotation,
                                 angularVelocityDegrees: calm ? 0 : spin, colorIndex: color)
    }

    /// A launch x that keeps clear of stickers still near the bottom.
    private mutating func pickLaunchX(_ current: [VocabPopperTarget]) -> Float {
        let minDistance = 2 * Self.spriteRadiusX
        let near = current.filter { $0.isInteractive && $0.y > Self.nearLaunchZoneY }
        guard !near.isEmpty else { return random.nextFloat(Self.minLaunchX, Self.maxLaunchX) }
        var best: Float = 0.5
        var bestClearance: Float = -1
        for _ in 0..<Self.launchXCandidates {
            let candidate = random.nextFloat(Self.minLaunchX, Self.maxLaunchX)
            let clearance = near.map { abs($0.x - candidate) }.min() ?? 1
            if clearance >= minDistance { return candidate }
            if clearance > bestClearance {
                bestClearance = clearance
                best = candidate
            }
        }
        return best
    }

    private mutating func drawNextDeckItem(_ current: [VocabPopperTarget]) -> VocabGameItem? {
        guard !deck.isEmpty else { return nil }
        let active = Set(current.filter(\.isInteractive).map(\.item.key))
        if bag.isEmpty { bag = random.shuffled(deck) }
        if let index = bag.firstIndex(where: { !active.contains($0.key) }) {
            return bag.remove(at: index)
        }
        return bag.removeFirst()
    }

    private mutating func spawnPopEffects(_ target: VocabPopperTarget, award: VocabGameScoreAward) {
        state.banners.append(VocabPopperBanner(id: allocateID(), word: target.item.display,
                                               pointsAwarded: award.pointsAwarded,
                                               multiplier: award.multiplier,
                                               x: target.x, y: target.y, progress: 0))
        guard !calm else { return }
        for i in 0..<Self.particlesPerPop {
            let base = 2 * Float.pi * Float(i) / Float(Self.particlesPerPop)
            let angle = base + random.nextFloat(-0.18, 0.18)
            let speed = random.nextFloat(0.22, 0.58)
            state.particles.append(VocabPopperParticle(
                id: allocateID(), x: target.x, y: target.y,
                vx: Float(cos(Double(angle))) * speed, vy: Float(sin(Double(angle))) * speed - 0.12,
                radius: random.nextFloat(4.5, 9.5),
                colorIndex: (target.colorIndex + i) % Self.paletteColorCount, lifeProgress: 0))
        }
    }

    /// Separates overlapping stickers and bounces them like equal masses; vertical deltas are
    /// scaled so the bounds are round on a portrait screen.
    private func resolveCollisions(_ targets: inout [VocabPopperTarget]) {
        let minDistance = 2 * Self.spriteRadiusX
        let minDistanceSquared = minDistance * minDistance
        let minX = Self.spriteRadiusX
        let maxX = 1 - Self.spriteRadiusX
        let scaleY = Self.verticalToHorizontalScale
        for pass in 0..<2 {
            for i in targets.indices where targets[i].isInteractive {
                for j in (i + 1)..<max(i + 1, targets.count) where targets[j].isInteractive {
                    var a = targets[i]
                    var b = targets[j]
                    let dx = b.x - a.x
                    let dy = (b.y - a.y) * scaleY
                    let distanceSquared = dx * dx + dy * dy
                    guard distanceSquared < minDistanceSquared else { continue }
                    let distance = distanceSquared.squareRoot()
                    let nx: Float = distance > 0.0001 ? dx / distance : 1
                    let ny: Float = distance > 0.0001 ? dy / distance : 0
                    let push = (minDistance - distance) * 0.5
                    a.x = min(maxX, max(minX, a.x - nx * push))
                    a.y -= (ny * push) / scaleY
                    b.x = min(maxX, max(minX, b.x + nx * push))
                    b.y += (ny * push) / scaleY
                    if pass == 0 {
                        let rvx = b.vx - a.vx
                        let rvy = (b.vy - a.vy) * scaleY
                        let approach = rvx * nx + rvy * ny
                        if approach < 0 {
                            let impulse = -(1 + Self.collisionRestitution) * approach * 0.5
                            a.vx -= impulse * nx
                            a.vy -= (impulse * ny) / scaleY
                            b.vx += impulse * nx
                            b.vy += (impulse * ny) / scaleY
                        }
                    }
                    targets[i] = a
                    targets[j] = b
                }
            }
        }
    }

    private mutating func allocateID() -> Int {
        defer { nextEntityID += 1 }
        return nextEntityID
    }

    /// Replaces the flying stickers, for tests of hit-testing and matching.
    mutating func setTargetsForTesting(_ targets: [VocabPopperTarget], currentTarget: VocabGameItem? = nil) {
        state.targets = targets
        if let currentTarget {
            state.currentTarget = currentTarget
            isCurrentTapWaveResolved = false
        }
        if let maxID = targets.map(\.id).max(), maxID >= nextEntityID { nextEntityID = maxID + 1 }
    }
}
