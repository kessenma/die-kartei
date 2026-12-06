//
//  LautpaareDrillView.swift
//  german-ai-flashcards
//
//  The Lautpaare drill: one word plays in one German voice; the learner picks which of the two it
//  was (big buttons with the English); right or wrong shows, both words can be played side by
//  side in that voice, and the next item comes in another voice. A round is ~20 items; it ends on
//  a short finish (score, per contrast, the misses). The items, voices and answers are
//  `LautpaareRound` / `LautpaarePlanner` (Lautpaare.swift, pure); saving is a `HoerenRound` of kind
//  lautpaare through `HoerenScoringService` (day credit like the other Hören drills).
//

import SwiftData
import SwiftUI

struct LautpaareDrillView: View {
    let setup: LautpaareSetup

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(DiktatPrefs.musicKey) private var musicRaw = HoerenMusic.duck.rawValue

    @State private var round: LautpaareRound
    @State private var player = HoerenPlayer()
    @State private var startedAt = Date()
    @State private var saved = false
    @State private var debugApplied = false

    init(setup: LautpaareSetup) {
        self.setup = setup
        _round = State(initialValue: LautpaareRound(items: setup.items))
    }

    private var content: LautpaareContent { setup.content }

    var body: some View {
        Group {
            if round.isFinished {
                LautpaareFinishView(round: round, content: content, voices: setup.voices,
                                    seconds: Int(Date().timeIntervalSince(startedAt)),
                                    onAgain: again, onDone: { dismiss() })
            } else if let item = round.current, let pair = content.pair(item.pairID) {
                drill(item, pair)
            }
        }
        .navigationTitle(HoerenRoundKind.lautpaare.germanLabel)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fertig") {
                    saveIfNeeded()
                    dismiss()
                }
            }
            if !round.isFinished {
                ToolbarItem(placement: .topBarTrailing) {
                    Text("\(min(round.index + 1, round.items.count)) / \(round.items.count)")
                        .monospacedDigit()
                        .foregroundStyle(HoerenTile.tint)
                        .accessibilityLabel("Item \(round.index + 1) of \(round.items.count)")
                }
            }
        }
        .themedScreen()
        .onAppear {
            if applyDebugStage() { return }
            playCurrent(after: 0.4)
        }
        .onDisappear {
            player.stop()
            saveIfNeeded()
        }
    }

    // MARK: - Drill

    private func drill(_ item: LautpaareItem, _ pair: LautpaarePair) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                dashes
                if let contrast = content.contrast(item.contrastID) {
                    Text(contrast.label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.secondary.opacity(0.12), in: Capsule())
                }
                speaker(item, pair)
                choices(item, pair)
                if let answer = round.currentAnswer {
                    feedback(answer, item: item, pair: pair)
                }
            }
            .padding(20)
            .readableWidth(560)
            .frame(maxWidth: .infinity)
        }
    }

    /// One dash per item: done ones filled.
    private var dashes: some View {
        HStack(spacing: 3) {
            ForEach(0..<round.items.count, id: \.self) { i in
                Capsule()
                    .fill(i < round.answers.count ? HoerenTile.tint : Color.secondary.opacity(0.2))
                    .frame(height: 4)
            }
        }
        .accessibilityHidden(true)
    }

    private func speaker(_ item: LautpaareItem, _ pair: LautpaarePair) -> some View {
        VStack(spacing: 10) {
            Button {
                if player.isPlaying { player.stop() } else { play(pair.word(item.target).text, voice: item.voice) }
            } label: {
                Image(systemName: player.isPlaying ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 112, height: 112)
                    .background(HoerenTile.tint, in: Circle())
                    .shadow(color: HoerenTile.tint.opacity(0.35), radius: 12, y: 4)
                    .spokenAs(player.plays == 0 ? "Play the word" : "Hear it again")
            }
            .buttonStyle(.plain)

            Text(voiceCaption(item))
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 6)
    }

    /// „Stimme 3 von 5 · Markus · tap to hear again“.
    private func voiceCaption(_ item: LautpaareItem) -> String {
        var parts: [String] = []
        if let id = item.voice, let at = setup.voices.firstIndex(where: { $0.id == id }) {
            let v = setup.voices[at]
            parts.append("Stimme \(at + 1) von \(setup.voices.count)")
            parts.append(v.quality == .basic ? v.name : "\(v.name) (\(v.quality.label))")
        } else {
            parts.append("App-Stimme · App voice")
        }
        if round.isAnswered {
            parts.append("tap to hear it again")
        } else {
            parts.append(player.plays == 0 ? "listen" : "tap to hear again")
        }
        return parts.joined(separator: " · ")
    }

    private func choices(_ item: LautpaareItem, _ pair: LautpaarePair) -> some View {
        HStack(spacing: 12) {
            ForEach(0..<2, id: \.self) { side in
                let word = pair.word(side)
                let state = choiceState(side, item: item)
                Button {
                    choose(side)
                } label: {
                    VStack(spacing: 6) {
                        Text(word.text)
                            .font(.system(size: 28, weight: .bold))
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                            .foregroundStyle(state == .right ? Color.green : (state == .wrong ? Color.red : Color.primary))
                        Text(word.english)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 118)
                    .background(background(state), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(border(state), lineWidth: state == .plain ? 0 : 2)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // Not `.disabled`: that greys the answered cards, which must stay readable.
                .allowsHitTesting(!round.isAnswered && player.plays > 0)
                .opacity(!round.isAnswered && player.plays == 0 ? 0.5 : 1)
                .accessibilityLabel("\(word.text), \(word.english)")
                .accessibilityAddTraits(state == .right ? .isSelected : [])
            }
        }
    }

    private enum ChoiceState { case plain, right, wrong }

    private func choiceState(_ side: Int, item: LautpaareItem) -> ChoiceState {
        guard let answer = round.currentAnswer, let pair = content.pair(item.pairID) else { return .plain }
        if side == item.target { return .right }
        return answer.typed == pair.word(side).text ? .wrong : .plain
    }

    private func background(_ state: ChoiceState) -> Color {
        switch state {
        case .plain: Color.secondary.opacity(0.1)
        case .right: Color.green.opacity(0.14)
        case .wrong: Color.red.opacity(0.1)
        }
    }

    private func border(_ state: ChoiceState) -> Color {
        switch state {
        case .plain: .clear
        case .right: .green
        case .wrong: .red.opacity(0.7)
        }
    }

    private func feedback(_ answer: HoerenItem, item: LautpaareItem, pair: LautpaarePair) -> some View {
        let contrast = content.contrast(item.contrastID)
        let more = setup.voices.count > 1 && round.index + 1 < round.items.count ? " Next: a new voice." : ""
        return VStack(spacing: 14) {
            VStack(spacing: 4) {
                if answer.correct {
                    Text("\(Text("Richtig").bold()) · \(Text(answer.expected).bold()).\(more)")
                } else {
                    Text("\(Text("Nicht ganz").bold()) · it was \(Text(answer.expected).bold()), not \(answer.typed).")
                    if let tip = contrast?.tip {
                        Text(tip).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .font(.callout)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(12)
            .background((answer.correct ? Color.green : Color.orange).opacity(0.13),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(spacing: 6) {
                HStack(spacing: 12) {
                    ForEach(0..<2, id: \.self) { side in
                        Button {
                            play(pair.word(side).text, voice: item.voice)
                        } label: {
                            Label(pair.word(side).text, systemImage: "play.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(HoerenTile.tint.opacity(0.12), in: Capsule())
                                .foregroundStyle(HoerenTile.tint)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Play \(pair.word(side).text)")
                    }
                }
                Text("Hear both side by side · in this voice")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button {
                next()
            } label: {
                Text(round.index + 1 < round.items.count ? "Weiter · Next" : "Fertig · Finish")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(HoerenTile.tint)
        }
    }

    // MARK: - Flow

    private func play(_ text: String, voice: String?) {
        player.voice = voice
        player.music = DiktatDevice.musicAvailable ? HoerenMusic(rawValue: musicRaw) : nil
        player.play(text)
    }

    private func playCurrent(after delay: Double) {
        guard let item = round.current, let pair = content.pair(item.pairID) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard round.current?.id == item.id, !round.isAnswered, player.plays == 0 else { return }
            play(pair.word(item.target).text, voice: item.voice)
        }
    }

    private func choose(_ side: Int) {
        guard !round.isAnswered, player.plays > 0 else { return }
        player.stop()
        round.answer(choice: side, replays: player.replays, content: content)
    }

    private func next() {
        player.reset()
        round.advance()
        if round.isFinished {
            saveIfNeeded()
        } else {
            playCurrent(after: 0.35)
        }
    }

    private func again() {
        saveIfNeeded()
        var rng = SystemRandomNumberGenerator()
        let history = (try? modelContext.fetch(FetchDescriptor<HoerenRound>(
            predicate: #Predicate { $0.kindRaw == "lautpaare" })))?.map { (date: $0.date, items: $0.items) } ?? []
        let fresh = LautpaareSetup.make(content: content, history: history, voices: setup.voices, rng: &rng)
        round = LautpaareRound(items: fresh.items)
        saved = false
        startedAt = Date()
        player.reset()
        playCurrent(after: 0.4)
    }

    private func saveIfNeeded() {
        guard !saved, !round.answers.isEmpty else { return }
        saved = true
        let r = HoerenRound(kind: .lautpaare)
        r.sourceRaw = "lautpaare:v\(content.version)"
        r.askedCount = round.answers.count
        r.correctCount = round.right
        r.firstPassCount = round.firstPass
        r.replayCount = round.replays
        r.durationSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        r.items = round.answers
        HoerenScoringService.save(r, in: modelContext)
    }

    /// DEBUG screenshots (`-hoeren.debugOpen lautpaareAnswered|lautpaareRight|lautpaareMidway|
    /// lautpaareFinish`): answers by itself, no sound. Returns true when it did.
    private func applyDebugStage() -> Bool {
        #if DEBUG
        guard let stage = setup.debugStage, !debugApplied else { return false }
        debugApplied = true
        saved = true   // screenshot states are never saved as rounds
        func answer(right: Bool) {
            guard let item = round.current else { return }
            round.answer(choice: right ? item.target : 1 - item.target, replays: 0, content: content)
        }
        switch stage {
        case "answered": answer(right: false)
        case "right": answer(right: true)
        case "midway":
            for i in 0..<8 {
                answer(right: i != 2 && i != 5)
                round.advance()
            }
            answer(right: true)
        case "finish":
            while !round.isFinished {
                answer(right: round.index % 6 != 1)
                round.advance()
            }
        default: return false
        }
        return true
        #else
        return false
        #endif
    }
}

/// The end of a round: the score, each contrast of this round, and the misses.
struct LautpaareFinishView: View {
    let round: LautpaareRound
    let content: LautpaareContent
    let voices: [DiktatVoiceOption]
    let seconds: Int
    let onAgain: () -> Void
    let onDone: () -> Void

    var body: some View {
        let stats = LautpaareStats.contrasts([(date: Date(), items: round.answers)])
        let misses = round.answers.filter { !$0.correct }
        List {
            Section {
                VStack(spacing: 6) {
                    Image(systemName: "ear")
                        .font(.system(size: 34))
                        .foregroundStyle(HoerenTile.tint)
                        .accessibilityHidden(true)
                    Text("\(round.right) von \(round.answers.count) richtig")
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .themedListRow()

            Section {
                ForEach(content.activeContrasts.filter { stats[$0.id] != nil }) { contrast in
                    let s = stats[contrast.id]!
                    HStack {
                        Text(contrast.label).font(.body.weight(.medium))
                        Spacer()
                        Text("\(s.right) / \(s.asked)")
                            .monospacedDigit()
                            .foregroundStyle(s.right == s.asked ? Color.green : Color.secondary)
                    }
                }
            } header: {
                Text("Diese Runde · This round").themedSectionHeader()
            }
            .themedListRow()

            if !misses.isEmpty {
                Section {
                    ForEach(misses) { miss in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(miss.expected).font(.body.weight(.semibold))
                                Text("heard as").font(.caption).foregroundStyle(.secondary)
                                Text(miss.typed).strikethrough().foregroundStyle(.red)
                            }
                            Text(voiceName(miss.voice)).font(.caption).foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Verwechselt · Mixed up").themedSectionHeader()
                } footer: {
                    Text("They come up again first next time.")
                }
                .themedListRow()
            }

            Section {
                Button {
                    onAgain()
                } label: {
                    Text("Noch eine Runde · Another round").font(.headline).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(HoerenTile.tint)
                .listRowBackground(Color.clear)
                Button("Fertig · Done", action: onDone)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
        }
        .themedListScreen()
    }

    private var subtitle: String {
        var parts = ["\(round.firstPass) on the first hearing"]
        if round.replays > 0 { parts.append("\(round.replays) replay\(round.replays == 1 ? "" : "s")") }
        let used = Set(round.answers.compactMap(\.voice)).count
        if used > 1 { parts.append("\(used) voices") }
        return parts.joined(separator: " · ")
    }

    private func voiceName(_ id: String?) -> String {
        guard let id, let v = voices.first(where: { $0.id == id }) else { return "App-Stimme · App voice" }
        return "Stimme · Voice: \(v.name)"
    }
}
