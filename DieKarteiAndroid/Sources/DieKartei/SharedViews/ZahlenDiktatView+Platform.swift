// Android's side of the shared `ZahlenDiktatView` (iOS's file, linked): a finished round is a
// `HoerenRoundRecord` with the fields iOS's `HoerenRound` gets, saved through `HoerenHistory`
// (which also credits the day, as iOS's `HoerenScoringService.save` does).

@testable import DieKarteiCore
import SwiftUI

extension ZahlenDiktatView {
    func saveRound() {
        var round = HoerenRoundRecord(kind: .zahlen)
        round.modeRaw = config.mode.rawValue
        round.playbackRaw = config.playback.rawValue
        round.levelRaw = config.level.rawValue
        round.sourceRaw = (config.tag.map { "\($0):" } ?? "") + config.kinds.map(\.rawValue).joined(separator: ",")
        round.askedCount = results.count
        round.correctCount = results.filter(\.correct).count
        round.firstPassCount = results.filter(\.firstPass).count
        round.replayCount = results.reduce(0) { $0 + $1.replays }
        round.durationSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        round.setItems(results)
        HoerenHistory.shared.save(round)
    }
}
