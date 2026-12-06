//
//  StoryRetellView+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of Nacherzählen (StoryRetellView.swift, shared with Android): the screen's host
//  over the `StudyStory` row, the MLX tutors, SwiftData and `SpeechRecognitionService`, doing what
//  the view used to do itself; the iPad's Pencil page; the press-and-hold peek. Android has the
//  same names in StoryRetell+Android.swift.
//

import SwiftData
import SwiftUI

/// The screen as the story screen and the DEBUG presenter open it: the host built over the
/// story with this screen's model context.
struct StoryRetellScreen: View {
    @Bindable var story: StudyStory
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        StoryRetellView(host: StoryRetellBox(story: story, modelManager: modelManager,
                                             mlxService: mlxService, context: modelContext))
    }
}

/// Nacherzählen's `StoryRetellHost` on iOS.
@MainActor
final class StoryRetellBox: StoryRetellHost {
    let story: StudyStory
    let modelManager: MLXModelManager
    let mlxService: MLXGenerationService
    let context: ModelContext

    init(story: StudyStory, modelManager: MLXModelManager, mlxService: MLXGenerationService, context: ModelContext) {
        self.story = story
        self.modelManager = modelManager
        self.mlxService = mlxService
        self.context = context
    }

    var retellStory: any StudyStoryFacts { story }

    var themeModel: MLXModel {
        StoryStudyService.followUpModel(wrote: story.model, fallback: modelManager.selectedStoryModel)
    }

    var cueImages: [StoryImageRecord] {
        #if DEBUG
        // `-stories.debugRetell nopictures`: the word cues on the seeded (illustrated) story.
        if StoryRetellDebug.state == .nopictures { return [] }
        #endif
        return story.images
    }

    private var tutorModel: MLXModel? {
        StoryRetell.preferredTutor(story: story.model, allowed: WritingTutorPick.options,
                                   fallback: WritingTutorPick.current(modelManager))
    }

    var tutorAvailable: Bool {
        #if DEBUG
        // `-stories.debugRetell notutor`: the screen as on a device with no tutor.
        if StoryRetellDebug.state == .notutor { return false }
        if StoryRetellDebug.state != nil || WritingCannedTutor.isRequested { return true }
        #endif
        return tutorModel != nil
    }

    func makeTutor() -> WritingTutor? {
        #if DEBUG
        if StoryRetellDebug.state == .notutor { return nil }
        if let canned = StoryRetellDebug.cannedTutor() { return canned }
        if WritingCannedTutor.isRequested { return WritingCannedTutor() }
        #endif
        return tutorModel.map { WritingMLXTutor(service: mlxService, model: $0) }
    }

    func correctionHint() -> String { LearnerMemoryService.correctionHint(in: context) }

    var feedsCoach: Bool { modelManager.storyFeedsCoach }

    func makeSpeechInput() -> any SpeechInput { SpeechRecognitionService() }

    func retellAppeared() { SyncInUse.begin(story.id) }

    func retellDisappeared() { SyncInUse.end(story.id) }

    func finishRetell(check: WritingCheck?, text: String, seconds: Int) {
        StoryRetellRecorder.finish(check: check, text: text, seconds: seconds,
                                   feedsCoach: modelManager.storyFeedsCoach, in: context)
    }
}

extension StoryRetellView {
    /// The iPad's „Stift“ button, next to Sprechen.
    var pencilButton: some View {
        Button {
            editorFocused = false
            showPencil = true
        } label: {
            Label("Stift", systemImage: "pencil")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .foregroundStyle(Color.primary)
                .background(Color(.tertiarySystemFill), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(runner.phase.isRunning || recognizer.isRecording)
    }

    /// The DEBUG launch argument's state, a moment after the screen appears.
    func retellPlatformAppear() {
        #if DEBUG
        applyDebugState()
        #endif
    }
}

extension View {
    /// The iPad's Pencil page over the retell screen.
    func retellPencilSheet(_ screen: StoryRetellView) -> some View {
        sheet(isPresented: screen.$showPencil) {
            StoryRetellPencilSheet(ink: screen.$pencilInk, typedText: screen.text, accent: screen.theme.accent) { taken in
                screen.text = taken
            } onCheck: {
                screen.runCheck()
            }
            .presentationSizing(.page)
        }
    }

    /// VoiceOver's way to peek: an action that shows the text for a few seconds.
    func retellPeekAction(_ action: @escaping () -> Void) -> some View {
        accessibilityAction(named: "Show the story for a moment", action)
    }

    /// Hold to peek: pressing shows the text, letting go hides it.
    func retellPeekGesture(_ onPressingChanged: @escaping (Bool) -> Void) -> some View {
        onLongPressGesture(minimumDuration: .infinity, maximumDistance: 80, perform: {}, onPressingChanged: onPressingChanged)
    }
}
