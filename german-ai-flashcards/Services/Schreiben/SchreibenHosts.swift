//
//  SchreibenHosts.swift
//  german-ai-flashcards
//
//  What the Schreiben screens shared with Android need from their app. `JournalCheckView` (Prüfen)
//  takes a `JournalCheckHost`: the entry, the tutors to pick from, and where a check and an
//  applied fix are kept. `JournalPromptPickerView` (Neuer Aufsatz) takes a `JournalPromptHost`: the
//  learner's level, the coach's shaky structures, the tutor that writes a prompt, and where a new
//  essay goes. iOS answers with boxes over SwiftData and MLX (the views' `+Platform.swift`),
//  Android with its journal and `TutorStore`. Foundation only (DieKarteiCore).
//

import Foundation

@MainActor
protocol JournalCheckHost: AnyObject {
    /// The entry as it is now: the check lands on it, and an applied fix changes its text.
    var checkEntry: any JournalEntryFacts { get }
    /// The downloaded tutors the check can ask.
    var tutorOptions: [MLXModel] { get }
    /// The tutor the check asks; nil when none is downloaded.
    var tutorChoice: MLXModel? { get set }
    /// True when a tutor can be asked (one is downloaded, or a debug stand-in answers).
    var tutorAvailable: Bool { get }
    /// One check with the chosen tutor, its result kept on the entry.
    func runCheck(_ runner: WritingCheckRunner) async
    /// One sentence's fix taken into the text (`WritingCheckRunner.applying`), kept.
    func applyFix(_ sentence: WritingSentenceCheck)
}

@MainActor
protocol JournalPromptHost: AnyObject {
    /// The learner's declared level, which picks the bank's level.
    var declaredLevel: CEFRLevel { get }
    /// The structures the coach counts as shaky, worst first (the suggestion practises them).
    var shakyFocuses: [GrammarFocus] { get }
    /// True when a tutor can be asked to write a prompt.
    var tutorAvailable: Bool { get }
    /// The tutor that writes a prompt, or nil when none is downloaded.
    func makeTutor() -> WritingTutor?
    /// A new essay with this prompt frozen on it, saved and opened.
    func startEssay(de: String, en: String?, promptID: String?, source: JournalPromptSource,
                    focus: GrammarFocus?, target: ClosedRange<Int>?, level: CEFRLevel)
}
