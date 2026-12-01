import Foundation

/// What screens show about the tutor's runtime: which model is ready, and a download or load
/// that's under way (status line, progress, bytes, elapsed time, Cancel).
///
/// Views take `any TutorStatus` instead of the runtime itself, so the same view file runs on both
/// apps. iOS: `MLXGenerationService` (MLX, where a load downloads first). Android: `TutorStore`
/// (llama.cpp: the chosen model's download, then the load into memory). Shared with Android
/// through DieKarteiCore.
///
/// The learner's *choice* of tutor isn't here: iOS keeps four (general, chat, documents, stories)
/// on `MLXModelManager` among its other settings, Android one on `TutorStore`. It moves with
/// those settings.
@MainActor
protocol TutorStatus: AnyObject {
    /// The model in memory and ready to answer, if any.
    var loadedModel: MLXModel? { get }
    /// A download or a load into memory is under way.
    var isLoading: Bool { get }
    /// The download's fraction (0…1) when it's known; `nil` while connecting or loading.
    var downloadProgress: Double? { get }
    /// What's happening, worded for the learner ("Downloading…", "Loading into memory…").
    var downloadInfo: String? { get }
    /// Bytes so far and in total, worded ("1.2 GB / 3.1 GB"), during a download.
    var downloadBytesInfo: String? { get }
    /// When the current download or load started, for an elapsed-time line.
    var loadStartTime: Date? { get }
    /// Why the last load failed, worded for the learner. `nil` after a successful load.
    var loadError: String? { get }
    /// Stops the download or load under way.
    func cancelLoad()
}

extension TutorStatus {
    /// A tutor can answer right now.
    var isTutorAvailable: Bool { loadedModel != nil }
}
