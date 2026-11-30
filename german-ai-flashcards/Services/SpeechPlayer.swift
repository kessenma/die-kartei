import Foundation

/// The app's German voice, as shared code calls it: speak a line, stop.
///
/// Shared code (the Hören room's `HoerenPlayer`, the conversation through `SpeechOutput`) takes
/// `any SpeechPlayer` instead of a platform voice, so it runs on both apps. iOS:
/// `SpeechService` (AVSpeechSynthesizer, the learner's chosen voice). Android: `GermanVoicePlayer`
/// (TextToSpeech, through the GermanVoice module). Each app's `AppVoice.player` is its voice.
/// Shared with Android through DieKarteiCore.
///
/// iOS-only playback (voice per segment, pause, skipping, the lock screen) stays on
/// `SpeechService` until a shared screen needs it.
@MainActor
protocol SpeechPlayer: AnyObject {
    /// Speak `text`, cutting off anything still playing (whose callbacks are dropped).
    /// `onWord` gets each word's UTF-16 range as it's spoken, if the voice reports it. `onFinish`
    /// fires once: at the end, or on `stop()`.
    func speak(_ text: String, slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void)
    /// Stop speaking. The pending `onFinish` fires.
    func stop()
}
