// Android's side of the shared `DiktatView` (iOS's file, linked): a finished round is a
// `HoerenRoundRecord` saved through `HoerenHistory` (the day's Hören items and seconds, and the
// coach's ending slips, as iOS's `HoerenScoringService.save`); a missed word goes to the Hören deck
// in the Library. Android ships no Wiktionary yet, so only a sentence's own headword (the Goethe
// and Perfekt sentences) can be saved, not other missed words.

@testable import DieKarteiCore
import SwiftUI

extension DiktatView {
    func saveRound() {
        var round = HoerenRoundRecord(kind: .diktat)
        round.playbackRaw = config.playback.rawValue
        round.levelRaw = config.level.rawValue
        round.sourceRaw = config.sourceRaw
        round.askedCount = results.count
        round.correctCount = results.filter(\.correct).count
        round.firstPassCount = results.filter(\.firstPass).count
        round.replayCount = results.reduce(0) { $0 + $1.replays }
        round.durationSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        round.setItems(results)
        HoerenHistory.shared.save(round)
    }

    func saveToHoerenDeck(german: String, english: String, sentence: String) {
        DeckLibrary.shared.addToHoerenDeck(german: german, english: english, sentence: sentence)
    }

    /// No dictionary on Android yet (iOS: the bundled Wiktionary).
    func dictionaryEntry(_ word: String) -> (english: String, article: String?)? { nil }
}
