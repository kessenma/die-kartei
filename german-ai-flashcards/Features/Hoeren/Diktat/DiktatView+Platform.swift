//
//  DiktatView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared `DiktatView`: a finished round is a SwiftData `HoerenRound`, saved
//  through `HoerenScoringService` (which credits the day and hands the misses to the coach); a
//  missed word goes to the Hören deck (`HoerenDeckStore`) with the bundled Wiktionary's English.
//  Android's file of the same name stores a `HoerenRoundRecord` and has no dictionary yet.
//
//  Also what this device offers Diktat's options (`DiktatDevice`: the Pencil on an iPad, the music
//  rule, the AVSpeech German voices), the iPad's two pads (`DiktatPads`), and clearing the window's
//  text undo after an answer. The iPad's writing panel is `DiktatView+Pencil.swift`.
//

import AVFoundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// What this device can offer Diktat.
enum DiktatDevice {
    /// The Pencil (Scribble or ink): an iPad.
    static var pencilAvailable: Bool { ThisDevice.kind == .iPad }

    /// The music rule needs an audio session: not on the Mac.
    static var musicAvailable: Bool {
        #if os(macOS)
        false
        #else
        true
        #endif
    }

    /// Verstanden? (read a revealed sentence aloud): iPhone and iPad. Not on the Mac for now (its
    /// microphone path is untested; docs/ON_DEVICE_AI.md ▸ 3).
    static var readAloudAvailable: Bool {
        #if os(iOS)
        true
        #else
        false
        #endif
    }

    /// Where more voices come from.
    static var moreVoicesHint: String {
        #if os(macOS)
        "More German voices: System Settings ▸ Accessibility ▸ Spoken Content ▸ System Voice ▸ Manage Voices."
        #else
        "More German voices: Settings ▸ Accessibility ▸ Spoken Content ▸ Voices ▸ German."
        #endif
    }

    /// The installed German voices, natural ones first (`GermanVoiceCatalog`).
    static func voices() -> [DiktatVoiceOption] {
        #if DEBUG
        // `-hoeren.debugVoices 1`: a list like a device with natural voices (the simulator has one
        // German voice). These ids aren't installed, so the app's voice reads.
        if UserDefaults.standard.bool(forKey: "hoeren.debugVoices") {
            return [DiktatVoiceOption(id: "debug.anna", name: "Anna", quality: .premium),
                    DiktatVoiceOption(id: "debug.markus", name: "Markus", quality: .enhanced),
                    DiktatVoiceOption(id: "debug.petra", name: "Petra", quality: .enhanced),
                    DiktatVoiceOption(id: "debug.yannick", name: "Yannick", quality: .basic),
                    DiktatVoiceOption(id: "debug.helena", name: "Helena", quality: .basic, detail: "Schweiz")]
        }
        #endif
        return GermanVoiceCatalog.sorted().map { voice in
            DiktatVoiceOption(id: voice.identifier, name: voice.name, quality: quality(voice.quality),
                              detail: region(voice.language))
        }
    }

    static func quality(_ q: AVSpeechSynthesisVoiceQuality) -> DiktatVoiceOption.Quality {
        switch q {
        case .premium: .premium
        case .enhanced: .enhanced
        default: .basic
        }
    }

    /// Austria, Switzerland…; nil for Germany.
    static func region(_ language: String) -> String? {
        switch language.split(separator: "-").last.map(String.init)?.uppercased() {
        case "AT": "Österreich"
        case "CH": "Schweiz"
        case "BE": "Belgien"
        case "LU": "Luxemburg"
        default: nil
        }
    }
}

/// The two Pencil pads of one item, each with its own canvas and undo. New for every item.
@Observable
final class DiktatPads {
    let id = UUID()
    let first = PencilBoard()
    let second = PencilBoard()
}

extension DiktatView {
    func saveRound() {
        let round = HoerenRound(kind: .diktat)
        round.playbackRaw = config.playback.rawValue
        round.levelRaw = config.level.rawValue
        round.sourceRaw = config.sourceRaw
        round.askedCount = results.count
        round.correctCount = results.filter(\.correct).count
        round.firstPassCount = results.filter(\.firstPass).count
        round.replayCount = results.reduce(0) { $0 + $1.replays }
        round.durationSeconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        round.items = results
        HoerenScoringService.save(round, in: modelContext)
    }

    func saveToHoerenDeck(german: String, english: String, sentence: String) {
        HoerenDeckStore.save(german: german, english: english, sentence: sentence, context: modelContext)
    }

    /// After an answer: the window's text undo is emptied, so Undo in the next field can't reach
    /// back into the one before (its own stack for the iPad's Scribble field: `DiktatTextView`).
    func clearTextUndo() {
        #if canImport(UIKit)
        for scene in UIApplication.shared.connectedScenes {
            for window in (scene as? UIWindowScene)?.windows ?? [] {
                window.undoManager?.removeAllActions()
            }
        }
        #elseif canImport(AppKit)
        NSApplication.shared.keyWindow?.undoManager?.removeAllActions()
        #endif
    }

    /// Verstanden?: „Jetzt du“ under a revealed sentence (`ReadAloudStepView`), new per item, with
    /// the item's voice for „Stimme“. It replaces the Weiter button: Überspringen, Nochmal, Weiter.
    func readAloudStep(_ sentence: DiktatSentence) -> some View {
        ReadAloudStepView(sentence: sentence.text, voice: itemVoice,
                          music: DiktatDevice.musicAvailable ? (HoerenMusic(rawValue: musicRaw) ?? .duck) : nil,
                          isLast: index + 1 >= sentences.count,
                          debugStage: debugStage,
                          onRead: { noteReadAloud($0) },
                          onShow: { readAloudScroll += 1 },
                          onNext: { next() })
            .id("\(index)|\(sentence.text)")
    }

    /// The dictionary's English for a missed word, with the article when it's a noun of one gender.
    func dictionaryEntry(_ word: String) -> (english: String, article: String?)? {
        guard let found = WiktionaryValidator.shared.translation(for: word) else { return nil }
        return (english: found.english, article: found.article?.rawValue)
    }
}
