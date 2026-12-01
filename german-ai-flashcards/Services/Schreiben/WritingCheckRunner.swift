//
//  WritingCheckRunner.swift
//  german-ai-flashcards
//
//  iOS's half of the Schreiben check. The tutor seam and the runner's flow are shared with
//  Android (WritingTutor.swift); here are which downloaded MLX tutor answers, the MLX adapter,
//  the simulator's canned tutor, and the writes of a check onto the `JournalEntry` row.
//
//  `WritingTutor` is the seam the simulator uses: `WritingCannedTutor` (WritingCannedTutor.swift)
//  answers from fixtures so the whole flow (status, results, apply, hand-off) can be driven where
//  MLX cannot run.
//

import Foundation
import SwiftData

/// Which downloaded tutor the Schreiben room asks: the learner's document tutor when it is a
/// German tutor on this device, else the best German tutor on it. Never Apple Intelligence, which
/// corrects German it shouldn't (docs/WORKSHEETS.md), so it is not even offered.
@MainActor
enum WritingTutorPick {
    static var options: [MLXModel] { DocumentTutorChoice.downloaded.filter { $0 != .appleIntelligence } }

    static func current(_ modelManager: MLXModelManager) -> MLXModel? {
        let picked = DocumentTutorChoice.current(modelManager)
        if picked != .appleIntelligence, options.contains(picked) { return picked }
        return options.first
    }

    /// The tutor to run with: the canned one in DEBUG when asked for, else the MLX pick, else nil.
    static func tutor(_ modelManager: MLXModelManager, service: MLXGenerationService) -> WritingTutor? {
        #if DEBUG
        if WritingCannedTutor.isRequested { return WritingCannedTutor() }
        #endif
        return current(modelManager).map { WritingMLXTutor(service: service, model: $0) }
    }

    static func isAvailable(_ modelManager: MLXModelManager) -> Bool {
        #if DEBUG
        if WritingCannedTutor.isRequested { return true }
        #endif
        return current(modelManager) != nil
    }
}

@MainActor
final class WritingMLXTutor: WritingTutor {
    let service: MLXGenerationService
    let model: MLXModel
    /// Seconds one tutor call may take before it is cancelled.
    var timeout: Double = 90

    init(service: MLXGenerationService, model: MLXModel) {
        self.service = service
        self.model = model
    }

    var modelID: String { model.rawValue }

    func prepare() async -> String? {
        if model == .appleIntelligence {
            return "Apple Intelligence doesn't check German reliably. Pick a downloaded tutor."
        }
        if BatchQueueService.shared.isRunning {
            return "The queue is using the tutor right now. Try again once it finishes."
        }
        if service.isGenerating { return "The tutor is still answering. Try again in a moment." }
        if service.isModelLoaded && service.currentModel == model { return nil }
        await service.loadModel(model)
        if service.isModelLoaded && service.currentModel == model { return nil }
        return service.loadError ?? "Couldn't load \(model.rawValue)."
    }

    func reply(system: String, user: String, maxTokens: Int) async throws -> String {
        let service = service, model = model
        return try await WritingTutorTimeout.run(seconds: timeout) {
            try await service.generateText(system: system, user: user, model: model, maxTokens: maxTokens)
        }
    }
}

// MARK: - The runner, onto the row

extension WritingCheckRunner {
    /// Check `entry` with `tutor` and write the result onto it. Returns when done or failed.
    func run(entry: JournalEntry, tutor: WritingTutor, in context: ModelContext) async {
        await run(entry: entry, tutor: tutor, memoryHint: { LearnerMemoryService.correctionHint(in: context) }) { check, text in
            // The entry may have been edited while the tutor worked: the hash records the text that
            // was checked, so the row shows "edited since" rather than claiming the new text passed.
            entry.check = check
            entry.checkedAt = check.checkedAt
            entry.checkedModelID = tutor.modelID
            entry.checkedTextHash = WritingCheck.hash(of: text)
            entry.touch()
            try? context.save()
        }
    }

    /// Replace the sentence in the entry's text with its correction and keep the check current.
    static func apply(_ sentence: WritingSentenceCheck, to entry: JournalEntry, in context: ModelContext) {
        guard let applied = applying(sentence, to: entry.text, check: entry.check) else { return }
        entry.text = applied.text
        entry.check = applied.check
        entry.checkedTextHash = WritingCheck.hash(of: entry.text)
        entry.touch()
        try? context.save()
    }
}
