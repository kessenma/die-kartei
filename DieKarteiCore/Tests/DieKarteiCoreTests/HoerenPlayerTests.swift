import Foundation
import Testing
@testable import DieKarteiCore

/// A voice for the tests: records what it was asked, and finishes when told to.
@MainActor
final class FakeSpeechPlayer: SpeechPlayer {
    var spoken: [(text: String, slow: Bool)] = []
    var stops = 0
    private var pending: (() -> Void)?

    func speak(_ text: String, slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
        spoken.append((text, slow))
        pending = onFinish   // a new line replaces the one playing, dropping its callback
    }

    func stop() {
        stops += 1
        finish()
    }

    /// The voice reaches the end of the line.
    func finish() {
        let callback = pending
        pending = nil
        callback?()
    }
}

/// The Hören room's player (`HoerenPlayer`), as both apps play through it.
@MainActor
@Suite struct HoerenPlayerTests {
    @Test func naturalEndRunsTheCallback() {
        let voice = FakeSpeechPlayer()
        let player = HoerenPlayer(speech: voice)
        var ended = 0
        player.play("vierundzwanzig") { ended += 1 }
        #expect(player.isPlaying)
        #expect(voice.spoken.map(\.text) == ["vierundzwanzig"])
        voice.finish()
        #expect(!player.isPlaying)
        #expect(ended == 1)
    }

    @Test func stopIsNotANaturalEnd() {
        let voice = FakeSpeechPlayer()
        let player = HoerenPlayer(speech: voice)
        var ended = 0
        player.play("dreizehn") { ended += 1 }
        player.stop()
        #expect(voice.stops == 1)
        #expect(!player.isPlaying)
        #expect(ended == 0)
    }

    @Test func aStaleFinishIsDropped() {
        let voice = FakeSpeechPlayer()
        let player = HoerenPlayer(speech: voice)
        var first = 0, second = 0
        let staleFinish = player.startPlay(slow: false) { first += 1 }
        player.play("zwei") { second += 1 }
        staleFinish()          // the replaced line's finish arrives late
        #expect(first == 0)
        #expect(player.isPlaying)
        voice.finish()
        #expect(second == 1)
        #expect(!player.isPlaying)
    }

    @Test func countsReplaysAndSlowUntilReset() {
        let voice = FakeSpeechPlayer()
        let player = HoerenPlayer(speech: voice)
        player.play("elf")
        voice.finish()
        player.play("elf", slow: true)
        voice.finish()
        #expect(player.plays == 2)
        #expect(player.replays == 1)
        #expect(player.slowUsed)
        #expect(voice.spoken.map(\.slow) == [false, true])
        player.reset()
        #expect(player.plays == 0)
        #expect(player.replays == 0)
        #expect(!player.slowUsed)
        #expect(voice.stops == 0)   // nothing was playing
    }
}
