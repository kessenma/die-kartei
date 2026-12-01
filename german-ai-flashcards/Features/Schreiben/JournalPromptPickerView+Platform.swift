import SwiftData
import SwiftUI

// iOS's half of Neuer Aufsatz (JournalPromptPickerView.swift, shared with Android): the picker's
// host over the MLX tutors, the coach's profile and SwiftData, doing what the view used to do itself.

extension JournalPromptPickerView {
    init(modelManager: MLXModelManager, mlxService: MLXGenerationService, context: ModelContext,
         onStart: @escaping (JournalEntry) -> Void) {
        self.init(host: JournalPromptBox(modelManager: modelManager, mlxService: mlxService, context: context,
                                         onStart: onStart))
    }
}

extension View {
    /// Vorschlag · Bank · Vom Tutor · Eigenes as segments (Android: a menu, four segments wrap on a phone).
    func promptTabPickerStyle() -> some View {
        pickerStyle(.segmented)
    }
}

/// The picker's `JournalPromptHost` on iOS.
@MainActor
final class JournalPromptBox: JournalPromptHost {
    let modelManager: MLXModelManager
    let mlxService: MLXGenerationService
    let context: ModelContext
    /// The new essay, inserted and saved.
    let onStart: (JournalEntry) -> Void

    init(modelManager: MLXModelManager, mlxService: MLXGenerationService, context: ModelContext,
         onStart: @escaping (JournalEntry) -> Void) {
        self.modelManager = modelManager
        self.mlxService = mlxService
        self.context = context
        self.onStart = onStart
    }

    var declaredLevel: CEFRLevel { modelManager.germanLevel }

    var shakyFocuses: [GrammarFocus] {
        LearnerMemoryService.shakyFocuses((try? context.fetch(FetchDescriptor<LearnerProfile>()))?.first)
    }

    var tutorAvailable: Bool { WritingTutorPick.isAvailable(modelManager) }

    func makeTutor() -> WritingTutor? { WritingTutorPick.tutor(modelManager, service: mlxService) }

    func startEssay(de: String, en: String?, promptID: String?, source: JournalPromptSource,
                    focus: GrammarFocus?, target: ClosedRange<Int>?, level: CEFRLevel) {
        let entry = JournalEntryStore.makeEssay(de: de, en: en, promptID: promptID, source: source, focus: focus,
                                                target: target, level: level, in: context)
        onStart(entry)
    }
}
