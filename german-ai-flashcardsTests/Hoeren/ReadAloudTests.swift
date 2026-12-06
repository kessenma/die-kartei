//
//  ReadAloudTests.swift
//  german-ai-flashcardsTests
//
//  Verstanden? on iOS (docs/ON_DEVICE_AI.md ▸ 3): the setting's key and default, the probe's
//  sentences against the real Diktat bank, a read-aloud on a SwiftData round surviving the sync
//  codec and folding into the stats, and the invariant that it never reaches the coach. The pure
//  comparison is tested in the core (`ReadAloudCheckTests`).
//

import Foundation
import SwiftData
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct ReadAloudTests {

    @Test func settingIsOffByDefault() {
        #expect(DiktatPrefs.readAloudKey == "hoeren.diktatReadAloud")
        let defaults = UserDefaults(suiteName: "ReadAloudTests")!
        defaults.removePersistentDomain(forName: "ReadAloudTests")
        // Nothing stored means off (`@AppStorage(DiktatPrefs.readAloudKey) … = false`).
        #expect(defaults.object(forKey: DiktatPrefs.readAloudKey) == nil)
        #expect(defaults.bool(forKey: DiktatPrefs.readAloudKey) == false)
    }

    @Test func probeSentencesComeFromTheDiktatBank() {
        let bank = Set(DiktatSentenceBank.all.map(\.text))
        for item in ReadAloudProbe.items {
            #expect(bank.contains(item.sentence), "not in the bank: \(item.sentence)")
        }
    }

    @Test func readAloudSurvivesTheSyncCodecAndFoldsIntoTheStats() throws {
        let context = ModelContext(ModelContainer.inMemory([HoerenRound.self]))
        let round = HoerenRound(kind: .diktat, date: Date(timeIntervalSinceReferenceDate: 817_000_000))
        round.levelRaw = "A2"
        round.sourceRaw = "vocab"
        let sentence = "Wir fahren am Wochenende zu meiner Großmutter nach Würzburg."
        var item = HoerenItem(id: 0, expected: sentence, spoken: sentence)
        item.typed = sentence
        item.correct = true
        item.diktat = DiktatScorer.score(reference: sentence, typed: sentence)
        item.readAloud = ReadAloudCheck.compare(reference: sentence,
                                                heard: "Wir fahren am Wochenende zu meiner Grußmutter nach Wirzburg").record(tries: 2)
        round.items = [item]
        round.askedCount = 1
        context.insert(round)

        let payload = HoerenRoundCodec.known(round)
        let copy = HoerenRound(kind: .zahlen)
        HoerenRoundCodec.update(copy, from: payload, in: context)
        #expect(copy.items.first?.readAloud == ReadAloudRecord(words: 9, understood: 7, tries: 2))
        // The Diktat's own numbers are untouched by the reading.
        #expect(copy.items.first?.diktat?.isPerfect == true)

        let stats = HoerenStats(rounds: [copy])
        #expect(stats.readAloudSentences == 1)
        #expect(stats.readAloudWords == 9)
        #expect(stats.readAloudUnderstood == 7)
        #expect(stats.diktatWords == 9 && stats.diktatRight == 9)
    }

    @Test func aRoundWithoutReadAloudStoresTheSameItemsAsBefore() throws {
        let sentence = "Das Auto steht vor der Tür."
        var item = HoerenItem(id: 0, expected: sentence, spoken: sentence)
        item.diktat = DiktatScorer.score(reference: sentence, typed: sentence)
        let json = String(decoding: try JSONEncoder().encode([item]), as: UTF8.self)
        #expect(!json.contains("readAloud"))
    }

    @Test func coachNotesIgnoreTheReading() {
        // A sentence typed right but read with two words not understood: nothing for the coach.
        let sentence = "Wir fahren am Wochenende zu meiner Großmutter nach Würzburg."
        var item = HoerenItem(id: 0, expected: sentence, spoken: sentence)
        item.typed = sentence
        item.correct = true
        item.diktat = DiktatScorer.score(reference: sentence, typed: sentence)
        let plain = DiktatRoundStats(items: [item], seconds: 30)
        item.readAloud = ReadAloudRecord(words: 9, understood: 7)
        let read = DiktatRoundStats(items: [item], seconds: 30)
        // Only the read-aloud numbers move.
        #expect(plain.wordsHeard == read.wordsHeard && plain.words == read.words && plain.rightFirstTry == read.rightFirstTry)
        #expect(read.readAloud == 1 && read.readAloudUnderstood == 7)
        let notes = DiktatCoachNotes.notes([item])
        #expect(notes.slips.isEmpty && notes.vocab.isEmpty)
    }
}
