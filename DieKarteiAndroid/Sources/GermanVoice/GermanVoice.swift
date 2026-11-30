#if !SKIP_BRIDGE
import Foundation
#if SKIP
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.os.Handler
import android.os.Looper
#elseif canImport(AVFoundation)
import AVFoundation
#endif

/// Speaks German with the platform voice: Android's TextToSpeech (transpiled Kotlin), or
/// AVSpeechSynthesizer on Apple platforms (only Skip's iOS shell builds that side).
///
/// The callbacks follow iOS's `SpeechService`: `onWord` gets each word's UTF-16 range as it's
/// spoken (Android's `onRangeStart`; not every engine reports it), `onFinish` fires once when the
/// voice really stops: at the end, on `stop()`, or on an engine error. A new `speak` replaces the
/// one playing and drops its callbacks without calling them, as iOS does. Both arrive on the main
/// thread.
public final class GermanVoice {
    public static let shared = GermanVoice()

    #if SKIP
    private var engine: TextToSpeech? = nil
    private var ready = false
    private var pending: String? = nil
    private var pendingSlow = false
    /// The utterance whose callbacks are live; other ids' events are stale and ignored.
    private var currentID: String? = nil
    private var counter = 0
    private var onWord: ((Int, Int) -> Void)? = nil
    private var onFinish: (() -> Void)? = nil
    #elseif canImport(AVFoundation)
    private let synthesizer = AVSpeechSynthesizer()
    #endif

    public init() {
    }

    /// Whether the Android engine has started and accepted German. Always true elsewhere.
    public var isReady: Bool {
        #if SKIP
        return ready
        #else
        return true
        #endif
    }

    /// Opens Android's text-to-speech settings, where voices are picked and downloaded.
    /// Returns false where there is no such screen (Apple platforms, or a device without one).
    public func openSystemVoiceSettings() -> Bool {
        #if SKIP
        let intent = android.content.Intent("com.android.settings.TTS_SETTINGS")
        intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
        do {
            try ProcessInfo.processInfo.androidContext.startActivity(intent)
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    /// Whether an utterance is playing (or waiting for the engine) with live callbacks.
    public var isSpeaking: Bool {
        #if SKIP
        return currentID != nil
        #else
        return synthesizer.isSpeaking
        #endif
    }

    /// Speaks `text` now, cutting off anything still playing. `slow` is the replay-slower button.
    public func speak(_ text: String, slow: Bool) {
        speak(text, slow: slow, onWord: { _, _ in }, onFinish: {})
    }

    /// Speaks `text`, reporting each word's range (`location`, `length` in UTF-16 units) and the
    /// real end. See the type's note for when `onFinish` fires.
    public func speak(_ text: String, slow: Bool, onWord: @escaping (Int, Int) -> Void, onFinish: @escaping () -> Void) {
        #if SKIP
        counter += 1
        let id = "diekartei-\(counter)"
        currentID = id
        self.onWord = onWord
        self.onFinish = onFinish
        if ready, let engine = engine {
            engine.setSpeechRate(slow ? Float(0.6) : Float(0.95))
            if engine.speak(text, TextToSpeech.QUEUE_FLUSH, nil, id) != TextToSpeech.SUCCESS {
                finish(id)
            }
            return
        }
        // The engine starts asynchronously; the first request waits for it.
        pending = text
        pendingSlow = slow
        if engine == nil {
            let context = ProcessInfo.processInfo.androidContext
            engine = TextToSpeech(context, TextToSpeech.OnInitListener { status in
                guard status == TextToSpeech.SUCCESS else {
                    // No engine: nothing will ever play, so don't leave a caller waiting.
                    self.engine = nil
                    self.pending = nil
                    if let waiting = self.currentID { self.finish(waiting) }
                    return
                }
                self.engine?.setLanguage(java.util.Locale.GERMANY)
                self.engine?.setOnUtteranceProgressListener(VoiceProgress(voice: self))
                self.ready = true
                if let waiting = self.pending, let id = self.currentID {
                    self.pending = nil
                    self.engine?.setSpeechRate(self.pendingSlow ? Float(0.6) : Float(0.95))
                    if self.engine?.speak(waiting, TextToSpeech.QUEUE_FLUSH, nil, id) != TextToSpeech.SUCCESS {
                        self.finish(id)
                    }
                }
            })
        }
        #elseif canImport(AVFoundation)
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "de-DE")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * (slow ? 0.7 : 1.0)
        synthesizer.speak(utterance)
        #endif
    }

    /// Stops whatever is being spoken; its `onFinish` fires.
    public func stop() {
        #if SKIP
        pending = nil
        engine?.stop()
        if let id = currentID { finish(id) }
        #elseif canImport(AVFoundation)
        synthesizer.stopSpeaking(at: .immediate)
        #endif
    }

    #if SKIP
    /// Main thread only. Ends utterance `id` if its callbacks are still the live ones.
    func finish(_ id: String) {
        guard id == currentID else { return }
        let callback = onFinish
        currentID = nil
        onFinish = nil
        onWord = nil
        callback?()
    }

    /// Main thread only.
    func word(_ id: String, start: Int, end: Int) {
        guard id == currentID, end > start else { return }
        onWord?(start, end - start)
    }
    #endif
}

#if SKIP
/// TextToSpeech's progress events, which arrive on a binder thread: each hops to the main thread
/// before it reaches `GermanVoice`.
private final class VoiceProgress: UtteranceProgressListener {
    let voice: GermanVoice
    let main = Handler(Looper.getMainLooper())

    init(voice: GermanVoice) {
        self.voice = voice
    }

    override func onStart(utteranceId: String?) {}

    override func onDone(utteranceId: String?) {
        guard let id = utteranceId else { return }
        main.post { self.voice.finish(id) }
    }

    override func onError(utteranceId: String?) {
        guard let id = utteranceId else { return }
        main.post { self.voice.finish(id) }
    }

    override func onError(utteranceId: String?, errorCode: Int) {
        guard let id = utteranceId else { return }
        main.post { self.voice.finish(id) }
    }

    /// Flushed by a newer utterance or by `stop()`: `stop()` has already finished it, and a newer
    /// one replaced its callbacks, so there's nothing left to call.
    override func onStop(utteranceId: String?, interrupted: Bool) {}

    override func onRangeStart(utteranceId: String?, start: Int, end: Int, frame: Int) {
        guard let id = utteranceId else { return }
        main.post { self.voice.word(id, start: start, end: end) }
    }
}
#endif
#endif
