import Foundation
import Testing
@testable import DieKarteiCore

/// Schreibblatt ▸ Abruf: the Vorlage's German blank (`SchreibblattLayout.hideGerman`), the learner's
/// own marks (`SchreibblattRecallMarks`) and their misses in Braucht Übung (`SchreibblattRecall`,
/// `SchreibblattPractice.Reason.recallMisses`). docs/SCHREIBBLATT.md ▸ Abruf.
@MainActor
@Suite struct SchreibblattRecallTests {
    static let words = [
        SchreibblattWord(german: "das Haus", english: "the house"),
        SchreibblattWord(german: "der Hund", english: "the dog"),
        SchreibblattWord(german: "die Straße", english: "the street"),
    ]

    @Test func anAbrufSheetPrintsNoGermanAnywhere() {
        let recall = SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true, hideGerman: true)
        let plain = SchreibblattLayout(words: Self.words, repetitions: 3, prefillEnglish: true)
        #expect(recall.tables.flatMap(\.rows).allSatisfy { !$0.showsGerman })
        #expect(recall.tables.filter(\.isVorlage).flatMap(\.rows).allSatisfy { $0.showsEnglish })
        #expect(plain.tables.filter(\.isVorlage).flatMap(\.rows).allSatisfy { $0.showsGerman })
        // Same geometry: only what is printed differs, so ink sits on the same rules.
        #expect(recall.tables.map(\.frame) == plain.tables.map(\.frame))
        #expect(recall.pageCount == plain.pageCount)
    }

    @Test func theKnobIsFrozenOnTheRecord() throws {
        var sheet = SchreibblattSheetRecord(id: UUID(), createdAt: Date(timeIntervalSinceReferenceDate: 0))
        sheet.wordsData = try JSONEncoder().encode(Self.words)
        // Off: nothing new in the payload, so older sheets and goldens read the same.
        #expect(sheet.payload["hideGerman"] == nil && sheet.payload["recallMarksData"] == nil)
        #expect(!sheet.layout.hideGerman)
        sheet.hideGerman = true
        var marks = SchreibblattRecallMarks()
        marks.set(false, table: 2, row: 1)
        sheet.recallMarksData = marks.encoded
        let back = SchreibblattSheetRecord(payload: sheet.payload)
        #expect(back.hideGerman && back.layout.hideGerman)
        #expect(back.recallMarks == marks)
        #expect(back.payload == sheet.payload)
    }

    @Test func marksCountMissesPerWordOverTables() {
        var marks = SchreibblattRecallMarks()
        marks.set(true, table: 1, row: 0)
        marks.set(false, table: 1, row: 2)
        marks.set(false, table: 2, row: 2)
        marks.set(false, table: SchreibblattRecallMarks.paperTable, row: 1)
        #expect(marks.missesByRow == [2: 2, 1: 1])
        #expect(marks.checkedCount(table: 1) == 2)
        marks.set(nil, table: 2, row: 2)
        #expect(marks.missesByRow == [2: 1, 1: 1])
        #expect(SchreibblattRecallMarks.decode(marks.encoded) == marks)
        #expect(SchreibblattRecallMarks().encoded == nil)
        #expect(SchreibblattRecallMarks.decode(nil).isEmpty)
    }

    @Test func missesRankWordsInBrauchtUebung() {
        let day = Date(timeIntervalSinceReferenceDate: 817_000_000)
        var a = SchreibblattRecallMarks()
        a.set(false, table: 1, row: 2)
        var b = SchreibblattRecallMarks()
        b.set(false, table: 1, row: 2)
        b.set(true, table: 1, row: 0)
        let stats = SchreibblattRecall.missStats(sheets: [(Self.words, a, day), (Self.words, b, day.addingTimeInterval(60))])
        #expect(stats.count == 1)
        #expect(stats.first?.key == SchreibblattPractice.joinKey("die Straße") && stats.first?.timesMissed == 2)
        #expect(stats.first?.lastMissedAt == day.addingTimeInterval(60))

        func card(_ german: String) -> SchreibblattPractice.CardFacts {
            SchreibblattPractice.CardFacts(id: UUID(), german: german, english: "", deckID: UUID(), deckTitle: "D",
                                           deckCreatedAt: day, sortOrder: 0, lapses: 0, repetitions: 0, interval: 0,
                                           lastReviewWasCorrect: nil, lastReviewedAt: nil, nextReviewDate: nil)
        }
        let ranked = SchreibblattPractice.ordered(
            SchreibblattPractice.candidates(cards: [card("das Haus"), card("die Straße")], recallStats: stats, now: day),
            by: .uebung)
        #expect(ranked.first?.word.german == "die Straße")
        #expect(ranked.first?.reasons == [.recallMisses(2)])
        #expect(ranked.first?.detail == "missed on recall sheets 2×")
    }
}
