//
//  VocabGameEar.swift
//  german-ai-flashcards
//
//  How Popper and Runner listen. The games read a running transcript and two signals from it: a
//  new recognition segment (the transcript starts over) and a pause (the words so far are spent).
//  Gallery's `XrLanguageTeacherGameSpeechSession` keeps those rules next to its recognizer; here
//  the platform part is a small `VocabGameEar` per app and the rules are `VocabGameListening`,
//  shared, so both apps pause and roll over the same way.
//
//  Ears: iOS `GameSpeechListener` (SFSpeechRecognizer de-DE, on-device when it can, partial
//  results, the round's words as contextual strings), Android `AndroidGameEar` (the app's
//  `AndroidSpeechInput`; Parakeet replaces it when the voice branch lands, see
//  docs/SPRECHSPIELE.md ▸ A), and `CannedVocabGameEar` below for the simulator, the emulator and
//  tests, which say scripted words.
//
//  Shared with the Android app (DieKarteiCore).
//

import Foundation

nonisolated enum VocabGameMicState: String, Sendable {
    case idle, starting, listening, denied, unavailable

    /// Speak mode can't run: the round falls back to Tap.
    var isBlocked: Bool { self == .denied || self == .unavailable }
}

@MainActor
protocol VocabGameEar: AnyObject {
    /// The current segment's running transcript (partial results included).
    var transcript: String { get }
    /// Bumped each time a new recognition segment starts and `transcript` starts over.
    var segment: Int { get }
    var micState: VocabGameMicState { get }
    /// Why listening isn't possible, in the app's words.
    var message: String? { get }
    /// Asks for the microphone and speech permission if needed, then listens. `hints` are the
    /// round's words, to bias the recognizer toward them where the platform can.
    func start(hints: [String]) async
    func stop()
    /// Canned ears move on with the game's clock; live ones ignore it.
    func tick(seconds: Double)
}

extension VocabGameEar {
    func tick(seconds: Double) {}
}

/// The pause and segment rules over an ear's transcript (Gallery: 950 ms of no new words is a
/// pause). Feed it every frame; it says what the engine should do.
nonisolated struct VocabGameListening: Sendable {
    static let pauseSeconds = 0.95

    enum Signal: Equatable, Sendable {
        /// Nothing new.
        case none
        /// A new segment started: reset the engine's watermark (then match `text` if non-empty).
        case newSegment(String)
        /// New words: match them.
        case transcript(String)
        /// The learner paused: spend what was said.
        case pause
    }

    private var lastSegment = -1
    private var lastText = ""
    private var quietSeconds = 0.0
    private var pausePending = false

    mutating func update(segment: Int, transcript: String, seconds: Double) -> Signal {
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        if segment != lastSegment {
            lastSegment = segment
            lastText = text
            quietSeconds = 0
            pausePending = !text.isEmpty
            return .newSegment(text)
        }
        if text != lastText {
            lastText = text
            quietSeconds = 0
            pausePending = !text.isEmpty
            return text.isEmpty ? .none : .transcript(text)
        }
        guard pausePending else { return .none }
        quietSeconds += seconds
        if quietSeconds >= Self.pauseSeconds {
            pausePending = false
            return .pause
        }
        return .none
    }
}

/// An ear that says scripted words: the simulator has no microphone, the emulator's is the
/// host's, and tests need the same words every time. DEBUG launch argument
/// `-spiele.debugEar auto|denied|unavailable|<word>,<word>,…` (docs/SPIELE.md).
@MainActor
final class CannedVocabGameEar: VocabGameEar {
    enum Script: Equatable {
        /// Says the word the game most needs (`nextWord`) every `every` seconds.
        case auto(every: Double)
        /// Says these lines in turn, one per `every` seconds, each as its own segment.
        case lines([String], every: Double)
        /// The microphone or speech permission was refused.
        case denied
        /// No German recognizer on this device.
        case unavailable

        /// Reads `-spiele.debugEar`: "auto", "denied", "unavailable", or comma-separated words.
        init?(argument: String?) {
            guard let raw = argument?.trimmingCharacters(in: .whitespaces), !raw.isEmpty else { return nil }
            switch raw.lowercased() {
            case "auto":        self = .auto(every: 2.4)
            case "denied":      self = .denied
            case "unavailable": self = .unavailable
            default:
                let lines = raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                guard !lines.isEmpty else { return nil }
                self = .lines(lines, every: 1.6)
            }
        }
    }

    private(set) var transcript = ""
    private(set) var segment = 0
    private(set) var micState = VocabGameMicState.idle
    private(set) var message: String?
    /// What `.auto` says next (the game sets it: the nearest sticker's word).
    var nextWord: () -> String? = { nil }

    private let script: Script
    private var clock = 0.0
    private var said = 0

    init(_ script: Script) {
        self.script = script
    }

    func start(hints: [String]) async {
        switch script {
        case .denied:
            micState = .denied
            message = VocabGameCopy.micDenied
        case .unavailable:
            micState = .unavailable
            message = VocabGameCopy.micUnavailable
        case .auto, .lines:
            micState = .listening
        }
    }

    func stop() {
        if !micState.isBlocked { micState = .idle }
    }

    func tick(seconds: Double) {
        guard micState == .listening else { return }
        clock += seconds
        switch script {
        case .auto(let every):
            guard clock >= every * Double(said + 1) else { return }
            said += 1
            if let word = nextWord() { say(word) }
        case .lines(let lines, let every):
            guard said < lines.count, clock >= every * Double(said + 1) else { return }
            say(lines[said])
            said += 1
        case .denied, .unavailable:
            break
        }
    }

    private func say(_ text: String) {
        segment += 1
        transcript = text
    }
}

/// The games' copy about listening, one place for both apps.
nonisolated enum VocabGameCopy {
    static let micDenied = "Die Kartei may not use the microphone. Playing with taps instead; you can allow it in Settings."
    static let micUnavailable = "German speech recognition isn't available right now. Playing with taps instead."
    /// What Speak mode checks, said plainly on the setup screen.
    static let speakCheck = "Speak checks that the word was heard, not how it was pronounced."
}
