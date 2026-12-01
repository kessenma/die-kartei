//
//  StoryReadAloud+Android.swift
//  DieKarteiCore (Android only; not linked from the iOS app)
//
//  Android's read-aloud for a story, iOS's `StoryReadAloudView` + `SpeechService.speak(segments:)`
//  in one small player: the story in sentences (each with its UTF-16 offset in the whole story,
//  as iOS's `StorySpeechSegmenter` keeps them), read one after the other by the app's voice, the
//  spoken word's range reported in whole-story coordinates for the highlight, play/pause, skip,
//  slow, and start from any sentence. iOS's sentence split is `NSString.enumerateSubstrings
//  (.bySentences)`, which Android's Foundation doesn't have, so the split here is a plain one.
//

import Foundation
import Observation
#if os(Android)
import SkipFuse
#endif

/// One sentence to read: its text, where it starts in the whole story (UTF-16), and the voice
/// that reads it (a dialogue speaker's; nil: the app's voice).
struct StoryReadAloudSegment: Equatable {
    let text: String
    let rangeOffset: Int
    var voiceName: String? = nil
}

/// A voice that can read one utterance in a named voice (Android's `GermanVoicePlayer`): what a
/// dialogue's speakers need. A plain `SpeechPlayer` reads every line in the app's voice.
@MainActor
protocol VoicedSpeechPlayer: SpeechPlayer {
    func speak(_ text: String, slow: Bool, voiceName: String?, onWord: @escaping (NSRange) -> Void,
               onFinish: @escaping () -> Void)
}

enum StoryReadAloudText {
    /// Words that end in a full stop without ending the sentence.
    static let abbreviations: Set<String> = [
        "z", "b", "dr", "hr", "fr", "nr", "st", "bzw", "usw", "ca", "evtl", "ggf", "inkl", "max", "min",
        "mio", "mrd", "prof", "str", "tel", "u", "v", "vgl", "d", "h", "o", "a", "bspw", "etc",
    ]

    /// The text in sentences, line by line (a dialogue line is never joined to the next), each
    /// trimmed, with its offset into `text`. A sentence ends at . ! ? or … (and any closing quote
    /// or bracket after it) before a space or the end of the line; not after a number („am 3.
    /// Mai“) or a short abbreviation („z. B.“, „Dr.“).
    /// With `speakers`, a dialogue's lines carry their speaker's voice (iOS's
    /// `StorySpeechSegmenter`), the sentences of one line all in that voice.
    static func sentences(in text: String, speakers: StorySpeakerVoices? = nil) -> [StoryReadAloudSegment] {
        var result: [StoryReadAloudSegment] = []
        var voices = speakers
        var lineStart = 0
        for line in text.components(separatedBy: "\n") {
            let voice = voices?.voice(forLine: line) ?? nil
            result += sentences(inLine: line, offset: lineStart).map {
                StoryReadAloudSegment(text: $0.text, rangeOffset: $0.rangeOffset, voiceName: voice)
            }
            lineStart += line.utf16.count + 1
        }
        return result
    }

    private static func sentences(inLine line: String, offset: Int) -> [StoryReadAloudSegment] {
        let chars = Array(line)
        var out: [StoryReadAloudSegment] = []
        var start = 0
        var i = 0
        func emit(upTo end: Int) {
            guard end > start else { return }
            let piece = String(chars[start..<end])
            let leading = piece.prefix { $0.isWhitespace }
            let trimmed = piece.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty {
                let before = String(chars[0..<start]).utf16.count + String(leading).utf16.count
                out.append(StoryReadAloudSegment(text: trimmed, rangeOffset: offset + before))
            }
            start = end
        }
        while i < chars.count {
            let c = chars[i]
            if ".!?…".contains(c) {
                var end = i + 1
                while end < chars.count, ".!?…\"“”„»«')]".contains(chars[end]) { end += 1 }
                let atBreak = end == chars.count || chars[end].isWhitespace
                if atBreak, !(c == "." && isAbbreviationOrNumber(chars, dotAt: i)) {
                    emit(upTo: end)
                }
                i = end
            } else {
                i += 1
            }
        }
        emit(upTo: chars.count)
        return out
    }

    /// The word before the full stop at `dot` is a number or a known abbreviation.
    private static func isAbbreviationOrNumber(_ chars: [Character], dotAt dot: Int) -> Bool {
        var j = dot - 1
        while j >= 0, chars[j].isLetter || chars[j].isNumber { j -= 1 }
        let word = String(chars[(j + 1)..<dot])
        guard !word.isEmpty else { return false }
        if word.allSatisfy(\.isNumber) { return true }
        return abbreviations.contains(word.lowercased())
    }
}

/// Plays a story sentence by sentence through `voice`, reporting the spoken word.
@MainActor
@Observable
final class StoryReadAloudPlayer {
    let segments: [StoryReadAloudSegment]
    private(set) var currentIndex = 0
    /// The word being spoken, in whole-story UTF-16 coordinates.
    private(set) var spokenRange: NSRange?
    private(set) var isPlaying = false
    private(set) var isPaused = false
    private(set) var slow = false
    /// Called when the last sentence has been read (not on a stop or pause): Hören's
    /// "heard to the end".
    @ObservationIgnored var onFinish: (() -> Void)?
    @ObservationIgnored private let voice: any SpeechPlayer
    /// Bumped by every start and stop, so a replaced utterance's callbacks are ignored.
    @ObservationIgnored private var run = 0

    init(text: String, voice: any SpeechPlayer, speakers: StorySpeakerVoices? = nil) {
        self.segments = StoryReadAloudText.sentences(in: text, speakers: speakers)
        self.voice = voice
    }

    /// The voice changed (the reading-voice sheet): the current sentence starts again in it.
    func voiceChanged() {
        if isPlaying, !isPaused { speakCurrent() }
    }

    /// Reads from sentence `index` to the end.
    func start(at index: Int) {
        guard !segments.isEmpty else { return }
        currentIndex = min(max(index, 0), segments.count - 1)
        isPlaying = true
        isPaused = false
        speakCurrent()
    }

    /// Pause keeps the place; play goes on from the start of that sentence (Android's voice
    /// can't resume mid-sentence).
    func playPause() {
        if !isPlaying {
            start(at: currentIndex)
        } else if isPaused {
            isPaused = false
            speakCurrent()
        } else {
            isPaused = true
            silence()
        }
    }

    func next() {
        guard currentIndex + 1 < segments.count else { return }
        currentIndex += 1
        if isPlaying, !isPaused { speakCurrent() }
    }

    func previous() {
        guard currentIndex > 0 else { return }
        currentIndex -= 1
        if isPlaying, !isPaused { speakCurrent() }
    }

    func setSlow(_ on: Bool) {
        slow = on
        if isPlaying, !isPaused { speakCurrent() }
    }

    func stop() {
        silence()
        isPlaying = false
        isPaused = false
    }

    /// The spoken word's range inside sentence `index`, or nil.
    func highlight(for index: Int) -> NSRange? {
        guard index == currentIndex, let range = spokenRange, index < segments.count else { return nil }
        let segment = segments[index]
        let location = range.location - segment.rangeOffset
        guard location >= 0, location + range.length <= segment.text.utf16.count else { return nil }
        return NSRange(location: location, length: range.length)
    }

    private func silence() {
        run += 1
        spokenRange = nil
        voice.stop()
    }

    private func speakCurrent() {
        run += 1
        let token = run
        spokenRange = nil
        let segment = segments[currentIndex]
        let onWord: (NSRange) -> Void = { [weak self] range in
            guard let self, self.run == token else { return }
            self.spokenRange = NSRange(location: segment.rangeOffset + range.location, length: range.length)
        }
        let onFinish: () -> Void = { [weak self] in
            guard let self, self.run == token else { return }
            self.advance()
        }
        if let voiced = voice as? any VoicedSpeechPlayer, segment.voiceName != nil {
            voiced.speak(segment.text, slow: slow, voiceName: segment.voiceName, onWord: onWord, onFinish: onFinish)
        } else {
            voice.speak(segment.text, slow: slow, onWord: onWord, onFinish: onFinish)
        }
    }

    private func advance() {
        if currentIndex + 1 < segments.count {
            currentIndex += 1
            speakCurrent()
        } else {
            run += 1
            spokenRange = nil
            isPlaying = false
            isPaused = false
            onFinish?()
        }
    }
}
