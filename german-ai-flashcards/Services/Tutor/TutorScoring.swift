import Foundation

/// The tutor as a scorer (docs/ON_DEVICE_AI.md ▸ 1): instead of writing, the model says how
/// probable each finished candidate is. iOS answers it with `MLXGenerationService` (a forward pass,
/// `LMOutput.logits`); Android can follow with llama.cpp's logits. Apple Intelligence gives no
/// probabilities, so only the German tutors (Gemma, Granite) score.
///
/// Kept apart from ``TutorGenerating`` so a runtime that can't score (Android today) still
/// conforms to that one unchanged. The decision rules live in ``TutorScorer`` (pure, shared).
@MainActor
protocol TutorScoring: AnyObject {
    /// One number per candidate, in order: the sum of the log-probabilities (natural log, "nats")
    /// of the candidate's tokens as the model's own reply to `user`, through the model's real
    /// chat template with thinking off. Higher is more probable; only differences between
    /// candidates scored with the same `user` mean anything.
    ///
    /// Throws when `model` isn't the loaded tutor, can't score (Apple Intelligence), or the tutor
    /// is busy writing something else.
    func scoreCandidates(user: String, candidates: [String], model: MLXModel) async throws -> [Double]
}

/// Why a score couldn't be had. The callers fall back to what the app did before the scorer.
enum TutorScoringError: Error, Equatable {
    /// No German tutor is loaded (or a different one is).
    case notLoaded
    /// The model gives no probabilities (Apple Intelligence).
    case unsupported
    /// The tutor is writing something else right now; scoring waits for no one.
    case busy
    /// The answer didn't come in time.
    case timedOut
}
