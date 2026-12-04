import Foundation

// iOS's side of the shared voice (`SpeechPlayer`, DieKarteiCore): `SpeechService` is the player.
// Android's `SpeechPlayer+Platform.swift` gives the same names its GermanVoice. iOS-only.

extension SpeechService: SpeechPlayer {
    func speak(_ text: String, slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
        speak(text, slow: slow, voiceIdentifier: nil, onWord: onWord, onFinish: onFinish)
    }
}

/// Diktat's voices and music rule (`HoerenPlayer.voice` / `.music`). A voice that isn't on this
/// device falls back to the app's (`speakCurrent`).
extension SpeechService: HoerenSpeaking {
    func speak(_ text: String, slow: Bool, voice: String?, music: HoerenMusic?,
               onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
        speak(segments: [Segment(text: text, voiceIdentifier: voice)], slow: slow, music: music,
              onWord: onWord, onFinish: onFinish)
    }
}

/// The app's voice, for shared code that isn't handed one.
enum AppVoice {
    @MainActor static var player: any SpeechPlayer { SpeechService.shared }
}

extension HoerenPlayer {
    /// Plays through the app's voice.
    convenience init() {
        self.init(speech: AppVoice.player)
    }

    /// Story-length playback, segment by segment with each speaker's voice (iOS only:
    /// `SpeechService`'s queue).
    func play(segments: [SpeechService.Segment], slow: Bool = false, onNaturalEnd: (() -> Void)? = nil) {
        let finished = startPlay(slow: slow, onNaturalEnd: onNaturalEnd)
        SpeechService.shared.speak(segments: segments, slow: slow, onFinish: finished)
    }
}
