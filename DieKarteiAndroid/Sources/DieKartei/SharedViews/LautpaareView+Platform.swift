// Android's side of the shared Lautpaare screens (iOS's LautpaareView.swift and
// LautpaareDrillView.swift, linked): the saved rounds are `HoerenRoundRecord`s of kind lautpaare in
// `HoerenHistory` (they sync as iOS's `HoerenRound`s), a finished or left round is saved through
// `HoerenHistory.save` (the day's Hören items and seconds, as iOS's `HoerenScoringService.save`),
// and „Stimmen · Voices“ / „add voices“ open Android's Settings ▸ Voice.
//
// The voices are `DiktatDevice.voices()` (DiktatView+Platform.swift): the speech engine's German
// voices that are installed and work offline, as Diktat's Zufällig uses them.

@testable import DieKarteiCore
import SwiftUI

/// Hören ▸ Lautpaare: the start screen over this phone's Lautpaare rounds.
struct LautpaareView: View {
    @State var history = HoerenHistory.shared

    var body: some View {
        LautpaareStartView(history: history.lautpaare, voiceSettings: AnyView(VoiceSettingsView()))
    }
}

extension LautpaareDrillView {
    /// The Lautpaare rounds saved so far, for Noch eine Runde's planner.
    func lautpaareHistory() -> [(date: Date, items: [HoerenItem])] {
        HoerenHistory.shared.lautpaare
    }

    /// The round so far as a `HoerenRoundRecord` of kind lautpaare, with iOS's fields.
    func saveRound() {
        var r = HoerenRoundRecord(kind: .lautpaare)
        r.sourceRaw = "lautpaare:v\(content.version)"
        r.askedCount = round.answers.count
        r.correctCount = round.right
        r.firstPassCount = round.firstPass
        r.replayCount = round.replays
        r.durationSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        r.setItems(round.answers)
        HoerenHistory.shared.save(r)
    }
}
