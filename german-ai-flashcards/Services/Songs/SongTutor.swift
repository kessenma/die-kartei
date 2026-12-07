//
//  SongTutor.swift
//  german-ai-flashcards
//
//  Which model reads a song on iOS, and the runtime it reads through (docs/SONGS.md ▸ Apple
//  Intelligence). A German tutor when one is on the device; else Apple Intelligence, as the
//  stand-in that needs no download. Apple's model is asked with its permissive guardrails: song
//  lyrics are text the learner brought in, and the default ones refused ordinary songs.
//

import Foundation

enum SongTutorRule {
    /// The model for this song: the one chosen for it (Apple Intelligence included) while it's
    /// usable, else the song's or the learner's German tutor on disk, else Apple Intelligence
    /// when it's on, else the tutor to download.
    static func model(chosen: MLXModel?, fallback: MLXModel) -> MLXModel {
        if chosen == .appleIntelligence, MLXModel.appleIntelligence.isDownloaded { return .appleIntelligence }
        let tutor = StoryStudyService.followUpModel(wrote: chosen, fallback: fallback)
        if !tutor.isDownloaded, MLXModel.appleIntelligence.isDownloaded { return .appleIntelligence }
        return tutor
    }

    /// The models the song's picker offers: the German tutors and Apple Intelligence.
    static func offers(_ model: MLXModel) -> Bool {
        StoryStudyService.isEligible(model) || model == .appleIntelligence
    }

    /// Something can translate a song on this device right now.
    static var anyReady: Bool {
        StoryStudyService.readyModel != nil || MLXModel.appleIntelligence.isDownloaded
    }
}

/// The MLX service for the song features, with Apple Intelligence's one-shot calls made under
/// the permissive guardrails. Everything else is passed through.
@MainActor
final class SongTutor: TutorGenerating {
    private let mlx: MLXGenerationService

    init(_ mlx: MLXGenerationService) { self.mlx = mlx }

    var readyModel: MLXModel? { mlx.readyModel }
    var loadFailure: String? { mlx.loadFailure }
    func wasEvicted(_ model: MLXModel) -> Bool { mlx.wasEvicted(model) }
    func loadTutor(_ model: MLXModel) async { await mlx.loadTutor(model) }

    func complete(system: String, user: String, model: MLXModel, maxTokens: Int) async throws -> String {
        guard model == .appleIntelligence else {
            return try await mlx.complete(system: system, user: user, model: model, maxTokens: maxTokens)
        }
        guard mlx.readyModel == .appleIntelligence else { throw MLXError.modelNotLoaded }
        return try await mlx.appleService.generateText(system: system, user: user, maxTokens: maxTokens, permissive: true)
    }

    func streamReply(history: [(role: ChatRole, content: String)], system: String, model: MLXModel, maxTokens: Int,
                     temperature: Float, onPartial: @escaping (String) -> Void) async throws -> String {
        try await mlx.streamReply(history: history, system: system, model: model, maxTokens: maxTokens,
                                  temperature: temperature, onPartial: onPartial)
    }

    func friendlyMessage(for error: Error) -> String? { mlx.friendlyMessage(for: error) }
}
