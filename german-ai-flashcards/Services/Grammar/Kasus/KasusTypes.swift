//
//  KasusTypes.swift
//  german-ai-flashcards
//
//  The values the Kasus engine passes between a story, its screens and `KasusService`: the hint
//  ladder, the story player's steps and session, the Endungen blanks, a pick's grade, one answer
//  and a finished round. Foundation only, so the Android app compiles the same file
//  (DieKarteiCore); the service that records rounds into SwiftData stays in KasusService.swift.
//

import Foundation

// MARK: - Hint level

/// The Endungen hint ladder, most help first. One control, remembered in `kasus.hintLevel`.
enum KasusHintLevel: String, CaseIterable, Identifiable {
    /// Lernhilfe: the case table in the exercise with the focused gap's cell highlighted (its
    /// case row, its gender column, the ending showing), the gender and case chips, the gender
    /// tag, the trigger underlined and fewer buttons. Practically the answer, so it never counts.
    case lern
    /// The case table (no highlight), the gender tag, the trigger underlined, and only the noun's
    /// own gender on the buttons.
    case viel
    /// The m/f/n/pl tag after the noun; the whole family on the buttons.
    case genus
    /// Nothing shown. A Tipp button reveals trigger → gender → case → answer.
    case ohne

    var id: String { rawValue }

    /// `@AppStorage` key. Empty (never set) means "follow the learner's level".
    static let storageKey = "kasus.hintLevel"

    var germanLabel: String {
        switch self {
        case .lern:  "Lernhilfe"
        case .viel:  "Viel Hilfe"
        case .genus: "Genus-Hilfe"
        case .ohne:  "Ohne Hilfe"
        }
    }

    var englishLabel: String {
        switch self {
        case .lern:  "Learning help"
        case .viel:  "Lots of help"
        case .genus: "Gender shown"
        case .ohne:  "No hints"
        }
    }

    /// Genus-Hilfe at A1–A2, Ohne Hilfe from B1. Read from the level anchor, never written back.
    static func defaultLevel(for level: CEFRLevel) -> KasusHintLevel {
        switch level {
        case .a1, .a2:          .genus
        case .b1, .b2, .c1:     .ohne
        }
    }

    /// The stored choice, or the level's default when there is none. For a view holding
    /// `@AppStorage(KasusHintLevel.storageKey) var raw = ""`.
    static func resolve(stored raw: String, level: CEFRLevel) -> KasusHintLevel {
        KasusHintLevel(rawValue: raw) ?? defaultLevel(for: level)
    }

    static func current(level: CEFRLevel, defaults: UserDefaults = SharedDefaults.store) -> KasusHintLevel {
        resolve(stored: defaults.string(forKey: storageKey) ?? "", level: level)
    }

    /// "Noch mal · eine Stufe schwerer". Nil at the top.
    var harder: KasusHintLevel? {
        switch self {
        case .lern:  .viel
        case .viel:  .genus
        case .genus: .ohne
        case .ohne:  nil
        }
    }

    /// Lernhilfe and Viel Hilfe show so much that no answer given there moves the coach.
    var neverCountsTowardSkill: Bool { self == .lern || self == .viel }

    /// Both show the case table in the exercise; Lernhilfe also highlights the gap's cell.
    var showsCaseTable: Bool { self == .lern || self == .viel }
}

// MARK: - Steps and sessions

/// The story player's screens, in order. Only Markieren (`finden`) and Endungen (`einsetzen`) are
/// scored; the case names are older than the exercises they now stand for.
enum KasusStep: String, CaseIterable, Identifiable {
    case lesen, finden, einsetzen, ergebnis

    var id: String { rawValue }

    var germanLabel: String {
        switch self {
        case .lesen:     "Lesen"
        case .finden:    "Markieren"
        case .einsetzen: "Endungen"
        case .ergebnis:  "Ergebnis"
        }
    }

    var englishLabel: String {
        switch self {
        case .lesen:     "Read"
        case .finden:    "Mark the case"
        case .einsetzen: "Fill in the endings"
        case .ergebnis:  "Result"
        }
    }

    /// What the step records as, if it records at all.
    var roundStep: KasusRoundStep? {
        switch self {
        case .finden:           .find
        case .einsetzen:        .fill
        case .lesen, .ergebnis: nil
        }
    }
}

/// The payload for launching a story via `Activity.kasusStory`.
struct KasusSession: Identifiable {
    let id = UUID()
    let storyID: String
    /// The unit the story is played in; what its rounds are filed under.
    let unit: KasusUnit
    /// "Noch mal · gemischt": Einsetzen blanks every case in play, not just the unit's own.
    var mixed: Bool = false
    var startStep: KasusStep = .lesen
    /// Set only by the DEBUG launch arguments, so a simulator that can't tap can still show a
    /// filled-in screen. Nil in every real session.
    var prefill: KasusPrefill? = nil
    /// A tutor-written story travels with its session (`GeneratedKasusStory.story`); a bundled one
    /// is looked up by id.
    var generated: KasusStory? = nil

    var story: KasusStory? { generated ?? KasusStoryBank.bundled.story(id: storyID) }

    /// A session for a tutor-written story: its rounds file under the story's id.
    init(generated story: KasusStory, unit: KasusUnit, startStep: KasusStep = .lesen) {
        storyID = story.id
        self.unit = unit
        self.startStep = startStep
        generated = story
    }

    init(storyID: String, unit: KasusUnit, mixed: Bool = false, startStep: KasusStep = .lesen,
         prefill: KasusPrefill? = nil) {
        self.storyID = storyID
        self.unit = unit
        self.mixed = mixed
        self.startStep = startStep
        self.prefill = prefill
    }
}

/// Answers and a hint level to start a screen with, for screenshots. DEBUG launch arguments only.
struct KasusPrefill: Hashable {
    enum Answers: String, Hashable {
        /// Every mark and every blank right.
        case right
        /// Roughly one in three wrong: gender slips where the form allows one, case misses,
        /// wrong brushes and misses in Finden.
        case mixed
    }

    var answers: Answers?
    var hint: KasusHintLevel?
    /// Both exercises' feedback mode for that launch, without overwriting the stored ones.
    var feedback: KasusFeedbackMode? = nil
    /// `-kasus.debugSeed <n>`: the drill shell composes its round from this seed, so a screenshot
    /// gets the same questions every launch.
    var seed: UInt64? = nil

    #if DEBUG
    /// `-kasus.debugAnswers right|mixed`, `-kasus.debugHint lern|viel|genus|ohne` and
    /// `-kasus.debugFeedback sofort|amEnde`. Nil when none is set.
    static func fromLaunchArguments(_ defaults: UserDefaults = SharedDefaults.store) -> KasusPrefill? {
        let answers = defaults.string(forKey: "kasus.debugAnswers").flatMap { Answers(rawValue: $0.lowercased()) }
        let hint = defaults.string(forKey: "kasus.debugHint").flatMap { KasusHintLevel(rawValue: $0.lowercased()) }
        let feedback = defaults.string(forKey: "kasus.debugFeedback").flatMap(KasusFeedbackMode.parse)
        let seed = defaults.string(forKey: "kasus.debugSeed").flatMap { UInt64($0) }
        guard answers != nil || hint != nil || feedback != nil || seed != nil else { return nil }
        return KasusPrefill(answers: answers, hint: hint, feedback: feedback, seed: seed)
    }
    #endif
}

/// A story validated once for a session: the located targets every step renders, and the story
/// as numbered sentences with every word classified for Markieren.
struct KasusPlayableStory {
    let story: KasusStory
    let report: KasusReport
    /// The numbered sentences both story exercises show (Lesen keeps the paragraphs).
    let numbered: KasusNumberedStory

    init(story: KasusStory, report: KasusReport, lexicon: some KasusLexicon) {
        self.story = story
        self.report = report
        numbered = KasusNumberedStory.build(story: story, targets: report.located, lexicon: lexicon)
    }

    /// Every target found in the text, in reading order.
    var targets: [KasusLocatedTarget] { report.located }
    /// The ones Markieren may count and score.
    var gradable: [KasusLocatedTarget] { report.located.filter(\.gradable) }
    var sentences: [KasusSentence] { numbered.sentences }

    func target(_ index: Int) -> KasusLocatedTarget? {
        report.located.first { $0.index == index }
    }
}

// MARK: - Einsetzen blanks

/// One Einsetzen blank: a target's determiner, the buttons for it, and what the hint level shows.
struct KasusBlank: Identifiable, Hashable {
    let target: KasusLocatedTarget
    let hintLevel: KasusHintLevel
    /// The buttons, in the endings table's order and capitalised like the word they replace
    /// („Der“ at a sentence start). The answer is always among them.
    let options: [String]

    var id: Int { target.index }
    var kasus: GrammarCase { target.kasus }
    var genus: Gender { target.genus }
    /// The determiner as written. Grade with `KasusService.grade(_:for:)`, which ignores case.
    var answer: String { target.answer }

    /// Viel Hilfe and Genus-Hilfe: the raised m/f/n/pl tag after the noun, in `Gender.color`.
    var showsGenderTag: Bool { hintLevel != .ohne }
    /// Lernhilfe and Viel Hilfe: the trigger gets an underline (`target.triggerRange`). Not on a
    /// bare time phrase, where the verb next to it isn't what decides.
    var underlinesTrigger: Bool { hintLevel.showsCaseTable && !isBareTimePhrase }
    /// A time phrase with no preposition („jeden Tag“): being a time phrase is what makes it
    /// Akkusativ, so there's no deciding word to point at, and the Tipp says so instead.
    var isBareTimePhrase: Bool { target.spec.reason == .time && target.preposition == nil }
    /// Ohne Hilfe, for a noun that reads the same in the plural (Schlüssel): a sg/pl tag, since
    /// the article is the only thing that would otherwise say which.
    var showsNumberTag: Bool { hintLevel == .ohne && target.numberAmbiguous }
    var numberTag: String { genus == .plural ? "pl" : "sg" }
}

/// How far the Ohne Hilfe Tipp button went before the first pick.
nonisolated enum KasusTipp: Int, CaseIterable, Comparable, Hashable {
    case none, trigger, gender, kasus, answer

    static func < (a: KasusTipp, b: KasusTipp) -> Bool { a.rawValue < b.rawValue }

    /// The next thing a tap reveals. Nil once the answer is showing.
    var next: KasusTipp? { KasusTipp(rawValue: rawValue + 1) }

    /// Showing the case (or the answer) makes the pick scaffolded. The trigger and the gender
    /// don't: they leave the case for the learner to work out.
    var revealsCase: Bool { self >= .kasus }
}

/// What a first pick was.
nonisolated enum KasusPickOutcome: Hashable {
    case right
    /// The right case for another singular gender („dem“ for „der“ in „in ___ Tasche“). Carries
    /// the gender whose form was picked, when there is one. A form the noun's own gender takes in
    /// another case („der“ for „dem Boden“) is a case miss, never a slip.
    case genderSlip(Gender?)
    /// The right case in the plural, on a noun that reads the same in the plural („die“ for
    /// „den“ in „nimmt ___ Schlüssel“).
    case numberSlip
    case caseMiss

    var isRight: Bool { self == .right }
    var isGenderSlip: Bool {
        if case .genderSlip = self { return true }
        return false
    }
    /// Right case, wrong gender or number: it says nothing about the case.
    var isSlip: Bool { isGenderSlip || self == .numberSlip }
}

// MARK: - Finden marks

/// A gradable target after the old Finden's Prüfen. Markieren grades words instead
/// (`KasusMarkVerdict`); this stays until the brush-sorting view is gone.
enum KasusFindMark: Hashable {
    /// Painted with its own case's brush.
    case right
    /// Painted with another brush, or painted at all when its case has no brush in this unit
    /// (so painting everything never scores 100%).
    case wrongPick(painted: GrammarCase)
    /// Its case has a brush, and it wasn't painted.
    case missed
}

extension KasusPickOutcome {
    /// The stored form of an Einsetzen pick's grade.
    var itemOutcome: KasusItemOutcome {
        switch self {
        case .right:       .right
        case .genderSlip:  .genderSlip
        case .numberSlip:  .numberSlip
        case .caseMiss:    .caseMiss
        }
    }
}

// MARK: - Round results

/// One answer, as `recordRound` needs it.
nonisolated struct KasusItemResult: Hashable {
    let kasus: GrammarCase
    let genus: Gender
    /// Right on the first pick (Endungen, Schnellrunde), every word marked (Markieren), or painted
    /// with the right brush (the old Finden).
    let firstTry: Bool
    /// Right case, wrong gender (or wrong number on a noun like Schlüssel). Practice for the
    /// streak, but it says nothing about the case.
    var slip: Bool = false
    /// How far the Tipp went before the first pick (Ohne Hilfe only).
    var tipp: KasusTipp = .none
    /// The story target, for "misses in their sentences". Nil for Schnellrunde items.
    var targetIndex: Int? = nil
    /// The round history's copy of this answer: its sentence, the pick and why. Nil in the debug
    /// checks' synthetic rounds.
    var record: KasusRoundItem? = nil
    /// Lösung zeigen showed the answer before the learner gave one. Never counts, and isn't
    /// answered for the streak.
    var revealed: Bool = false
    /// Am Ende: the gap was still empty at Prüfen. Asked, but not answered.
    var unanswered: Bool = false
    /// The answer was given with the article table pinned over the round (the question-mark
    /// menu's „Keep table visible“), so the cell was on screen: practice, never evidence.
    var scaffolded: Bool = false

    /// The learner gave an answer (right or wrong): what the streak counts.
    var isAnswered: Bool { !revealed && !unanswered }
}

/// A finished Markieren, Endungen or Schnellrunde (or an old Finden or Einsetzen), handed to
/// `KasusService.recordRound`.
struct KasusRoundResult {
    /// The story's id, or the step's `roundID(topicKey:)` for a round with no story.
    let storyID: String
    /// What the round files under (`KasusRound.unitRaw`): a unit of the case path, or a topic.
    let topic: GrammarTopic
    let step: KasusRoundStep
    /// Einsetzen only.
    var hintLevel: KasusHintLevel? = nil
    let items: [KasusItemResult]
    let durationSeconds: Int
    /// The old Finden only: how many phrases were painted. The unpainted ones are in `items` (as
    /// missed) for the score, but nobody answered them.
    var paintedCount: Int? = nil
    /// Markieren and Endungen: which mode the round ran in.
    var feedbackMode: KasusFeedbackMode? = nil
    /// Markieren: the case the round asked.
    var markCase: GrammarCase? = nil
    /// Markieren: the word counts behind the class sheet's score. When set, it, not `items`, is
    /// what the counts, the score and the per-case tally read: `items` are phrase-level history.
    var markScore: KasusMarkScore? = nil
    /// Lösung zeigen was tapped before the round was recorded (Endungen in Sofort, giving up on
    /// the last gaps). After recording, `KasusService.markAnswersShown(roundID:in:)` flags it.
    var revealedAnswers: Bool = false
    /// Ties the stored `KasusRound` to this result, so Lösung zeigen can find it later. Use the
    /// round's own id (`KasusMarkRound.id`, `KasusEndingsRound.id`).
    var id: UUID = UUID()

    /// Markieren: the words to find. Otherwise one per item.
    var askedCount: Int { markScore?.caseWords ?? items.count }
    /// What the streak and XP count. Markieren: the words to find (recognition, like the old
    /// Finden's painted phrases), or none when nothing was marked (Prüfen straight away, to see
    /// the answers). Otherwise every answer the learner gave: an empty gap or one Lösung zeigen
    /// filled in isn't one.
    var answeredCount: Int {
        if let markScore { return markScore.right + markScore.wrong > 0 ? markScore.caseWords : 0 }
        return paintedCount ?? items.filter(\.isAnswered).count
    }
    /// Markieren: the words marked right. Otherwise the items right on the first pick.
    var firstTryCount: Int { markScore?.right ?? items.filter(\.firstTry).count }
    /// Markieren: words marked wrong. Zero everywhere else.
    var wrongCount: Int { markScore?.wrong ?? 0 }
    /// Markieren: the class sheet's max(0, right − wrong) / words. Otherwise the first-try share.
    var score: Double {
        if let markScore { return markScore.fraction }
        return items.isEmpty ? 0 : Double(firstTryCount) / Double(items.count)
    }

    /// First tries per case. Markieren: its one case, with the class sheet's points (right minus
    /// wrong), so the case bars agree with the score and marking everything fills nothing.
    var perCase: [GrammarCase: KasusCaseTally] {
        if let markScore, let markCase {
            return [markCase: .init(asked: markScore.caseWords, firstTry: markScore.points)]
        }
        return items.reduce(into: [:]) { tally, item in
            tally[item.kasus, default: .init()].asked += 1
            if item.firstTry { tally[item.kasus, default: .init()].firstTry += 1 }
        }
    }

    /// Something to record: an answer, or a marking round with words to find.
    var isEmpty: Bool { items.isEmpty && (markScore?.caseWords ?? 0) == 0 }

    /// The unit, for a round of the case path; nil for a topic that isn't a case.
    var unit: KasusUnit? { topic.unit }
}

extension KasusRoundResult {
    /// A round of the case path, filed under its unit. The memberwise labels, so every caller
    /// that names a unit keeps reading as before.
    init(storyID: String, unit: KasusUnit, step: KasusRoundStep, hintLevel: KasusHintLevel? = nil,
         items: [KasusItemResult], durationSeconds: Int, paintedCount: Int? = nil,
         feedbackMode: KasusFeedbackMode? = nil, markCase: GrammarCase? = nil, markScore: KasusMarkScore? = nil,
         revealedAnswers: Bool = false, id: UUID = UUID()) {
        self.init(storyID: storyID, topic: .kasus(unit), step: step, hintLevel: hintLevel, items: items,
                  durationSeconds: durationSeconds, paintedCount: paintedCount, feedbackMode: feedbackMode,
                  markCase: markCase, markScore: markScore, revealedAnswers: revealedAnswers, id: id)
    }
}

/// One `applyDrillResult` call `recordRound` made.
struct KasusSkillMove: Hashable {
    let focus: GrammarFocus
    let correct: Int
    let total: Int
}

// MARK: - Feedback mode per exercise

extension KasusFeedbackMode {
    /// The `@AppStorage` key for an exercise: `.find` is Markieren, `.fill` Endungen (the
    /// Schnellrunde has no mode and reads as Endungen).
    static func storageKey(for step: KasusRoundStep) -> String {
        step == .find ? markStorageKey : endingsStorageKey
    }

    /// Markieren: Am Ende. Endungen: Sofort.
    static func defaultMode(for step: KasusRoundStep) -> KasusFeedbackMode {
        step == .find ? markDefault : endingsDefault
    }

    static func current(for step: KasusRoundStep, defaults: UserDefaults = SharedDefaults.store) -> KasusFeedbackMode {
        resolve(stored: defaults.string(forKey: storageKey(for: step)) ?? "", default: defaultMode(for: step))
    }
}
