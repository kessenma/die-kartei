// Android's side of Popper and Runner (iOS: Features/Spiele/Vocab/VocabGame+Platform.swift): the
// microphone and the card pictures as stickers, under the names the shared play view uses.
// Android-only.

@testable import DieKarteiCore
import Foundation
import SwiftUI

/// A card's picture ready for the game. Android has no cutout model: the plain picture sits in a
/// sticker frame (and Android keeps no card pictures yet, so cards show their English meaning).
struct VocabSticker {
    let image: UIImage
    let isCutout: Bool
}

@MainActor
enum VocabStickerImages {
    static func sticker(for word: GameWord) async -> VocabSticker? {
        guard let fileName = word.imageFileName, let deckID = word.imageDeckID,
              let image = CardImageStore.loadImage(fileName: fileName, deckID: deckID, maxPixelSize: 384)
        else { return nil }
        return VocabSticker(image: image, isCutout: false)
    }
}

@MainActor
enum VocabGameEars {
    /// The ear for a Speak round. A hidden test key, `spiele.debugEar` (auto|denied|unavailable|
    /// words, set in shared_prefs on the emulator), swaps in the canned ear, as iOS's launch argument.
    static func make() -> (any VocabGameEar)? {
        if let script = CannedVocabGameEar.Script(argument: UserDefaults.standard.string(forKey: "spiele.debugEar")) {
            return CannedVocabGameEar(script)
        }
        return AndroidGameEar()
    }

    /// `spiele.debugAutoplay`: Tap rounds answer by themselves (emulator screenshots).
    static var debugAutoplay: Bool { UserDefaults.standard.bool(forKey: "spiele.debugAutoplay") }
    static var debugFastForward: Bool { false }
    static var debugSkipsCountdown: Bool { false }
}

/// Popper's and Runner's ear on Android: `GermanListener.makeInput()` (Parakeet when downloaded
/// and on, else Android's recognizer, on-device German first), consumed through the shared
/// `SpeechInput` protocol. It folds the
/// recognizer's pause-to-pause utterances into one running transcript, which the games' watermark
/// reads; a pause still spends the words (`VocabGameListening`). No contextual hints: Android's
/// recognizer takes none, and neither does Parakeet. Parakeet is loaded when the round's mic
/// starts and let go when it stops (docs/SPRECHSPIELE.md ▸ C ▸ Memory).
@MainActor
final class AndroidGameEar: VocabGameEar {
    /// The recognizer, chosen in one place for every screen that listens.
    let input: any SpeechInput = GermanListener.makeInput()

    private(set) var segment = 0
    private(set) var micState = VocabGameMicState.idle
    private(set) var message: String?

    var transcript: String { input.transcript }

    func start(hints: [String]) async {
        micState = .starting
        GermanListener.prepare()
        guard await input.requestAuthorization() else {
            let why = input.unavailableMessage ?? ""
            micState = why.localizedCaseInsensitiveContains("microphone") ? .denied : .unavailable
            message = micState == .denied ? VocabGameCopy.micDenied : VocabGameCopy.micUnavailable
            return
        }
        listen()
    }

    private func listen() {
        input.start(onFinal: { _ in })
        if input.isRecording {
            segment += 1
            micState = .listening
        } else {
            micState = .unavailable
            message = VocabGameCopy.micUnavailable
        }
    }

    /// The input gives up after repeated recognizer errors: start it again while the round runs.
    func tick(seconds: Double) {
        guard micState == .listening, !input.isRecording else { return }
        listen()
    }

    func stop() {
        input.cancel()
        GermanListener.release()
        if !micState.isBlocked { micState = .idle }
    }
}
