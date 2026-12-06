import Foundation
import Testing
@testable import DieKarteiCore

/// The Hören stats, the Hör-Check rule and the Diktat coach notes over plain records, as Android
/// stores its rounds (iOS reads its `HoerenRound`s through the same `HoerenRoundFacts`).
@MainActor
@Suite struct HoerenStatsTests {
    static let now = Date(timeIntervalSinceReferenceDate: 817_000_000)

    static func rounds() -> [HoerenRoundRecord] {
        let items = SyncRecordTests.hoerenItems()
        var zahlen = HoerenRoundRecord(kind: .zahlen, date: now)
        zahlen.modeRaw = HoerenNumberMode.carrier.rawValue
        zahlen.levelRaw = "A2"
        zahlen.sourceRaw = HoerenCheck.tag + ":small,time"
        zahlen.askedCount = 2
        zahlen.correctCount = 1
        zahlen.firstPassCount = 1
        zahlen.setItems(items.zahlen)
        var diktat = HoerenRoundRecord(kind: .diktat, date: now.addingTimeInterval(60))
        diktat.levelRaw = "A1"
        diktat.askedCount = 1
        diktat.setItems(items.diktat)
        return [diktat, zahlen]
    }

    @Test func statsFoldTheRecords() {
        let stats = HoerenStats(rounds: Self.rounds())
        #expect(!stats.isEmpty)
        #expect(stats.kinds.map(\.kind) == [.small, .time])
        #expect(stats.kinds.first { $0.kind == .small }?.right == 0)
        #expect(stats.kinds.first { $0.kind == .time }?.firstPass == 1)
        #expect(stats.carrierAsked == 2 && stats.carrierRight == 1 && stats.bareAsked == 0)
        #expect(stats.confusions[.tensUnitsSwap] == 1)
        #expect(stats.pairs.map(\.id) == ["24→42"])
        #expect(stats.diktatWords == 5 && stats.diktatRight == 4)
        #expect(stats.diktatMisses[.ending] == 1)
        #expect(stats.endingByFocus[.dativ] == 1)
        #expect(stats.numbersByLevel["A2"]?.asked == 2)
        #expect(stats.wordsByLevel["A1"]?.total == 5)
        #expect(stats.checks.count == 1)
        #expect(stats.checks.first?.numbers == 0.5 && stats.checks.first?.words == nil)
        #expect(HoerenStats(rounds: []).isEmpty)
    }

    @Test func checkIsDueEveryFourWeeks() {
        let rounds = Self.rounds()
        let last = HoerenCheck.lastCheck(among: rounds)
        #expect(last == Self.now)
        #expect(!HoerenCheck.isDue(hasAnyRound: false, lastCheck: nil, now: Self.now))
        #expect(HoerenCheck.isDue(hasAnyRound: true, lastCheck: nil, now: Self.now))
        #expect(!HoerenCheck.isDue(hasAnyRound: true, lastCheck: last, now: Self.now.addingTimeInterval(27 * 86_400)))
        #expect(HoerenCheck.isDue(hasAnyRound: true, lastCheck: last, now: Self.now.addingTimeInterval(28 * 86_400)))
        #expect(HoerenCheck.level(.c1) == .b1 && HoerenCheck.level(.a2) == .a2)
    }

    @Test func diktatHandsTheCoachTheEndingAndTheHeadword() {
        let notes = DiktatCoachNotes.notes(SyncRecordTests.hoerenItems().diktat, now: Self.now)
        #expect(notes.slips.count == 1)
        #expect(notes.slips.first?.wrong == "den" && notes.slips.first?.right == "dem")
        #expect(notes.slips.first?.source == MemorySource.diktat)
        #expect(notes.slips.first?.note == "Diktat · Endung (Dativ)")
        // "Bus" was heard, so the headword isn't handed on.
        #expect(notes.vocab.isEmpty)
    }
}
