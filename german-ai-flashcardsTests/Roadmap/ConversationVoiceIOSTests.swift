//
//  ConversationVoiceIOSTests.swift
//  german-ai-flashcardsTests
//
//  The conversation's voice upgrades on iOS (docs/SPRECHSPIELE.md ▸ B): the settings the setup
//  screen and Settings write are the ones the session reads, the English voice comes from the
//  device, and a two-language reply becomes SpeechService's segment queue with its offsets. The
//  rules themselves are tested in DieKarteiCore (ConversationVoiceTests).
//

import Foundation
import Testing
import AVFoundation
@testable import Die_Kartei

@MainActor
@Suite struct ConversationVoiceIOSTests {

    @Test func settingsKeysReachTheSession() {
        let d = UserDefaults(suiteName: "ConversationVoiceIOSTests-\(UUID())")!
        #expect(ConversationVoiceOptions.load(from: d) == ConversationVoiceOptions())
        d.set(true, forKey: "chatHandsFree")
        d.set(true, forKey: "chatThinkingFillers")
        d.set(true, forKey: "chatMixedLanguageVoice")
        #expect(ConversationVoiceOptions.load(from: d) == ConversationVoiceOptions(fillers: true, handsFree: true, mixedVoice: true))
    }

    @Test func englishVoiceIsAnEnglishSystemVoice() throws {
        let id = try #require(EnglishVoice.identifier)
        let voice = try #require(AVSpeechSynthesisVoice(identifier: id))
        #expect(voice.language.hasPrefix("en"))
        #expect(!voice.voiceTraits.contains(.isNoveltyVoice))
    }

    @Test func twoLanguageReplyBecomesTheSegmentQueue() {
        let reply = "„Bahnhof“ means “train station”. You could say: Wo ist der Bahnhof?"
        let segments = MixedLanguageSegmenter.segments(of: reply)
        let queue = AppSpeechOutput.queue(segments, englishVoice: "en-voice")
        #expect(queue.map(\.voiceIdentifier) == [nil, "en-voice", nil])
        for (item, segment) in zip(queue, segments) {
            #expect((reply as NSString).substring(with: NSRange(location: item.rangeOffset,
                                                                  length: (item.text as NSString).length)) == item.text)
            #expect(item.text == segment.text)
        }
    }

    @Test func germanReplyIsOneGermanSegment() {
        let reply = "Ach, schön! Und was machst du am Sonntag?"
        let queue = AppSpeechOutput.queue(MixedLanguageSegmenter.segments(of: reply), englishVoice: "en-voice")
        #expect(queue.count == 1)
        #expect(queue[0].voiceIdentifier == nil)
        #expect(queue[0].text == reply)
    }
}
