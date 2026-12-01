// Android's side of `JobContextBudget` (shared in DieKarteiCore): the cap for this phone's tutor.
// iOS's `JobContextBudget+Platform.swift` gives the same names Memory Saver's rule. Android-only.

@testable import DieKarteiCore
import Foundation

extension JobContextBudget {
    /// The GGUF tutor reads each chat through one 3,072-token window (`TutorEngine.load`): the
    /// recruiter's instructions, the posting, the last twelve turns and the reply all share it. A
    /// posting of about 1,000 tokens leaves the interview room, so no tutor gets more than this.
    static let androidCharacters = 3_000

    /// Characters of posting text injected for `model` on this phone.
    static func characters(for model: MLXModel) -> Int {
        min(characters(for: model, memorySaver: false), androidCharacters)
    }

    /// Why the posting is cut where it is, under the meter.
    static func reason(for model: MLXModel) -> String {
        "The tutor reads the posting, its instructions and the conversation through one window, so the posting is cut at \(characters(for: model).formatted()) characters. Bring the tasks and the profile; leave benefits and the application process out."
    }
}
