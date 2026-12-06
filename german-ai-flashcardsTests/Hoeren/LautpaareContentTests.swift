//
//  LautpaareContentTests.swift
//  german-ai-flashcardsTests
//
//  Lautpaare on iOS: the bundled pair list (Resources/lautpaare.json, built by
//  training/scripts/lautpaare_build.py from the pairs the Mac voice check kept) and a finished
//  round saved as a `HoerenRound` with the day credited and the sync payload as before. The pure
//  planner and stats are tested in DieKarteiCore (LautpaareTests).
//

import Foundation
import SwiftData
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct LautpaareContentTests {

    @Test func theBundledPairsLoadAndPassTheirChecks() {
        let content = LautpaareContent.bundled
        #expect(content.version >= 1)
        #expect(content.problems().isEmpty, "\(content.problems())")
        #expect(content.pairs.count >= 30, "about 40 pairs are planned; the voice check drops some")
        #expect(content.activeContrasts.count == content.contrasts.count)
        for c in content.contrasts {
            #expect(content.pairs(in: c.id).count >= 2, "\(c.id) has fewer than two pairs")
        }
    }

    @Test func everyWordHasASourceAndAGloss() {
        let sources: Set<String> = ["goethe-a1", "goethe-a2", "goethe-b1", "wiktionary", "closed-class"]
        for pair in LautpaareContent.bundled.pairs {
            for w in pair.words {
                #expect(sources.contains(w.source), "\(w.text): \(w.source)")
                #expect(!w.english.isEmpty && !w.pos.isEmpty)
                if let level = w.goethe { #expect(["A1", "A2", "B1"].contains(level)) }
            }
            // Kept only when most Mac voices said the two words apart.
            let voices = pair.macVoices ?? 0, passed = pair.macVoicesPassed ?? 0
            #expect(voices > 0 && passed * 2 >= voices, "\(pair.id) \(passed)/\(voices)")
        }
    }

    /// No word-stress pairs in v1 (synthetic voices are unreliable at stress).
    @Test func noStressPairs() {
        for pair in LautpaareContent.bundled.pairs {
            #expect(pair.a.text.lowercased() != pair.b.text.lowercased(), "\(pair.id)")
        }
    }

    @Test func aRoundFromTheBundleIsTwentyItemsInTurningVoices() {
        var rng = SeededGenerator(seed: 21)
        let items = LautpaarePlanner.round(content: .bundled, voices: ["a", "b", "c", "d", "e"], rng: &rng)
        #expect(items.count == LautpaarePrefs.roundSize)
        for i in 1..<items.count {
            #expect(items[i].voice != items[i - 1].voice)
            #expect(items[i].pairID != items[i - 1].pairID)
        }
    }

    @Test func aSavedRoundCreditsTheDay() throws {
        let context = ModelContext(ModelContainer.inMemory([HoerenRound.self, StudyDay.self]))
        var rng = SeededGenerator(seed: 3)
        let content = LautpaareContent.bundled
        var round = LautpaareRound(items: LautpaarePlanner.round(content: content, count: 5, rng: &rng))
        while let item = round.current {
            round.answer(choice: item.target, replays: 0, content: content)
            round.advance()
        }
        let r = HoerenRound(kind: .lautpaare)
        r.askedCount = round.answers.count
        r.correctCount = round.right
        r.firstPassCount = round.firstPass
        r.durationSeconds = 40
        r.items = round.answers
        HoerenScoringService.save(r, in: context)

        let saved = try #require(try context.fetch(FetchDescriptor<HoerenRound>()).first)
        #expect(saved.kind == .lautpaare && saved.items.count == 5)
        #expect(saved.items.allSatisfy { $0.soundContrast != nil && $0.soundPair != nil })
        let day = try #require(try context.fetch(FetchDescriptor<StudyDay>()).first)
        #expect(day.hoerenItems == 5)

        // The sync payload is the same shape as every round's: a kind string and the items blob.
        let payload = HoerenRoundCodec.known(saved)
        #expect(payload["kindRaw"] != nil && payload["items"] != nil)
    }
}
