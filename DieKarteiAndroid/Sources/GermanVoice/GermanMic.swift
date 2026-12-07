#if !SKIP_BRIDGE
import Foundation
#if SKIP
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
#endif

/// Verstanden?'s own recording on Android (docs/ON_DEVICE_AI.md ▸ 3): the microphone through
/// `AudioRecord` into a 16 kHz mono 16-bit WAV file, so the learner can hear themselves („Du“) and
/// the same file goes to the speech recognizer afterwards (`GermanEar.recognizeFile`). While the
/// recognizer listens live it owns the microphone, so recording first and recognising the file
/// is how both work on one reading. Also plays a WAV back (`MediaPlayer`).
public final class GermanMic {
    public static let shared = GermanMic()

    /// What the recognizer is told the file holds.
    public static let sampleRate = 16000
    /// The header this class writes; the samples start here.
    public static let headerBytes = 44

    #if SKIP
    private var record: AudioRecord? = nil
    private var thread: java.lang.Thread? = nil
    private var running: java.util.concurrent.atomic.AtomicBoolean? = nil
    private var player: MediaPlayer? = nil
    #endif
    /// Bumped per playback: a stopped one's completion is ignored.
    private var playGeneration = 0

    public init() {
    }

    /// Records into a WAV file at `path` (replacing it) until `stop()`. `onLevel` gets the input
    /// level (0…1) on the main thread about ten times a second. False when the microphone can't
    /// start (no permission, in use).
    public func start(path: String, onLevel: @escaping (Double) -> Void) -> Bool {
        #if SKIP
        stop()
        let rate = GermanMic.sampleRate
        let minBuffer = AudioRecord.getMinBufferSize(rate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        guard minBuffer > 0 else { return false }
        let chunk = rate / 10   // samples in 100 ms
        var made: AudioRecord? = nil
        do {
            made = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, rate, AudioFormat.CHANNEL_IN_MONO,
                               AudioFormat.ENCODING_PCM_16BIT, max(minBuffer, chunk * 2) * 4)
        } catch {
            android.util.Log.w("GermanMic", "AudioRecord failed: \(error)")
            return false
        }
        guard let recorder = made else { return false }
        if recorder.getState() != AudioRecord.STATE_INITIALIZED {
            recorder.release()
            return false
        }
        var out: java.io.RandomAccessFile? = nil
        do {
            let file = java.io.File(path)
            file.delete()
            let opened = java.io.RandomAccessFile(file, "rw")
            opened.write(GermanMic.header(dataBytes: 0))
            out = opened
        } catch {
            recorder.release()
            return false
        }
        guard let writer = out else { return false }
        recorder.startRecording()
        if recorder.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING {
            recorder.release()
            writer.close()
            return false
        }
        let flag = java.util.concurrent.atomic.AtomicBoolean(true)
        let main = Handler(Looper.getMainLooper())
        let worker = java.lang.Thread {
            let samples = kotlin.ShortArray(chunk)
            let bytes = java.nio.ByteBuffer.allocate(chunk * 2).order(java.nio.ByteOrder.LITTLE_ENDIAN)
            var total = 0
            var peak = 0
            while flag.get() {
                let n = recorder.read(samples, 0, chunk)
                if n < 0 { break }
                if n == 0 { continue }
                bytes.clear()
                var sum = 0.0
                for i in 0..<n {
                    let s = samples[i]
                    bytes.putShort(s)
                    let a = abs(Int(s))
                    if a > peak { peak = a }
                    let v = Double(s) / 32768.0
                    sum += v * v
                }
                do {
                    writer.write(bytes.array(), 0, n * 2)
                    total += n * 2
                } catch {
                    break
                }
                // A speaking voice sits around -30…-10 dBFS; show that as most of the meter.
                let rms = Math.sqrt(sum / Double(n))
                let db = 20.0 * Math.log10(max(rms, 0.00001))
                let level = max(0.0, min(1.0, (db + 50.0) / 40.0))
                main.post { onLevel(level) }
            }
            do {
                // The VOICE_RECOGNITION source has no automatic gain: a voice a metre away comes
                // in around -35 dBFS, which the on-device recognizer hears as nothing. Bring the
                // loudest sample up to 70 % of full scale (at most 16×, so a silent room stays
                // quiet); the learner hears the same, louder recording.
                if peak > 0 {
                    let gain = min(16.0, 0.7 * 32767.0 / Double(peak))
                    if gain > 1.2 { GermanMic.scale(writer, dataBytes: total, gain: gain) }
                }
                writer.seek(Int64(0))
                writer.write(GermanMic.header(dataBytes: total))
                writer.close()
            } catch {
                android.util.Log.w("GermanMic", "closing the recording failed: \(error)")
            }
        }
        record = recorder
        running = flag
        thread = worker
        worker.start()
        return true
        #else
        return false
        #endif
    }

    /// Stops recording; the WAV file is complete when this returns.
    public func stop() {
        #if SKIP
        running?.set(false)
        if let recorder = record {
            do { recorder.stop() } catch {}
        }
        thread?.join(Int64(2000))
        record?.release()
        record = nil
        thread = nil
        running = nil
        #endif
    }

    public var isRecording: Bool {
        #if SKIP
        return record != nil
        #else
        return false
        #endif
    }

    /// Plays a sound file (the learner's recording); `onEnd` runs on the main thread when it ends
    /// or can't play, not after `stopPlaying()`.
    public func play(path: String, onEnd: @escaping () -> Void) {
        #if SKIP
        stopPlaying()
        playGeneration += 1
        let mine = playGeneration
        let made = MediaPlayer()
        do {
            made.setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build())
            made.setDataSource(path)
            made.setOnCompletionListener { _ in
                guard mine == self.playGeneration else { return }
                self.release()
                onEnd()
            }
            made.setOnErrorListener { _, _, _ in
                guard mine == self.playGeneration else { return true }
                self.release()
                onEnd()
                return true
            }
            made.prepare()
            player = made
            made.start()
        } catch {
            android.util.Log.w("GermanMic", "playback failed: \(error)")
            made.release()
            onEnd()
        }
        #else
        onEnd()
        #endif
    }

    public func stopPlaying() {
        playGeneration += 1
        release()
    }

    private func release() {
        #if SKIP
        if let p = player {
            do { p.stop() } catch {}
            p.release()
        }
        player = nil
        #endif
    }

    /// Where a WAV file's samples start and its sample rate (any WAV: the probe's files are
    /// pushed with adb), or nil when it isn't 16-bit mono PCM.
    public static func wavInfo(path: String) -> WavInfo? {
        #if SKIP
        do {
            let input = java.io.RandomAccessFile(java.io.File(path), "r")
            let head = kotlin.ByteArray(min(Int(input.length()), 65536))
            input.readFully(head)
            let length = input.length()
            input.close()
            let b = java.nio.ByteBuffer.wrap(head).order(java.nio.ByteOrder.LITTLE_ENDIAN)
            // Chunk ids as little-endian ints: "RIFF", "WAVE", "fmt ", "data".
            guard head.size >= 12, b.getInt(0) == 0x46464952, b.getInt(8) == 0x45564157 else { return nil }
            var at = 12
            var rate = 0
            var channels = 0
            var bits = 0
            while at + 8 <= head.size {
                let id = b.getInt(at)
                let size = b.getInt(at + 4)
                if id == 0x20746d66 {
                    channels = Int(b.getShort(at + 10))
                    rate = b.getInt(at + 12)
                    bits = Int(b.getShort(at + 22))
                } else if id == 0x61746164 {
                    guard channels == 1, bits == 16, rate > 0 else { return nil }
                    let dataBytes = min(Int64(size), length - Int64(at + 8))
                    return WavInfo(dataOffset: at + 8, sampleRate: rate, seconds: Double(dataBytes) / Double(rate * 2))
                }
                at += 8 + size + (size % 2)
            }
            return nil
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    /// Where the voice starts in a 16-bit mono WAV's samples, less a 0.3 s lead-in, as a byte
    /// offset in the file (at least `dataOffset`). The on-device recognizer's file session hears
    /// nothing at all when the file opens with two seconds or more of silence (measured on the
    /// Pixel 9a: the same reading was heard once the silence was cut), and a learner often
    /// taps Record well before reading. The voice starts at the first 100 ms that come within
    /// 20 dB of the loudest 100 ms.
    public static func speechStart(path: String, dataOffset: Int, sampleRate: Int) -> Int {
        #if SKIP
        do {
            let input = java.io.RandomAccessFile(java.io.File(path), "r")
            let length = Int(input.length()) - dataOffset
            guard length > 0 else {
                input.close()
                return dataOffset
            }
            let data = kotlin.ByteArray(length)
            input.seek(Int64(dataOffset))
            input.readFully(data)
            input.close()
            let b = java.nio.ByteBuffer.wrap(data).order(java.nio.ByteOrder.LITTLE_ENDIAN)
            let chunk = max(2, sampleRate / 10) * 2
            var levels: [Double] = []
            var loudest = -200.0
            var at = 0
            while at + chunk <= length {
                var sum = 0.0
                var i = at
                while i < at + chunk {
                    let v = Double(b.getShort(i)) / 32768.0
                    sum += v * v
                    i += 2
                }
                let db = 20.0 * Math.log10(max(Math.sqrt(sum / Double(chunk / 2)), 0.00001))
                levels.append(db)
                if db > loudest { loudest = db }
                at += chunk
            }
            if levels.isEmpty { return dataOffset }
            var first = 0
            while first < levels.count && levels[first] < loudest - 20.0 { first += 1 }
            return dataOffset + max(0, first - 3) * chunk
        } catch {
            return dataOffset
        }
        #else
        return dataOffset
        #endif
    }

    #if SKIP
    /// Multiplies the samples after the 44-byte header in place.
    static func scale(_ file: java.io.RandomAccessFile, dataBytes: Int, gain: Double) {
        let block = 32768
        let buffer = kotlin.ByteArray(block)
        var at = 0
        while at < dataBytes {
            let n = min(block, dataBytes - at)
            file.seek(Int64(GermanMic.headerBytes + at))
            file.readFully(buffer, 0, n)
            let b = java.nio.ByteBuffer.wrap(buffer, 0, n).order(java.nio.ByteOrder.LITTLE_ENDIAN)
            var i = 0
            while i + 1 < n {
                let v = Double(b.getShort(i)) * gain
                b.putShort(i, Int16(Int(max(-32768.0, min(32767.0, v)))))
                i += 2
            }
            file.seek(Int64(GermanMic.headerBytes + at))
            file.write(buffer, 0, n)
            at += n
        }
    }

    /// A 44-byte WAV header for 16 kHz mono 16-bit PCM.
    static func header(dataBytes: Int) -> kotlin.ByteArray {
        let rate = GermanMic.sampleRate
        let b = java.nio.ByteBuffer.allocate(44).order(java.nio.ByteOrder.LITTLE_ENDIAN)
        b.putInt(0x46464952)       // "RIFF"
        b.putInt(36 + dataBytes)
        b.putInt(0x45564157)       // "WAVE"
        b.putInt(0x20746d66)       // "fmt "
        b.putInt(16)
        b.putShort(Int16(1))       // PCM
        b.putShort(Int16(1))       // mono
        b.putInt(rate)
        b.putInt(rate * 2)         // bytes a second
        b.putShort(Int16(2))       // bytes a frame
        b.putShort(Int16(16))      // bits a sample
        b.putInt(0x61746164)       // "data"
        b.putInt(dataBytes)
        return b.array()
    }
    #endif
}

/// A WAV file's layout, for recognising it.
public struct WavInfo {
    public let dataOffset: Int
    public let sampleRate: Int
    public let seconds: Double

    public init(dataOffset: Int, sampleRate: Int, seconds: Double) {
        self.dataOffset = dataOffset
        self.sampleRate = sampleRate
        self.seconds = seconds
    }
}
#endif
