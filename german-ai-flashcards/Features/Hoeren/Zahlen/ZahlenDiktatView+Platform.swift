//
//  ZahlenDiktatView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared `ZahlenDiktatView`: a finished round is a SwiftData `HoerenRound`,
//  saved through `HoerenScoringService` (which also credits the day). Android's file of the same
//  name logs the day only.
//

import SwiftData
import SwiftUI

extension ZahlenDiktatView {
    func saveRound() {
        let round = HoerenRound(kind: .zahlen)
        round.modeRaw = config.mode.rawValue
        round.playbackRaw = config.playback.rawValue
        round.levelRaw = config.level.rawValue
        round.sourceRaw = (config.tag.map { "\($0):" } ?? "") + config.kinds.map(\.rawValue).joined(separator: ",")
        round.askedCount = results.count
        round.correctCount = results.filter(\.correct).count
        round.firstPassCount = results.filter(\.firstPass).count
        round.replayCount = results.reduce(0) { $0 + $1.replays }
        round.durationSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        round.items = results
        HoerenScoringService.save(round, in: modelContext)
    }
}
