import Foundation
import Observation
import SkipFuse
import SwiftUI
@testable import DieKarteiCore
import GermanVoice

// Android's listening, in one place (docs/SPRECHSPIELE.md ▸ C): Parakeet TDT 0.6B v3 when the
// learner has downloaded it (Settings ▸ Model ▸ Speech recognition) and it's switched on, else
// Android's own SpeechRecognizer (`AndroidSpeechInput`). Every screen that listens asks
// `GermanListener` for its input instead of making one, so all of them follow that choice.

/// The entry point: `GermanListener.makeInput()` for a spoken turn (any `SpeechInput` user: the
/// conversation, the games' Speak modes, dictation), `transcribeFile` for a recording.
@MainActor
enum GermanListener {
    /// Parakeet is on the phone and switched on.
    static var usesParakeet: Bool {
        ParakeetStore.shared.isOnDevice && ParakeetStore.shared.enabled
    }

    /// A learner's spoken turn: Parakeet, or Android's recognizer when Parakeet isn't there (or
    /// can't load: the Parakeet input falls back to it by itself).
    static func makeInput() -> any SpeechInput {
        #if DEBUG
        // The emulator's microphone hears nothing: `conversation.debugVoice` (set in
        // shared_prefs/defaults.xml) gives a chat a scripted mic with canned German, as iOS's
        // simulator gets with `-conversation.debugVoice` (docs/SPRECHSPIELE.md ▸ B).
        if let state = UserDefaults.standard.string(forKey: "conversation.debugVoice"), !state.isEmpty {
            return ScriptedSpeechInput(lines: ["Ich gehe heute Abend mit meiner Schwester ins Kino",
                                               "Wir sehen einen Film über einen Koch in Paris",
                                               "Danach essen wir vielleicht noch eine Pizza"], wordInterval: 0.35)
        }
        #endif
        return usesParakeet ? ParakeetSpeechInput() : AndroidSpeechInput()
    }

    /// Load Parakeet ahead of the first turn (a screen that will listen soon calls this when it
    /// opens), so the mic opens without the 2–4 s load. A no-op when Parakeet isn't in use.
    static func prepare() {
        guard usesParakeet else { return }
        Task { _ = await ParakeetStore.shared.ensureLoaded() }
    }

    /// The screen that listened is gone: let go of Parakeet (docs/SPRECHSPIELE.md ▸ C ▸ Memory).
    static func release() {
        ParakeetStore.shared.unload()
    }

    /// A recorded 16-bit mono WAV to text with Parakeet, or nil when Parakeet isn't in use or
    /// can't load: the caller then uses `GermanEar.recognizeFile` as before.
    static func transcribeFile(path: String) async -> String? {
        guard usesParakeet, await ParakeetStore.shared.ensureLoaded() else { return nil }
        return await withCheckedContinuation { continuation in
            ParakeetEar.shared.transcribeFile(path: path) { text, _, _ in
                continuation.resume(returning: text)
            }
        }
    }
}

// MARK: - The download and the loaded model

/// Parakeet's files on the phone (`files/models/parakeet-tdt-0.6b-v3-int8/`), their download
/// (as the tutors': resumable, checked, a user-initiated transfer), the on/off switch, and the
/// loaded model.
@Observable
@MainActor
final class ParakeetStore {
    static let shared = ParakeetStore()

    enum LoadState: Equatable { case idle, loading, ready, failed(String) }

    /// Listen with Parakeet when it's on the phone. On unless switched off on the models screen.
    var enabled: Bool = UserDefaults.standard.object(forKey: ParakeetCatalog.enabledKey) as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(enabled, forKey: ParakeetCatalog.enabledKey)
            if !enabled { unload() }
        }
    }
    private(set) var download: TutorStore.Download?
    private(set) var state: LoadState = .idle
    /// Bumped when the folder may have changed.
    private(set) var filesVersion = 0
    private var downloadTask: Task<Void, Never>?
    private var waiters: [CheckedContinuation<Bool, Never>] = []

    /// The least free memory a load needs (the model takes ~700 MB once loaded; measured on the
    /// emulator, docs/SPRECHSPIELE.md ▸ C ▸ Memory). Below it the turn uses Android's recognizer.
    static let loadFloorBytes: Int64 = 1_000_000_000

    static var folder: URL {
        TutorStore.modelsDirectory.appendingPathComponent(ParakeetCatalog.folderName, isDirectory: true)
    }

    static func url(for file: ParakeetCatalog.File) -> URL {
        folder.appendingPathComponent(file.release.fileName)
    }

    var isOnDevice: Bool {
        _ = filesVersion
        return ParakeetCatalog.files.allSatisfy { FileManager.default.fileExists(atPath: Self.url(for: $0).path) }
    }

    /// Bytes already on the phone (finished files and partial ones), for "Resume".
    var savedBytes: Int64 {
        _ = filesVersion
        return ParakeetCatalog.files.reduce(Int64(0)) { sum, file in
            let url = Self.url(for: file)
            if FileManager.default.fileExists(atPath: url.path) { return sum + file.release.bytes }
            return sum + GGUFDownloader.resumableBytes(for: url)
        }
    }

    func refresh() { filesVersion += 1 }

    /// Downloads the missing files one after the other, each checked against its SHA-256.
    func startDownload() {
        guard downloadTask == nil else { return }
        let total = ParakeetCatalog.totalBytes
        download = .running(savedBytes)
        let hold = "model-parakeet"
        downloadTask = Task {
            await TutorStore.shared.askForNotificationsOnce()
            let work = BackgroundWork.shared
            _ = work.beginTransfer(hold, title: "Downloading Parakeet", bytes: total - savedBytes)
            do {
                for file in ParakeetCatalog.files {
                    let url = Self.url(for: file)
                    if FileManager.default.fileExists(atPath: url.path) { continue }
                    let before = ParakeetCatalog.files.prefix { $0 != file }.reduce(Int64(0)) { $0 + $1.release.bytes }
                    try await GGUFDownloader().downloadResuming(file.release, from: file.url, to: url, onProgress: { [weak self] bytes in
                        self?.download = .running(before + bytes)
                        BackgroundWork.shared.updateTransfer(hold, done: before + bytes, total: total)
                    }, onWaiting: { [weak self] seconds in
                        guard let self else { return }
                        self.download = .waiting(saved: self.savedBytes, retryIn: Int(seconds))
                    })
                }
                download = nil
            } catch is CancellationError {
                download = nil
            } catch {
                download = .failed(error.localizedDescription)
            }
            work.endTransfer(hold)
            downloadTask = nil
            filesVersion += 1
        }
    }

    func cancelDownload() { downloadTask?.cancel() }

    func delete() {
        unload()
        downloadTask?.cancel()
        try? FileManager.default.removeItem(at: Self.folder)
        download = nil
        filesVersion += 1
    }

    /// Loads Parakeet if it isn't loaded. False when it isn't on the phone, the phone is short of
    /// memory right now, or the load fails: the caller listens with Android's recognizer then.
    func ensureLoaded() async -> Bool {
        if ParakeetEar.shared.isLoaded {
            state = .ready
            return true
        }
        guard isOnDevice, enabled else { return false }
        if state == .loading {
            return await withCheckedContinuation { waiters.append($0) }
        }
        let free = DeviceFacts.shared.availableMemoryBytes
        if free > 0, free < Self.loadFloorBytes {
            logger.warning("Parakeet: \(free / 1_000_000) MB free, below the floor; Android's recognizer this time")
            state = .failed("Not enough free memory right now.")
            return false
        }
        state = .loading
        let threads = max(1, min(4, ProcessInfo.processInfo.activeProcessorCount))
        let ok: Bool = await withCheckedContinuation { continuation in
            ParakeetEar.shared.load(folder: Self.folder.path, threads: threads) { ok in
                continuation.resume(returning: ok)
            }
        }
        state = ok ? .ready : .failed("Parakeet couldn't load.")
        logger.info("Parakeet: load \(ok ? "ok" : "failed"), rss \(ParakeetEar.residentMB()) MB")
        let waiting = waiters
        waiters = []
        for w in waiting { w.resume(returning: ok) }
        return ok
    }

    func unload() {
        guard ParakeetEar.shared.isLoaded else { return }
        ParakeetEar.shared.unload()
        state = .idle
    }
}

// MARK: - A spoken turn through Parakeet

/// The learner's spoken turn with Parakeet (iOS `SpeechRecognitionService`, Android's
/// `AndroidSpeechInput`): tap to start, tap to stop (or the hands-free pause), each stretch of
/// speech folded into the turn through the shared `SpeechTranscript`. While a voice is coming in
/// the transcript ends in „…“ (the text follows at the pause). When Parakeet can't load, the turn
/// goes to Android's recognizer instead.
@MainActor
@Observable
final class ParakeetSpeechInput: SpeechInput, SpeechActivityReporting {
    private(set) var transcript = ""
    private(set) var isRecording = false
    private(set) var level: Double = 0
    private(set) var unavailableMessage: String?
    private(set) var hearsSpeech = false
    private var granted = false

    @ObservationIgnored private var words = SpeechTranscript()
    @ObservationIgnored private var onFinal: ((String) -> Void)?
    @ObservationIgnored private var generation = 0
    /// Android's recognizer, for a turn Parakeet can't take.
    @ObservationIgnored private var fallback: AndroidSpeechInput?

    var isAvailable: Bool { granted }

    func requestAuthorization() async -> Bool {
        #if os(Android)
        granted = await UIApplication.shared.requestPermission("android.permission.RECORD_AUDIO")
        #else
        granted = false
        #endif
        unavailableMessage = granted ? nil : "Microphone access is required. Allow it in Settings › Apps › Die Kartei › Permissions."
        return granted
    }

    func start(onFinal: @escaping (String) -> Void) {
        guard !isRecording else { return }
        guard granted else {
            unavailableMessage = unavailableMessage ?? "Microphone access is required."
            return
        }
        self.onFinal = onFinal
        words = SpeechTranscript()
        transcript = ""
        isRecording = true
        generation += 1
        let mine = generation
        Task {
            let ready = await ParakeetStore.shared.ensureLoaded()
            guard mine == self.generation, self.isRecording else { return }
            if ready {
                self.listen(mine)
            } else {
                self.useFallback()
            }
        }
    }

    private func listen(_ mine: Int) {
        let started = ParakeetEar.shared.listen(
            onText: { [weak self] text, isFinal in
                MainActor.assumeIsolated {
                    guard let self, mine == self.generation, self.isRecording else { return }
                    self.words.ingest(text, isFinal: isFinal)
                    self.show()
                }
            },
            onSpeaking: { [weak self] speaking in
                MainActor.assumeIsolated {
                    guard let self, mine == self.generation, self.isRecording else { return }
                    self.hearsSpeech = speaking
                    self.show()
                }
            },
            onLevel: { [weak self] level in
                MainActor.assumeIsolated {
                    guard let self, mine == self.generation else { return }
                    self.level = level
                }
            },
            onEnd: { [weak self] code in
                MainActor.assumeIsolated {
                    guard let self, mine == self.generation else { return }
                    if code != 0 { logger.warning("ParakeetSpeechInput: ended with \(code)") }
                    if code == ParakeetEar.errorPermission { self.unavailableMessage = "Microphone access is required." }
                    self.deliver()
                }
            })
        if !started { useFallback() }
    }

    private func show() {
        transcript = hearsSpeech ? (words.text.isEmpty ? "…" : words.text + " …") : words.text
    }

    /// Parakeet couldn't take this turn: Android's recognizer takes it, delivering to the same place.
    private func useFallback() {
        logger.info("ParakeetSpeechInput: Android's recognizer for this turn")
        let backup = fallback ?? AndroidSpeechInput()
        fallback = backup
        Task {
            if !backup.isAvailable { _ = await backup.requestAuthorization() }
            let mine = self.generation
            backup.start { [weak self] text in
                guard let self, mine == self.generation else { return }
                self.words = SpeechTranscript()
                self.words.ingest(text, isFinal: true)
                self.fallbackActive = false
                self.deliver()
            }
            self.fallbackActive = true
            self.mirrorFallback(mine)
        }
    }

    @ObservationIgnored private var fallbackActive = false

    /// Shows the fallback's live transcript and level as this input's own.
    private func mirrorFallback(_ mine: Int) {
        Task {
            while self.fallbackActive, mine == self.generation, let backup = self.fallback {
                self.transcript = backup.transcript
                self.level = backup.level
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
    }

    func stop() {
        guard isRecording else { return }
        if fallbackActive, let backup = fallback {
            backup.stop()
            return
        }
        if ParakeetEar.shared.isListening {
            // The last stretch is transcribed, then `onEnd(0)` delivers.
            ParakeetEar.shared.stop()
        } else {
            deliver()
        }
    }

    func restart() {
        guard isRecording else { return }
        if fallbackActive, let backup = fallback {
            backup.restart()
            return
        }
        ParakeetEar.shared.cancel()
        words = SpeechTranscript()
        transcript = ""
        hearsSpeech = false
        level = 0
        generation += 1
        listen(generation)
    }

    func appendPunctuation(_ mark: String) {
        guard isRecording else { return }
        if fallbackActive, let backup = fallback {
            backup.appendPunctuation(mark)
            return
        }
        guard let next = words.punctuated(mark) else { return }
        words = next
        show()
    }

    func cancel() {
        onFinal = nil
        generation += 1
        if fallbackActive { fallback?.cancel() }
        fallbackActive = false
        ParakeetEar.shared.cancel()
        isRecording = false
        hearsSpeech = false
        words = SpeechTranscript()
        transcript = ""
        level = 0
    }

    private func deliver() {
        generation += 1
        fallbackActive = false
        isRecording = false
        hearsSpeech = false
        level = 0
        let final = words.text.trimmingCharacters(in: .whitespacesAndNewlines)
        transcript = final
        let callback = onFinal
        onFinal = nil
        callback?(final)
    }
}
