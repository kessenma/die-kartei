@testable import DieKarteiCore
import Foundation
import GermanVoice
import Observation
import SwiftUI

// The tutor models as Android has them: GGUF files run by llama.cpp (`TutorEngine`). The catalog
// (repo, file, size, SHA-256, RAM floor) is the shared one, `MLXModel.gguf`, next to the MLX repos
// in DieKarteiCore; scores and speeds in training/ANDROID_GGUF.md.

@Observable
@MainActor
final class TutorStore {
    static let shared = TutorStore()

    enum LoadState: Equatable {
        case idle, loading, ready, failed(String)
    }

    var selectedID: String? = UserDefaults.standard.string(forKey: "tutor.model") {
        didSet {
            UserDefaults.standard.set(selectedID, forKey: "tutor.model")
            unload()
        }
    }
    /// Set when the learner reads the memory check for a tutor over this phone's RAM tier and
    /// picks “Use It Anyway” (iOS's `MemorySaver.allowsOversizedModels`, same key). Until then
    /// `ensureLoaded` won't load such a tutor.
    var allowsOversizedModels: Bool = UserDefaults.standard.bool(forKey: "allowsOversizedModels") {
        didSet { UserDefaults.standard.set(allowsOversizedModels, forKey: "allowsOversizedModels") }
    }
    private(set) var state: LoadState = .idle
    /// From the last answer: shown under it, and on the model screen.
    private(set) var lastStats: TutorEngine.Stats?
    private(set) var threads: Int = 0
    private(set) var cpuFeatures: String = ""
    /// Bumped when the models folder may have changed, so views re-check which files exist.
    private(set) var filesVersion = 0
    /// Tokens of the story being streamed (`writeStreamed`), for the New Story overlay.
    private(set) var streamingTokenCount = 0
    /// Replies being written right now (chat, checks, stories) plus scoring calls: the scorer
    /// refuses while anything else runs on the model (iOS: `activeGenerations`).
    private(set) var activeGenerations = 0
    /// The scorer's calls since the last `resetScoreTotals()` (the probe's timing line).
    private(set) var scoreTotals = TutorEngine.ScoreStats()

    /// Downloads in progress, waiting out a lost connection, or failed, by model.
    enum Download: Equatable {
        case running(Int64)
        /// The connection went away; the download starts again by itself in `retryIn` seconds.
        case waiting(saved: Int64, retryIn: Int)
        case failed(String)
    }
    private(set) var downloads: [MLXModel: Download] = [:]
    private var downloadTasks: [MLXModel: Task<Void, Never>] = [:]

    private var engine: TutorEngine?
    private var loadedID: String?
    /// When the current load into memory began (`TutorStatus.loadStartTime`).
    private(set) var memoryLoadStart: Date?
    /// Bumped by `cancelLoad()`: a load that finishes under an older number is thrown away.
    private var loadGeneration = 0
    /// When each running download began.
    private var downloadStarts: [MLXModel: Date] = [:]

    /// `files/models` in the app's private storage. During development, put GGUFs there with
    /// `adb push` + `run-as` (see DieKarteiAndroid/README.md); later the app downloads them.
    nonisolated static var modelsDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("models", isDirectory: true)
    }

    nonisolated static func url(for release: GGUFRelease) -> URL {
        modelsDirectory.appendingPathComponent(release.fileName)
    }

    func isOnDevice(_ model: MLXModel) -> Bool {
        _ = filesVersion
        guard let release = model.gguf else { return false }
        return FileManager.default.fileExists(atPath: Self.url(for: release).path)
    }

    /// Bytes of an interrupted download still on the phone, so the button can say "Resume".
    func partialBytes(_ model: MLXModel) -> Int64 {
        _ = filesVersion
        guard let release = model.gguf else { return 0 }
        return GGUFDownloader.resumableBytes(for: Self.url(for: release))
    }

    /// Downloads the model from Hugging Face, continuing an interrupted download. The file is
    /// checked against its published SHA-256 before it can be loaded.
    ///
    /// Android holds it as a user-initiated transfer (`BackgroundWork`; iOS's background
    /// URLSession), so it keeps going with the screen locked, with its progress in a notification.
    /// When the connection drops anyway, it waits and starts again from the `.part` file by itself
    /// (`GGUFDownloader.downloadResuming`). The notification permission is asked the first time.
    func download(_ model: MLXModel) {
        guard let release = model.gguf, downloadTasks[model] == nil else { return }
        let saved = partialBytes(model)
        downloads[model] = .running(saved)
        downloadStarts[model] = Date()
        let hold = "model-\(model.rawValue)"
        downloadTasks[model] = Task {
            await askForNotificationsOnce()
            let work = BackgroundWork.shared
            _ = work.beginTransfer(hold, title: "Downloading \(model.displayName)", bytes: release.bytes - saved)
            do {
                try await GGUFDownloader().downloadResuming(release, to: Self.url(for: release), onProgress: { [weak self] bytes in
                    self?.downloads[model] = .running(bytes)
                    BackgroundWork.shared.updateTransfer(hold, done: bytes, total: release.bytes)
                }, onWaiting: { [weak self] seconds in
                    guard let self else { return }
                    self.downloads[model] = .waiting(saved: self.partialBytes(model), retryIn: Int(seconds))
                })
                downloads[model] = nil
                if selectedID == nil { selectedID = model.rawValue }
            } catch is CancellationError {
                downloads[model] = nil
            } catch {
                downloads[model] = .failed(error.localizedDescription)
            }
            work.endTransfer(hold)
            downloadTasks[model] = nil
            downloadStarts[model] = nil
            filesVersion += 1
        }
    }

    /// The download's notification needs the permission on Android 13+. Asked once, when the
    /// learner starts the first download; a "no" doesn't stop the download.
    func askForNotificationsOnce() async {
        let key = "tutor.askedNotifications"
        guard let permission = BackgroundWork.shared.notificationPermission,
              !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        #if os(Android)
        _ = await UIApplication.shared.requestPermission(permission)
        #endif
    }

    /// Stops a download; what's on the phone stays for "Resume".
    func cancelDownload(_ model: MLXModel) {
        downloadTasks[model]?.cancel()
    }

    /// Deletes the model file (and any partial download) from the phone.
    func delete(_ model: MLXModel) {
        guard let release = model.gguf else { return }
        if loadedID == model.rawValue { unload() }
        let url = Self.url(for: release)
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: GGUFDownloader.partURL(for: url))
        downloads[model] = nil
        filesVersion += 1
    }

    func refreshFiles() {
        try? FileManager.default.createDirectory(at: Self.modelsDirectory, withIntermediateDirectories: true)
        filesVersion += 1
        if selectedID == nil, let first = MLXModel.ggufTutors.first(where: isOnDevice) {
            selectedID = first.rawValue
        }
    }

    var selected: MLXModel? {
        MLXModel.ggufTutors.first { $0.rawValue == selectedID }
    }

    /// The selected model when its file is on the phone.
    var available: MLXModel? {
        guard let selected, isOnDevice(selected) else { return nil }
        return selected
    }

    /// Loads the selected model if it isn't loaded yet. False when there's none or it fails.
    func ensureLoaded() async -> Bool {
        #if canImport(CLlama)
        guard let model = available, let release = model.gguf else {
            state = .failed("No tutor model on this phone yet.")
            return false
        }
        if engine != nil, loadedID == model.rawValue { return true }
        // iOS's load gate: a tutor over the phone's RAM tier loads only after the memory check's
        // “Use It Anyway”. Every screen that starts the tutor comes through here.
        let advice = DeviceCapability.tutorAdvice
        if advice.refusesLoad(model, optedIn: allowsOversizedModels) {
            state = .failed("\(model.displayName) is made for phones with \(model.minimumRAMGB) GB of memory and this one "
                            + "has \(advice.ramGB) GB. Choose it under Settings ▸ Model & Downloads to run it anyway.")
            return false
        }
        unload()
        state = .loading
        memoryLoadStart = Date()
        loadGeneration += 1
        let generation = loadGeneration
        defer { if generation == loadGeneration { memoryLoadStart = nil } }
        let path = Self.url(for: release).path
        let facts = DeviceFacts.shared
        logger.info("tutor load: \(model.rawValue), phone \(advice.ramGB) GB, free now \(facts.availableMemoryBytes / 1_048_576) MB, low memory \(facts.isLowOnMemory)")
        do {
            let loaded = try await Task.detached(priority: .userInitiated) {
                try TutorEngine.load(path: path)
            }.value
            // Cancelled while loading (`cancelLoad`): drop it.
            guard generation == loadGeneration else { return false }
            engine = loaded
            loadedID = model.rawValue
            threads = loaded.threads
            cpuFeatures = loaded.systemInfo
            state = .ready
            return true
        } catch {
            if generation == loadGeneration { state = .failed(error.localizedDescription) }
            return false
        }
        #else
        state = .failed("The tutor runs on Android only in this build.")
        return false
        #endif
    }

    func unload() {
        engine = nil
        loadedID = nil
        if state != .loading { state = .idle }
    }

    /// One answer to one prompt: corrections, sentence checks. Low temperature, like iOS's
    /// `generateText`.
    func complete(system: String, user: String, maxTokens: Int) async throws -> String {
        try await generate([(role: "system", content: system), (role: "user", content: user)],
                           slot: .check, maxTokens: maxTokens, temperature: 0.1, onText: nil)
    }

    func startNewConversation() {
        #if canImport(CLlama)
        engine?.reset(.chat)
        #endif
    }

    func cancel() {
        #if canImport(CLlama)
        engine?.cancel()
        #endif
    }

    private func generate(_ messages: [(role: String, content: String)], slot: TutorSlot, maxTokens: Int,
                          temperature: Float, onText: (@MainActor (String) -> Void)?) async throws -> String {
        #if canImport(CLlama)
        guard await ensureLoaded(), let engine else { throw TutorUnavailable(reason: loadFailure) }
        // Counted so the scorer stays out of the way while the tutor writes (`scoreCandidates`).
        activeGenerations += 1
        defer { activeGenerations -= 1 }
        var callback: (@Sendable (String) -> Void)? = nil
        if let onText {
            callback = { @Sendable (text: String) in
                Task { @MainActor in onText(text) }
            }
        }
        let engineSlot: TutorEngine.Slot = slot == .chat ? .chat : .check
        let (text, stats) = try await engine.generate(messages: messages, slot: engineSlot, maxTokens: maxTokens,
                                                      temperature: temperature, onText: callback)
        lastStats = stats
        return text
        #else
        throw TutorUnavailable()
        #endif
    }
}

enum TutorSlot { case chat, check }

/// llama.cpp behind the shared tutor protocol, so the shared conversation session
/// (`ConversationSession`) runs on Android exactly as on iOS.
extension TutorStore: TutorGenerating {
    var readyModel: MLXModel? {
        guard state == .ready, let loadedID else { return nil }
        return MLXModel.ggufTutors.first { $0.rawValue == loadedID }
    }

    var loadFailure: String? {
        if case .failed(let message) = state { return message }
        return nil
    }

    /// Android doesn't shed the model in the background (yet).
    func wasEvicted(_ model: MLXModel) -> Bool { false }

    func loadTutor(_ model: MLXModel) async {
        if model.gguf != nil, selectedID != model.rawValue {
            selectedID = model.rawValue
        }
        _ = await ensureLoaded()
    }

    func complete(system: String, user: String, model: MLXModel, maxTokens: Int) async throws -> String {
        try await complete(system: system, user: user, maxTokens: maxTokens)
    }

    /// Same turn shape as iOS: normalized to strict user/assistant alternation (Gemma's template
    /// demands it), think blocks stripped from what the learner sees.
    func streamReply(
        history: [(role: ChatRole, content: String)],
        system: String,
        model: MLXModel,
        maxTokens: Int,
        temperature: Float,
        onPartial: @escaping (String) -> Void
    ) async throws -> String {
        let turns = ChatTurnNormalizer.normalized(history, openerSeed: ConversationPrompts.openerSeed)
        let messages = [(role: "system", content: system)] + turns.map { (role: $0.role.rawValue, content: $0.content) }
        let raw = try await generate(messages, slot: .chat, maxTokens: maxTokens, temperature: temperature) { partial in
            onPartial(ConversationPrompts.stripThinkBlocks(partial))
        }
        return ConversationPrompts.stripThinkBlocks(raw)
    }
}

/// Writing a story (StoryWriter.swift, shared with iOS): the story streamed at the writer's
/// temperature, its tokens counted for the overlay; a stop ends it with the text so far.
extension TutorStore: StoryTutor {
    func readyForStory(_ model: MLXModel) async -> Bool {
        await loadTutor(model)
        return readyModel == model
    }

    func writeStreamed(system: String, user: String, model: MLXModel, maxTokens: Int,
                       temperature: Float) async throws -> String {
        streamingTokenCount = 0
        return try await generate([(role: "system", content: system), (role: "user", content: user)],
                                  slot: .check, maxTokens: maxTokens, temperature: temperature) { [weak self] _ in
            self?.streamingTokenCount += 1
        }
    }

    func stopWriting() { cancel() }
}

struct TutorUnavailable: LocalizedError {
    /// Why the load failed (the memory check's refusal, a broken file), when there's a reason.
    var reason: String? = nil
    var errorDescription: String? { reason ?? "No tutor model is loaded. Pick one in Settings ▸ Model & Downloads." }
}

/// The tutor as a scorer (docs/ON_DEVICE_AI.md ▸ 1): llama.cpp's logits behind the shared
/// `TutorScoring`, as iOS's MLX one. The rules that use the numbers are the core's `TutorScorer`.
extension TutorStore: TutorScoring {
    func scoreCandidates(user: String, candidates: [String], model: MLXModel) async throws -> [Double] {
        #if canImport(CLlama)
        guard let engine, readyModel == model else { throw TutorScoringError.notLoaded }
        // One thing on the model at a time: a reply or a story in flight comes first (the engine
        // would queue the call behind it; the scorer waits for no one).
        guard activeGenerations == 0, state != .loading else { throw TutorScoringError.busy }
        // Memory nearly gone: skip quietly (the caller falls back to what the app did before).
        guard !DeviceFacts.shared.isLowOnMemory else { throw TutorScoringError.busy }
        guard !candidates.isEmpty else { return [] }
        activeGenerations += 1
        defer { activeGenerations -= 1 }
        let (scores, stats) = try await engine.score(messages: [(role: "user", content: user)], candidates: candidates)
        scoreTotals.candidates += stats.candidates
        scoreTotals.sharedTokens += stats.sharedTokens
        scoreTotals.reusedTokens += stats.reusedTokens
        scoreTotals.ownTokens += stats.ownTokens
        scoreTotals.decodes += stats.decodes
        scoreTotals.rows += stats.rows
        scoreTotals.seconds += stats.seconds
        return scores
        #else
        throw TutorScoringError.unsupported
        #endif
    }

    func resetScoreTotals() { scoreTotals = TutorEngine.ScoreStats() }

    /// The probe's timing line: tokens read per call (shared part, cached, each candidate's own),
    /// decodes and logit rows per call, engine time per call and per candidate.
    func scoreTimingLine(calls: Int) -> String {
        let t = scoreTotals
        guard calls > 0, t.candidates > 0 else { return "no scorer calls" }
        let perCall = { (x: Int) in String(format: "%.1f", Double(x) / Double(calls)) }
        return "engine: \(calls) calls, \(t.candidates) candidates · shared \(perCall(t.sharedTokens)) tokens a call "
            + "(\(perCall(t.reusedTokens)) cached) · own \(String(format: "%.1f", Double(t.ownTokens) / Double(t.candidates))) a candidate · "
            + "\(perCall(t.decodes)) decodes, \(perCall(t.rows)) logit rows a call · "
            + String(format: "%.0f ms a call, %.0f ms a candidate", t.seconds * 1000 / Double(calls), t.seconds * 1000 / Double(t.candidates))
    }
}

#if !canImport(CLlama)
/// Stand-in so the store compiles where llama.cpp isn't linked (the Darwin build of this package).
enum TutorEngine {
    struct Stats: Sendable {
        var promptTokens = 0, reusedTokens = 0, generatedTokens = 0
        var prefillSeconds = 0.0, generateSeconds = 0.0
        var tokensPerSecond: Double { 0 }
    }
    struct ScoreStats: Sendable {
        var candidates = 0, sharedTokens = 0, reusedTokens = 0, ownTokens = 0, decodes = 0, rows = 0
        var seconds = 0.0
    }
}
#endif

extension TutorEngine.Stats {
    /// "212 prompt tokens (180 cached) in 0.4 s · 31 tokens at 18.2/s", under an answer.
    var caption: String {
        let reused = reusedTokens > 0 ? " (\(reusedTokens) cached)" : ""
        let read = String(format: "%.1f", prefillSeconds)
        let speed = String(format: "%.1f", tokensPerSecond)
        return "\(promptTokens) prompt tokens\(reused) in \(read) s · \(generatedTokens) tokens at \(speed)/s"
    }
}

/// What screens show about the runtime, as iOS's `MLXGenerationService` reports it, so the shared
/// views (`ModelLoadingPanel`) run here too. iOS downloads as part of a load; here the chosen
/// model's download and its load into memory are two steps, reported in turn.
extension TutorStore: TutorStatus {
    var loadedModel: MLXModel? { readyModel }

    /// The chosen model's download, while it runs or waits for the connection.
    private var selectedDownload: (model: MLXModel, download: Download)? {
        guard let model = selected, let download = downloads[model] else { return nil }
        if case .failed = download { return nil }
        return (model, download)
    }

    var isLoading: Bool { state == .loading || selectedDownload != nil }

    var downloadProgress: Double? {
        guard let current = selectedDownload, let total = current.model.gguf?.bytes, total > 0,
              case .running(let bytes) = current.download else { return nil }
        return Double(bytes) / Double(total)
    }

    var downloadInfo: String? {
        if state == .loading, let model = selected { return "Loading \(model.displayName) into memory…" }
        guard let current = selectedDownload else { return nil }
        if case .waiting(_, let retryIn) = current.download { return "No connection. Trying again in \(retryIn) s" }
        return "Downloading \(current.model.displayName)…"
    }

    var downloadBytesInfo: String? {
        guard let current = selectedDownload, let total = current.model.gguf?.bytes else { return nil }
        let done: Int64
        switch current.download {
        case .running(let bytes): done = bytes
        case .waiting(let saved, _): done = saved
        case .failed: return nil
        }
        return String(format: "%.1f GB / %.1f GB", Double(done) / 1e9, Double(total) / 1e9)
    }

    var loadStartTime: Date? {
        if state == .loading { return memoryLoadStart }
        guard let model = selectedDownload?.model else { return nil }
        return downloadStarts[model]
    }

    var loadError: String? {
        if let failure = loadFailure { return failure }
        if let model = selected, case .failed(let message) = downloads[model] { return message }
        return nil
    }

    /// Stops the load into memory (its result is dropped when it lands) or the chosen model's
    /// download (what's on the phone stays for "Resume").
    func cancelLoad() {
        if state == .loading {
            loadGeneration += 1
            memoryLoadStart = nil
            state = .idle
        } else if let model = selectedDownload?.model {
            cancelDownload(model)
        }
    }
}
