import Foundation
@testable import DieKarteiCore

// How the Android app reads `ModelReadiness` (DieKarteiCore) off the phone. iOS has its own file
// of this name (Apple Intelligence, the MLX tutors in the hub cache, the picture model).

extension ModelReadiness {
    /// The phone's tutors: the best GGUF tutor on the phone, and the one to suggest for its RAM
    /// (`TutorAdvice.lead`, shared with iOS). No built-in model and no picture model on Android.
    static var current: ModelReadiness {
        let tutors = TutorStore.shared
        return ModelReadiness(
            appleIntelligence: false,
            tutor: MLXModel.ggufTutors.first(where: tutors.isOnDevice),
            fittingTutor: DeviceCapability.tutorAdvice.lead,
            hasImageModel: false
        )
    }
}

extension MLXModel {
    /// The download's size, as the Home card quotes it: the GGUF file on Android (iOS: the MLX
    /// weights, MLXModel+Descriptors.swift).
    var approximateSizeLabel: String {
        let bytes = Double(gguf?.bytes ?? 0)
        return bytes >= 1e9 ? String(format: "%.1f GB", bytes / 1e9) : "\(Int(bytes / 1e6)) MB"
    }
}
