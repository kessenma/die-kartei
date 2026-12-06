//
//  OnboardingHost.swift
//  german-ai-flashcards
//
//  What the placement check and the first-launch wizard need from the app around them, as
//  protocols, so the same view files run in both apps. iOS: `MLXModelManager` (the learner's
//  settings) and `MLXGenerationService` (the tutor runtime). Android: `LearnerSettings` and
//  `TutorStore`.
//

import Foundation

/// The placement check's screens: the level anchor, plus the haptics setting the marks buzz with.
@MainActor
protocol PlacementLearner: GermanLevelAnchor {
    var hapticFeedbackMode: HapticFeedbackMode { get }
}

/// The first-launch wizard: the placement learner, plus which tutor the learner has chosen.
@MainActor
protocol OnboardingLearner: PlacementLearner {
    var selectedMLXModel: MLXModel { get set }
}

/// The tutor runtime as the wizard drives it: its status, and starting a model.
@MainActor
protocol TutorLoading: TutorStatus {
    /// A model is loaded and ready (iOS) or on the phone and chosen (Android).
    var isModelLoaded: Bool { get }
    /// Downloads the model if needed and gets it ready.
    func loadModel(_ model: MLXModel) async
}
