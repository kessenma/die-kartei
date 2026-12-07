#if !SKIP_BRIDGE
import Foundation
#if SKIP
import android.speech.SpeechRecognizer
import android.speech.RecognizerIntent
import android.speech.RecognitionListener
import android.content.Intent
import android.media.AudioFormat
import android.os.Bundle
import android.os.ParcelFileDescriptor
#endif

/// Listens for German with Android's SpeechRecognizer (transpiled Kotlin). One `listen` is one
/// utterance: Android ends a recognition at a pause, so the app's `AndroidSpeechInput` starts
/// the next one itself while the learner's turn is open, and folds the results together with
/// the shared `SpeechTranscript`. Elsewhere it is never available.
public final class GermanEar {
    public static let shared = GermanEar()

    /// Android's `SpeechRecognizer.ERROR_*` codes the app reacts to.
    public static let errorNoMatch = 7
    public static let errorSpeechTimeout = 6
    public static let errorPermission = 9
    public static let errorBusy = 8
    public static let errorClient = 5
    /// No microphone audio (`ERROR_AUDIO`).
    public static let errorAudio = 3
    /// The recognition service dropped the connection (`ERROR_SERVER_DISCONNECTED`).
    public static let errorServerDisconnected = 11
    /// No German on the device's recognizer (`ERROR_LANGUAGE_NOT_SUPPORTED`, `_UNAVAILABLE`).
    public static let errorLanguageNotSupported = 12
    public static let errorLanguageUnavailable = 13

    #if SKIP
    private var recognizer: SpeechRecognizer? = nil
    /// The file recognizer: a fresh one per file, let go when the file is done. (A reused one
    /// fails every second session with error 11, and so does a new one bound while the last is
    /// still unbinding: the app's `ReadAloudRecognizer` tries again a moment later.)
    private var fileRecognizer: SpeechRecognizer? = nil
    #endif

    public init() {
    }

    /// Whether this device has a speech recognizer at all.
    public var isAvailable: Bool {
        #if SKIP
        return SpeechRecognizer.isRecognitionAvailable(ProcessInfo.processInfo.androidContext)
        #else
        return false
        #endif
    }

    /// Listen for one utterance. `onText` gets each hypothesis (`isFinal` once the utterance has
    /// ended), `onLevel` the input level (0…1), `onEnd` a final error code, or 0 after results.
    /// `onDevice`: ask for on-device recognition (iOS's preference); without it the platform may
    /// use its online recognizer.
    public func listen(onDevice: Bool, onText: @escaping (String, Bool) -> Void, onLevel: @escaping (Double) -> Void,
                       onEnd: @escaping (Int) -> Void) {
        #if SKIP
        let context = ProcessInfo.processInfo.androidContext
        if recognizer == nil {
            recognizer = SpeechRecognizer.createSpeechRecognizer(context)
        }
        guard let recognizer = recognizer else {
            onEnd(GermanEar.errorClient)
            return
        }
        recognizer.setRecognitionListener(Listener(onText: onText, onLevel: onLevel, onEnd: onEnd))
        let intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "de-DE")
        intent.putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        // As iOS: on the device when it can be.
        intent.putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, onDevice)
        recognizer.startListening(intent)
        #else
        onEnd(GermanEar.errorClient)
        #endif
    }

    /// Recognising a recorded file (`recognizeFile`) needs Android 13 (`EXTRA_AUDIO_SOURCE`).
    public var canRecognizeFiles: Bool {
        #if SKIP
        return android.os.Build.VERSION.SDK_INT >= 33
        #else
        return false
        #endif
    }

    /// The device has an on-device recognizer (Android 12+); whether it has German is only known
    /// when it answers (error 12/13 when it hasn't).
    public var onDeviceAvailable: Bool {
        #if SKIP
        guard android.os.Build.VERSION.SDK_INT >= 31 else { return false }
        return SpeechRecognizer.isOnDeviceRecognitionAvailable(ProcessInfo.processInfo.androidContext)
        #else
        return false
        #endif
    }

    /// Recognise a recorded 16-bit mono PCM WAV file (Verstanden?: the learner's own recording;
    /// the Developer probe: a file pushed with adb). The samples are handed to the recognizer as
    /// its audio source (`EXTRA_AUDIO_SOURCE`, Android 13+), from `dataOffset` on. `onDevice`:
    /// the on-device recognizer (`createOnDeviceSpeechRecognizer`), else the default one.
    /// `segmented`: one session over the whole file (`EXTRA_SEGMENTED_SESSION`), so a pause
    /// doesn't end it; each segment's text arrives as final. Never given any hint of what was said.
    /// `onEnd`: 0 when the file is done, else an error code.
    public func recognizeFile(path: String, dataOffset: Int, sampleRate: Int, onDevice: Bool, segmented: Bool,
                              onText: @escaping (String, Bool) -> Void, onEnd: @escaping (Int) -> Void) {
        #if SKIP
        guard android.os.Build.VERSION.SDK_INT >= 33 else {
            onEnd(GermanEar.errorClient)
            return
        }
        cancel()
        let context = ProcessInfo.processInfo.androidContext
        releaseFile()
        do {
            fileRecognizer = onDevice ? SpeechRecognizer.createOnDeviceSpeechRecognizer(context) : SpeechRecognizer.createSpeechRecognizer(context)
        } catch {
            android.util.Log.w("GermanEar", "no recognizer: \(error)")
        }
        guard let recognizer = fileRecognizer else {
            onEnd(GermanEar.errorClient)
            return
        }
        var source: ParcelFileDescriptor? = nil
        do {
            let opened = ParcelFileDescriptor.open(java.io.File(path), ParcelFileDescriptor.MODE_READ_ONLY)
            android.system.Os.lseek(opened.getFileDescriptor(), Int64(dataOffset), android.system.OsConstants.SEEK_SET)
            source = opened
        } catch {
            android.util.Log.w("GermanEar", "can't open \(path): \(error)")
        }
        guard let audio = source else {
            onEnd(GermanEar.errorAudio)
            return
        }
        recognizer.setRecognitionListener(FileListener(segmented: segmented, onText: onText, onEnd: { code in
            do { audio.close() } catch {}
            onEnd(code)
        }))
        let intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "de-DE")
        intent.putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        intent.putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, onDevice)
        intent.putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, audio)
        intent.putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
        intent.putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
        intent.putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, sampleRate)
        if segmented {
            intent.putExtra(RecognizerIntent.EXTRA_SEGMENTED_SESSION, RecognizerIntent.EXTRA_AUDIO_SOURCE)
        }
        recognizer.startListening(intent)
        #else
        onEnd(GermanEar.errorClient)
        #endif
    }

    /// What the device's recognizer says about German (Android 13+), for the probe's header:
    /// "installed", "pending", "online" or "none" (on-device or the default recognizer).
    public func germanSupport(onDevice: Bool, onResult: @escaping (String) -> Void) {
        #if SKIP
        guard android.os.Build.VERSION.SDK_INT >= 33 else {
            onResult("unknown (Android 12 or older)")
            return
        }
        let context = ProcessInfo.processInfo.androidContext
        do {
            let checker = onDevice ? SpeechRecognizer.createOnDeviceSpeechRecognizer(context) : SpeechRecognizer.createSpeechRecognizer(context)
            let intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "de-DE")
            let main = android.os.Handler(android.os.Looper.getMainLooper())
            checker.checkRecognitionSupport(intent, java.util.concurrent.Executors.newSingleThreadExecutor(), SupportCallback(onDone: { text in
                main.post {
                    checker.destroy()
                    onResult(text)
                }
            }))
        } catch {
            onResult("unknown (\(error))")
        }
        #else
        onResult("unknown")
        #endif
    }

    /// Let go of the file recognizer (a file done, or left unfinished).
    public func releaseFile() {
        #if SKIP
        fileRecognizer?.cancel()
        fileRecognizer?.destroy()
        fileRecognizer = nil
        #endif
    }

    /// Ask the device to fetch its German speech pack (Android 13+); false when it can't.
    public func downloadGerman() -> Bool {
        #if SKIP
        guard android.os.Build.VERSION.SDK_INT >= 33 else { return false }
        let context = ProcessInfo.processInfo.androidContext
        let intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "de-DE")
        do {
            let downloader = recognizer ?? SpeechRecognizer.createSpeechRecognizer(context)
            downloader.triggerModelDownload(intent)
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    /// End the utterance now; its last result still arrives.
    public func stopListening() {
        #if SKIP
        recognizer?.stopListening()
        #endif
    }

    /// Drop the utterance in progress, keeping the recognizer for the next one.
    public func interrupt() {
        #if SKIP
        recognizer?.cancel()
        #endif
    }

    /// Stop without a result, and let go of the recognizer.
    public func cancel() {
        #if SKIP
        recognizer?.cancel()
        recognizer?.destroy()
        recognizer = nil
        #endif
    }
}

#if SKIP
/// A file's recognition: partial results as they come, each segment's text as final, then 0
/// when the session (or the one utterance, unsegmented) has ended.
private final class FileListener: RecognitionListener {
    let segmented: Bool
    let onText: (String, Bool) -> Void
    let onEnd: (Int) -> Void
    var ended = false

    init(segmented: Bool, onText: @escaping (String, Bool) -> Void, onEnd: @escaping (Int) -> Void) {
        self.segmented = segmented
        self.onText = onText
        self.onEnd = onEnd
    }

    func end(_ code: Int) {
        guard !ended else { return }
        ended = true
        onEnd(code)
    }

    override func onReadyForSpeech(params: Bundle?) {}
    override func onBeginningOfSpeech() {}
    override func onBufferReceived(buffer: kotlin.ByteArray?) {}
    override func onEndOfSpeech() {}
    override func onEvent(eventType: Int, params: Bundle?) {}
    override func onRmsChanged(rmsdB: Float) {}

    override func onPartialResults(partialResults: Bundle?) {
        if let text = Listener.best(partialResults) { onText(text, false) }
    }

    override func onResults(results: Bundle?) {
        onText(Listener.best(results) ?? "", true)
        if !segmented { end(0) }
    }

    override func onSegmentResults(segmentResults: Bundle) {
        onText(Listener.best(segmentResults) ?? "", true)
    }

    override func onEndOfSegmentedSession() {
        end(0)
    }

    override func onError(error: Int) {
        end(error)
    }
}

/// `checkRecognitionSupport`'s answer for German, in a word.
private final class SupportCallback: android.speech.RecognitionSupportCallback {
    let onDone: (String) -> Void

    init(onDone: @escaping (String) -> Void) {
        self.onDone = onDone
    }

    override func onSupportResult(recognitionSupport: android.speech.RecognitionSupport) {
        let tag = "de-DE"
        if recognitionSupport.getInstalledOnDeviceLanguages().contains(tag) {
            onDone("installed")
        } else if recognitionSupport.getPendingOnDeviceLanguages().contains(tag) {
            onDone("pending (downloading)")
        } else if recognitionSupport.getSupportedOnDeviceLanguages().contains(tag) {
            onDone("supported, not downloaded")
        } else if recognitionSupport.getOnlineLanguages().contains(tag) {
            onDone("online only")
        } else {
            onDone("none")
        }
    }

    override func onError(error: Int) {
        onDone("error \(error)")
    }
}

private final class Listener: RecognitionListener {
    let onText: (String, Bool) -> Void
    let onLevel: (Double) -> Void
    let onEnd: (Int) -> Void

    init(onText: @escaping (String, Bool) -> Void, onLevel: @escaping (Double) -> Void, onEnd: @escaping (Int) -> Void) {
        self.onText = onText
        self.onLevel = onLevel
        self.onEnd = onEnd
    }

    override func onReadyForSpeech(params: Bundle?) {}
    override func onBeginningOfSpeech() {}
    override func onBufferReceived(buffer: kotlin.ByteArray?) {}
    override func onEndOfSpeech() {}
    override func onEvent(eventType: Int, params: Bundle?) {}

    /// Android reports dB, roughly -2…10; the meter wants 0…1.
    override func onRmsChanged(rmsdB: Float) {
        onLevel(Double(max(Float(0.0), min(Float(1.0), (rmsdB + Float(2.0)) / Float(12.0)))))
    }

    override func onPartialResults(partialResults: Bundle?) {
        if let text = Listener.best(partialResults) { onText(text, false) }
    }

    override func onResults(results: Bundle?) {
        onText(Listener.best(results) ?? "", true)
        onEnd(0)
    }

    override func onError(error: Int) {
        onEnd(error)
    }

    static func best(_ bundle: Bundle?) -> String? {
        let list = bundle?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
        guard let list = list, list.size > 0 else { return nil }
        return list.get(0)
    }
}
#endif
#endif
