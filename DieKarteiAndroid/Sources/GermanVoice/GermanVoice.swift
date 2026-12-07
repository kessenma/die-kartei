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
    private var pendingVoice: String? = nil
    /// The voice list is logged once per launch (names and features, for reports from phones).
    private var loggedVoices = false
    /// The voice set on the engine: its name, "" for the engine's default German voice, nil when
    /// unknown (the next `speak` sets it again).
    private var appliedVoice: String? = nil
    /// The utterance whose callbacks are live; other ids' events are stale and ignored.
    private var currentID: String? = nil
    private var counter = 0
    private var onWord: ((Int, Int) -> Void)? = nil
    private var onFinish: (() -> Void)? = nil
    /// `synthesize` calls waiting for the engine, by utterance id.
    private var rendering: [String: (Bool) -> Void] = [:]
    #elseif canImport(AVFoundation)
    private let synthesizer = AVSpeechSynthesizer()
    #endif

    /// Google's speech engine, preferred when the phone has it (its German voices are the ones
    /// Settings ▸ Voice describes); otherwise Android picks the default engine.
    public static let googleEngine = "com.google.android.tts"

    /// The voice the app speaks with: an engine voice name from `germanVoices()`, or nil for the
    /// engine's default German voice. One that isn't downloaded (or isn't on this phone) reads
    /// in the default voice; the choice itself stays, as on iOS.
    public var preferredVoiceName: String? = nil

    public init() {
    }

    /// Starts the engine (it starts on the first `speak` otherwise), so `germanVoices()` fills.
    public func start() {
        #if SKIP
        startEngine()
        #endif
    }

    /// The engine's German voices (`TextToSpeech.getVoices()`), without the legacy alias for the
    /// default voice. Empty until the engine has started.
    public func germanVoices() -> [GermanVoiceOption] {
        var options: [GermanVoiceOption] = []
        #if SKIP
        startEngine()
        guard ready, let engine = engine else { return options }
        guard let all = engine.getVoices() else { return options }
        for voice in all {
            let locale = voice.getLocale()
            guard locale.getLanguage() == "de" else { continue }
            let features = voice.getFeatures()
            if features?.contains("legacySetLanguageVoice") == true { continue }
            let missing = features?.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) == true
            if !loggedVoices {
                android.util.Log.i("GermanVoice", "listed \(voice.getName()) q\(voice.getQuality()) l\(voice.getLatency()) net \(voice.isNetworkConnectionRequired()) \(features)")
            }
            options.append(GermanVoiceOption(name: voice.getName(), locale: locale.toLanguageTag(),
                                             quality: voice.getQuality(), latency: voice.getLatency(),
                                             needsNetwork: voice.isNetworkConnectionRequired(),
                                             installed: !missing))
        }
        if !options.isEmpty { loggedVoices = true }
        #endif
        return options
    }

    /// Asks the engine to download `voiceName`'s data, from inside the app: Android's engines
    /// fetch a `notInstalled` voice when it's set (`TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED`).
    /// There is no progress callback; `germanVoices()` shows it installed once it's done. False
    /// when the engine isn't ready, doesn't list the voice, or refuses.
    public func download(_ voiceName: String) -> Bool {
        #if SKIP
        guard ready, let engine = engine, let voice = engineVoice(voiceName) else { return false }
        let status = engine.setVoice(voice)
        // Whatever the engine holds now, the next `speak` sets the app's voice again.
        appliedVoice = nil
        return status == TextToSpeech.SUCCESS
        #else
        return false
        #endif
    }

    /// The speech engine's name as the phone shows it ("Speech Services by Google"), or nil
    /// when Google's engine isn't on the phone.
    public var engineLabel: String? {
        #if SKIP
        do {
            let manager = ProcessInfo.processInfo.androidContext.getPackageManager()
            let info = try manager.getApplicationInfo(Self.googleEngine, 0)
            guard info.enabled else { return nil }
            return manager.getApplicationLabel(info).toString()
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    /// Opens the engine's own voice-data screen (`Engine.ACTION_INSTALL_TTS_DATA`), the fallback
    /// when a download doesn't start from the list. False when there's no such screen.
    public func openVoiceInstaller() -> Bool {
        #if SKIP
        let context = ProcessInfo.processInfo.androidContext
        let intent = android.content.Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA)
        intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
        if engineLabel != nil { intent.setPackage(Self.googleEngine) }
        do {
            try context.startActivity(intent)
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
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
        say(text, slow: slow, voiceName: nil, onWord: onWord, onFinish: onFinish)
    }

    /// Speaks `text` in voice `voiceName` (a dialogue speaker's; nil: the app's voice), reporting
    /// words and the end as `speak` does. The next plain `speak` goes back to the app's voice.
    public func speak(_ text: String, slow: Bool, voiceName: String?, onWord: @escaping (Int, Int) -> Void, onFinish: @escaping () -> Void) {
        say(text, slow: slow, voiceName: voiceName, onWord: onWord, onFinish: onFinish)
    }

    /// Plays `text` once in voice `voiceName` (Settings ▸ Voice's samples); the next `speak`
    /// goes back to the app's voice. A voice that isn't downloaded reads in the default voice.
    public func preview(_ text: String, voiceName: String) {
        say(text, slow: false, voiceName: voiceName, onWord: { _, _ in }, onFinish: {})
    }

    func say(_ text: String, slow: Bool, voiceName: String?, onWord: @escaping (Int, Int) -> Void, onFinish: @escaping () -> Void) {
        #if SKIP
        counter += 1
        let id = "diekartei-\(counter)"
        currentID = id
        self.onWord = onWord
        self.onFinish = onFinish
        if ready, let engine = engine {
            applyVoice(voiceName ?? preferredVoiceName)
            engine.setSpeechRate(slow ? Float(0.6) : Float(0.95))
            if engine.speak(text, TextToSpeech.QUEUE_FLUSH, nil, id) != TextToSpeech.SUCCESS {
                finish(id)
            }
            return
        }
        // The engine starts asynchronously; the first request waits for it.
        pending = text
        pendingSlow = slow
        pendingVoice = voiceName
        startEngine()
        #elseif canImport(AVFoundation)
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "de-DE")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * (slow ? 0.7 : 1.0)
        synthesizer.speak(utterance)
        #endif
    }

    /// Renders `text` in voice `voiceName` to a WAV file at `path` (`TextToSpeech.synthesizeToFile`,
    /// the drill's speaking rate); nothing plays. `onDone(true)` once the engine has written it,
    /// on the main thread. False at once when the engine isn't up or the voice isn't installed (it
    /// would render in the default voice). Developer ▸ Lautpaare voice check; touches no study data.
    public func synthesize(_ text: String, voiceName: String, path: String, onDone: @escaping (Bool) -> Void) {
        #if SKIP
        guard ready, let engine = engine, let voice = engineVoice(voiceName),
              voice.getFeatures()?.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) != true else {
            onDone(false)
            return
        }
        applyVoice(voiceName)
        engine.setSpeechRate(Float(0.95))
        counter += 1
        let id = "render-\(counter)"
        rendering[id] = onDone
        let file = java.io.File(path)
        file.getParentFile()?.mkdirs()
        if engine.synthesizeToFile(text, android.os.Bundle(), file, id) != TextToSpeech.SUCCESS {
            rendering[id] = nil
            onDone(false)
        }
        #else
        onDone(false)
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
    /// Creates the engine once (Google's when the phone has it). When it's up, German is set and
    /// a request that came in meanwhile plays.
    private func startEngine() {
        guard engine == nil else { return }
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
            self.appliedVoice = ""
            self.engine?.setOnUtteranceProgressListener(VoiceProgress(voice: self))
            self.ready = true
            if let waiting = self.pending, let id = self.currentID {
                self.pending = nil
                self.applyVoice(self.pendingVoice ?? self.preferredVoiceName)
                self.engine?.setSpeechRate(self.pendingSlow ? Float(0.6) : Float(0.95))
                if self.engine?.speak(waiting, TextToSpeech.QUEUE_FLUSH, nil, id) != TextToSpeech.SUCCESS {
                    self.finish(id)
                }
            }
        }, Self.googleEngine)
    }

    /// Sets voice `name` on the engine if it's downloaded, else the default German voice.
    private func applyVoice(_ name: String?) {
        guard let engine = engine else { return }
        var wanted: android.speech.tts.Voice? = nil
        if let name = name, let voice = engineVoice(name) {
            let missing = voice.getFeatures()?.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) == true
            if !missing { wanted = voice }
        }
        let key = wanted?.getName() ?? ""
        if key == appliedVoice { return }
        if let voice = wanted, engine.setVoice(voice) == TextToSpeech.SUCCESS {
            appliedVoice = key
            android.util.Log.i("GermanVoice", "voice \(key)")
            return
        }
        engine.setLanguage(java.util.Locale.GERMANY)
        appliedVoice = ""
        android.util.Log.i("GermanVoice", "voice: default German")
    }

    private func engineVoice(_ name: String) -> android.speech.tts.Voice? {
        guard let all = engine?.getVoices() else { return nil }
        for voice in all {
            if voice.getName() == name { return voice }
        }
        return nil
    }

    /// Main thread only. Ends render `id` (`synthesize`); false when `id` isn't a render.
    func rendered(_ id: String, ok: Bool) -> Bool {
        guard let done = rendering[id] else { return false }
        rendering[id] = nil
        done(ok)
        return true
    }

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

/// One voice of the speech engine, as Settings ▸ Voice lists it (`android.speech.tts.Voice`).
public final class GermanVoiceOption {
    /// The engine's name for it, e.g. `de-de-x-dea-local`.
    public let name: String
    /// BCP 47, e.g. `de-DE`.
    public let locale: String
    /// `Voice.QUALITY_*` (100 very low … 500 very high).
    public let quality: Int
    /// `Voice.LATENCY_*` (100 very low … 500 very high).
    public let latency: Int
    public let needsNetwork: Bool
    /// False while the engine flags it `notInstalled`.
    public let installed: Bool

    public init(name: String, locale: String, quality: Int, latency: Int, needsNetwork: Bool, installed: Bool) {
        self.name = name
        self.locale = locale
        self.quality = quality
        self.latency = latency
        self.needsNetwork = needsNetwork
        self.installed = installed
    }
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
        main.post { if !self.voice.rendered(id, ok: true) { self.voice.finish(id) } }
    }

    override func onError(utteranceId: String?) {
        guard let id = utteranceId else { return }
        main.post { if !self.voice.rendered(id, ok: false) { self.voice.finish(id) } }
    }

    override func onError(utteranceId: String?, errorCode: Int) {
        guard let id = utteranceId else { return }
        main.post { if !self.voice.rendered(id, ok: false) { self.voice.finish(id) } }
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
