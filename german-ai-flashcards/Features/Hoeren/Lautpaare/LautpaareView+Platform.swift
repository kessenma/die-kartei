//
//  LautpaareView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared Lautpaare screens (LautpaareView.swift and LautpaareDrillView.swift are
//  linked into the Android app; Android has its own file under this name): the saved rounds from
//  SwiftData, the Voice screen, and saving a round through `HoerenScoringService`.
//

import SwiftData
import SwiftUI

/// Hören ▸ Lautpaare: the start screen over this device's Lautpaare rounds.
struct LautpaareView: View {
    let modelManager: MLXModelManager

    @Query(filter: #Predicate<HoerenRound> { $0.kindRaw == "lautpaare" }, sort: \HoerenRound.date, order: .reverse)
    private var rounds: [HoerenRound]

    var body: some View {
        LautpaareStartView(history: rounds.map { ($0.date, $0.items) },
                           voiceSettings: AnyView(VoiceSettingsView(modelManager: modelManager)))
    }
}

extension LautpaareDrillView {
    /// The Lautpaare rounds saved so far, for Noch eine Runde's planner.
    func lautpaareHistory() -> [(date: Date, items: [HoerenItem])] {
        let rounds = try? modelContext.fetch(FetchDescriptor<HoerenRound>(
            predicate: #Predicate { $0.kindRaw == "lautpaare" }))
        return rounds?.map { (date: $0.date, items: $0.items) } ?? []
    }

    /// The round so far as a `HoerenRound` of kind lautpaare (day credit as every Hören drill).
    func saveRound() {
        let r = HoerenRound(kind: .lautpaare)
        r.sourceRaw = "lautpaare:v\(content.version)"
        r.askedCount = round.answers.count
        r.correctCount = round.right
        r.firstPassCount = round.firstPass
        r.replayCount = round.replays
        r.durationSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        r.items = round.answers
        HoerenScoringService.save(r, in: modelContext)
    }
}
