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
final class GermanVoicePlayer: SpeechOutput, VoicedSpeechPlayer, HoerenSpeaking, MixedLanguageSpeaking {
    static let shared = GermanVoicePlayer()

    /// Bumped by every speak and stop, so a stopped (or replaced) two-voice reply doesn't go on to
    /// its next stretch.
    private var chain = 0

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
        chain += 1
        GermanVoice.shared.speak(text, slow: slow, onWord: { location, length in
            onWord(NSRange(location: location, length: length))
        }, onFinish: onFinish)
    }
    func stop() {
        chain += 1
        GermanVoice.shared.stop()
    }

    // MARK: German inside English (docs/SPRECHSPIELE.md ▸ B)

    var canSpeakEnglish: Bool { GermanVoice.shared.hasEnglishVoice }

    /// One stretch after the other, each in its language's voice; word ranges shifted to the whole
    /// reply. `onFinish` once, after the last stretch or on `stop()`.
    func speak(segments: [SpokenSegment], slow: Bool, onWord: @escaping (NSRange) -> Void,
               onFinish: @escaping () -> Void) {
        chain += 1
        speakSegment(0, of: segments, chain: chain, slow: slow, onWord: onWord, onFinish: onFinish)
    }

    private func speakSegment(_ index: Int, of segments: [SpokenSegment], chain mine: Int, slow: Bool,
                              onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
        guard index < segments.count else {
            onFinish()
            return
        }
        let segment = segments[index]
        let offset = segment.range.location
        let word: (Int, Int) -> Void = { location, length in
            onWord(NSRange(location: offset + location, length: length))
        }
        let next: () -> Void = { [weak self] in
            guard let self else { return }
            // Stopped or replaced: the stop already reported the end.
            guard self.chain == mine else {
                onFinish()
                return
            }
            self.speakSegment(index + 1, of: segments, chain: mine, slow: slow, onWord: onWord, onFinish: onFinish)
        }
        if segment.language == .english {
            GermanVoice.shared.speakEnglish(segment.text, slow: slow, onWord: word, onFinish: next)
        } else {
            GermanVoice.shared.speak(segment.text, slow: slow, onWord: word, onFinish: next)
        }
    }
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
