//
//  StoryRetellHost.swift
//  german-ai-flashcards
//
//  What Nacherzählen's screen (Features/Stories/Retell/StoryRetellView.swift, shared with
//  Android) asks of the app around it: the story, which tutor checks, the microphone, and what
//  Fertig leaves behind. iOS: `StoryRetellBox` (StoryRetellView+Platform.swift: SwiftData, the MLX
//  tutors, `SpeechRecognitionService`); Android: `AndroidStoryRetellHost` (the record store, the
//  llama.cpp tutor, `AndroidSpeechInput`). The rules themselves are StoryRetell.swift's.
//
//  Foundation only (DieKarteiCore).
//

import Foundation

@MainActor
protocol StoryRetellHost: AnyObject {
    /// The story being retold, as it is now.
    var retellStory: any StudyStoryFacts { get }
    /// The tutor whose colours the screen wears (the one that wrote the story, or the app's pick).
    var themeModel: MLXModel { get }
    /// The pictures that may show as cues (`StoryRetell.cues` orders and caps them).
    var cueImages: [StoryImageRecord] { get }
    /// True when a tutor can check the sentences (one is downloaded, or a debug stand-in answers).
    var tutorAvailable: Bool { get }
    /// The tutor that checks, by the Schreiben check's rules; nil when there is none.
    func makeTutor() -> WritingTutor?
    /// The coach's correction hint for the check prompt (`WritingCheckRunner.run`'s `memoryHint`).
    func correctionHint() -> String
    /// Stories feed the coach: Fertig hands the one-word fixes over.
    var feedsCoach: Bool { get }
    /// A fresh microphone for spoken input (no contextual hints: it hears what was said).
    func makeSpeechInput() -> any SpeechInput
    /// The screen came up / went away (iOS keeps sync off the story while it is open).
    func retellAppeared()
    func retellDisappeared()
    /// Fertig: the day credited with the words and the time, the fixes to the coach when
    /// `feedsCoach` (`StoryRetell.credit`, `StoryRetell.coachCorrections`). Once per attempt.
    func finishRetell(check: WritingCheck?, text: String, seconds: Int)
}
