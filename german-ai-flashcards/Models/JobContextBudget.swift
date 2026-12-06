import Foundation

/// How much of a job posting reaches the recruiter prompt, in characters.
///
/// The posting shares the tutor's reading window with the conversation itself, and that window
/// is not the same on every phone: under Memory Saver the KV cache rotates past
/// `MemorySaver.maxKVSize` tokens, so anything longer than that is evicted mid-interview anyway.
/// German runs at roughly three characters per token, which is what these numbers assume.
///
/// The setup screen, the clipper's meter, and the injected prompt all read the same function, so
/// the number the learner sees is the number the model gets. Shared with Android (DieKarteiCore);
/// each app's `JobContextBudget+Platform.swift` adds `characters(for:)` and `reason(for:)` for its
/// own runtime.
@MainActor
enum JobContextBudget {
    /// Characters of posting text injected for `model`, with or without Memory Saver governing it.
    static func characters(for model: MLXModel, memorySaver: Bool) -> Int {
        let base = baseCharacters(for: model)
        return memorySaver ? min(base, saverCharacters) : base
    }

    /// The cap while Memory Saver governs generation: about 500 tokens, leaving the rest of the
    /// 1,024-token rotating cache for the interview.
    static let saverCharacters = 1_500

    /// The cap by tutor alone, before the device has a say.
    static func baseCharacters(for model: MLXModel) -> Int {
        switch model {
        case .gemma4_E4B_german: 6_000
        case .gemma4_E2B_german: 4_500
        case .granite41_3B_german, .granite2B_german: 3_000
        case .appleIntelligence: 3_000   // a 4,096-token window shared with the whole chat
        }
    }

    /// "2,340 / 5,000"
    static func label(used: Int, cap: Int) -> String {
        "\(used.formatted()) / \(cap.formatted())"
    }
}
