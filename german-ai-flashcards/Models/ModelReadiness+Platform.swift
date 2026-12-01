//
//  ModelReadiness+Platform.swift
//  german-ai-flashcards
//
//  How the iOS app reads `ModelReadiness` off this device: Apple Intelligence, the MLX tutors in
//  the hub cache, the RAM, the picture model. The Android app has its own file of this name (the
//  GGUF tutors on the phone).
//

import Foundation

extension ModelReadiness {
    /// Reads the world. Cheap enough to call from a view body behind a refresh token, but it does
    /// touch the filesystem once per tutor, so don't call it in a loop.
    static var current: ModelReadiness {
        #if DEBUG
        if let forced = debugOverride { return forced }
        #endif
        return ModelReadiness(
            appleIntelligence: AppleIntelligenceService.currentlyAvailable(),
            // `germanTutors` is ordered best-first, so `first` is the best one present.
            tutor: MLXModel.germanTutors.first(where: \.isDownloaded),
            fittingTutor: MLXModel.leadTutor(ramGB: DeviceCapability.ramGB),
            hasImageModel: PictureEngine.isReady
        )
    }

    #if DEBUG
    /// `-onboarding.debugTier none|apple|tutor` forces the answer.
    ///
    /// Every surface that reacts to readiness — the Home card, the conversation nudge, the pictures
    /// nudge — is otherwise unreachable on a simulator, which can't run MLX and can't be tapped
    /// through a multi-gigabyte download. `fittingTutor` stays real so the "never pitch a model this
    /// phone can't hold" guard is exercised rather than bypassed.
    private static var debugOverride: ModelReadiness? {
        guard let raw = UserDefaults.standard.string(forKey: "onboarding.debugTier") else { return nil }
        let fitting = MLXModel.leadTutor(ramGB: DeviceCapability.ramGB)
        switch raw.lowercased() {
        case "none":
            return ModelReadiness(appleIntelligence: false, tutor: nil, fittingTutor: fitting, hasImageModel: false)
        case "apple":
            return ModelReadiness(appleIntelligence: true, tutor: nil, fittingTutor: fitting, hasImageModel: false)
        case "tutor":
            return ModelReadiness(
                appleIntelligence: false,
                tutor: fitting ?? .hero,
                fittingTutor: fitting,
                hasImageModel: false
            )
        default:
            return nil
        }
    }
    #endif
}
