import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// The Hören rounds played on this phone, as iOS keeps its `HoerenRound`s: `HoerenRoundRecord`s
/// in the record store (they sync as iOS's rows), read through `HoerenRoundFacts` so Zuletzt, the
/// stats (`HoerenStats`) and the Hör-Check rule (`HoerenCheck`) are the same shared code as on iOS.
@MainActor
@Observable
final class HoerenHistory {
    static let shared = HoerenHistory()

    /// Every stored round, newest first.
    private(set) var rounds: [HoerenRoundRecord] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    func reload() {
        rounds = (records?.records(HoerenRoundRecord.self) ?? []).sorted { $0.date > $1.date }
    }

    var facts: [any HoerenRoundFacts] { rounds }

    /// The Lautpaare rounds (date and items), newest first, for its stats and round planner.
    var lautpaare: [(date: Date, items: [HoerenItem])] {
        rounds.filter { $0.kindRaw == HoerenRoundKind.lautpaare.rawValue }.map { (date: $0.date, items: $0.items) }
    }

    /// Today's Up Next offers the Hör-Check (iOS `HoerenCheck.isDue(in:)`).
    func isCheckDue(now: Date = Date()) -> Bool {
        HoerenCheck.isDue(hasAnyRound: !rounds.isEmpty, lastCheck: HoerenCheck.lastCheck(among: facts), now: now)
    }

    /// iOS's `HoerenScoringService.save`: the round, the day's Hören items and seconds (right or
    /// wrong), and a Diktat's ending misses and missed headwords for the coach.
    func save(_ round: HoerenRoundRecord) {
        do {
            try records?.put(round)
        } catch {
            logger.error("HoerenHistory: could not save the round: \(error)")
        }
        StudyLog.shared.record(.hoeren(max(1, round.askedCount)), seconds: round.durationSeconds)
        if round.kind == .diktat {
            let notes = DiktatCoachNotes.notes(round.items)
            CoachMemory.shared.noteSlips(notes.slips)
            CoachMemory.shared.noteVocabEncounters(notes.vocab, source: MemorySource.diktat)
        }
        reload()
    }
}
