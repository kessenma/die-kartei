#if canImport(CLlama)
import CLlama
@testable import DieKarteiCore
import Foundation

/// The tutor models on Android: llama.cpp's C API, called straight from Swift.
///
/// What makes it quick on a phone:
/// - **The right kernels per phone.** llama.cpp's CPU backend ships as one library per ARM feature
///   level (dotprod, i8mm, SVE2, SME); `ggml_backend_load_all_from_path` picks the best one the
///   phone supports at launch.
/// - **The fast cores only.** Phones pair a few fast cores with slow efficiency cores, and a
///   llama.cpp step waits for its slowest thread, so the thread count is the number of cores
///   outside the slowest cluster (`performanceCores`).
/// - **Nothing computed twice.** The tutor sends the same long system prompt on every turn, and a
///   conversation only grows. Each slot keeps what is already in the KV cache and only the new
///   tokens are read. The conversation and the per-turn correction check use different system
///   prompts, so they get separate slots and don't evict each other.
/// - **Q4_0 weights**, which llama.cpp repacks for ARM's int8 dot-product instructions (see
///   training/ANDROID_GGUF.md for the speed and score numbers).
///
/// All llama.cpp calls run on one serial queue; the engine is not reentrant.
final class TutorEngine: @unchecked Sendable {
    /// A KV-cache sequence with its own reused prefix.
    enum Slot: Int32, CaseIterable {
        /// The conversation: system prompt, then every turn.
        case chat = 0
        /// One-off checks (corrections, sentence checks) that share a system prompt.
        case check = 1
    }

    struct Stats: Sendable {
        var promptTokens = 0
        /// Prompt tokens that were already in the cache and not read again.
        var reusedTokens = 0
        var generatedTokens = 0
        var prefillSeconds = 0.0
        var generateSeconds = 0.0

        var tokensPerSecond: Double {
            generateSeconds > 0 ? Double(generatedTokens) / generateSeconds : 0
        }
    }

    enum EngineError: LocalizedError {
        case loadFailed(String)
        case promptTooLong(Int, Int)
        case decodeFailed(Int32)

        var errorDescription: String? {
            switch self {
            case .loadFailed(let path): "Could not load the model at \(path)."
            case .promptTooLong(let n, let max): "The conversation is too long for the model (\(n) of \(max) tokens)."
            case .decodeFailed(let code): "The model stopped with error \(code)."
            }
        }
    }

    let format: ChatPromptFormat
    let threads: Int
    /// Context per slot, in tokens.
    let slotContext: Int
    /// What llama.cpp reports about the CPU features it is using.
    let systemInfo: String

    private let model: OpaquePointer
    private let context: OpaquePointer
    private let vocab: OpaquePointer
    private let queue = DispatchQueue(label: "die.kartei.tutor-engine")
    private var cached: [Slot: [llama_token]] = [:]
    private let cancelLock = NSLock()
    private var cancelRequested = false

    private init(model: OpaquePointer, context: OpaquePointer, format: ChatPromptFormat, threads: Int, slotContext: Int) {
        self.model = model
        self.context = context
        self.vocab = llama_model_get_vocab(model)
        self.format = format
        self.threads = threads
        self.slotContext = slotContext
        self.systemInfo = String(cString: llama_print_system_info())
    }

    deinit {
        llama_free(context)
        llama_model_free(model)
    }

    // MARK: - Loading

    /// Loads llama.cpp's backends once per process, from the directory the app's libraries were
    /// extracted to (where libllama.so lives).
    private static let backendsLoaded: Void = {
        // llama.cpp logs to stderr, which Android drops; send warnings and errors to logcat.
        llama_log_set({ level, text, _ in
            guard let text, level.rawValue >= GGML_LOG_LEVEL_WARN.rawValue else { return }
            let line = String(cString: text).trimmingCharacters(in: .whitespacesAndNewlines)
            if line.count > 1 { logger.warning("llama.cpp: \(line)") }   // skips the load progress dots
        }, nil)
        if let dir = nativeLibraryDirectory() {
            logger.info("llama.cpp: loading backends from \(dir)")
            dir.withCString { ggml_backend_load_all_from_path($0) }
        } else {
            ggml_backend_load_all()
        }
        llama_backend_init()
    }()

    /// Loads a GGUF. Slow (seconds): call it off the main thread.
    static func load(path: String, slotContext: Int = 3072) throws -> TutorEngine {
        _ = backendsLoaded

        var modelParams = llama_model_default_params()
        modelParams.n_gpu_layers = 0       // CPU: the phone GPU backends are a later step
        modelParams.load_mode = LLAMA_LOAD_MODE_MMAP     // weights stay in the file; pages come in as used
        modelParams.lazy_mode = LLAMA_LAZY_MODE_ON       // Gemma's per-layer embeddings: only the rows a token needs
        guard let model = path.withCString({ llama_model_load_from_file($0, modelParams) }) else {
            logger.error("llama.cpp: could not load \(path)")
            throw EngineError.loadFailed(path)
        }
        logger.info("llama.cpp: loaded \(path); \(String(cString: llama_print_system_info()))")

        let threads = performanceCores()
        var contextParams = llama_context_default_params()
        contextParams.n_seq_max = UInt32(Slot.allCases.count)
        contextParams.n_ctx = UInt32(slotContext * Slot.allCases.count)
        contextParams.kv_unified = false    // the slots share no prefix
        contextParams.swa_full = true       // lets Gemma's sliding-window layers keep a reusable prefix
        contextParams.n_batch = 512
        contextParams.n_ubatch = 512
        contextParams.n_threads = Int32(threads)
        contextParams.n_threads_batch = Int32(threads)
        guard let context = llama_init_from_model(model, contextParams) else {
            llama_model_free(model)
            throw EngineError.loadFailed(path)
        }

        let architecture = metadata(model, "general.architecture") ?? ""
        let format: ChatPromptFormat = architecture.hasPrefix("gemma") ? .gemma4 : .granite
        return TutorEngine(model: model, context: context, format: format, threads: threads, slotContext: slotContext)
    }

    // MARK: - Generating

    func cancel() {
        cancelLock.withLock { cancelRequested = true }
    }

    private var isCancelled: Bool {
        cancelLock.withLock { cancelRequested }
    }

    /// Generates a reply to `messages` (system first, then alternating user/assistant). `onText`
    /// gets the whole reply so far after every token, on the engine's queue.
    func generate(
        messages: [(role: String, content: String)],
        slot: Slot,
        maxTokens: Int,
        temperature: Float,
        onText: (@Sendable (String) -> Void)? = nil
    ) async throws -> (text: String, stats: Stats) {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    continuation.resume(returning: try self.run(messages: messages, slot: slot, maxTokens: maxTokens,
                                                                temperature: temperature, onText: onText))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func run(
        messages: [(role: String, content: String)],
        slot: Slot,
        maxTokens: Int,
        temperature: Float,
        onText: (@Sendable (String) -> Void)?
    ) throws -> (text: String, stats: Stats) {
        cancelLock.withLock { cancelRequested = false }
        var stats = Stats()
        let tokens = tokenize(prompt(for: messages))
        stats.promptTokens = tokens.count
        guard tokens.count + maxTokens <= slotContext else {
            throw EngineError.promptTooLong(tokens.count + maxTokens, slotContext)
        }

        // Keep the longest prefix already in this slot's cache; read only the rest. At least one
        // token is always read, for the logits of the next one.
        let memory = llama_get_memory(context)
        var have = cached[slot] ?? []
        var keep = zip(have, tokens).prefix { $0 == $1 }.count
        keep = min(keep, tokens.count - 1)
        if keep < have.count {
            if !llama_memory_seq_rm(memory, slot.rawValue, llama_pos(keep), -1) {
                llama_memory_seq_rm(memory, slot.rawValue, -1, -1)
                keep = 0
            }
            have = Array(have.prefix(keep))
        }
        stats.reusedTokens = keep

        let prefillStart = Date()
        try decode(Array(tokens[keep...]), slot: slot, startingAt: keep)
        have = tokens
        cached[slot] = have
        stats.prefillSeconds = Date().timeIntervalSince(prefillStart)

        let sampler = makeSampler(temperature: temperature)
        defer { llama_sampler_free(sampler) }

        let generateStart = Date()
        var bytes: [UInt8] = []
        var text = ""
        for _ in 0..<maxTokens {
            if isCancelled { break }
            let token = llama_sampler_sample(sampler, context, -1)
            if llama_vocab_is_eog(vocab, token) { break }
            bytes += piece(token)
            try decode([token], slot: slot, startingAt: have.count)
            have.append(token)
            cached[slot] = have
            stats.generatedTokens += 1
            text = String(decoding: bytes, as: UTF8.self)
            // A multi-byte character can arrive split over two tokens; don't show half of it.
            if text.last == "\u{FFFD}" { continue }
            onText?(Self.clean(text))
        }
        stats.generateSeconds = Date().timeIntervalSince(generateStart)
        return (Self.clean(String(decoding: bytes, as: UTF8.self)), stats)
    }

    /// Forgets a slot's cache, e.g. when a new conversation starts.
    func reset(_ slot: Slot) {
        queue.async {
            llama_memory_seq_rm(llama_get_memory(self.context), slot.rawValue, -1, -1)
            self.cached[slot] = []
        }
    }

    // MARK: - Scoring (the tutor as a scorer, docs/ON_DEVICE_AI.md ▸ 1)

    /// Where a scoring call's time and tokens went (the probe's timing line).
    struct ScoreStats: Sendable {
        var candidates = 0
        /// Tokens read once for every candidate: the chat prompt and the candidates' common start.
        var sharedTokens = 0
        /// Of those, already in the slot's cache from the call before.
        var reusedTokens = 0
        /// Tokens read per candidate after the common start.
        var ownTokens = 0
        var decodes = 0
        /// Logits rows turned into log-probabilities.
        var rows = 0
        var seconds = 0.0
    }

    /// One number per candidate: the sum of the log-probabilities (nats) of its tokens as the
    /// model's own reply to `messages`, as iOS's `MLXGenerationService.scoreCandidates` (same chat
    /// template, thinking off, candidate tokenized on its own after the opened model turn).
    ///
    /// Runs in the check slot. What every candidate shares is read once: the chat prompt (kept in
    /// the slot's cache from the call before when it's the same, as a vetting deal's second call),
    /// then the candidates' common first tokens (a gap sentence's words before the gap); each
    /// candidate then reads only its own rest from that point, and the slot is cut back to it
    /// before the next (`llama_memory_seq_rm`). The context's two slots are separate KV streams
    /// (`kv_unified = false`), so the candidates can't run side by side as extra sequences in one
    /// `llama_decode` without a full-buffer copy per sequence; on the CPU a token costs about the
    /// same in a batch of one candidate or of four.
    func score(messages: [(role: String, content: String)], candidates: [String]) async throws -> (scores: [Double], stats: ScoreStats) {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    continuation.resume(returning: try self.runScore(messages: messages, candidates: candidates))
                } catch {
                    // Whatever got half read is dropped, so the slot's cache list stays true.
                    llama_memory_seq_rm(llama_get_memory(self.context), Slot.check.rawValue, -1, -1)
                    self.cached[.check] = []
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func runScore(messages: [(role: String, content: String)], candidates: [String]) throws -> (scores: [Double], stats: ScoreStats) {
        let start = Date()
        var stats = ScoreStats()
        stats.candidates = candidates.count
        let slot = Slot.check
        let prefix = tokenize(prompt(for: messages))
        let ids = candidates.map { tokenizePlain($0) }
        let longest = ids.map(\.count).max() ?? 0
        guard prefix.count > 0, longest > 0 else { return (candidates.map { _ in -Double.infinity }, stats) }

        // The candidates' common first tokens are read once with the prompt.
        let nonEmpty = ids.filter { !$0.isEmpty }
        var common = nonEmpty[0].count
        for other in nonEmpty.dropFirst() {
            common = min(common, zip(nonEmpty[0], other).prefix { $0 == $1 }.count)
        }
        let shared = prefix + nonEmpty[0].prefix(common)
        guard shared.count + longest <= slotContext else {
            throw EngineError.promptTooLong(shared.count + longest, slotContext)
        }

        // Keep the prompt already in the slot, but read again from its last token: that token's
        // logits predict the candidates' first one.
        let memory = llama_get_memory(context)
        var have = cached[slot] ?? []
        var keep = zip(have, shared).prefix { $0 == $1 }.count
        keep = min(keep, prefix.count - 1)
        if keep < have.count {
            if !llama_memory_seq_rm(memory, slot.rawValue, llama_pos(keep), -1) {
                llama_memory_seq_rm(memory, slot.rawValue, -1, -1)
                keep = 0
            }
            have = Array(have.prefix(keep))
        }
        cached[slot] = have
        stats.sharedTokens = shared.count
        stats.reusedTokens = keep

        // The shared part. Position p's logits predict token p + 1: inside the common start that's
        // the same token for every candidate; at its last position, each candidate's first own one.
        var commonSum = 0.0
        var firstOwn = [Double](repeating: 0, count: ids.count)
        let firstTargets = ids.map { $0.count > common ? $0[common] : -1 }
        try decodeForScoring(Array(shared[keep...]), slot: slot, startingAt: keep,
                             wantsLogits: { $0 >= prefix.count - 1 }, stats: &stats) { position, row in
            if position < shared.count - 1 {
                commonSum += self.logProbs(row, [shared[position + 1]])[0]
            } else {
                let targets = firstTargets.filter { $0 >= 0 }
                let values = self.logProbs(row, targets)
                var next = 0
                for (i, target) in firstTargets.enumerated() where target >= 0 {
                    firstOwn[i] = values[next]
                    next += 1
                }
            }
        }
        cached[slot] = shared

        // Each candidate's own rest, from the end of the shared part; cut back after each.
        var scores: [Double] = []
        for tokens in ids {
            guard !tokens.isEmpty else { scores.append(-.infinity); continue }
            guard tokens.count > common else { scores.append(commonSum); continue }
            var total = commonSum + firstOwn[scores.count]
            // Tokens common..<count-1 are read; each one's logits predict the next.
            let own = Array(tokens[common..<(tokens.count - 1)])
            if !own.isEmpty {
                try decodeForScoring(own, slot: slot, startingAt: shared.count,
                                     wantsLogits: { _ in true }, stats: &stats) { position, row in
                    total += self.logProbs(row, [tokens[common + 1 + (position - shared.count)]])[0]
                }
                stats.ownTokens += own.count
                llama_memory_seq_rm(memory, slot.rawValue, llama_pos(shared.count), -1)
            }
            scores.append(total)
        }
        stats.seconds = Date().timeIntervalSince(start)
        return (scores, stats)
    }

    /// Plain text to tokens, as the candidate follows the prompt: no BOS, special-token text not
    /// parsed (iOS: `encode(text:, addSpecialTokens: false)`).
    private func tokenizePlain(_ text: String) -> [llama_token] {
        let utf8Count = Int32(text.utf8.count)
        guard utf8Count > 0 else { return [] }
        var tokens = [llama_token](repeating: 0, count: Int(utf8Count) + 8)
        var n = llama_tokenize(vocab, text, utf8Count, &tokens, Int32(tokens.count), false, false)
        if n < 0 {
            tokens = [llama_token](repeating: 0, count: Int(-n))
            n = llama_tokenize(vocab, text, utf8Count, &tokens, Int32(tokens.count), false, false)
        }
        return Array(tokens.prefix(Int(max(n, 0))))
    }

    /// log p(target) under the row's softmax, in double (CLlama's `kartei_log_probs`).
    private func logProbs(_ row: UnsafePointer<Float>, _ targets: [llama_token]) -> [Double] {
        var out = [Double](repeating: -.infinity, count: targets.count)
        let vocabSize = llama_vocab_n_tokens(vocab)
        targets.withUnsafeBufferPointer { t in
            out.withUnsafeMutableBufferPointer { o in
                kartei_log_probs(row, vocabSize, t.baseAddress, Int32(targets.count), o.baseAddress)
            }
        }
        return out
    }

    /// Reads `tokens` into `slot` at positions `start...` in batches, with logits where
    /// `wantsLogits(position)` says so; `onRow(position, logits)` gets each such row right after its
    /// batch (a later batch overwrites them).
    private func decodeForScoring(_ tokens: [llama_token], slot: Slot, startingAt start: Int,
                                  wantsLogits: (Int) -> Bool, stats: inout ScoreStats,
                                  onRow: (Int, UnsafePointer<Float>) -> Void) throws {
        // Small batches: every row asked for is a vocabulary-wide float row in llama.cpp's output
        // buffer (1 MB each for Gemma), and that buffer keeps its largest size.
        let batchSize = 64
        var batch = llama_batch_init(Int32(batchSize), 0, 1)
        defer { llama_batch_free(batch) }
        var offset = 0
        while offset < tokens.count {
            let chunk = tokens[offset..<min(offset + batchSize, tokens.count)]
            batch.n_tokens = Int32(chunk.count)
            var rows: [(index: Int32, position: Int)] = []
            for (i, token) in chunk.enumerated() {
                let position = start + offset + i
                batch.token[i] = token
                batch.pos[i] = llama_pos(position)
                batch.n_seq_id[i] = 1
                batch.seq_id[i]![0] = slot.rawValue
                let wants = wantsLogits(position)
                batch.logits[i] = wants ? 1 : 0
                if wants { rows.append((Int32(i), position)) }
            }
            let result = llama_decode(context, batch)
            guard result == 0 else { throw EngineError.decodeFailed(result) }
            stats.decodes += 1
            for row in rows {
                guard let logits = llama_get_logits_ith(context, row.index) else { throw EngineError.decodeFailed(-1) }
                onRow(row.position, UnsafePointer(logits))
                stats.rows += 1
            }
            offset += chunk.count
        }
    }

    // MARK: - Prompt format

    /// The prompt, in the format the model was trained and evaluated with. Written out in Swift
    /// (llama.cpp has no Jinja engine) and tested byte for byte against the real templates in
    /// DieKarteiCore (`ChatPromptFormatTests`).
    private func prompt(for messages: [(role: String, content: String)]) -> String {
        format.render(messages.map { (role: ChatRole(rawValue: $0.role) ?? .user, content: $0.content) })
    }

    /// Drops what a model sometimes writes past its answer: an end-of-turn marker as text, or a
    /// thinking block.
    private static func clean(_ text: String) -> String {
        var t = text
        for marker in ["<turn|>", "<|end_of_text|>", "<end_of_turn>"] {
            if let r = t.range(of: marker) { t = String(t[..<r.lowerBound]) }
        }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - llama.cpp plumbing

    private func tokenize(_ text: String) -> [llama_token] {
        let utf8Count = Int32(text.utf8.count)
        var tokens = [llama_token](repeating: 0, count: Int(utf8Count) + 8)
        var n = llama_tokenize(vocab, text, utf8Count, &tokens, Int32(tokens.count), true, true)
        if n < 0 {
            tokens = [llama_token](repeating: 0, count: Int(-n))
            n = llama_tokenize(vocab, text, utf8Count, &tokens, Int32(tokens.count), true, true)
        }
        return Array(tokens.prefix(Int(max(n, 0))))
    }

    private func piece(_ token: llama_token) -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 64)
        var n = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        if n < 0 {
            buffer = [CChar](repeating: 0, count: Int(-n))
            n = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        }
        return buffer.prefix(Int(max(n, 0))).map { UInt8(bitPattern: $0) }
    }

    /// Reads `tokens` into `slot` at positions `start...`, in batches; logits for the last one only.
    private func decode(_ tokens: [llama_token], slot: Slot, startingAt start: Int) throws {
        let batchSize = 512
        var batch = llama_batch_init(Int32(batchSize), 0, 1)
        defer { llama_batch_free(batch) }
        var offset = 0
        while offset < tokens.count {
            let chunk = tokens[offset..<min(offset + batchSize, tokens.count)]
            batch.n_tokens = Int32(chunk.count)
            for (i, token) in chunk.enumerated() {
                batch.token[i] = token
                batch.pos[i] = llama_pos(start + offset + i)
                batch.n_seq_id[i] = 1
                batch.seq_id[i]![0] = slot.rawValue
                batch.logits[i] = (offset + i == tokens.count - 1) ? 1 : 0
            }
            let result = llama_decode(context, batch)
            guard result == 0 else { throw EngineError.decodeFailed(result) }
            offset += chunk.count
        }
    }

    private func makeSampler(temperature: Float) -> UnsafeMutablePointer<llama_sampler> {
        let chain = llama_sampler_chain_init(llama_sampler_chain_default_params())!
        if temperature <= 0.05 {
            llama_sampler_chain_add(chain, llama_sampler_init_greedy())
        } else {
            llama_sampler_chain_add(chain, llama_sampler_init_min_p(0.05, 1))
            llama_sampler_chain_add(chain, llama_sampler_init_temp(temperature))
            llama_sampler_chain_add(chain, llama_sampler_init_dist(UInt32.random(in: 0...UInt32.max)))
        }
        return chain
    }

    private static func metadata(_ model: OpaquePointer, _ key: String) -> String? {
        var buffer = [CChar](repeating: 0, count: 256)
        let n = llama_model_meta_val_str(model, key, &buffer, buffer.count)
        guard n > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(n)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    // MARK: - The phone

    /// Cores outside the slowest cluster: on a phone with 1 prime, 3 performance and 4 efficiency
    /// cores, 4. Falls back to 4 (or fewer) where the CPU doesn't report frequencies, as on the
    /// emulator.
    static func performanceCores() -> Int {
        let count = ProcessInfo.processInfo.activeProcessorCount
        let frequencies: [Int] = (0..<count).compactMap { cpu in
            let path = "/sys/devices/system/cpu/cpu\(cpu)/cpufreq/cpuinfo_max_freq"
            guard let s = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
            return Int(s.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        guard frequencies.count == count, let slowest = frequencies.min(), let fastest = frequencies.max(),
              fastest > slowest else {
            return max(1, min(4, count))
        }
        let fast = frequencies.filter { $0 > slowest }.count
        return max(2, min(fast, 8))
    }

    /// Where Android extracted the app's native libraries: the directory holding libllama.so.
    private static func nativeLibraryDirectory() -> String? {
        // procfs files report size 0, so read to EOF instead of by size.
        guard let handle = FileHandle(forReadingAtPath: "/proc/self/maps") else { return nil }
        defer { try? handle.close() }
        let maps = String(decoding: handle.readDataToEndOfFile(), as: UTF8.self)
        for line in maps.split(separator: "\n") where line.hasSuffix("/libllama.so") {
            guard let start = line.firstIndex(of: "/") else { continue }
            let path = String(line[start...])
            return (path as NSString).deletingLastPathComponent
        }
        return nil
    }
}
#endif
