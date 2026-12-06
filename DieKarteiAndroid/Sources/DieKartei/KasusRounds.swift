import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// The Kasus rounds played on this phone, as iOS keeps its `KasusRound`s: `KasusRoundRecord`s in
/// the record store (they sync as iOS's rows), read through `KasusRoundFacts` so the unit dots, the
/// „Weiter“ pick and a unit's rounds come from the same shared code as on iOS (`KasusProgress`,
/// `KasusPath`).
@MainActor
@Observable
final class KasusRounds {
    static let shared = KasusRounds()

    /// Every stored round and lesson read, oldest first.
    private(set) var rounds: [KasusRoundRecord] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    var facts: [any KasusRoundFacts] { rounds }
    var progress: KasusProgress { KasusProgress(rounds: facts) }

    /// A unit's rounds, newest first, without lesson reads (iOS's „Deine Runden“).
    func listed(_ unit: KasusUnit) -> [KasusRoundRecord] {
        rounds.filter { $0.unitRaw == unit.rawValue && $0.isListed }.sorted { $0.date > $1.date }
    }

    /// iOS's `KasusService.recordRound`: the streak and grammar time (every answer given), one
    /// round for the dots, the path and Verlauf, and the coach's case skills from the answers that
    /// count (`KasusService.skillMoves`: Endungen, the Schnellrunde …; Markieren moves none).
    /// Returns the moves, as iOS does.
    @discardableResult
    func record(_ result: KasusRoundResult) -> [KasusSkillMove] {
        guard !result.isEmpty else { return [] }
        StudyLog.shared.record(.grammar(result.answeredCount), seconds: result.durationSeconds)
        do {
            try records?.put(KasusRoundRecord(result: result))
        } catch {
            logger.error("KasusRounds: could not save: \(error)")
        }
        let moves = KasusService.skillMoves(for: result)
        for move in moves {
            CoachMemory.shared.applyDrillResult(focus: move.focus, correct: move.correct, total: move.total)
        }
        reload()
        return moves
    }

    /// Lösung zeigen after the round was recorded (iOS `KasusService.markAnswersShown`): flags the
    /// stored round with that id. Nothing else moves: the streak and the coach already heard only
    /// what was answered before.
    @discardableResult
    func markAnswersShown(roundID: UUID) -> Bool {
        guard var round = rounds.first(where: { $0.roundKey == roundID.uuidString }) else { return false }
        round.applyAnswersShown()
        do {
            try records?.put(round)
        } catch {
            logger.error("KasusRounds: could not flag: \(error)")
            return false
        }
        reload()
        return true
    }

    /// The lesson read through (iOS `KasusService.recordLessonRead`): once per unit.
    func lessonRead(_ unit: KasusUnit, seconds: Int) {
        StudyLog.shared.lessonRead(topicKey: unit.rawValue, seconds: seconds)
        reload()
    }

    func reload() {
        rounds = records?.records(KasusRoundRecord.self) ?? []
    }
}
