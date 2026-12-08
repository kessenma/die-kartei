//
//  KasusPath.swift
//  german-ai-flashcards
//
//  Which Kasus steps are done (`KasusProgress`, read from the round history) and where to pick up
//  (`KasusPath.next`, the hub's "Weiter" row). Foundation only, shared with Android: it reads
//  rounds through `KasusRoundFacts`, and the coach's shaky cases come in as focuses.
//

import Foundation

// MARK: - Progress

/// Which steps are done and when each was last played, read from `KasusRound` history. Keyed on
/// (storyID, unit, step), never on a display string. Played at all counts as done: the marks say
/// "you've been here", and the Ergebnis is where the score lives.
struct KasusProgress {
    private struct Key: Hashable {
        let storyID: String
        let unitRaw: String
        let stepRaw: String
    }

    private var latest: [Key: Date] = [:]

    init(rounds: [any KasusRoundFacts]) {
        for round in rounds {
            let key = Key(storyID: round.storyID, unitRaw: round.unitRaw, stepRaw: round.stepRaw)
            if let seen = latest[key], seen >= round.date { continue }
            latest[key] = round.date
        }
    }

    func isDone(storyID: String, unit: KasusUnit, step: KasusRoundStep) -> Bool {
        isDone(storyID: storyID, topicKey: unit.rawValue, step: step)
    }

    func lastPlayed(storyID: String, unit: KasusUnit, step: KasusRoundStep) -> Date? {
        latest[Key(storyID: storyID, unitRaw: unit.rawValue, stepRaw: step.rawValue)]
    }

    /// By the topic key `KasusRound.unitRaw` stores: a unit's raw value, or a topic's own key.
    func isDone(storyID: String, topicKey: String, step: KasusRoundStep) -> Bool {
        latest[Key(storyID: storyID, unitRaw: topicKey, stepRaw: step.rawValue)] != nil
    }

    /// A round of a step with no story has been played in the topic: the Schnellrunde, Bau das
    /// Wort, a Verstehen exercise, a read lesson. Keyed on the step's own round id.
    func drillDone(_ step: KasusRoundStep, topicKey: String) -> Bool {
        isDone(storyID: step.roundID(topicKey: topicKey), topicKey: topicKey, step: step)
    }

    /// The last Markieren or Endungen (or Finden or Einsetzen) of a story. Nil when never played.
    func lastPlayed(storyID: String, unit: KasusUnit) -> Date? {
        [KasusRoundStep.find, .fill].compactMap { lastPlayed(storyID: storyID, unit: unit, step: $0) }.max()
    }

    func isDone(_ story: KasusStory, step: KasusRoundStep) -> Bool {
        guard let unit = story.unit else { return false }
        return isDone(storyID: story.id, unit: unit, step: step)
    }

    func lastPlayed(_ story: KasusStory) -> Date? {
        guard let unit = story.unit else { return nil }
        return lastPlayed(storyID: story.id, unit: unit)
    }

    /// Markieren and Endungen both played: the story's dot fills.
    func isFinished(_ story: KasusStory) -> Bool {
        isDone(story, step: .find) && isDone(story, step: .fill)
    }

    func quickRoundDone(_ unit: KasusUnit) -> Bool {
        drillDone(.quick, topicKey: unit.rawValue)
    }
}

// MARK: - The path

/// The hub's "Weiter · Up next" row. Derived on every render, never stored.
struct KasusHero: Hashable {
    enum Action: Hashable {
        /// Play a story, starting at this step.
        case story(storyID: String, step: KasusStep)
        /// The unit's Schnellrunde.
        case quickRound
        /// Read the unit's lesson (Verstehen).
        case lesson
        /// Play a Verstehen exercise.
        case concept(KasusConceptExercise)
    }

    enum Reason: Hashable {
        /// Rule 1: the coach counts this case as shaky.
        case shaky(GrammarFocus)
        /// Rule 1b: the unit's lesson or Rollen before its first story (Verstehen).
        case understand
        /// Rule 2: a story not played yet.
        case newStory
        /// Rule 3: the first unfinished step from the start unit on.
        case nextStep
        /// Rule 4: everything's done; the story played longest ago.
        case review
    }

    let unit: KasusUnit
    let action: Action
    let reason: Reason
    /// The story's title, for a story action.
    let storyTitle: String?

    var storyID: String? {
        if case .story(let id, _) = action { return id }
        return nil
    }

    var step: KasusStep? {
        if case .story(_, let step) = action { return step }
        return nil
    }

    /// „Der verlorene Schlüssel“ · Endungen, Wiederholen · „Der verlorene Schlüssel“,
    /// Schnellrunde · Nom + Akk + Dat, Lektion · Verstehen, or Rollen · Who does what?.
    var subtitle: String {
        switch action {
        case .story(_, let step):
            let title = "„\(storyTitle ?? unit.germanTitle)“"
            return reason == .review ? "Wiederholen · \(title)" : "\(title) · \(step.germanLabel)"
        case .quickRound:
            return "Schnellrunde · \(unit.casesInPlay.map(\.short).joined(separator: " + "))"
        case .lesson:
            return "Lektion · Verstehen"
        case .concept(let exercise):
            return BilingualLabel.text(de: exercise.germanTitle, en: exercise.englishTitle)
        }
    }

    /// What to launch for a drill action: the unit's Schnellrunde, or a Verstehen exercise.
    var drillSession: GrammarDrillSession? {
        switch action {
        case .quickRound:            GrammarDrillSession(kind: .quick, topic: .kasus(unit))
        case .concept(let exercise): GrammarDrillSession(kind: exercise.kind, topic: .kasus(unit))
        case .story, .lesson:        nil
        }
    }

    /// What to launch for a story action.
    var storySession: KasusSession? {
        guard case .story(let id, let step) = action else { return nil }
        return KasusSession(storyID: id, unit: unit, startStep: step)
    }
}

enum KasusPath {

    /// Where to pick up, first rule that fits:
    ///   1. a shaky akk/dat/gen case whose unit has a story → that unit's least-recently-played
    ///      story (Lesen if it was never played, else Einsetzen, the step that moves the skill);
    ///   1b. with `concepts`: before a unit's first story, its lesson while unread, then Rollen
    ///      while unplayed (Verstehen: the idea before the worksheet);
    ///   2. an unplayed story, the start unit's first;
    ///   3. the first unfinished step from the start unit on (Markieren, Endungen, Schnellrunde);
    ///   4. the story played longest ago, "Wiederholen".
    /// The start unit comes from the learner's level (A1 → Nominativ, A2 → Akkusativ,
    /// B1+ → Dativ); nothing is ever written back.
    /// `shaky`: the coach's shaky focuses (`LearnerMemoryService.shakyFocuses`); iOS calls
    /// `next(profile:…)` in KasusService.swift, which reads them from the profile.
    static func next(shaky: [GrammarFocus], level: CEFRLevel, rounds: [any KasusRoundFacts],
                     bank: KasusStoryBank, concepts: KasusConceptBank? = nil) -> KasusHero {
        let progress = KasusProgress(rounds: rounds)
        let start = KasusUnit.start(for: level)
        let path = Array(KasusUnit.allCases.drop { $0 != start })

        func hero(_ story: KasusStory, _ unit: KasusUnit, _ step: KasusStep, _ reason: KasusHero.Reason) -> KasusHero {
            KasusHero(unit: unit, action: .story(storyID: story.id, step: step), reason: reason,
                      storyTitle: story.title)
        }

        // 1. A shaky case with a story.
        for focus in shaky {
            guard let unit = KasusUnit.allCases.first(where: { $0.focus == focus }) else { continue }
            let stories = bank.stories(for: unit)
            guard let story = stories.min(by: {
                (progress.lastPlayed($0) ?? .distantPast) < (progress.lastPlayed($1) ?? .distantPast)
            }) else { continue }
            let step: KasusStep = progress.lastPlayed(story) == nil ? .lesen : .einsetzen
            return hero(story, unit, step, .shaky(focus))
        }

        // 2. An unplayed story, from the start unit on, then any earlier one. With the Verstehen
        //    items in hand (1b), a unit's lesson and Rollen come before its first story.
        let unitOrder = path + KasusUnit.allCases.filter { !path.contains($0) }
        for unit in unitOrder {
            if let story = bank.stories(for: unit).first(where: { progress.lastPlayed($0) == nil }) {
                if let concepts {
                    if !progress.lessonRead(unit) {
                        return KasusHero(unit: unit, action: .lesson, reason: .understand, storyTitle: nil)
                    }
                    if concepts.offers(.roles, for: unit), !progress.conceptDone(unit, .roles) {
                        return KasusHero(unit: unit, action: .concept(.roles), reason: .understand, storyTitle: nil)
                    }
                }
                return hero(story, unit, .lesen, .newStory)
            }
        }

        // 3. The first unfinished step from the start unit on.
        for unit in path {
            for story in bank.stories(for: unit) {
                if !progress.isDone(story, step: .find) { return hero(story, unit, .finden, .nextStep) }
                if !progress.isDone(story, step: .fill) { return hero(story, unit, .einsetzen, .nextStep) }
            }
            if !progress.quickRoundDone(unit) {
                return KasusHero(unit: unit, action: .quickRound, reason: .nextStep, storyTitle: nil)
            }
        }

        // 4. The story played longest ago.
        let played = bank.stories.compactMap { story in progress.lastPlayed(story).map { (story, $0) } }
        if let oldest = played.min(by: { $0.1 < $1.1 })?.0, let unit = oldest.unit {
            return hero(oldest, unit, .lesen, .review)
        }
        return KasusHero(unit: start, action: .quickRound, reason: .review, storyTitle: nil)
    }
}
