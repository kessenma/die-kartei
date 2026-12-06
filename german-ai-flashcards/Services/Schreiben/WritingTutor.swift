//
//  WritingTutor.swift
//  german-ai-flashcards
//
//  The Schreiben room's check, shared by both apps: the tutor seam (`WritingTutor`, which iOS's
//  MLX tutor and Android's `TutorStore` answer) and the runner that checks one entry. The runner
//  prepares the tutor (the Kasus writer's refuse-then-load), splits the text, skips sentences
//  that are not German in a Tagebuch entry, asks in batches of six, reads the replies through the
//  gates (`WritingTutorCheck`), asks for the one-line comment and scores an essay. Where the
//  result is kept is each app's: iOS writes it onto the `JournalEntry` row
//  (WritingCheckRunner.swift), Android onto its journal record.
//
//  Memory: one heavy resident, so nothing here loads anything but the tutor; batches are small
//  and `maxTokens` is capped per call; and every call runs under a timeout
//  (`WritingTutorTimeout.run`), because a generation has no stall watchdog of its own and a
//  stalled run would pin the tutor.
//
//  Foundation only (DieKarteiCore).
//

import Foundation
import Observation
#if os(Android)
import SkipFuse   // Android: @Observable through Skip's registrar, so Compose sees the changes
#endif

// MARK: - The tutor seam

@MainActor
protocol WritingTutor: AnyObject {
    var modelID: String { get }
    /// Nil when ready; else why not, in the learner's words.
    func prepare() async -> String?
    func reply(system: String, user: String, maxTokens: Int) async throws -> String
}

struct WritingTutorTimeout: Error {
    /// `work` under a watchdog: past `seconds` it is cancelled and this throws
    /// `WritingTutorTimeout`. `onTimeout` runs when the watchdog fires (a runtime that doesn't
    /// stop on task cancellation stops its generation there). Think blocks are stripped.
    @MainActor
    static func run(seconds: Double, onTimeout: (@MainActor () -> Void)? = nil,
                    _ work: @escaping @MainActor () async throws -> String) async throws -> String {
        let work = Task { @MainActor in
            try await work()
        }
        let watchdog = Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            work.cancel()
            onTimeout?()
        }
        defer { watchdog.cancel() }
        do {
            let text = try await withTaskCancellationHandler {
                try await work.value
            } onCancel: {
                work.cancel()
            }
            return ConversationPrompts.stripThinkBlocks(text)
        } catch is CancellationError where watchdog.isCancelled == false {
            throw WritingTutorTimeout()
        }
    }
}

// MARK: - The runner

@MainActor
@Observable
final class WritingCheckRunner {

    enum Phase: Equatable {
        case idle
        case preparing
        case checking(done: Int, total: Int)
        case commenting
        case finished
        case failed(String)

        var isRunning: Bool {
            switch self {
            case .preparing, .checking, .commenting: true
            default: false
            }
        }
    }

    private(set) var phase: Phase = .idle
    private var task: Task<Void, Never>?

    init() {}

    /// Where the status line reads from.
    var statusText: String? {
        switch phase {
        case .idle: nil
        case .preparing: "Loading the tutor…"
        case .checking(let done, let total): "Checking sentences \(min(done + 1, total)) of \(total)…"
        case .commenting: "Asking for a comment…"
        case .finished: nil
        case .failed(let why): why
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        if phase.isRunning { phase = .idle }
    }

    /// Check `entry` with `tutor` and hand the result to `save` with the text that was checked
    /// (the entry may be edited while the tutor works; the hash of that text marks the check
    /// stale then). Returns when done or failed. `memoryHint` is the coach's watch-for line, read
    /// once the tutor is ready.
    func run(entry: any JournalEntryFacts, tutor: WritingTutor, memoryHint: () -> String,
             save: (_ check: WritingCheck, _ checkedText: String) -> Void) async {
        guard !phase.isRunning else { return }
        let text = entry.text
        let all = WritingSentences.split(text)
        guard !all.isEmpty else {
            phase = .failed("Nothing to check yet.")
            return
        }
        phase = .preparing
        if let why = await tutor.prepare() {
            phase = .failed(why)
            return
        }
        let system = WritingTutorCheck.system(level: entry.level, focus: entry.promptFocus, memoryHint: memoryHint())
        let promptContext = [entry.promptDE ?? ""].filter { !$0.isEmpty }

        // Which sentences go to the tutor: in a Tagebuch entry, the German ones.
        var results: [WritingSentenceCheck] = []
        var toCheck: [(index: Int, text: String)] = []
        for (i, sentence) in all.enumerated() {
            if entry.kind == .tagebuch, WritingSentences.guessLanguage(sentence) == .english {
                results.append(WritingSentenceCheck(index: i, original: sentence, outcome: .skipped))
            } else {
                toCheck.append((i, sentence))
            }
        }
        var limit: Int?
        if toCheck.count > WritingTutorCheck.maxSentencesPerRun {
            limit = WritingTutorCheck.maxSentencesPerRun
            toCheck = Array(toCheck.prefix(WritingTutorCheck.maxSentencesPerRun))
        }

        var done = 0
        for batchStart in stride(from: 0, to: toCheck.count, by: WritingTutorCheck.batchSize) {
            if Task.isCancelled { phase = .idle; return }
            let batch = Array(toCheck[batchStart..<min(batchStart + WritingTutorCheck.batchSize, toCheck.count)])
            phase = .checking(done: done, total: toCheck.count)
            let sentences = batch.map(\.text)
            let reply: String
            do {
                reply = try await tutor.reply(system: system, user: WritingTutorCheck.prompt(sentences: sentences),
                                              maxTokens: WritingTutorCheck.maxTokens(sentences: sentences.count))
            } catch is WritingTutorTimeout {
                reply = ""   // every sentence in the batch reads as "the tutor didn't answer"
            } catch is CancellationError {
                phase = .idle
                return
            } catch {
                phase = .failed("The tutor stopped: \(error.localizedDescription)")
                return
            }
            let parsed = WritingTutorCheck.parse(reply, sentences: sentences, startIndex: 0, context: promptContext)
            for (offset, var check) in parsed.enumerated() {
                check.index = batch[offset].index
                results.append(check)
            }
            done += batch.count
        }
        results.sort { $0.index < $1.index }

        // The comment, only when something was judged.
        var comment: String?
        var fallback = false
        if results.contains(where: { $0.outcome == .ok || $0.outcome == .fix }) {
            phase = .commenting
            let reply = try? await tutor.reply(system: WritingTutorCheck.commentSystem,
                                               user: WritingTutorCheck.commentPrompt(text: text, check: results),
                                               maxTokens: WritingTutorCheck.commentMaxTokens)
            comment = reply.flatMap(WritingTutorCheck.parseComment)
            if comment == nil {
                comment = WritingTutorCheck.fallbackComment(results)
                fallback = true
            }
        }

        var score: WritingScore?
        if entry.kind == .aufsatz {
            score = WritingScore(
                ok: results.filter { $0.outcome == .ok }.count,
                fix: results.filter { $0.outcome == .fix }.count,
                unsure: results.filter { $0.outcome == .unsure }.count,
                skipped: results.filter { $0.outcome == .skipped }.count,
                words: WritingSentences.wordCount(text),
                targetMin: entry.targetMin, targetMax: entry.targetMax
            )
        }

        let check = WritingCheck(sentences: results, comment: comment, commentIsFallback: fallback,
                                 score: score, modelID: tutor.modelID, checkedAt: Date(),
                                 checkedSentenceLimit: limit)
        save(check, text)
        phase = .finished
    }

    /// The text with `sentence` replaced by its correction, and the check with the sentence
    /// marked applied; nil when there's nothing to apply (no fix, or the sentence is no longer in
    /// the text). The caller stores both and re-hashes the text so the check stays current.
    static func applying(_ sentence: WritingSentenceCheck, to text: String,
                         check: WritingCheck?) -> (text: String, check: WritingCheck)? {
        guard sentence.outcome == .fix, let corrected = sentence.corrected, var check,
              let row = check.sentences.firstIndex(where: { $0.index == sentence.index }),
              let range = text.range(of: sentence.original) else { return nil }
        var text = text
        text.replaceSubrange(range, with: corrected)
        check.sentences[row].applied = true
        return (text, check)
    }
}
