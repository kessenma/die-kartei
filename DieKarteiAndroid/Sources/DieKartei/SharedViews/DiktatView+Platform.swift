// Android's side of the shared `DiktatView` (iOS's file, linked): a finished round is a
// `HoerenRoundRecord` saved through `HoerenHistory` (the day's Hören items and seconds, and the
// coach's ending slips, as iOS's `HoerenScoringService.save`); a missed word goes to the Hören deck
// in the Library. Android ships no Wiktionary yet, so only a sentence's own headword (the Goethe
// and Perfekt sentences) can be saved, not other missed words.
//
// What Android offers Diktat's options (`DiktatDevice`): the engine's installed German voices; no
// Pencil and no music rule yet (the engine's own audio focus applies), so those options and the
// iPad's writing panel (iOS `DiktatView+Pencil.swift`) have empty stand-ins here.
//
// Verstanden? (read a revealed sentence aloud) is iOS's `ReadAloudStepView`, linked; its recognizer
// and playback are Android's (ReadAloudStepView+Platform.swift).

@testable import DieKarteiCore
import GermanVoice
import SwiftUI

/// What this device can offer Diktat.
@MainActor
enum DiktatDevice {
    static var pencilAvailable: Bool { false }
    static var musicAvailable: Bool { false }
    /// Verstanden? (read a sentence aloud, docs/ON_DEVICE_AI.md ▸ 3): where the phone has a
    /// speech recognizer.
    static var readAloudAvailable: Bool { GermanEar.shared.isAvailable }
    /// Where more voices come from.
    static let moreVoicesHint = "More German voices: Settings ▸ Voice in this app."

    /// The speech engine's installed German voices that work offline (empty until the engine is
    /// up). The online twins of the same speakers are left out: a dictation shouldn't stop on a
    /// lost connection, and two "Woman 1" rows read as a mistake.
    static func voices() -> [DiktatVoiceOption] {
        VoiceChoice.voices().filter { $0.installed && !$0.needsNetwork }.map { voice in
            DiktatVoiceOption(id: voice.id, name: SystemVoiceCatalog.name(for: voice),
                              quality: voice.quality >= 500 ? .premium : (voice.quality >= 400 ? .enhanced : .basic),
                              detail: SystemVoiceCatalog.region(of: voice.locale).map { SystemVoiceCatalog.regions[$0] ?? $0 })
        }
    }
}

/// iOS keeps the iPad's two Pencil pads here; Android has none.
struct DiktatPads {
    let id = UUID()
}

extension DiktatView {
    func clearTextUndo() {}
    func lockFirstPad() {}
    func pencilInsets(in size: CGSize) -> (top: Double, bottom: Double) { (0, 0) }
    func pencilPanel(_ sentence: DiktatSentence, in size: CGSize) -> some View { EmptyView() }
    /// Verstanden?: „Jetzt du“ under a revealed sentence (`ReadAloudStepView`), new per item, with
    /// the item's voice for „Stimme“ (as iOS's; no music rule on Android).
    func readAloudStep(_ sentence: DiktatSentence) -> some View {
        ReadAloudStepView(sentence: sentence.text, voice: itemVoice,
                          music: nil,
                          isLast: index + 1 >= sentences.count,
                          debugStage: debugStage,
                          onRead: { noteReadAloud($0) },
                          onShow: { readAloudScroll += 1 },
                          onNext: { next() })
            .id("\(index)|\(sentence.text)")
    }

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
