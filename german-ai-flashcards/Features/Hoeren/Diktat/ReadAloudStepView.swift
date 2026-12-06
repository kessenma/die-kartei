//
//  ReadAloudStepView.swift
//  german-ai-flashcards
//
//  Verstanden? · Read it aloud (docs/ON_DEVICE_AI.md ▸ 3): under a revealed Diktat sentence,
//  „Jetzt du“: tap the microphone, read the sentence, tap to stop. The system speech recognizer
//  (`SpeechRecognitionService`, de-DE, on the device where supported) writes down what it heard,
//  and `ReadAloudCheck` shows each word as understood or not, what was heard for the missed ones,
//  and the learner's own recording („Du“) beside the Diktat's voice („Stimme“).
//
//  No score and never „falsch“: a recognizer is not a teacher. The expected sentence is never
//  given to the recognizer. The counts go on the Diktat item (`HoerenItem.readAloud`) and nowhere
//  else: not the schedule, not `LearnerProfile.grammar`, not the coach's slips. The recording is a
//  temp file, overwritten by the next one and never stored or synced.
//
//  iOS only (the shared `DiktatView` asks for it through `readAloudStep`; Android draws nothing).
//  Debug stages (`-hoeren.debugOpen readAloud…`): idle, a fake recording, a canned result, denied.
//

import AVFoundation
import SwiftUI

struct ReadAloudStepView: View {
    let sentence: String
    /// The voice that read the Diktat item (nil: the app's), for „Stimme“.
    let voice: String?
    let music: HoerenMusic?
    let isLast: Bool
    var debugStage: String? = nil
    /// A reading finished: its counts for the Diktat item.
    let onRead: (ReadAloudRecord) -> Void
    /// Bring this card into view (its result may sit under the fold).
    let onShow: () -> Void
    let onNext: () -> Void

    @State private var recognizer = SpeechRecognitionService()
    @State private var playback = ReadAloudPlayback()
    @State private var result: ReadAloudResult?
    @State private var tries = 0
    @State private var startedAt: Date?
    @State private var levels: [Double] = []
    @State private var hasRecording = false
    @State private var problem: String?
    /// Debug: the recording look without a microphone.
    @State private var fakeRecording = false

    /// The one recording, overwritten by the next.
    static let recordingURL = FileManager.default.temporaryDirectory.appendingPathComponent("verstanden-du.caf")
    /// A reading stops by itself after this long.
    static let maxSeconds: Double = 30

    static let understoodColor = Color(light: 0x1E7B34, dark: 0x5FD27A)

    private var recording: Bool { recognizer.isRecording || fakeRecording }

    var body: some View {
        VStack(spacing: 14) {
            if let result {
                resultCard(result)
                compareRow
                note
                HStack(spacing: 12) {
                    Button {
                        again()
                    } label: {
                        Self.twoLine("Nochmal", "Again")
                    }
                    .buttonStyle(.bordered)
                    Button {
                        leave()
                    } label: {
                        Self.twoLine(isLast ? "Fertig" : "Weiter", isLast ? "Finish" : "Next")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .controlSize(.large)
                .tint(HoerenTile.tint)
                Text("Kept in its own stats · never touches your cards or your level")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                turnCard
                HStack(spacing: 12) {
                    Button {
                        leave()
                    } label: {
                        Self.twoLine("Überspringen", "Skip")
                    }
                    .buttonStyle(.bordered)
                    Button {
                        toggle()
                    } label: {
                        Self.twoLine(recording ? "Stopp" : "Aufnehmen", recording ? "Stop" : "Record")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(recognizer.finishing)
                }
                .controlSize(.large)
                .tint(HoerenTile.tint)
                Text("Optional step · switch it off in Diktat's options (Verstanden?)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .onChange(of: recognizer.level) { _, level in
            guard recognizer.isRecording else { return }
            levels.append(level)
            if levels.count > Self.bars { levels.removeFirst(levels.count - Self.bars) }
        }
        .task(id: startedAt) {
            // A reading stops by itself.
            guard startedAt != nil else { return }
            try? await Task.sleep(for: .seconds(Self.maxSeconds))
            if recognizer.isRecording { recognizer.stop(waitForFinal: 1.2) }
        }
        .onAppear(perform: runDebug)
        .onDisappear {
            recognizer.cancel()
            playback.stop()
        }
    }

    // MARK: - Jetzt du

    private static let bars = 28

    /// A button's German word with its English under it (two side by side don't fit „A · B“).
    static func twoLine(_ german: String, _ english: String) -> some View {
        VStack(spacing: 1) {
            Text(german).font(.headline)
            Text(english).font(.caption2).opacity(0.8)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(german), \(english)")
    }

    private var turnCard: some View {
        VStack(spacing: 10) {
            Text("Jetzt du · Your turn")
                .font(.title3.weight(.bold))
            Text("Read the sentence aloud")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button(action: toggle) {
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(recording ? 0.18 : 0.10))
                        .frame(width: 112, height: 112)
                    Circle()
                        .fill(Color.red)
                        .frame(width: 84, height: 84)
                    Image(systemName: recording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(recognizer.finishing)
            .spokenAs(recording ? "Stop recording" : "Record yourself reading the sentence")
            .padding(.vertical, 4)

            if recording {
                meter
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let seconds = Int(context.date.timeIntervalSince(startedAt ?? context.date))
                    Text("\(seconds / 60):" + String(format: "%02d", seconds % 60) + " · tap to stop")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            } else if recognizer.finishing {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Reading what it heard…").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text("Tap the microphone, read the sentence, tap again to stop.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let problem {
                Label(problem, decorativeSystemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .themedCard()
    }

    /// The input level as red bars, newest on the right (fake in the debug recording).
    private var meter: some View {
        TimelineView(.animation(minimumInterval: 0.08, paused: !fakeRecording)) { context in
            let values: [Double] = fakeRecording
                ? (0..<Self.bars).map { i in
                    let t = context.date.timeIntervalSinceReferenceDate * 6 + Double(i) * 0.7
                    return 0.25 + 0.6 * abs(sin(t) * cos(t * 0.37 + Double(i)))
                }
                : Array(repeating: 0, count: max(0, Self.bars - levels.count)) + levels
            HStack(alignment: .center, spacing: 3) {
                ForEach(Array(values.enumerated()), id: \.offset) { _, v in
                    Capsule()
                        .fill(Color.red)
                        .frame(width: 4, height: 6 + 30 * min(1, max(0, v)))
                }
            }
            .frame(height: 38)
        }
        .accessibilityHidden(true)
    }

    // MARK: - What it heard

    private func resultCard(_ r: ReadAloudResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Verstanden · Understood")
                .font(.caption)
                .foregroundStyle(.secondary)

            WrapLayout(spacing: 7) {
                ForEach(r.words) { word in
                    wordView(word)
                }
            }
            .accessibilityElement(children: .combine)

            HStack(spacing: 14) {
                countLabel(Self.understoodColor, "\(r.understoodCount) verstanden")
                if r.missedCount > 0 {
                    countLabel(.secondary, "\(r.missedCount) nicht verstanden")
                }
            }
            .font(.caption)

            heardBox(r)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
    }

    private func wordView(_ word: ReadAloudWord) -> some View {
        Text(word.leading + word.text + word.trailing)
            .font(.title3)
            .foregroundStyle(word.understood ? Self.understoodColor : Color.secondary)
            .strikethrough(!word.understood, color: .secondary)
            .accessibilityLabel(word.text + (word.understood ? "" : ", not understood"))
    }

    private func countLabel(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).foregroundStyle(color)
        }
    }

    /// „Gehört · Heard“: the recognizer's words around the misses, the unmatched ones bold.
    @ViewBuilder
    private func heardBox(_ r: ReadAloudResult) -> some View {
        let line = heardLine(r)
        if let line {
            line
                .font(.callout)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func heardLine(_ r: ReadAloudResult) -> Text? {
        if r.nothingHeard {
            return Text("Nothing was heard. Try again a little closer to the microphone.")
        }
        if r.allUnderstood {
            return Text("Every word understood.")
        }
        var out = AttributedString()
        if let parts = r.heardSnippet {
            out += AttributedString("Heard: „")
            for (k, part) in parts.enumerated() {
                var piece = AttributedString(part.text)
                if part.unmatched { piece.inlinePresentationIntent = .stronglyEmphasized }
                out += piece
                if k < parts.count - 1, part.text != "…" { out += AttributedString(" ") }
            }
            out += AttributedString("“")
        }
        let unheard = r.missedUnheard
        if !unheard.isEmpty {
            if !out.characters.isEmpty { out += AttributedString(". ") }
            out += AttributedString("Nothing heard for „" + unheard.joined(separator: "“, „") + "“.")
        }
        return out.characters.isEmpty ? nil : Text(out)
    }

    private var compareRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Vergleichen · Compare")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                compareButton("Du", part: .du, symbol: "play.fill")
                    .disabled(!hasRecording)
                compareButton("Stimme", part: .stimme, symbol: "play.fill")
                compareButton("Beide", part: .beide, symbol: "forward.fill")
                    .disabled(!hasRecording)
            }
            if !hasRecording {
                Text("Your recording couldn't be kept this time.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func compareButton(_ title: String, part: ReadAloudPlayback.Part, symbol: String) -> some View {
        let active = playback.playing == part
        return Button {
            if active {
                playback.stop()
            } else {
                playback.play(part, recording: Self.recordingURL, sentence: sentence, voice: voice, music: music)
            }
        } label: {
            Label(title, decorativeSystemImage: active ? "stop.fill" : symbol)
                .font(.callout.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.regular)
        .tint(.blue)
        .accessibilityHint(part == .du ? "Plays your recording" : part == .stimme ? "Plays the voice" : "Plays your recording, then the voice")
    }

    private var note: some View {
        Text("A recognizer is not a teacher: it fixes some slips by itself and is hard on accents. „Nicht verstanden“ means the machine didn't catch it, not that you were wrong.")
            .font(.footnote)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.yellow.opacity(0.16), in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Flow

    private func toggle() {
        if fakeRecording {
            fakeRecording = false
            return
        }
        if recognizer.isRecording {
            recognizer.stop(waitForFinal: 1.2)
            return
        }
        Task { await startRecording() }
    }

    private func startRecording() async {
        playback.stop()
        if !recognizer.isAvailable {
            let granted = await recognizer.requestAuthorization()
            guard granted else {
                problem = recognizer.unavailableMessage ?? "Microphone and speech recognition access are needed to read aloud."
                return
            }
        }
        problem = nil
        levels = []
        startedAt = Date()
        recognizer.start(recordingTo: Self.recordingURL) { heard in
            finish(heard)
        }
        if !recognizer.isRecording {
            problem = recognizer.unavailableMessage ?? "Recording couldn't start."
            startedAt = nil
        } else {
            onShow()
        }
    }

    private func finish(_ heard: String) {
        startedAt = nil
        tries += 1
        let checked = ReadAloudCheck.compare(reference: sentence, heard: heard)
        hasRecording = FileManager.default.fileExists(atPath: Self.recordingURL.path)
        result = checked
        onRead(checked.record(tries: tries))
        onShow()
    }

    private func again() {
        playback.stop()
        result = nil
        if debugStage != nil {
            fakeRecording = true
            startedAt = Date()
            return
        }
        Task { await startRecording() }
    }

    private func leave() {
        recognizer.cancel()
        playback.stop()
        onNext()
    }

    /// `-hoeren.debugOpen readAloud…`: the states the simulator (no microphone) can't reach.
    private func runDebug() {
        #if DEBUG
        switch debugStage {
        case "readAloudRecording":
            fakeRecording = true
            startedAt = Date().addingTimeInterval(-3)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { onShow() }
        case "readAloudResult":
            let heard = UserDefaults.standard.string(forKey: "hoeren.debugHeard")
                ?? "Wir fahren am Wochenende zu meiner Grußmutter nach Wirzburg"
            tries = 1
            let checked = ReadAloudCheck.compare(reference: sentence, heard: heard)
            result = checked
            // No microphone in the simulator: the buttons look as they would with a recording.
            hasRecording = true
            onRead(checked.record(tries: tries))
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { onShow() }
        case "readAloudDenied":
            problem = "Microphone access is required. Enable it in Settings › Privacy › Microphone."
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { onShow() }
        case "readAloud":
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { onShow() }
        default:
            break
        }
        #endif
    }
}

/// Plays the learner's recording („Du“), the sentence in the Diktat's voice („Stimme“), or both
/// back to back („Beide“: you first, then the voice).
@MainActor
@Observable
final class ReadAloudPlayback: NSObject, AVAudioPlayerDelegate {
    enum Part { case du, stimme, beide }

    private(set) var playing: Part?

    @ObservationIgnored private var audio: AVAudioPlayer?
    @ObservationIgnored private let voicePlayer = HoerenPlayer()
    @ObservationIgnored private var afterDu: (() -> Void)?
    @ObservationIgnored private var generation = 0

    func play(_ part: Part, recording: URL, sentence: String, voice: String?, music: HoerenMusic?) {
        stop()
        generation += 1
        let mine = generation
        playing = part
        let speakVoice = { [weak self] in
            guard let self, self.generation == mine else { return }
            self.voicePlayer.voice = voice
            self.voicePlayer.music = music
            self.voicePlayer.play(sentence) { [weak self] in
                guard let self, self.generation == mine else { return }
                self.playing = nil
            }
        }
        switch part {
        case .stimme:
            speakVoice()
        case .du:
            playRecording(recording) { [weak self] in
                guard let self, self.generation == mine else { return }
                self.playing = nil
            }
        case .beide:
            playRecording(recording) {
                // A short breath between the two.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { speakVoice() }
            }
        }
    }

    private func playRecording(_ url: URL, then: @escaping () -> Void) {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        guard let player = try? AVAudioPlayer(contentsOf: url) else {
            playing = nil
            return
        }
        player.delegate = self
        audio = player
        afterDu = then
        player.play()
    }

    func stop() {
        generation += 1
        audio?.stop()
        audio = nil
        afterDu = nil
        voicePlayer.stop()
        playing = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            let next = self.afterDu
            self.afterDu = nil
            self.audio = nil
            next?()
        }
    }
}
