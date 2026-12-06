#if !SKIP_BRIDGE
import Foundation
#if SKIP
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
#endif

/// Stammtisch's background noise under the tutor's voice (iOS `StammtischNoise`): soft brown noise
/// with a slow swell, like a room's murmur, made on the phone so there's no recording to ship. iOS
/// generates it live on the audio thread; here the same noise is made once (three swells, so the
/// loop joins at the same point of the swell) and an `AudioTrack` loops it. The chat starts it
/// when the tutor starts speaking and stops it when the voice finishes, so it never reaches the
/// microphone.
public final class PubNoise {
    public static let shared = PubNoise()

    /// Quiet enough to be under the voice, loud enough to make listening work (iOS: 0.12).
    public var volume: Double = 0.12

    #if SKIP
    private var track: AudioTrack? = nil
    #endif
    private var running = false

    public init() {
    }

    public func start() {
        #if SKIP
        guard !running else { return }
        if track == nil { track = makeTrack() }
        guard let track = track else { return }
        track.play()
        running = true
        #endif
    }

    public func stop() {
        #if SKIP
        guard running else { return }
        track?.pause()
        running = false
        #endif
    }

    #if SKIP
    private func makeTrack() -> AudioTrack {
        let rate = 22050
        // 0.35 swells a second (iOS): three of them.
        let frames = 189000
        let random = java.util.Random()

        // Brown noise: integrated white noise, leaking back toward zero (iOS's numbers).
        let brown = kotlin.DoubleArray(frames)
        var value = 0.0
        for i in 0..<frames {
            value = (value + (random.nextDouble() * 2.0 - 1.0) * 0.02) * 0.998
            brown[i] = value
        }
        // Tilt it so the end meets the start: no click where the loop joins.
        let drift = brown[frames - 1] - brown[0]

        let pcm = kotlin.ShortArray(frames)
        for i in 0..<frames {
            let joined = brown[i] - drift * Double(i) / Double(frames - 1)
            let swell = 0.75 + 0.25 * Math.sin(2.0 * Math.PI * Double(i) * 0.35 / Double(rate))
            var sample = joined * 3.5 * swell * volume
            if sample > 1.0 { sample = 1.0 }
            if sample < -1.0 { sample = -1.0 }
            pcm[i] = Int16(Int(sample * 32767.0))
        }

        let attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        let format = AudioFormat.Builder()
            .setSampleRate(rate)
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
            .build()
        let made = AudioTrack.Builder()
            .setAudioAttributes(attributes)
            .setAudioFormat(format)
            .setTransferMode(AudioTrack.MODE_STATIC)
            .setBufferSizeInBytes(frames * 2)
            .build()
        made.write(pcm, 0, frames)
        made.setLoopPoints(0, frames, -1)
        android.util.Log.i("PubNoise", "noise ready: \(frames) frames at \(rate) Hz")
        return made
    }
    #endif
}
#endif
