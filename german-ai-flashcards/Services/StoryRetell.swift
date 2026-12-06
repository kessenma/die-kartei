//
//  StoryRetell.swift
//  german-ai-flashcards
//
//  Nacherzählen · Retell the story (docs/ON_DEVICE_AI.md ▸ 5): after a story, the text hides,
//  its pictures stay as cues, and the learner retells it in a few German sentences. The
//  sentences go through the Schreiben check (`WritingCheckRunner`, the Aufsatz gates); the
//  story's key points are ticked Ja · Teilweise · Nein by the learner, in the Worum geht's?
//  format (0 nein, 1 teilweise, 2 ja). The check judges language only, never whether the
//  retelling is true: the tutor sees the learner's sentences and nothing of the story.
//
//  Everything that decides something lives here, pure and tested (StoryRetellTests): the
//  setting, which cues show, how the text is split and capped, what the check is run on, how a
//  finished check folds into the step, what goes to the coach and what the day is credited.
//  The screen (Features/Stories/Retell/) only shows it. Nothing of an attempt is stored with
//  the story (no synced field): the day credit and the coach's slips are what stays.
//
//  Foundation only (DieKarteiCore).
//

import Foundation

enum StoryRetell {

    // MARK: - Setting

    /// Shows the Nacherzählen entry on the story screen. Bound on the story setup screen and in
    /// Settings ▸ Stories.
    static let settingKey = "stories.retell"
    static let settingDefault = true

    static func isOn(_ store: UserDefaults = SharedDefaults.store) -> Bool {
        (store.object(forKey: settingKey) as? Bool) ?? settingDefault
    }

    // MARK: - Cues

    enum Cues: Equatable {
        /// The story's pictures, header first, then in reading order.
        case pictures([StoryImageRecord])
        /// No pictures: the glossary's words in the order the story first uses them. German
        /// words, not the English key points: those are what the learner ticks afterwards.
        case words([String])
        case none
    }

    static let maxPictures = 6
    static let maxWords = 6

    static func cues(images: [StoryImageRecord], glossary: [GlossaryEntry], storyText: String) -> Cues {
        let pictures = orderedPictures(images)
        if !pictures.isEmpty { return .pictures(Array(pictures.prefix(maxPictures))) }
        let words = wordCues(glossary: glossary, storyText: storyText)
        return words.isEmpty ? .none : .words(words)
    }

    /// The header picture (no anchor) first, then the inline ones by paragraph, then file name.
    /// A file name seen twice (a data glitch) shows once.
    static func orderedPictures(_ images: [StoryImageRecord]) -> [StoryImageRecord] {
        var seen = Set<String>()
        return images
            .sorted { ($0.paragraphAnchorIndex ?? -1, $0.fileName) < ($1.paragraphAnchorIndex ?? -1, $1.fileName) }
            .filter { seen.insert($0.fileName).inserted }
    }

    /// Glossary words (as the glossary writes them, with their article) in the order the story
    /// first uses them. A word the story never uses is left out: a cue should point at the story.
    static func wordCues(glossary: [GlossaryEntry], storyText: String) -> [String] {
        guard !glossary.isEmpty, !storyText.isEmpty else { return [] }
        let found = StoryGlossaryHighlighter.highlight(for: glossary, in: storyText)
        var firstUse: [String: (offset: Int, entry: GlossaryEntry)] = [:]
        func note(_ form: String, _ entry: GlossaryEntry) {
            guard let offset = firstWordOffset(of: form, in: storyText) else { return }
            if let known = firstUse[entry.id], known.offset <= offset { return }
            firstUse[entry.id] = (offset, entry)
        }
        for (form, entry) in found.words { note(form, entry) }
        for phrase in found.phrases {
            if let entry = found.phraseEntries[phrase.lowercased()] { note(phrase, entry) }
        }
        return firstUse.values
            .sorted { ($0.offset, $0.entry.german) < ($1.offset, $1.entry.german) }
            .prefix(maxWords)
            .map(\.entry.german)
    }

    /// Where `form` first stands as a whole word (or words) in `text`, ignoring case; in
    /// characters from the start.
    static func firstWordOffset(of form: String, in text: String) -> Int? {
        guard !form.isEmpty else { return nil }
        var searchStart = text.startIndex
        while let range = text.range(of: form, options: [.caseInsensitive], range: searchStart..<text.endIndex) {
            let before = range.lowerBound > text.startIndex ? text[text.index(before: range.lowerBound)] : nil
            let after = range.upperBound < text.endIndex ? text[range.upperBound] : nil
            if !(before?.isLetter ?? false), !(after?.isLetter ?? false) {
                return text.distance(from: text.startIndex, to: range.lowerBound)
            }
            searchStart = text.index(after: range.lowerBound)
        }
        return nil
    }

    // MARK: - The text

    /// What a full retelling is; the screen says so, nothing blocks outside it.
    static let targetSentences = 3...5
    /// At most this many sentences go to the tutor: a retelling, not an essay, and a short run.
    static let maxCheckedSentences = 8

    struct Draft: Equatable {
        let sentences: [String]
        var count: Int { sentences.count }
        var canCheck: Bool { count >= 1 }
        /// Sentences past the cap, left out of the check.
        var leftOut: Int { max(0, count - StoryRetell.maxCheckedSentences) }
        /// What the tutor is given: the first sentences up to the cap.
        var checkedText: String { sentences.prefix(StoryRetell.maxCheckedSentences).joined(separator: " ") }

        var buttonTitle: String {
            let n = min(count, StoryRetell.maxCheckedSentences)
            switch n {
            case 0: return "Prüfen"
            case 1: return "Prüfen · 1 Satz"
            default: return "Prüfen · \(n) Sätze"
            }
        }

        /// A line under the field; nil when the count is in the target.
        var hint: String? {
            let target = StoryRetell.targetSentences
            switch count {
            case 0:
                return "\(target.lowerBound)–\(target.upperBound) Sätze · \(target.lowerBound)–\(target.upperBound) sentences"
            case ..<target.lowerBound:
                let more = target.lowerBound - count
                return "Noch \(more) für eine ganze Nacherzählung · \(more) more \(more == 1 ? "makes" : "make") a full retelling"
            case target:
                return nil
            case ...StoryRetell.maxCheckedSentences:
                return "Mehr als \(target.upperBound) Sätze: gut, alle werden geprüft · All are checked"
            default:
                return "Die ersten \(StoryRetell.maxCheckedSentences) Sätze werden geprüft · The first \(StoryRetell.maxCheckedSentences) are checked"
            }
        }
    }

    static func draft(_ text: String) -> Draft {
        Draft(sentences: WritingSentences.split(text))
    }

    /// A confirmed transcript (spoken or handwritten) added after what is already written,
    /// as written: no full stop is added for the learner, the check should see what they said.
    static func appending(_ addition: String, to text: String) -> String {
        let add = addition.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !add.isEmpty else { return text }
        guard !base.isEmpty else { return add }
        return base + " " + add
    }

    /// What the check runs on: an essay-kind entry (the Aufsatz rules) at the story's level with
    /// no focus and no target length. Its "prompt" is the story's title, which is all the
    /// stray-noun gate may count as given: a correction that brings in other story nouns is
    /// adding content, and reads as "prüfen".
    static func checkEntry(title: String, level: CEFRLevel, text: String) -> JournalEntryRecord {
        var entry = JournalEntryRecord.essay(de: title, en: nil, promptID: nil, source: .own,
                                             focus: nil, target: nil, level: level)
        entry.text = draft(text).checkedText
        return entry
    }

    /// Which tutor checks: the story's own tutor when the Schreiben check allows it (no model
    /// swap from the reader), else the Schreiben room's pick. Never anything outside `allowed`.
    static func preferredTutor<Model: Equatable>(story: Model?, allowed: [Model], fallback: Model?) -> Model? {
        if let story, allowed.contains(story) { return story }
        if let fallback, allowed.contains(fallback) { return fallback }
        return allowed.first
    }

    // MARK: - The step

    enum Phase: Equatable {
        /// Writing (typed, spoken, by Pencil).
        case writing
        /// Checked (or the check skipped): the sentences, the key points to tick, Text zeigen.
        case checked
        /// Fertig: credited and handed over once.
        case done
    }

    /// One retelling's state. The screen holds one; tests drive it directly.
    struct Step: Equatable {
        var phase: Phase = .writing
        var check: WritingCheck?
        /// The text the check was run on (`WritingCheck.hash`).
        var checkedHash: String?
        /// No tutor (or the learner went on without one): key points only.
        var skippedCheck = false
        /// Per key point: 0 nein, 1 teilweise, 2 ja; nil until ticked (Worum geht's?'s format).
        var ticks: [Int?] = []
        /// Press-and-holds on "kurz zeigen" while writing.
        var peeks = 0
        var textShown = false

        /// A check came back for `text`; the key points start unticked (or keep the ticks of an
        /// earlier round when the point count is the same).
        mutating func checked(_ check: WritingCheck, text: String, points: Int) {
            self.check = check
            checkedHash = WritingCheck.hash(of: text)
            skippedCheck = false
            resetTicks(points)
            phase = .checked
        }

        /// On to the key points with no sentence check.
        mutating func skipCheck(points: Int) {
            check = nil
            checkedHash = nil
            skippedCheck = true
            resetTicks(points)
            phase = .checked
        }

        /// Back to the text: the check no longer describes it, so it goes; the ticks stay.
        mutating func edit() {
            guard phase == .checked else { return }
            check = nil
            checkedHash = nil
            skippedCheck = false
            textShown = false
            phase = .writing
        }

        mutating func tick(_ index: Int, _ value: Int, points: Int) {
            guard index >= 0, index < points, (0...2).contains(value), phase == .checked else { return }
            if ticks.count != points { ticks = Array(repeating: nil, count: points) }
            ticks[index] = value
        }

        private mutating func resetTicks(_ points: Int) {
            if ticks.count != points { ticks = Array(repeating: nil, count: points) }
        }

        /// Halves of a point ticked (ja 2, teilweise 1), as Worum geht's? counts them.
        var halves: Int { ticks.compactMap { $0 }.reduce(0, +) }

        var canFinish: Bool { phase == .checked }

        /// Claims the one Fertig: false when it already ran or nothing was checked yet.
        mutating func finish() -> Bool {
            guard canFinish else { return false }
            phase = .done
            return true
        }
    }

    // MARK: - What a finished retelling leaves behind

    /// The one-word fixes, for `noteWrittenCorrections`, as the Aufsatz hand-off picks them
    /// (`JournalCoachExport.pendingPlan`): only a `fix` whose correction changes exactly one word,
    /// each correction once.
    static func coachCorrections(_ check: WritingCheck?) -> [(original: String, corrected: String)] {
        guard let check else { return [] }
        var seen = Set<String>()
        var out: [(original: String, corrected: String)] = []
        for sentence in check.sentences where sentence.outcome == .fix {
            guard let corrected = sentence.corrected,
                  LearnerMemory.singleTokenDiff(sentence.original, corrected) != nil,
                  seen.insert(corrected.lowercased()).inserted else { continue }
            out.append((original: sentence.original, corrected: corrected))
        }
        return out
    }

    /// A screen left open is not study time.
    static let maxCreditedSeconds = 30 * 60

    /// The day credit on Fertig: the words written (as the Schreiben room counts them) and the
    /// time on the screen, capped. Nil when nothing was written.
    static func credit(text: String, seconds: Int) -> (words: Int, seconds: Int)? {
        let words = WritingSentences.wordCount(text)
        guard words > 0 else { return nil }
        return (words, min(max(0, seconds), maxCreditedSeconds))
    }

    /// "3 von 4 Sätzen sauber · 1 prüfen" over a check.
    static func summary(_ check: WritingCheck) -> String {
        let judged = check.okCount + check.fixCount
        var line = "\(check.okCount) von \(judged) \(judged == 1 ? "Satz" : "Sätzen") sauber"
        if check.unsureCount > 0 { line += " · \(check.unsureCount) prüfen" }
        return line
    }
}
