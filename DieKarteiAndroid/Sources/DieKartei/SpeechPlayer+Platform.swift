// Android's side of the shared voice (`SpeechPlayer`, DieKarteiCore): GermanVoice, the system
// TextToSpeech. iOS's `SpeechPlayer+Platform.swift` gives the same names its SpeechService.
// Android-only.

@testable import DieKarteiCore
import Foundation
import GermanVoice

/// The app's voice on Android, and the tutor's in chats. `GermanVoice` reports each word as it's
/// spoken (when the engine does; Google's does) and the real end, on the main thread, so the
/// read-along highlight, the speaking state, auto-play's pacing and the Hören room's auto-advance
/// follow the voice as on iOS. Stammtisch's pub noise is `PubNoise` (iOS `StammtischNoise`).
final class GermanVoicePlayer: SpeechOutput, VoicedSpeechPlayer, HoerenSpeaking {
    static let shared = GermanVoicePlayer()

    /// Diktat's chosen voice (an engine voice name). Android has no music rule yet: the engine's
    /// own audio focus applies, so `music` is ignored (the option is hidden on Android).
    func speak(_ text: String, slow: Bool, voice: String?, music: HoerenMusic?,
               onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
        speak(text, slow: slow, voiceName: voice, onWord: onWord, onFinish: onFinish)
    }

    /// A dialogue speaker's line, in their voice (`StorySpeakerVoices`).
    func speak(_ text: String, slow: Bool, voiceName: String?, onWord: @escaping (NSRange) -> Void,
               onFinish: @escaping () -> Void) {
        GermanVoice.shared.speak(text, slow: slow, voiceName: voiceName, onWord: { location, length in
            onWord(NSRange(location: location, length: length))
        }, onFinish: onFinish)
    }

    func speak(_ text: String, slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
        GermanVoice.shared.speak(text, slow: slow, onWord: { location, length in
            onWord(NSRange(location: location, length: length))
        }, onFinish: onFinish)
    }
    func stop() { GermanVoice.shared.stop() }
    func startBackgroundNoise() { PubNoise.shared.start() }
    func stopBackgroundNoise() { PubNoise.shared.stop() }
}

/// The app's voice, for shared code that isn't handed one.
enum AppVoice {
    @MainActor static var player: any SpeechPlayer { GermanVoicePlayer.shared }
}

extension HoerenPlayer {
    /// Plays through the app's voice.
    convenience init() {
        self.init(speech: AppVoice.player)
    }
}
