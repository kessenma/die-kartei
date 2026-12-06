//
//  HoerenPlayer.swift
//  german-ai-flashcards
//
//  The one way the Hören room plays audio: the app's voice (`SpeechPlayer`), with the room's
//  bookkeeping on top. It counts plays (the first is the hearing, every later one a replay) and
//  whether slow speech was used, and it tells a natural end from a stop.
//
//  Two traps it exists for. The voice fires `onFinish` on `stop()` as well as at the end, and a
//  fresh `speak` replaces the one before. A generation counter drops stale callbacks, and
//  `manualStop` marks a stop, so auto-advance never fires because the learner pressed stop or
//  left the screen.
//
//  Shared with Android through DieKarteiCore. Each app's `HoerenPlayer()` (in its
//  `SpeechPlayer+Platform.swift`) plays through that app's voice.
//

import Foundation
import Observation
#if os(Android)
import SkipFuse   // Android: @Observable through Skip's registrar, so Compose sees the changes
#endif

/// A voice that can read a line in a chosen voice, with a rule for other apps' music (Diktat's
/// options): iOS's `SpeechService`, Android's `GermanVoicePlayer` (which has no music rule yet and
/// ignores it). A plain `SpeechPlayer` reads in the app's voice and leaves the audio as it is.
@MainActor
protocol HoerenSpeaking: SpeechPlayer {
    /// `voice`: an identifier from the device's voices, nil for the app's. `music`: nil keeps the
    /// app's usual audio session.
    func speak(_ text: String, slow: Bool, voice: String?, music: HoerenMusic?,
               onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void)
}

@MainActor
@Observable
final class HoerenPlayer {
    private(set) var isPlaying = false
    /// Plays of the current item. The first is the hearing; the rest are replays.
    private(set) var plays = 0
    private(set) var slowUsed = false

    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var manualStop = false
    @ObservationIgnored private let speech: any SpeechPlayer
    /// The voice for the next plays (Diktat picks one per item). Nil: the app's voice.
    @ObservationIgnored var voice: String?
    /// What other apps' music does while this player speaks. Nil: the app's usual session.
    @ObservationIgnored var music: HoerenMusic?

    var replays: Int { max(0, plays - 1) }

    init(speech: any SpeechPlayer) {
        self.speech = speech
    }

    /// Plays `text`. `onNaturalEnd` runs only when the speech reaches its end by itself.
    func play(_ text: String, slow: Bool = false, onNaturalEnd: (() -> Void)? = nil) {
        let finished = startPlay(slow: slow, onNaturalEnd: onNaturalEnd)
        if voice != nil || music != nil, let options = speech as? any HoerenSpeaking {
            options.speak(text, slow: slow, voice: voice, music: music, onWord: { _ in }, onFinish: finished)
        } else {
            speech.speak(text, slow: slow, onWord: { _ in }, onFinish: finished)
        }
    }

    /// Counts a play, and returns what the voice should call when it finishes: it ends this play
    /// (if it's still the current one) and runs `onNaturalEnd` unless it was a stop.
    func startPlay(slow: Bool, onNaturalEnd: (() -> Void)?) -> () -> Void {
        generation += 1
        let mine = generation
        manualStop = false
        plays += 1
        if slow { slowUsed = true }
        isPlaying = true
        return { [weak self] in
            guard let self, self.generation == mine else { return }
            self.isPlaying = false
            let stopped = self.manualStop
            self.manualStop = false
            if !stopped { onNaturalEnd?() }
        }
    }

    func stop() {
        guard isPlaying else { return }
        manualStop = true
        speech.stop()
        isPlaying = false
    }

    /// A new item: the counts start again.
    func reset() {
        stop()
        plays = 0
        slowUsed = false
    }
}
