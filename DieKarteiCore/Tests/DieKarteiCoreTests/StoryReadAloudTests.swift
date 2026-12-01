import Foundation
import Testing
@testable import DieKarteiCore

/// Android's read-aloud (Platform/StoryReadAloud+Android.swift): the sentence split and its
/// offsets, and the player's sequence, word ranges, pause and stop.
@MainActor
@Suite struct StoryReadAloudTests {

    final class FakeVoice: SpeechPlayer {
        var spoken: [String] = []
        var onWord: ((NSRange) -> Void)?
        var onFinish: (() -> Void)?
        var stops = 0

        func speak(_ text: String, slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
            spoken.append(text)
            self.onWord = onWord
            self.onFinish = onFinish
        }

        func stop() {
            stops += 1
            let finish = onFinish
            onFinish = nil
            finish?()   // as GermanVoice: a stop fires the pending finish
        }

        func finish() {
            let finish = onFinish
            onFinish = nil
            finish?()
        }
    }

    @Test func sentencesKeepTheirOffsets() {
        let text = "Anna: Guten Morgen! Wie geht's?\n\nTom: Gut, danke. Am 3. Mai fahre ich z. B. nach Köln…\nEnde"
        let parts = StoryReadAloudText.sentences(in: text)
        #expect(parts.map(\.text) == ["Anna: Guten Morgen!", "Wie geht's?", "Tom: Gut, danke.",
                                      "Am 3. Mai fahre ich z. B. nach Köln…", "Ende"])
        let ns = text as NSString
        for part in parts {
            #expect(ns.substring(with: NSRange(location: part.rangeOffset, length: part.text.utf16.count)) == part.text)
        }
    }

    @Test func aQuoteAfterTheStopStaysWithTheSentence() {
        let parts = StoryReadAloudText.sentences(in: "Er sagt: „Komm mit!“ Sie geht.")
        #expect(parts.map(\.text) == ["Er sagt: „Komm mit!“", "Sie geht."])
    }

    @Test func thePlayerReadsOnAndReportsWords() {
        let voice = FakeVoice()
        let player = StoryReadAloudPlayer(text: "Eins zwei. Drei vier.", voice: voice)
        var finished = 0
        player.onFinish = { finished += 1 }
        player.start(at: 0)
        #expect(voice.spoken == ["Eins zwei."])
        voice.onWord?(NSRange(location: 5, length: 4))
        #expect(player.spokenRange == NSRange(location: 5, length: 4))
        #expect(player.highlight(for: 0) == NSRange(location: 5, length: 4))
        voice.finish()
        #expect(player.currentIndex == 1)
        #expect(voice.spoken.last == "Drei vier.")
        voice.onWord?(NSRange(location: 0, length: 4))
        #expect(player.spokenRange == NSRange(location: 11, length: 4))
        #expect(player.highlight(for: 1) == NSRange(location: 0, length: 4))
        #expect(player.highlight(for: 0) == nil)
        #expect(finished == 0)
        voice.finish()
        #expect(!player.isPlaying)
        #expect(player.spokenRange == nil)
        #expect(finished == 1)
    }

    @Test func pauseAndStopDoNotSkipAhead() {
        let voice = FakeVoice()
        let player = StoryReadAloudPlayer(text: "Eins. Zwei. Drei.", voice: voice)
        player.start(at: 1)
        player.playPause()
        #expect(player.isPaused)
        #expect(player.currentIndex == 1)
        #expect(voice.spoken == ["Zwei."])
        player.playPause()
        #expect(voice.spoken == ["Zwei.", "Zwei."])
        player.next()
        #expect(voice.spoken.last == "Drei.")
        var finished = false
        player.onFinish = { finished = true }
        player.stop()
        #expect(!finished)
        #expect(!player.isPlaying)
        #expect(player.currentIndex == 2)
        #expect(voice.spoken.count == 3)
    }

    final class VoicedFake: SpeechPlayer, VoicedSpeechPlayer {
        var spoken: [(text: String, voice: String?)] = []
        var onFinish: (() -> Void)?

        func speak(_ text: String, slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
            spoken.append((text, nil))
            self.onFinish = onFinish
        }

        func speak(_ text: String, slow: Bool, voiceName: String?, onWord: @escaping (NSRange) -> Void,
                   onFinish: @escaping () -> Void) {
            spoken.append((text, voiceName))
            self.onFinish = onFinish
        }

        func stop() {}

        func finish() {
            let finish = onFinish
            onFinish = nil
            finish?()
        }
    }

    static func speakers() -> StorySpeakerVoices {
        StorySpeakerVoices(
            speakers: [StorySpeaker(name: "Anna", role: .female)],
            roleVoice: { $0 == .female ? "frau" : "app" },
            fallbacks: ["mann", "frau", "junge", "mädchen"]
        )
    }

    /// iOS's `StorySpeechSegmenter` rules: the roster's role first, then the role voices in turn
    /// by first appearance, narration in the app's voice.
    @Test func eachSpeakerKeepsOneVoice() {
        var voices = Self.speakers()
        #expect(voices.voice(forLine: "Anna: Hallo!") == "frau")
        #expect(voices.voice(forLine: "Tom: Hallo, Anna.") == "mann")
        #expect(voices.voice(forLine: "Lisa: Und ich?") == "frau")
        #expect(voices.voice(forLine: "TOM: Wieder ich.") == "mann")
        #expect(voices.voice(forLine: "Es war ein schöner Tag.") == nil)
        #expect(StorySpeakerVoices.speakerName(in: "Um 8:30 Uhr ging er.") == nil)
    }

    @Test func aDialogueIsReadInItsSpeakersVoices() {
        let voice = VoicedFake()
        let player = StoryReadAloudPlayer(text: "Anna: Hallo! Wie geht's?\nTom: Gut.\nSie lachen.",
                                          voice: voice, speakers: Self.speakers())
        #expect(player.segments.map(\.voiceName) == ["frau", "frau", "mann", nil])
        player.start(at: 0)
        voice.finish()
        voice.finish()
        voice.finish()
        #expect(voice.spoken.map(\.voice) == ["frau", "frau", "mann", nil])
        #expect(voice.spoken.last?.text == "Sie lachen.")
    }
}
