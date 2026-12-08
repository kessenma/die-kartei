//
//  VocabGamePlayView.swift
//  german-ai-flashcards
//
//  Popper and Runner in play. The round is a `VocabGamePlayModel` (DieKarteiCore); this screen
//  draws its engine's state every frame (a `.task` loop, ~60 fps, the same on both apps), sends
//  taps and choices back, and shows the score screen when the round ends.
//
//  Speak mode says „Gehört“ (heard), never „richtig ausgesprochen“: the recognizer is biased toward
//  the round's words and the check is whether it heard the word, not how it was said.
//
//  Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews). The
//  per-platform parts are `VocabGameEars.make()` (the microphone) and `VocabStickerImages` (the
//  card pictures as stickers: iOS cuts the subject out with Vision; Android shows the plain
//  picture in a sticker frame).
//

import SwiftUI

struct VocabGamePlayView: View {
    let session: VocabGameSession
    var hapticMode: HapticFeedbackMode = .all
    let onFinish: (SpieleRoundResult) -> Void
    let onDismiss: () -> Void

    @Environment(\.appTheme) var appTheme

    @State var model: VocabGamePlayModel
    @State var round = 0
    @State var stickers: [String: VocabSticker] = [:]
    @State var flashWrong = false

    init(session: VocabGameSession, hapticMode: HapticFeedbackMode = .all,
         onFinish: @escaping (SpieleRoundResult) -> Void, onDismiss: @escaping () -> Void) {
        self.session = session
        self.hapticMode = hapticMode
        self.onFinish = onFinish
        self.onDismiss = onDismiss
        _model = State(initialValue: Self.makeModel(session, onFinish: onFinish))
    }

    static func makeModel(_ session: VocabGameSession,
                          onFinish: @escaping (SpieleRoundResult) -> Void) -> VocabGamePlayModel {
        let model = VocabGamePlayModel(
            session: session,
            ear: session.options.mode == .speak ? VocabGameEars.make() : nil,
            voice: AppVoice.player,
            onFinish: onFinish)
        model.autoplay = VocabGameEars.debugAutoplay
        return model
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            if let message = model.fallbackMessage {
                Label(message, decorativeSystemImage: "mic.fill")
                    .font(.caption)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.18)))
                    .padding(.horizontal, 12)
            }
            if session.kind == .runner {
                VocabRunnerTrackView(model: model, stickers: stickers)
            } else {
                VocabPopperArenaView(model: model, stickers: stickers)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 0)
                .stroke(Color.red.opacity(flashWrong ? 0.7 : 0), lineWidth: 6)
                .allowsHitTesting(false)
        }
        .overlay { countdownOverlay }
        .overlay {
            if model.phase == .finished {
                VocabGameSummaryView(model: model, onAgain: playAgain, onDone: onDismiss)
            }
        }
        .themedScreen()
        .tint(appTheme.accent(model: nil))
        .sensoryFeedback(.success, trigger: model.score) { old, new in
            new > old && hapticMode.playsSuccess
        }
        .sensoryFeedback(.error, trigger: model.wrongFlash) { old, new in
            new > old && hapticMode.playsError
        }
        .onChange(of: model.wrongFlash) { _, _ in
            flashWrong = true
            Task {
                try? await Task.sleep(nanoseconds: 280_000_000)
                flashWrong = false
            }
        }
        .task(id: round) { await loadStickers() }
        .task(id: round) { await runLoop() }
    }

    // MARK: - The loop

    func runLoop() async {
        let fastForward = VocabGameEars.debugFastForward && round == 0
        await model.prepare(countdown: VocabGameEars.debugSkipsCountdown || fastForward ? 0 : 3)
        if fastForward { model.fastForward(Double(session.options.duration.rawValue) + 61) }
        var last = Date()
        while !Task.isCancelled, model.phase != .finished {
            try? await Task.sleep(nanoseconds: 16_000_000)
            let now = Date()
            model.advance(seconds: min(0.1, max(0.001, now.timeIntervalSince(last))))
            last = now
        }
    }

    func loadStickers() async {
        for item in session.items() where item.hasPicture && stickers[item.key] == nil {
            if let sticker = await VocabStickerImages.sticker(for: item.word) {
                stickers[item.key] = sticker
            }
        }
    }

    func playAgain() {
        var next = session
        next.seed = UInt64.random(in: 1..<UInt64.max)
        model = Self.makeModel(next, onFinish: onFinish)
        round += 1
    }

    // MARK: - Pieces

    var topBar: some View {
        HStack(spacing: 12) {
            Button {
                model.stop()
                onDismiss()
            } label: {
                Image(systemName: "xmark").font(.body.weight(.semibold)).spokenAs("Close")
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text("\(session.kind.germanTitle) · \(model.mode.germanTitle)")
                    .font(.footnote.weight(.semibold))
                Text(session.topic).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if model.mode == .tap {
                HStack(spacing: 2) {
                    ForEach(0..<VocabPopperEngine.initialLives, id: \.self) { index in
                        Image(systemName: "heart.fill")
                            .font(.caption)
                            .accessibilityHidden(true)
                            .foregroundStyle(index < model.lives ? Color.red : Color.secondary.opacity(0.3))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(model.lives) lives"))
            }
            if model.streakMultiplier > 1 {
                Text("×\(model.streakMultiplier)")
                    .font(.caption.weight(.heavy))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.orange.opacity(0.25)))
            }
            VStack(alignment: .trailing, spacing: 1) {
                Text("\(model.score)").font(.headline)
                Text("\(model.remainingSeconds) s").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    var countdownOverlay: some View {
        if case .countdown(let left) = model.phase {
            VStack(spacing: 10) {
                Text("\(max(1, Int(left.rounded(.up))))")
                    .font(.system(size: 72, weight: .heavy, design: .rounded))
                Text(model.mode == .speak ? "Sprich die Wörter · Say the words" : "Tippe · Tap")
                    .font(.headline)
                if model.mode == .speak {
                    Text("Gehört counts what the microphone heard, not how it was pronounced.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(28)
            .background(RoundedRectangle(cornerRadius: 24).fill(Color.gray.opacity(0.15)))
            .padding(40)
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Popper

struct VocabPopperArenaView: View {
    let model: VocabGamePlayModel
    let stickers: [String: VocabSticker]

    var body: some View {
        VStack(spacing: 8) {
            if model.mode == .tap, let wanted = model.popper?.state.currentTarget {
                HStack(spacing: 8) {
                    Text("Finde · Find:").font(.subheadline).foregroundStyle(.secondary)
                    Text(wanted.display).font(.title3.weight(.bold))
                    if model.session.options.readAloud {
                        Button { model.readPrompt() } label: {
                            Image(systemName: "speaker.wave.2.fill").spokenAs("Read aloud")
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            GeometryReader { geo in
                arena(geo.size)
            }
            .clipped()
            if model.mode == .speak {
                VocabListeningBar(model: model)
            }
        }
    }

    func arena(_ size: CGSize) -> some View {
        let w = size.width
        let h = size.height
        let side = CGFloat(VocabPopperEngine.spriteRadiusX * 2) * w
        // Nothing flies before „3 · 2 · 1“ is over (the first wave waits below the edge).
        let state = model.phase == .playing ? model.popper?.state : nil
        return ZStack(alignment: .topLeading) {
            Color.clear.frame(width: w, height: h)
            ForEach(state?.targets ?? []) { target in
                VocabStickerView(item: target.item, sticker: stickers[target.item.key],
                                 colorIndex: target.colorIndex, side: side)
                    .scaleEffect(scale(target))
                    .opacity(opacity(target))
                    .rotationEffect(.degrees(Double(target.rotationDegrees)))
                    .offset(x: CGFloat(target.x) * w - side / 2, y: CGFloat(target.y) * h - side / 2)
                    .onTapGesture { model.tap(targetID: target.id) }
            }
            ForEach(state?.particles ?? []) { particle in
                Circle()
                    .fill(VocabStickerView.palette[particle.colorIndex % VocabStickerView.palette.count])
                    .frame(width: CGFloat(particle.radius) * 2, height: CGFloat(particle.radius) * 2)
                    .opacity(Double(1 - particle.lifeProgress))
                    .offset(x: CGFloat(particle.x) * w - CGFloat(particle.radius),
                            y: CGFloat(particle.y) * h - CGFloat(particle.radius))
                    .allowsHitTesting(false)
            }
            ForEach(state?.banners ?? []) { banner in
                Text("+\(banner.pointsAwarded) \(banner.word)")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(Color.green)
                    .fixedSize()
                    .frame(width: 220)
                    .opacity(Double(1 - banner.progress))
                    .offset(x: CGFloat(banner.x) * w - 110, y: CGFloat(banner.y) * h - side / 2 - 24)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: w, height: h, alignment: .topLeading)
    }

    func scale(_ target: VocabPopperTarget) -> CGFloat {
        if let pop = target.popProgress { return 1 + CGFloat(pop) * 0.45 }
        if let dismiss = target.dismissProgress { return 1 - CGFloat(dismiss) * 0.3 }
        return 1
    }

    func opacity(_ target: VocabPopperTarget) -> Double {
        if let pop = target.popProgress { return Double(1 - pop) }
        if let dismiss = target.dismissProgress { return Double(1 - dismiss) }
        return 1
    }
}

// MARK: - Runner

struct VocabRunnerTrackView: View {
    let model: VocabGamePlayModel
    let stickers: [String: VocabSticker]

    var body: some View {
        VStack(spacing: 12) {
            Text(model.mode == .speak ? "Sag das Wort zum nächsten Bild · Say the next picture's word"
                                      : "Tippe das Wort zum nächsten Bild · Tap the next picture's word")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
            Spacer(minLength: 0)
            GeometryReader { geo in
                track(geo.size)
            }
            .frame(height: 280)
            .clipped()
            Spacer(minLength: 0)
            // At the bottom, where the thumbs are.
            if model.mode == .tap {
                choices
            } else {
                VocabListeningBar(model: model)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    func track(_ size: CGSize) -> some View {
        let w = size.width
        let h = size.height
        let groundY = h * 0.78
        let side = min(w * 0.26, h * 0.42)
        let state = model.runner?.state
        let obstacles = model.phase == .playing ? (state?.obstacles ?? []) : []
        let pose = state.map { VocabRunnerPose($0, calm: model.isCalm) }
        let distance = CGFloat(state?.trackDistance ?? 0)
        let dashSpacing: CGFloat = 0.18
        let dashShift = (distance.truncatingRemainder(dividingBy: dashSpacing)) * w
        let current = model.runner?.currentTargetObstacle?.id
        return ZStack(alignment: .topLeading) {
            Color.clear.frame(width: w, height: h)
            Rectangle()
                .fill(Color.secondary.opacity(0.35))
                .frame(width: w, height: 3)
                .offset(y: groundY)
            ForEach(0..<8, id: \.self) { index in
                Capsule()
                    .fill(Color.secondary.opacity(0.25))
                    .frame(width: w * 0.06, height: 3)
                    .offset(x: CGFloat(index) * dashSpacing * w - dashShift, y: groundY + 14)
            }
            ForEach(obstacles) { obstacle in
                VocabStickerView(item: obstacle.item, sticker: stickers[obstacle.item.key],
                                 colorIndex: obstacle.id % VocabStickerView.palette.count, side: side)
                    .overlay(alignment: .top) {
                        if model.mode == .speak, obstacle.id == current, obstacle.bumpCount > 0 {
                            HStack(spacing: 3) {
                                ForEach(0..<VocabRunnerEngine.maxBumpsPerObstacle, id: \.self) { bump in
                                    Circle()
                                        .fill(bump < obstacle.bumpCount ? Color.red : Color.secondary.opacity(0.3))
                                        .frame(width: 7, height: 7)
                                }
                            }
                            .offset(y: -12)
                        }
                    }
                    .scaleEffect(scale(obstacle))
                    .rotationEffect(.degrees(obstacle.didBreak ? Double(obstacle.clearProgress ?? 0) * 40 : 0))
                    .opacity(Double(1 - (obstacle.clearProgress ?? 0)))
                    .offset(x: CGFloat(obstacle.x) * w - side / 2,
                            y: groundY - side - CGFloat(obstacle.didBreak ? 0 : (obstacle.clearProgress ?? 0)) * 40)
            }
            Image(systemName: "figure.run")
                .font(.system(size: 54, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .rotationEffect(.degrees(Double(pose?.tiltDegrees ?? 0)))
                .frame(width: 70, height: 70)
                .offset(x: CGFloat(VocabRunnerEngine.runnerX + (state?.recoilOffset ?? 0)) * w - 35,
                        y: groundY - 70 - CGFloat(pose?.bob ?? 0))
                .accessibilityHidden(true)
        }
        .frame(width: w, height: h, alignment: .topLeading)
    }

    func scale(_ obstacle: VocabRunnerObstacle) -> CGFloat {
        guard let progress = obstacle.clearProgress else { return 1 }
        return obstacle.didBreak ? 1 - CGFloat(progress) * 0.5 : 1 + CGFloat(progress) * 0.35
    }

    var choices: some View {
        let options = model.runner?.state.choices ?? []
        return VStack(spacing: 10) {
            ForEach(Array(stride(from: 0, to: options.count, by: 2)), id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(Array(options[row..<min(row + 2, options.count)])) { item in
                        Button {
                            model.choose(item.key)
                        } label: {
                            Text(item.display)
                                .font(.headline)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, minHeight: 50)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - Listening

/// Speak mode's strip under the game: the microphone's state, what it hears, and „Gehört“.
struct VocabListeningBar: View {
    let model: VocabGamePlayModel

    var body: some View {
        VStack(spacing: 6) {
            if let heard = model.heardLine {
                Label(heard, decorativeSystemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.green)
            }
            HStack(spacing: 8) {
                Image(systemName: "mic.fill")
                    .foregroundStyle(Color.red)
                    .accessibilityHidden(true)
                Text(model.liveTranscript.isEmpty ? "Hört zu … · Listening" : model.liveTranscript)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.gray.opacity(0.15)))
        }
        .frame(minHeight: 64)
        .padding(.bottom, 10)
    }
}

// MARK: - Stickers

/// A card's picture as a sticker: the Vision cutout with its white edge (iOS), the picture in a
/// rounded white frame, or, for a card without a picture, its English meaning on a coloured tile.
struct VocabStickerView: View {
    let item: VocabGameItem
    let sticker: VocabSticker?
    let colorIndex: Int
    let side: CGFloat

    static let palette: [Color] = [
        Color(red: 0.93, green: 0.36, blue: 0.33), Color(red: 0.98, green: 0.67, blue: 0.20),
        Color(red: 0.30, green: 0.69, blue: 0.47), Color(red: 0.25, green: 0.55, blue: 0.85),
        Color(red: 0.58, green: 0.41, blue: 0.82), Color(red: 0.90, green: 0.42, blue: 0.67),
    ]

    var body: some View {
        Group {
            if let sticker, sticker.isCutout {
                Image(uiImage: sticker.image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: side, height: side)
                    // The white edge needs a little shade to read on a light background.
                    .shadow(color: .black.opacity(0.22), radius: 3, y: 2)
            } else if let sticker {
                Image(uiImage: sticker.image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: side - 10, height: side - 10)
                    .clipShape(RoundedRectangle(cornerRadius: side * 0.14))
                    .padding(5)
                    .background(
                        RoundedRectangle(cornerRadius: side * 0.17)
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                    )
            } else {
                Text(item.meaning)
                    .font(.system(size: meaningFontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(8)
                    .frame(width: side, height: side * 0.78)
                    .background(
                        RoundedRectangle(cornerRadius: side * 0.17)
                            .fill(Self.palette[colorIndex % Self.palette.count])
                            .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: side * 0.17)
                            .stroke(Color.white, lineWidth: 4)
                    )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(item.meaning))
        .accessibilityAddTraits(.isButton)
    }

    /// Shorter meanings get bigger type; nothing is cut at three lines.
    var meaningFontSize: CGFloat {
        let length = item.meaning.count
        let scale: CGFloat = length <= 6 ? 0.19 : (length <= 12 ? 0.15 : 0.12)
        return max(11, side * scale)
    }
}
