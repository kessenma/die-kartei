// Android's side of the shared `ReadAloudStepView` (Verstanden?, iOS's file, linked) and
// `ReadAloudProbeView`: the recognizer and the playback under iOS's names.
//
// Android's SpeechRecognizer owns the microphone while it listens live, so the learner's own
// recording („Du“) and the recognition can't both come from the microphone at once. Instead the
// reading is recorded first (`GermanMic`: `AudioRecord`, 16 kHz mono 16-bit WAV), and on Stopp that
// file is handed to the recognizer as its audio (`GermanEar.recognizeFile`, Android 13+): the
// on-device recognizer when the phone has German for it, one segmented session over the whole file
// so a pause doesn't end it. If that fails it tries the next way (the phone's default recognizer,
// which may send the audio to Google, then both unsegmented), and remembers the one that worked
// for this app run. Never given the sentence as a hint.
// Android 12 and older can't recognise a file: there the reading is recognised live
// (`AndroidSpeechInput`) and nothing is recorded, so „Du“ and „Beide“ stay off, as on an iPhone
// that couldn't keep its recording.

@testable import DieKarteiCore
import Foundation
import Observation
import SkipFuse
import SwiftUI
import GermanVoice

@MainActor
@Observable
final class ReadAloudRecognizer {
    /// The learner's recording, in the temp folder (iOS: a .caf).
    static let readAloudFileName = "verstanden-du.wav"
    /// The Vorlese-Probe's readings (`start(onFinal:)`), apart from the learner's.
    static let probeFileName = "verstanden-probe.wav"

    private(set) var isRecording = false
    /// Stopped; the recognizer is reading the recording.
    private(set) var finishing = false
    private(set) var level: Double = 0
    private(set) var unavailableMessage: String?
    private(set) var transcript = ""
    /// The way the last reading was recognised, for the probe and the log ("file · on device ·
    /// segmented", "live").
    private(set) var lastRoute: String?
    /// The last reading's audio, and how long its recognition took after Stopp.
    private(set) var lastAudioSeconds: Double = 0
    private(set) var lastWaitSeconds: Double = 0
    private var granted = false

    @ObservationIgnored private var words = SpeechTranscript()
    @ObservationIgnored private var onFinal: ((String) -> Void)?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var recordingPath: String?
    @ObservationIgnored private var recordStarted = Date()
    @ObservationIgnored private var recognizeStarted = Date()
    /// Retries of the current attempt after the service dropped the connection.
    @ObservationIgnored private var retries = 0
    /// Android 12 and older: live recognition, no recording.
    @ObservationIgnored private var live: AndroidSpeechInput?

    /// The ways to recognise a file, best first.
    struct Attempt: Equatable {
        let onDevice: Bool
        let segmented: Bool

        var label: String { "file · " + (onDevice ? "on device" : "default recognizer") + (segmented ? " · segmented" : "") }
    }
    static let attempts = [Attempt(onDevice: true, segmented: true), Attempt(onDevice: false, segmented: true),
                           Attempt(onDevice: true, segmented: false), Attempt(onDevice: false, segmented: false)]
    /// The attempt that worked last (this app run), tried first next time.
    static var working: Int = 0

    var isAvailable: Bool { granted && GermanEar.shared.isAvailable }
    var recognizesOnDevice: Bool {
        if let lastRoute { return lastRoute.contains("on device") }
        return GermanEar.shared.onDeviceAvailable && GermanEar.shared.canRecognizeFiles
    }
    var localeIdentifier: String { "de-DE" }

    /// The microphone permission (asked now, at the moment of use), then whether there's a recognizer.
    func requestAuthorization() async -> Bool {
        guard GermanEar.shared.isAvailable else {
            unavailableMessage = "German speech recognition isn't available on this device."
            return false
        }
        #if os(Android)
        granted = await UIApplication.shared.requestPermission("android.permission.RECORD_AUDIO")
        #else
        granted = false
        #endif
        unavailableMessage = granted ? nil : "Microphone access is required. Allow it in Settings › Apps › Die Kartei › Permissions."
        if granted && !GermanEar.shared.canRecognizeFiles {
            let input = AndroidSpeechInput()
            _ = await input.requestAuthorization()
            live = input
        }
        return granted
    }

    /// The probe's reading: recorded to its own file, recognised the same way as Verstanden?.
    func start(onFinal: @escaping (String) -> Void) {
        start(recordingTo: FileManager.default.temporaryDirectory.appendingPathComponent(Self.probeFileName), onFinal: onFinal)
    }

    /// Record (to `recordingTo`, replacing it) until `stop(waitForFinal:)`, then recognise it.
    func start(recordingTo url: URL?, onFinal: @escaping (String) -> Void) {
        guard !isRecording, !finishing else { return }
        guard isAvailable else {
            unavailableMessage = unavailableMessage ?? "Speech recognition is temporarily unavailable."
            return
        }
        unavailableMessage = nil
        generation += 1
        let mine = generation
        words = SpeechTranscript()
        transcript = ""
        self.onFinal = onFinal
        let path = (url ?? FileManager.default.temporaryDirectory.appendingPathComponent(Self.readAloudFileName)).path
        try? FileManager.default.removeItem(atPath: path)

        if let live {
            // No recognising a file on this phone: listen live, keep no recording.
            lastRoute = "live"
            live.start { [weak self] heard in
                guard let self, mine == self.generation else { return }
                self.isRecording = false
                self.level = 0
                self.transcript = heard
                self.deliver()
            }
            isRecording = live.isRecording
            if !isRecording { unavailableMessage = live.unavailableMessage }
            return
        }

        let started = GermanMic.shared.start(path: path, onLevel: { [weak self] level in
            MainActor.assumeIsolated {
                guard let self, mine == self.generation, self.isRecording else { return }
                self.level = level
            }
        })
        guard started else {
            unavailableMessage = "The microphone couldn't start. Another app may be using it."
            return
        }
        recordingPath = path
        recordStarted = Date()
        isRecording = true
    }

    /// Stop the microphone and recognise the recording. Android reads the whole file after
    /// Stopp, so the wait is longer than iOS's `seconds` (which waits only for the last word):
    /// the result comes when the recognizer is done with the file, or after a watchdog.
    func stop(waitForFinal seconds: Double) {
        if let live, isRecording {
            live.stop()
            return
        }
        guard isRecording, !finishing, let path = recordingPath else { return }
        GermanMic.shared.stop()
        isRecording = false
        level = 0
        finishing = true
        lastAudioSeconds = Date().timeIntervalSince(recordStarted)
        #if DEBUG
        // Testing without a person (the emulator has no microphone): a WAV pushed to
        // files/readaloud-debug.wav stands in for the reading, played as „Du“ and recognised.
        let stand = TutorStore.modelsDirectory.deletingLastPathComponent().appendingPathComponent("readaloud-debug.wav")
        if FileManager.default.fileExists(atPath: stand.path) {
            try? FileManager.default.removeItem(atPath: path)
            try? FileManager.default.copyItem(atPath: stand.path, toPath: path)
            logger.info("ReadAloud: debug, the reading replaced by files/readaloud-debug.wav")
        }
        #endif
        guard let info = GermanMic.wavInfo(path: path) else {
            logger.warning("ReadAloud: the recording at \(path) isn't readable")
            deliver()
            return
        }
        retries = 0
        recognize(path: path, info: info, attempt: Self.working, seconds: max(seconds, 12 + info.seconds * 2))
    }

    /// The Developer path: recognise a WAV file (16-bit mono PCM, e.g. pushed with adb) the same
    /// way as a reading. `onFinal` gets what was heard ("" when nothing, or the file isn't usable).
    func recognize(fileAt url: URL, onFinal: @escaping (String) -> Void) {
        cancel()
        guard let info = GermanMic.wavInfo(path: url.path) else {
            unavailableMessage = "Not a 16-bit mono WAV file: \(url.lastPathComponent)"
            onFinal("")
            return
        }
        unavailableMessage = nil
        generation += 1
        words = SpeechTranscript()
        transcript = ""
        self.onFinal = onFinal
        finishing = true
        lastAudioSeconds = info.seconds
        retries = 0
        recognize(path: url.path, info: info, attempt: Self.working, seconds: 12 + info.seconds * 2)
    }

    private func recognize(path: String, info: WavInfo, attempt index: Int, seconds: Double) {
        generation += 1
        let mine = generation
        let attempt = Self.attempts[index]
        recognizeStarted = Date()
        words = SpeechTranscript()
        transcript = ""
        GermanEar.shared.recognizeFile(
            path: path, dataOffset: info.dataOffset, sampleRate: info.sampleRate,
            onDevice: attempt.onDevice, segmented: attempt.segmented,
            onText: { [weak self] text, isFinal in
                MainActor.assumeIsolated {
                    guard let self, mine == self.generation else { return }
                    self.words.ingest(text, isFinal: isFinal)
                    self.transcript = self.words.text
                }
            },
            onEnd: { [weak self] code in
                MainActor.assumeIsolated {
                    guard let self, mine == self.generation else { return }
                    self.ended(code, path: path, info: info, attempt: index, seconds: seconds)
                }
            })
        // A watchdog: a recognizer that never answers mustn't hold the step.
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard let self, mine == self.generation, self.finishing else { return }
            logger.warning("ReadAloud: no end from the recognizer after \(Int(seconds)) s (\(attempt.label))")
            self.lastRoute = attempt.label
            self.deliver()
        }
    }

    private func ended(_ code: Int, path: String, info: WavInfo, attempt index: Int, seconds: Double) {
        let attempt = Self.attempts[index]
        let heardSomething = !words.text.trimmingCharacters(in: .whitespaces).isEmpty
        switch code {
        case 0, GermanEar.errorNoMatch, GermanEar.errorSpeechTimeout:
            // Done (or nothing in it was speech): this way works.
            Self.working = index
            lastRoute = attempt.label
            deliver()
        case let c where [GermanEar.errorServerDisconnected, GermanEar.errorBusy, GermanEar.errorClient].contains(c) && !heardSomething && retries < 2:
            // The recognition service was still letting go of the last session (it unbinds after
            // each one): a fresh recognizer a moment later works.
            retries += 1
            logger.info("ReadAloud: \(attempt.label) error \(code), trying again")
            GermanEar.shared.releaseFile()
            generation += 1
            let mine = generation
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 400_000_000)
                guard let self, mine == self.generation, self.finishing else { return }
                self.recognize(path: path, info: info, attempt: index, seconds: seconds)
            }
        default:
            logger.warning("ReadAloud: \(attempt.label) ended with error \(code)")
            if code == GermanEar.errorLanguageNotSupported || code == GermanEar.errorLanguageUnavailable, attempt.onDevice {
                // No German speech pack on the phone: ask for it; the default recognizer meanwhile.
                _ = GermanEar.shared.downloadGerman()
            }
            if heardSomething || index + 1 >= Self.attempts.count {
                lastRoute = attempt.label + " · error \(code)"
                if !heardSomething {
                    unavailableMessage = code == GermanEar.errorLanguageUnavailable || code == GermanEar.errorLanguageNotSupported
                        ? "German speech recognition isn't on this phone yet. Add German under Settings › System › Languages › Speech."
                        : "The speech recognizer couldn't read the recording (error \(code))."
                }
                deliver()
            } else {
                recognize(path: path, info: info, attempt: index + 1, seconds: seconds)
            }
        }
    }

    /// Discard the reading (leaving the screen, Überspringen).
    func cancel() {
        generation += 1
        onFinal = nil
        if GermanMic.shared.isRecording { GermanMic.shared.stop() }
        live?.cancel()
        GermanEar.shared.releaseFile()
        isRecording = false
        finishing = false
        level = 0
    }

    private func deliver() {
        generation += 1
        GermanEar.shared.releaseFile()
        isRecording = false
        finishing = false
        level = 0
        lastWaitSeconds = Date().timeIntervalSince(recognizeStarted)
        let final = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        logger.info("ReadAloud: \(self.lastRoute ?? "?") · audio \(String(format: "%.1f", self.lastAudioSeconds)) s · result \(String(format: "%.1f", self.lastWaitSeconds)) s after Stopp · heard „\(final)“")
        let callback = onFinal
        onFinal = nil
        callback?(final)
    }
}

/// Plays the learner's recording („Du“), the sentence in the Diktat's voice („Stimme“), or both
/// back to back („Beide“: you first, then the voice), as iOS's. The recording plays through
/// `GermanMic` (`MediaPlayer`), the voice through the Hören player.
@MainActor
@Observable
final class ReadAloudPlayback {
    enum Part { case du, stimme, beide }

    private(set) var playing: Part?

    @ObservationIgnored private let voicePlayer = HoerenPlayer()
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
            GermanMic.shared.play(path: recording.path) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.generation == mine else { return }
                    self.playing = nil
                }
            }
        case .beide:
            GermanMic.shared.play(path: recording.path) {
                // A short breath between the two.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { speakVoice() }
            }
        }
    }

    func stop() {
        generation += 1
        GermanMic.shared.stopPlaying()
        voicePlayer.stop()
        playing = nil
    }
}
