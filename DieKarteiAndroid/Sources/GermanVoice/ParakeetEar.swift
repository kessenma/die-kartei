#if !SKIP_BRIDGE
import Foundation
#if SKIP
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import com.k2fsa.sherpa.onnx.FeatureConfig
import com.k2fsa.sherpa.onnx.OfflineModelConfig
import com.k2fsa.sherpa.onnx.OfflineRecognizer
import com.k2fsa.sherpa.onnx.OfflineRecognizerConfig
import com.k2fsa.sherpa.onnx.OfflineTransducerModelConfig
import com.k2fsa.sherpa.onnx.SileroVadModelConfig
import com.k2fsa.sherpa.onnx.Vad
import com.k2fsa.sherpa.onnx.VadModelConfig
#endif

/// Parakeet TDT 0.6B v3 (NVIDIA, CC-BY-4.0) through sherpa-onnx (Apache-2.0): German speech
/// recognition on the phone, offline, once its files are downloaded (docs/SPRECHSPIELE.md ▸ C).
/// Transpiled Kotlin around sherpa-onnx's Android API.
///
/// One `listen` is one turn: the microphone (`AudioRecord`, 16 kHz mono) feeds the Silero voice
/// detector, every stretch of speech it closes (a pause of ¼ s) is transcribed on a worker thread
/// and arrives as a final text, the next stretch follows until `stop()`. `transcribeFile` runs a
/// WAV through the very same detector and recognizer (the Developer probe, Verstanden?'s recording).
/// Callbacks arrive on the main thread.
public final class ParakeetEar {
    public static let shared = ParakeetEar()

    /// The files in the model folder (`ParakeetCatalog` in the core has sizes and checksums).
    public static let encoderFile = "encoder.int8.onnx"
    public static let decoderFile = "decoder.int8.onnx"
    public static let joinerFile = "joiner.int8.onnx"
    public static let tokensFile = "tokens.txt"
    public static let vadFile = "silero_vad.onnx"
    public static let sampleRate = 16000

    /// `onEnd` codes, as `GermanEar`'s: 0 after a normal stop.
    public static let errorAudio = 3
    public static let errorNotLoaded = 5
    public static let errorPermission = 9

    #if SKIP
    private var recognizer: OfflineRecognizer? = nil
    private var vad: Vad? = nil
    private var record: AudioRecord? = nil
    private var reader: java.lang.Thread? = nil
    private var running: java.util.concurrent.atomic.AtomicBoolean? = nil
    private var worker: java.util.concurrent.ExecutorService? = nil
    private let main = Handler(Looper.getMainLooper())
    #endif
    /// Bumped by every listen, stop and cancel: late results of an older turn are dropped.
    private var generation = 0
    private var loading = false

    public init() {
    }

    public var isLoaded: Bool {
        #if SKIP
        return recognizer != nil && vad != nil
        #else
        return false
        #endif
    }

    public var isListening: Bool {
        #if SKIP
        return record != nil
        #else
        return false
        #endif
    }

    /// Loads the recognizer and the voice detector from `folder` on a background thread (a few
    /// seconds: the encoder is 650 MB); `onDone(true)` on the main thread when ready.
    public func load(folder: String, threads: Int, onDone: @escaping (Bool) -> Void) {
        #if SKIP
        if isLoaded {
            onDone(true)
            return
        }
        if loading { return }
        loading = true
        let started = System.currentTimeMillis()
        let thread = java.lang.Thread {
            var made: OfflineRecognizer? = nil
            var detector: Vad? = nil
            do {
                let transducer = OfflineTransducerModelConfig(encoder: folder + "/" + ParakeetEar.encoderFile,
                                                              decoder: folder + "/" + ParakeetEar.decoderFile,
                                                              joiner: folder + "/" + ParakeetEar.joinerFile)
                let model = OfflineModelConfig(transducer: transducer, numThreads: threads, debug: false,
                                               provider: "cpu", modelType: "nemo_transducer",
                                               tokens: folder + "/" + ParakeetEar.tokensFile)
                let config = OfflineRecognizerConfig(featConfig: FeatureConfig(sampleRate: ParakeetEar.sampleRate, featureDim: 80, dither: Float(0.0)),
                                                     modelConfig: model, decodingMethod: "greedy_search")
                made = OfflineRecognizer(assetManager: nil, config: config)
                let silero = SileroVadModelConfig(model: folder + "/" + ParakeetEar.vadFile, threshold: Float(0.45),
                                                  minSilenceDuration: Float(0.3), minSpeechDuration: Float(0.2),
                                                  windowSize: 512, maxSpeechDuration: Float(12.0))
                detector = Vad(assetManager: nil, config: VadModelConfig(sileroVadModelConfig: silero,
                                                                         sampleRate: ParakeetEar.sampleRate,
                                                                         numThreads: 1, provider: "cpu", debug: false))
            } catch {
                android.util.Log.w("ParakeetEar", "load failed: \(error)")
            }
            let ms = System.currentTimeMillis() - started
            android.util.Log.i("ParakeetEar", "loaded in \(ms) ms, rss \(ParakeetEar.residentMB()) MB")
            self.main.post {
                self.loading = false
                if let made = made, let detector = detector {
                    self.recognizer = made
                    self.vad = detector
                    if self.worker == nil {
                        self.worker = java.util.concurrent.Executors.newSingleThreadExecutor()
                    }
                    onDone(true)
                } else {
                    made?.release()
                    detector?.release()
                    onDone(false)
                }
            }
        }
        thread.start()
        #else
        onDone(false)
        #endif
    }

    /// Lets go of the model (650 MB+ resident while loaded).
    public func unload() {
        #if SKIP
        cancel()
        let r = recognizer
        let v = vad
        recognizer = nil
        vad = nil
        // Release on the worker, after any transcription still running there.
        if let w = worker {
            w.execute {
                r?.release()
                v?.release()
            }
            w.shutdown()
            worker = nil
        } else {
            r?.release()
            v?.release()
        }
        android.util.Log.i("ParakeetEar", "unloaded")
        #endif
    }

    /// Opens the microphone for one turn. `onText(text, true)` per stretch of speech (in order),
    /// `onSpeaking(true/false)` when the detector hears a voice start and stop, `onLevel` the
    /// input level (0…1), `onEnd(code)` once after `stop()` has transcribed the rest (0), or on
    /// a failure. False when it can't start (not loaded, no microphone).
    public func listen(onText: @escaping (String, Bool) -> Void, onSpeaking: @escaping (Bool) -> Void,
                       onLevel: @escaping (Double) -> Void, onEnd: @escaping (Int) -> Void) -> Bool {
        #if SKIP
        cancel()
        guard let detector = vad, recognizer != nil else {
            onEnd(ParakeetEar.errorNotLoaded)
            return false
        }
        let rate = ParakeetEar.sampleRate
        let minBuffer = AudioRecord.getMinBufferSize(rate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        guard minBuffer > 0 else {
            onEnd(ParakeetEar.errorAudio)
            return false
        }
        var made: AudioRecord? = nil
        do {
            made = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, rate, AudioFormat.CHANNEL_IN_MONO,
                               AudioFormat.ENCODING_PCM_16BIT, max(minBuffer, rate) * 2)
        } catch {
            android.util.Log.w("ParakeetEar", "AudioRecord failed: \(error)")
            onEnd(ParakeetEar.errorPermission)
            return false
        }
        guard let recorder = made, recorder.getState() == AudioRecord.STATE_INITIALIZED else {
            made?.release()
            onEnd(ParakeetEar.errorAudio)
            return false
        }
        recorder.startRecording()
        if recorder.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING {
            recorder.release()
            onEnd(ParakeetEar.errorAudio)
            return false
        }
        generation += 1
        let mine = generation
        detector.reset()
        let flag = java.util.concurrent.atomic.AtomicBoolean(true)
        let session = ParakeetTurn(ear: self, generation: mine, onText: onText, onSpeaking: onSpeaking, onEnd: onEnd)
        let thread = java.lang.Thread {
            let chunk = 512   // the detector's window: 32 ms
            let samples = kotlin.ShortArray(chunk)
            let floats = kotlin.FloatArray(chunk)
            var gain = 1.0
            while flag.get() {
                let n = recorder.read(samples, 0, chunk)
                if n < 0 { break }
                if n == 0 { continue }
                var peak = 0.0
                var sum = 0.0
                for i in 0..<n {
                    let v = Double(samples[i]) / 32768.0
                    sum += v * v
                    let a = abs(v)
                    if a > peak { peak = a }
                }
                // VOICE_RECOGNITION has no automatic gain: a voice a metre away arrives near
                // -35 dBFS. Bring loud stretches up to about a third of full scale, at most 8×.
                if peak > 0.002 {
                    let wanted = min(8.0, max(1.0, 0.33 / peak))
                    gain = wanted < gain ? wanted : gain + (wanted - gain) * 0.05
                }
                for i in 0..<chunk {
                    floats[i] = i < n ? Float(max(-1.0, min(1.0, Double(samples[i]) / 32768.0 * gain))) : Float(0.0)
                }
                let rms = Math.sqrt(sum / Double(n)) * gain
                let db = 20.0 * Math.log10(max(rms, 0.00001))
                let level = max(0.0, min(1.0, (db + 50.0) / 40.0))
                self.main.post { onLevel(level) }
                session.feed(floats, detector: detector)
            }
            do { recorder.stop() } catch {}
            recorder.release()
            // The turn is over: what the detector still holds is the last stretch.
            session.finish(detector: detector)
        }
        record = recorder
        running = flag
        reader = thread
        thread.start()
        return true
        #else
        onEnd(ParakeetEar.errorNotLoaded)
        return false
        #endif
    }

    /// Ends the turn: the microphone closes, the last stretch is transcribed, then `onEnd(0)`.
    public func stop() {
        #if SKIP
        running?.set(false)
        record = nil
        reader = nil
        running = nil
        #endif
    }

    /// Ends the turn without any more results.
    public func cancel() {
        #if SKIP
        generation += 1
        running?.set(false)
        reader?.join(Int64(1000))
        record = nil
        reader = nil
        running = nil
        #endif
    }

    /// Transcribes a 16-bit mono WAV through the same detector and recognizer as the microphone
    /// (the Developer probe; a recording to grade). `onDone(text, audioSeconds, decodeSeconds)`
    /// on the main thread; empty text when nothing was heard or the model isn't loaded.
    public func transcribeFile(path: String, onDone: @escaping (String, Double, Double) -> Void) {
        #if SKIP
        guard let detector = vad, recognizer != nil, let w = worker else {
            onDone("", 0.0, 0.0)
            return
        }
        w.execute {
            var text = ""
            var audioSeconds = 0.0
            let started = System.currentTimeMillis()
            do {
                let input = java.io.RandomAccessFile(java.io.File(path), "r")
                let length = Int(input.length())
                let data = kotlin.ByteArray(length)
                input.readFully(data)
                input.close()
                let b = java.nio.ByteBuffer.wrap(data).order(java.nio.ByteOrder.LITTLE_ENDIAN)
                // The samples start after the "data" chunk header.
                var at = 12
                var offset = 44
                while at + 8 <= length {
                    let id = b.getInt(at)
                    let size = b.getInt(at + 4)
                    if id == 0x61746164 {
                        offset = at + 8
                        break
                    }
                    at += 8 + size + (size % 2)
                }
                let count = (length - offset) / 2
                audioSeconds = Double(count) / Double(ParakeetEar.sampleRate)
                var pieces: [String] = []
                detector.reset()
                let tape = ParakeetTape()
                let chunk = 512
                let floats = kotlin.FloatArray(chunk)
                // Half a second of silence first, as a microphone has before the learner speaks:
                // the detector needs it to catch a word right at the start.
                let lead = ParakeetEar.sampleRate / 2
                var i = -lead
                while i < count {
                    for k in 0..<chunk {
                        let at = i + k
                        floats[k] = at >= 0 && at < count ? Float(Double(b.getShort(offset + 2 * at)) / 32768.0) : Float(0.0)
                    }
                    tape.append(floats)
                    detector.acceptWaveform(floats)
                    while !detector.empty() {
                        let piece = self.decode(tape.segment(detector.front()))
                        detector.pop()
                        if !piece.isEmpty { pieces.append(piece) }
                    }
                    i += chunk
                }
                detector.flush()
                while !detector.empty() {
                    let piece = self.decode(tape.segment(detector.front()))
                    detector.pop()
                    if !piece.isEmpty { pieces.append(piece) }
                }
                detector.reset()
                text = pieces.joined(separator: " ")
            } catch {
                android.util.Log.w("ParakeetEar", "transcribeFile failed: \(error)")
            }
            let seconds = Double(System.currentTimeMillis() - started) / 1000.0
            self.main.post { onDone(text, audioSeconds, seconds) }
        }
        #else
        onDone("", 0.0, 0.0)
        #endif
    }

    /// The app's resident memory now (VmRSS), in MB: for the memory notes.
    public static func residentMB() -> Int {
        #if SKIP
        do {
            let lines = java.io.File("/proc/self/status").readLines()
            for line in lines {
                if line.startsWith("VmRSS:") {
                    let kb = line.replace("VmRSS:", "").replace("kB", "").trim().toLong()
                    return Int(kb / Int64(1024))
                }
            }
        } catch {}
        #endif
        return 0
    }

    #if SKIP
    /// One stretch of speech to text. Worker thread only.
    func decode(_ samples: kotlin.FloatArray) -> String {
        guard let r = recognizer, samples.size > 0 else { return "" }
        let stream = r.createStream()
        stream.acceptWaveform(samples, ParakeetEar.sampleRate)
        r.decode(stream)
        let text = r.getResult(stream).text.trim()
        stream.release()
        return text
    }

    func post(_ generation: Int, _ block: @escaping () -> Void) {
        main.post {
            guard generation == self.generation else { return }
            block()
        }
    }

    func submit(_ job: @escaping () -> Void) {
        worker?.execute(job)
    }
    #endif
}

#if SKIP
/// Everything a turn (or a file) has fed the detector, so a stretch of speech can be cut with a
/// lead-in: the detector marks speech a little after it starts, and the first word („Am“, „Im“)
/// was lost without the 0.3 s before it (measured on the WAV probe).
final class ParakeetTape {
    var samples = kotlin.FloatArray(ParakeetEar.sampleRate * 20)
    var count = 0

    func append(_ window: kotlin.FloatArray) {
        if count + window.size > samples.size {
            samples = samples.copyOf(samples.size * 2)
        }
        for k in 0..<window.size {
            samples[count + k] = window[k]
        }
        count += window.size
    }

    /// The segment's audio with 0.3 s before it, from the tape (the detector's own copy when the
    /// tape doesn't reach).
    func segment(_ segment: com.k2fsa.sherpa.onnx.SpeechSegment) -> kotlin.FloatArray {
        let own = segment.samples
        let start = segment.start
        let end = start + own.size
        guard start >= 0, end <= count else { return own }
        let from = max(0, start - ParakeetEar.sampleRate * 3 / 10)
        return samples.copyOfRange(from, end)
    }
}

/// One `listen`: hands closed stretches of speech to the worker in order, and ends the turn
/// after the last one. Its detector calls stay on the reader thread.
final class ParakeetTurn {
    let ear: ParakeetEar
    let generation: Int
    let onText: (String, Bool) -> Void
    let onSpeaking: (Bool) -> Void
    let onEnd: (Int) -> Void
    var speaking = false
    let tape = ParakeetTape()

    init(ear: ParakeetEar, generation: Int, onText: @escaping (String, Bool) -> Void,
         onSpeaking: @escaping (Bool) -> Void, onEnd: @escaping (Int) -> Void) {
        self.ear = ear
        self.generation = generation
        self.onText = onText
        self.onSpeaking = onSpeaking
        self.onEnd = onEnd
    }

    /// Reader thread.
    func feed(_ window: kotlin.FloatArray, detector: Vad) {
        tape.append(window)
        detector.acceptWaveform(window)
        let now = detector.isSpeechDetected()
        if now != speaking {
            speaking = now
            let g = generation
            ear.post(g) { self.onSpeaking(now) }
        }
        drain(detector)
    }

    /// Reader thread, after the microphone closed.
    func finish(detector: Vad) {
        detector.flush()
        drain(detector)
        detector.reset()
        let g = generation
        ear.submit {
            self.ear.post(g) {
                self.onSpeaking(false)
                self.onEnd(0)
            }
        }
    }

    private func drain(_ detector: Vad) {
        while !detector.empty() {
            let samples = tape.segment(detector.front())
            detector.pop()
            let g = generation
            ear.submit {
                let started = System.currentTimeMillis()
                let text = self.ear.decode(samples)
                let ms = System.currentTimeMillis() - started
                android.util.Log.i("ParakeetEar", "segment \(samples.size / 16) ms → \(ms) ms: \(text)")
                if !text.isEmpty {
                    self.ear.post(g) { self.onText(text, true) }
                }
            }
        }
    }
}
#endif
#endif
