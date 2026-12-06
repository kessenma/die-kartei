//
//  DiktatOptions.swift
//  german-ai-flashcards
//
//  Diktat's choices, shared by the setup and the in-exercise options (docs/HOEREN.md ▸ Diktat ▸
//  Options): how the answer is written, what other apps' music does while a word plays, which
//  voices read, strict spelling, and where the writing area sits on an iPad. Plus the numbers of
//  a finished round (`DiktatRoundStats`). Foundation only, shared with Android (DieKarteiCore).
//

import Foundation

/// The `@AppStorage` keys, one per choice. Global: the same in every round.
nonisolated enum DiktatPrefs {
    /// `DiktatInput`, iPad only. Default pencil.
    static let inputKey = "hoeren.diktatInput"
    /// `DiktatInk`, with the Pencil. Default fade (Scribble).
    static let inkKey = "hoeren.diktatInk"
    /// `HoerenMusic`. Default duck.
    static let musicKey = "hoeren.music"
    /// `DiktatVoiceMode`. Default one.
    static let voiceModeKey = "hoeren.diktatVoiceMode"
    /// The chosen voices' identifiers, joined by `|`. Empty: the app's voice.
    static let voicesKey = "hoeren.diktatVoices"
    /// Typos count as missed words. Default off.
    static let strictKey = "hoeren.diktatStrictSpelling"
    /// `DiktatPadFrame.raw`: the writing area on an iPad.
    static let padKey = "hoeren.diktatPad"
    /// Verstanden?: after a sentence is revealed, read it aloud (`ReadAloudCheck`). Default off
    /// (Kyle, 2026-12-06). Sentences only: not for Diktat ▸ Wörter, the table or the Hör-Check.
    static let readAloudKey = "hoeren.diktatReadAloud"

    static func voices(from raw: String) -> [String] {
        raw.split(separator: "|").map(String.init).filter { !$0.isEmpty }
    }

    static func raw(voices: [String]) -> String {
        var seen = Set<String>()
        return voices.filter { !$0.isEmpty && seen.insert($0).inserted }.joined(separator: "|")
    }
}

/// How the answer is written on an iPad: with the Pencil or the keyboard. Phones, the Mac and
/// Android always type.
nonisolated enum DiktatInput: String, CaseIterable, Identifiable, Sendable {
    case pencil, keyboard
    var id: String { rawValue }
}

/// With the Pencil: Scribble (the writing turns into text and fades, checked by the app), or ink
/// that stays on a pad like the Schreibblatt's (checked by the learner: nothing reads ink).
nonisolated enum DiktatInk: String, CaseIterable, Identifiable, Sendable {
    case fade, stays
    var id: String { rawValue }

    var label: String {
        switch self {
        case .fade: "Schreiben und verblassen"
        case .stays: "Tinte bleibt"
        }
    }

    var detail: String {
        switch self {
        case .fade: "Your writing turns into text, and the app checks it."
        case .stays: "Your writing stays, like on a Schreibblatt. You check it yourself against the answer."
        }
    }
}

/// What music from another app does while a word is read.
nonisolated enum HoerenMusic: String, CaseIterable, Identifiable, Sendable {
    /// Quieter while the voice speaks, back to full volume after.
    case duck
    /// Paused while the voice speaks; the music app may carry on after.
    case pause
    /// Plays on at full volume under the voice.
    case mix

    var id: String { rawValue }

    var label: String {
        switch self {
        case .duck: "Leiser"
        case .pause: "Pausieren"
        case .mix: "Normal"
        }
    }

    var detail: String {
        switch self {
        case .duck: "Music gets quieter while a word is read, then comes back."
        case .pause: "Music pauses while a word is read. Most music apps carry on after."
        case .mix: "Music keeps playing at full volume."
        }
    }
}

/// Which voice reads each word.
nonisolated enum DiktatVoiceMode: String, CaseIterable, Identifiable, Sendable {
    /// The one chosen voice (or the app's).
    case one
    /// A voice picked at random for each word, from the ticked ones (all German voices if none).
    case random
    /// The ticked voices in turn.
    case alternate

    var id: String { rawValue }

    var label: String {
        switch self {
        case .one: "Eine Stimme"
        case .random: "Zufällig"
        case .alternate: "Abwechselnd"
        }
    }
}

/// A German voice on this device, as the options list it.
nonisolated struct DiktatVoiceOption: Identifiable, Hashable, Sendable {
    nonisolated enum Quality: Int, Comparable, Sendable {
        case basic, enhanced, premium

        static func < (a: Quality, b: Quality) -> Bool { a.rawValue < b.rawValue }

        var label: String {
            switch self {
            case .basic: "Basic"
            case .enhanced: "Enhanced"
            case .premium: "Premium"
            }
        }
    }

    var id: String
    var name: String
    var quality: Quality
    /// A region or accent worth naming (Austria, Switzerland), else nil.
    var detail: String? = nil

    var isNatural: Bool { quality != .basic }
}

/// Which voice reads item `index` of a round. Pure: the installed list comes from the app.
nonisolated enum DiktatVoicePlan {
    /// The voices a round can use: the chosen ones that are on this device, in their order. For
    /// random and alternate with none chosen (or none left), every installed German voice.
    static func candidates(mode: DiktatVoiceMode, chosen: [String], installed: [String]) -> [String] {
        let present = chosen.filter { installed.contains($0) }
        switch mode {
        case .one: return Array(present.prefix(1))
        case .random, .alternate: return present.isEmpty ? installed : present
        }
    }

    /// The voice for item `index`; nil means the app's own voice (nothing chosen, or a chosen
    /// voice that isn't on this device). Random avoids repeating `previous` when it can.
    static func voice<R: RandomNumberGenerator>(at index: Int, mode: DiktatVoiceMode, chosen: [String],
                                                installed: [String], previous: String?,
                                                rng: inout R) -> String? {
        let pool = candidates(mode: mode, chosen: chosen, installed: installed)
        guard !pool.isEmpty else { return nil }
        switch mode {
        case .one:
            return pool[0]
        case .alternate:
            return pool[((index % pool.count) + pool.count) % pool.count]
        case .random:
            let others = pool.count > 1 ? pool.filter { $0 != previous } : pool
            return others.randomElement(using: &rng) ?? pool[0]
        }
    }
}

/// The writing area on an iPad: a panel the learner moves (by its bar) and resizes (by its
/// corner), kept as fractions of the screen so it fits after a rotation. One for every round.
nonisolated struct DiktatPadFrame: Equatable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    /// The lower half, nearly full width: where a hand rests to write.
    static let standard = DiktatPadFrame(x: 0.04, y: 0.5, width: 0.92, height: 0.34)
    /// The smallest panel, in points.
    static let minimumWidth = 320.0
    static let minimumHeight = 150.0

    var raw: String {
        [x, y, width, height].map { String(format: "%.4f", $0) }.joined(separator: ",")
    }

    init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    /// The stored frame, or the standard one when it's missing or unreadable.
    init(raw: String) {
        let parts = raw.split(separator: ",").compactMap { Double(String($0)) }
        if parts.count == 4, parts.allSatisfy({ $0.isFinite }) {
            self.init(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
        } else {
            self = .standard
        }
    }

    /// In points inside a container of `size`, at least the minimum size and wholly inside.
    func rect(in size: (width: Double, height: Double)) -> (x: Double, y: Double, width: Double, height: Double) {
        let w = min(size.width, max(Self.minimumWidth, width * size.width))
        let h = min(size.height, max(Self.minimumHeight, height * size.height))
        let px = min(max(0, x * size.width), max(0, size.width - w))
        let py = min(max(0, y * size.height), max(0, size.height - h))
        return (px, py, w, h)
    }

    /// Moved by a drag of `dx`, `dy` points, kept inside.
    func moved(dx: Double, dy: Double, in size: (width: Double, height: Double)) -> DiktatPadFrame {
        guard size.width > 0, size.height > 0 else { return self }
        let r = rect(in: size)
        return DiktatPadFrame(points: (r.x + dx, r.y + dy, r.width, r.height), in: size)
    }

    /// Resized from its bottom-right corner by `dx`, `dy` points, kept inside and above the minimum.
    func resized(dx: Double, dy: Double, in size: (width: Double, height: Double)) -> DiktatPadFrame {
        guard size.width > 0, size.height > 0 else { return self }
        let r = rect(in: size)
        let w = min(size.width - r.x, max(Self.minimumWidth, r.width + dx))
        let h = min(size.height - r.y, max(Self.minimumHeight, r.height + dy))
        return DiktatPadFrame(points: (r.x, r.y, w, h), in: size)
    }

    private init(points r: (x: Double, y: Double, width: Double, height: Double),
                 in size: (width: Double, height: Double)) {
        let w = min(size.width, max(Self.minimumWidth, r.width))
        let h = min(size.height, max(Self.minimumHeight, r.height))
        let px = min(max(0, r.x), max(0, size.width - w))
        let py = min(max(0, r.y), max(0, size.height - h))
        self.init(x: px / size.width, y: py / size.height, width: w / size.width, height: h / size.height)
    }
}

/// The numbers on a finished round's screen.
nonisolated struct DiktatRoundStats: Equatable, Sendable {
    /// Items in the round (sentences or words).
    var items = 0
    /// Words the learner wrote: typed words, or the dictated words for ink checked by hand.
    var wordsWritten = 0
    /// Words heard right (right, capital and typo).
    var wordsHeard = 0
    /// Words dictated.
    var words = 0
    var replays = 0
    /// Items right on the first try (before any second try).
    var rightFirstTry = 0
    var typos = 0
    var secondTries = 0
    var seconds = 0
    /// Verstanden?: sentences read aloud, their words, and the words the recognizer understood.
    var readAloud = 0
    var readAloudWords = 0
    var readAloudUnderstood = 0

    init(items list: [HoerenItem], seconds: Int) {
        items = list.count
        self.seconds = max(0, seconds)
        for item in list {
            let result = item.diktat
            words += result?.referenceCount ?? 0
            wordsHeard += result?.rightCount ?? 0
            typos += result?.typos.count ?? 0
            if item.selfChecked == true {
                wordsWritten += result?.referenceCount ?? 0
            } else {
                wordsWritten += DiktatScorer.words(item.typed).count
            }
            replays += item.replays
            if item.correct { rightFirstTry += 1 }
            if item.corrected != nil || item.secondInk == true { secondTries += 1 }
            if let read = item.readAloud {
                readAloud += 1
                readAloudWords += read.words
                readAloudUnderstood += read.understood
            }
        }
    }

    /// "3:05", or "45 s" under a minute.
    var timeLabel: String {
        seconds < 60 ? "\(seconds) s" : "\(seconds / 60):" + String(format: "%02ld", seconds % 60)
    }
}
