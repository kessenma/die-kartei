import Foundation
import Speech
import AVFoundation

/// On-device German speech-to-text for the conversation feature, Say it, and Diktat's
/// Verstanden? (which also keeps the audio, `start(recordingTo:)`, to play the learner back).
/// Tap to start, tap to stop; the final transcript is delivered via `onFinal`.
/// No contextual strings are ever set: the recognizer must not be told what to expect.
@Observable
@MainActor
final class SpeechRecognitionService {

    enum Availability {
        case unknown
        case ready
        case denied(String)
        case unavailable(String)
    }

    /// Live partial transcript shown while recording.
    private(set) var transcript: String = ""
    private(set) var isRecording = false
    private(set) var availability: Availability = .unknown
    /// Audio input level (0…1), updated while recording for a simple meter animation.
    private(set) var level: Double = 0

    private let recognizer: SFSpeechRecognizer?
    private let audioEngine = AVAudioEngine()

    init(localeIdentifier: String = "de-DE") {
        self.recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier))
    }
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var onFinal: ((String) -> Void)?
    private var hasDelivered = false
    // Bumped every time we (re)create the recognition task. Callbacks from a task that
    // was swapped out by `restart()` / `appendPunctuation(_:)` carry a stale value and
    // are ignored, so their cancellation error can't tear down the live session.
    private var recognitionGeneration = 0
    /// Verstanden?: the microphone's audio is also written here while recording (nil: not kept).
    private var recordFile: AVAudioFile?
    /// `stop(waitForFinal:)`: audio has ended, the recognizer's final result is awaited.
    private(set) var finishing = false

    // On-device recognition resets `formattedString` after each pause/utterance, so the whole
    // spoken turn is accumulated in `SpeechTranscript` (shared with Android).
    private var words = SpeechTranscript()

    var isAvailable: Bool {
        if case .ready = availability { return true }
        return false
    }

    /// Recognition runs on the device for this language (no audio leaves the phone).
    var recognizesOnDevice: Bool { recognizer?.supportsOnDeviceRecognition ?? false }

    /// The recognizer's language, for the probe's report.
    var localeIdentifier: String { recognizer?.locale.identifier ?? "?" }

    // MARK: - Authorization

    /// Request microphone + speech-recognition permission. Returns true if both granted.
    @discardableResult
    func requestAuthorization() async -> Bool {
        guard recognizer != nil else {
            availability = .unavailable("German speech recognition isn’t available on this device.")
            return false
        }

        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        guard speechStatus == .authorized else {
            availability = .denied("Speech recognition permission is required. Enable it in Settings › Privacy › Speech Recognition.")
            return false
        }

        let micGranted = await requestMicPermission()
        guard micGranted else {
            availability = .denied("Microphone access is required. Enable it in Settings › Privacy › Microphone.")
            return false
        }

        availability = .ready
        return true
    }

    private func requestMicPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            if #available(iOS 17.0, *) {
                AVAudioApplication.requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            } else {
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        }
    }

    // MARK: - Recording

    func start(onFinal: @escaping (String) -> Void) {
        start(recordingTo: nil, onFinal: onFinal)
    }

    /// `recordingTo`: also write the microphone's audio to this file (a `.caf`), for Verstanden?'s
    /// „Du“ playback. The file is complete once `onFinal` has run.
    func start(recordingTo recordURL: URL?, onFinal: @escaping (String) -> Void) {
        guard !isRecording else { return }
        guard let recognizer, recognizer.isAvailable else {
            availability = .unavailable("Speech recognition is temporarily unavailable. Check your connection and try again.")
            return
        }

        self.onFinal = onFinal
        self.hasDelivered = false
        self.transcript = ""
        self.words = SpeechTranscript()
        self.finishing = false

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            if let recordURL {
                let format = audioEngine.inputNode.outputFormat(forBus: 0)
                try? FileManager.default.removeItem(at: recordURL)
                recordFile = try AVAudioFile(forWriting: recordURL, settings: format.settings,
                                             commonFormat: format.commonFormat, interleaved: format.isInterleaved)
            }

            try startRecognitionTask(with: recognizer)
            isRecording = true
        } catch {
            availability = .unavailable("Couldn’t start recording: \(error.localizedDescription)")
            teardownAudio()
            isRecording = false
        }
    }

    /// Build a fresh recognition request + task on the audio engine, starting the engine
    /// if it isn't already running. Shared by `start()`, `restart()`, and `appendPunctuation(_:)`.
    private func startRecognitionTask(with recognizer: SFSpeechRecognizer) throws {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        // Let the recognizer insert commas/periods/question marks from prosody, so a spoken
        // "Ich glaube, dass…" doesn't come back comma-less and read as an error downstream.
        request.addsPunctuation = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        let file = recordFile
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            try? file?.write(from: buffer)
            let rms = Self.rms(of: buffer)
            Task { @MainActor in self?.level = rms }
        }

        if !audioEngine.isRunning {
            audioEngine.prepare()
            try audioEngine.start()
        }

        recognitionGeneration += 1
        let generation = recognitionGeneration
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                // Ignore callbacks from a task we've since swapped out (restart / punctuation).
                guard generation == self.recognitionGeneration else { return }
                if let result {
                    self.ingest(result.bestTranscription.formattedString, isFinal: result.isFinal)
                    // Stopping with `waitForFinal`: the final result is the one to deliver.
                    if result.isFinal && self.finishing { self.deliverAndTeardown() }
                }
                if error != nil {
                    // Deliver whatever we have on error (often just "no speech").
                    self.deliverAndTeardown()
                }
            }
        }
    }

    /// Tear down the in-flight recognition (task + request) without stopping the audio
    /// engine or delivering a result — used to swap in a fresh recognizer mid-recording.
    private func resetRecognitionTask() {
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
    }

    /// Stop recording and deliver the current transcript.
    func stop() {
        guard isRecording else { return }
        deliverAndTeardown()
    }

    /// Stop the microphone, then wait up to `waitForFinal` seconds for the recognizer's final
    /// result before delivering (the last word is often still a partial guess when the learner
    /// taps stop). Verstanden? uses it; chat keeps the immediate `stop()`.
    func stop(waitForFinal seconds: Double) {
        guard isRecording, !finishing else { return }
        finishing = true
        level = 0
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        recordFile = nil
        request?.endAudio()
        let generation = recognitionGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self, self.finishing, generation == self.recognitionGeneration else { return }
            self.deliverAndTeardown()
        }
    }

    /// Discard everything spoken so far and keep listening from scratch — for when the
    /// learner doesn't like what they said. The mic stays open; only the transcript resets.
    func restart() {
        guard isRecording, let recognizer else { return }
        resetRecognitionTask()
        words = SpeechTranscript()
        transcript = ""
        level = 0
        try? startRecognitionTask(with: recognizer)
    }

    /// Append a punctuation mark (e.g. "." or "?") to the running transcript. On-device
    /// recognition doesn't add end punctuation, so this lets the learner mark sentence
    /// boundaries while speaking — it matters in German, where "?" vs "." changes the meaning.
    func appendPunctuation(_ mark: String) {
        guard isRecording, let recognizer, let next = words.punctuated(mark) else { return }
        // Swap in a fresh recognizer so the in-progress utterance isn't re-delivered (and
        // re-appended) after we fold it into the committed text with its new mark.
        resetRecognitionTask()
        words = next
        transcript = words.text
        level = 0
        try? startRecognitionTask(with: recognizer)
    }

    /// Fold one recognizer result into the turn (`SpeechTranscript.ingest`).
    private func ingest(_ raw: String, isFinal: Bool) {
        words.ingest(raw, isFinal: isFinal)
        transcript = words.text
    }

    /// Cancel without delivering a result (e.g. leaving the screen).
    func cancel() {
        onFinal = nil
        hasDelivered = true
        finishing = false
        teardownAudio()
        task?.cancel()
        task = nil
        request = nil
        isRecording = false
        transcript = ""
        words = SpeechTranscript()
        level = 0
    }

    private func deliverAndTeardown() {
        guard !hasDelivered else { return }
        hasDelivered = true
        finishing = false

        request?.endAudio()
        teardownAudio()
        task?.finish()
        task = nil
        request = nil
        isRecording = false
        level = 0

        let final = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        let callback = onFinal
        onFinal = nil
        callback?(final)
    }

    private func teardownAudio() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        // Closes the recording (the file is written out when the last reference goes).
        recordFile = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private static func rms(of buffer: AVAudioPCMBuffer) -> Double {
        guard let channel = buffer.floatChannelData?[0] else { return 0 }
        let count = Int(buffer.frameLength)
        guard count > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<count { sum += channel[i] * channel[i] }
        let rms = (sum / Float(count)).squareRoot()
        // Map to a roughly 0…1 range for the meter.
        return Double(min(1, max(0, rms * 12)))
    }
}
