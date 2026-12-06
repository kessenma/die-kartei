import SwiftData
import SwiftUI

// iOS's half of Prüfen (JournalCheckView.swift, shared with Android): the check's host over the
// `JournalEntry` row, the MLX tutors and SwiftData, doing what the view used to do itself.

extension JournalCheckView {
    init(entry: JournalEntry, modelManager: MLXModelManager, mlxService: MLXGenerationService, context: ModelContext) {
        self.init(host: JournalCheckBox(entry: entry, modelManager: modelManager, mlxService: mlxService, context: context))
    }

    static var noTutorFooter: String {
        "No tutor is downloaded. Download one under Settings ▸ Model & Downloads; Apple Intelligence is not used here, because it corrects German it shouldn't."
    }
}

/// The check's `JournalCheckHost` on iOS.
@MainActor
final class JournalCheckBox: JournalCheckHost {
    let entry: JournalEntry
    let modelManager: MLXModelManager
    let mlxService: MLXGenerationService
    let context: ModelContext

    init(entry: JournalEntry, modelManager: MLXModelManager, mlxService: MLXGenerationService, context: ModelContext) {
        self.entry = entry
        self.modelManager = modelManager
        self.mlxService = mlxService
        self.context = context
    }

    var checkEntry: any JournalEntryFacts { entry }

    var tutorOptions: [MLXModel] { WritingTutorPick.options }

    var tutorChoice: MLXModel? {
        get { WritingTutorPick.current(modelManager) }
        set { if let newValue { modelManager.selectedPaperModel = newValue } }
    }

    var tutorAvailable: Bool { WritingTutorPick.isAvailable(modelManager) }

    func runCheck(_ runner: WritingCheckRunner) async {
        guard let tutor = WritingTutorPick.tutor(modelManager, service: mlxService) else { return }
        await runner.run(entry: entry, tutor: tutor, in: context)
    }

    func applyFix(_ sentence: WritingSentenceCheck) {
        WritingCheckRunner.apply(sentence, to: entry, in: context)
    }
}
