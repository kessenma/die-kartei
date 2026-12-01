import Foundation

// iOS's side of `JobContextBudget` (shared in DieKarteiCore): the cap on this device, with
// Memory Saver, and why. Android's `JobContextBudget+Platform.swift` gives the same names its own
// tutor's window.

extension JobContextBudget {
    /// Characters of posting text injected for `model` on this device, right now.
    static func characters(for model: MLXModel) -> Int {
        characters(for: model, memorySaver: MemorySaver.isActive(for: model))
    }

    /// Why this tutor gets the cap it does on this device, for the info sheet.
    static func reason(for model: MLXModel) -> String {
        if MemorySaver.isActive(for: model) {
            return "Memory Saver is on for \(model.rawValue) on this \(ThisDevice.name). It keeps the tutor's memory of the conversation to about a thousand words, so the posting is trimmed to leave room for the interview itself."
        }
        switch model {
        case .appleIntelligence:
            return "Apple Intelligence reads about 4,000 tokens in total, shared between the posting, the recruiter's instructions, and the conversation."
        case .gemma4_E4B_german:
            return "The largest tutor reads the most. A whole posting usually fits, so bring the sections you want the recruiter to ask about."
        case .gemma4_E2B_german:
            return "A mid-sized tutor. Room for the tasks and the profile in full; benefits and the application process are best left out."
        case .granite41_3B_german, .granite2B_german:
            return "The small tutors keep a shorter window so the interview stays quick on 4 GB phones. Bring the tasks and the profile and leave the rest."
        }
    }
}
