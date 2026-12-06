@testable import DieKarteiCore
import SwiftUI

// Nacherzählen · Retell on Android (docs/ON_DEVICE_AI.md ▸ 5 ▸ Android). The screen is iOS's own
// (`StoryRetellView`, linked); this file is its Android half, the names iOS has in
// StoryRetellView+Platform.swift: the host over `StoryLibrary`, the phone's llama.cpp tutor and
// `AndroidSpeechInput`; no Pencil page (Android has no stylus path yet); the peek as a press that
// lasts as long as the finger is down.

/// Nacherzählen's `StoryRetellHost` on Android (iOS: `StoryRetellBox`).
@MainActor
final class AndroidStoryRetellHost: StoryRetellHost {
    let storyID: UUID
    let snapshot: StudyStoryRecord
    let library: StoryLibrary
    let tutors: TutorStore

    init(story: StudyStoryRecord, library: StoryLibrary = .shared, tutors: TutorStore = .shared) {
        self.storyID = story.id
        self.snapshot = story
        self.library = library
        self.tutors = tutors
    }

    var retellStory: any StudyStoryFacts { library.story(storyID) ?? snapshot }

    /// The colours of the tutor that wrote the story, or the phone's tutor (the story screen's).
    var themeModel: MLXModel {
        snapshot.modelRaw.flatMap { MLXModel(rawValue: $0) } ?? tutors.available ?? .gemma4_E4B_german
    }

    /// No picture cues: Android draws no story pictures and has no picture files, so the cues are
    /// the story's glossary words (`StoryRetell.cues`' fallback, as on iOS for a story without).
    var cueImages: [StoryImageRecord] { [] }

    /// The Schreiben check's tutor, as Prüfen picks it on Android (`AndroidJournalCheckHost`): the
    /// phone's chosen tutor, else the first downloaded one. Android holds one tutor, so the story's
    /// own tutor isn't swapped in (iOS prefers it when downloaded). The debug canned tutor
    /// (`schreiben.debugCanned`) answers when set.
    var tutorAvailable: Bool { WritingTutors.canned != nil || !tutors.writingTutorOptions.isEmpty }

    func makeTutor() -> WritingTutor? {
        if let canned = WritingTutors.canned { return canned }
        guard !tutors.writingTutorOptions.isEmpty else { return nil }
        if tutors.available == nil, let first = tutors.writingTutorOptions.first { tutors.selectedID = first.rawValue }
        return tutors
    }

    func correctionHint() -> String { CoachMemory.shared.memory.correctionHint }

    var feedsCoach: Bool { LearnerSettings.shared.storyFeedsCoach }

    func makeSpeechInput() -> any SpeechInput { AndroidSpeechInput() }

    /// Android has no sync to hold off.
    func retellAppeared() {}
    func retellDisappeared() {}

    /// iOS's `StoryRetellRecorder.finish` on Android's stores: the words and time to today's
    /// writing, the one-word fixes to the coach when stories feed it.
    func finishRetell(check: WritingCheck?, text: String, seconds: Int) {
        if let credit = StoryRetell.credit(text: text, seconds: seconds) {
            StudyLog.shared.record(.writing(credit.words), seconds: credit.seconds)
        }
        if feedsCoach {
            CoachMemory.shared.noteWrittenCorrections(StoryRetell.coachCorrections(check))
        }
    }
}

extension StoryRetellView {
    /// iOS shows „Stift“ on an iPad; `ThisDevice.kind` is never `.iPad` here.
    var pencilButton: some View { EmptyView() }

    /// iOS applies its DEBUG launch argument here; Android has none.
    func retellPlatformAppear() {}
}

extension View {
    /// iOS's Pencil page; none on Android (no stylus path yet: docs/android-parity/stylus.md).
    func retellPencilSheet(_ screen: StoryRetellView) -> some View { self }

    /// iOS's VoiceOver action to peek; SkipUI has no custom accessibility actions, so TalkBack
    /// readers compare with Text zeigen after the check.
    func retellPeekAction(_ action: @escaping () -> Void) -> some View { self }

    /// Hold to peek. SkipUI's long press reports the press but never the release, so a drag that
    /// starts at the touch (no slop) carries it: down shows the text, up or cancel hides it.
    func retellPeekGesture(_ onPressingChanged: @escaping (Bool) -> Void) -> some View {
        gesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in onPressingChanged(true) }
            .onEnded { _ in onPressingChanged(false) })
    }
}

/// iOS's picture cues (StoryRetellPictureStrip.swift). Never shown on Android: the host gives no
/// pictures, so the cues are words.
struct StoryRetellPictureStrip: View {
    let records: [StoryImageRecord]
    let storyID: UUID
    let accent: Color
    let side: CGFloat

    var body: some View { EmptyView() }
}
