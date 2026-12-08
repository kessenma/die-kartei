//
//  JourneyService.swift
//  german-ai-flashcards
//
//  Assembles „Dein Weg" — the learner's journey — from records the app already keeps. Almost
//  everything here is *derived*, not stored: placement checks carry their own dates, mastered
//  slips their `archivedAt`, badges their earned date, and the never-pruned `StudyDay` log lets
//  streak milestones and level-ups be replayed years later. Only what no record dates (layer
//  completions, comeback words, probe outcomes) arrives via `RecordedMilestone`.
//
//  Earned-only, like the pyramid: placement rows are *blueprint* events — the check drew or
//  redrew the outline — never progress. The moment a retake could manufacture a milestone, the
//  timeline would stop meaning anything.
//
//  Foundation-only and shared with the Android app (DieKarteiCore): the rules read the facts
//  protocols both apps' rows adopt. iOS's call with its SwiftData models is in
//  JourneyService+Platform.swift; a row's colour is a `JourneyTint` name, mapped to a SwiftUI
//  colour in JourneyEvent+Tint.swift.
//

import Foundation

/// What Dein Weg reads from an archived coach item (iOS `ArchivedMemoryItem`, Android's
/// `ArchivedMemoryRecord`).
nonisolated protocol ArchivedMemoryFacts {
    var id: UUID { get }
    var kindRaw: String { get }
    var reasonRaw: String { get }
    var archivedAt: Date { get }
    /// Human-readable primary text (vocab: the German word; slip: "wrong → right").
    var title: String { get }
    /// The encoded original `VocabTouch` / `LexicalSlip`.
    var archivedPayload: Data? { get }
}

nonisolated extension ArchivedMemoryFacts {
    var memoryKind: MemoryKind { MemoryKind(rawValue: kindRaw) ?? .vocab }
    var archiveReason: ArchiveReason { ArchiveReason(rawValue: reasonRaw) ?? .agedOut }
}

extension ArchivedMemoryRecord: ArchivedMemoryFacts {
    var archivedPayload: Data? { payloadData }
}

/// A timeline row's colour, by name (the core has no SwiftUI). JourneyEvent+Tint.swift maps it.
nonisolated enum JourneyTint: Equatable {
    case orange, blue, green, pink, indigo, teal
    case achievement(AchievementAccent)
    case rank(LearnerRank)
}

/// One dated row on the timeline.
struct JourneyEvent: Identifiable {
    let id: String
    let date: Date
    let systemImage: String
    /// Bauhaus icon asset slug (`pyramid-icon-<slug>`), where one exists; SF Symbol otherwise.
    let assetSlug: String?
    let tintName: JourneyTint
    let title: String
    let subtitle: String
}

/// One month of the timeline, newest first.
struct JourneyMonth: Identifiable {
    let id: Date
    let title: String
    let events: [JourneyEvent]
}

@MainActor
enum JourneyService {

    /// Mirrors `CelebrationCenter.streakMilestones` (private there); a run crossing one of these
    /// is worth a timeline row.
    static let streakMilestones = [7, 14, 30, 50, 100, 200, 365]

    // MARK: - Assembly

    static func events(
        studyDays: [some StudyDayCounts],
        attempts: [PlacementAttempt],
        archived: [some ArchivedMemoryFacts],
        badges: [AchievementService.State],
        storyAttempts: [some StoryQuizFacts],
        conversations: [(createdAt: Date, summary: ConversationSummary?)],
        recorded: [RecordedMilestone]
    ) -> [JourneyEvent] {
        var out: [JourneyEvent] = []
        out += startEvent(studyDays)
        out += placementEvents(attempts)
        out += masteredEvents(archived)
        out += badgeEvents(badges)
        out += storyEvents(storyAttempts)
        out += conversationEvent(conversations)
        out += streakEvents(studyDays)
        out += levelEvents(studyDays)
        out += recorded.map(event(for:))
        return out.sorted { $0.date > $1.date }
    }

    /// The timeline's month groups, newest month first and newest row first within one.
    static func months(_ events: [JourneyEvent]) -> [JourneyMonth] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: events) { event in
            calendar.date(from: calendar.dateComponents([.year, .month], from: event.date)) ?? event.date
        }
        return grouped.keys.sorted(by: >).map { key in
            JourneyMonth(id: key,
                         title: monthFormatter.string(from: key),
                         events: grouped[key]?.sorted { $0.date > $1.date } ?? [])
        }
    }

    static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        return formatter
    }()

    // MARK: - Then and now

    /// Where the journey began: the oldest real placement check, or the first study day.
    static func startAnchor(attempts: [PlacementAttempt], studyDays: [some StudyDayCounts]) -> (line: String, detail: String) {
        if let first = attempts.last(where: { !$0.isBeginnerDeclaration }) {
            return ("Eingestuft \(first.result.estimatedLevel.rawValue)",
                    first.takenAt.formatted(date: .abbreviated, time: .omitted))
        }
        if let firstDay = studyDays.filter(\.hasActivity).map(\.dayStart).min() {
            return (BilingualLabel.text("Bei null · from zero"), firstDay.formatted(date: .abbreviated, time: .omitted))
        }
        return ("Bei null · from zero", "Your first session starts the clock")
    }

    /// Today's standing, read from the latest snapshot (with a live fallback before one exists).
    static func nowAnchor(studyDays: [some StudyDayCounts], document: JourneyDocument) -> (line: String, detail: String) {
        let level = ExperienceService.level(for: studyDays)
        let built: Double
        if let latest = document.snapshots.last {
            built = mean(latest.earnedFill)
        } else {
            built = 0
        }
        return ("Level \(level.level) · \(level.rank.germanName)",
                "\(Int((built * 100).rounded())) % built")
    }

    static func trendLine(document: JourneyDocument) -> String? {
        let snapshots = document.snapshots
        guard let first = snapshots.first, let last = snapshots.last, snapshots.count >= 2 else { return nil }
        let from = Int((mean(first.earnedFill) * 100).rounded())
        let to = Int((mean(last.earnedFill) * 100).rounded())
        guard to > from else { return nil }
        return "\(from) % → \(to) % built since \(monthFormatter.string(from: first.takenAt))"
    }

    private static func mean(_ fills: [String: Double]) -> Double {
        guard !fills.isEmpty else { return 0 }
        return fills.values.reduce(0, +) / Double(fills.count)
    }

    /// Words forgotten at least once and re-proven — detectable live but not datable (cards carry
    /// no history), so they get a summary card rather than fake timeline dates.
    static func comebackWords(cards: [some WortschatzCard]) -> [String] {
        var seen = Set<String>()
        return cards
            .filter { $0.lapses > 0 && $0.repetitions >= PyramidService.provenRepetitions }
            .map(\.germanWord)
            .filter { seen.insert($0.lowercased()).inserted }
            .sorted()
    }

    // MARK: - Sources

    private static func startEvent(_ studyDays: [some StudyDayCounts]) -> [JourneyEvent] {
        guard let first = studyDays.filter(\.hasActivity).min(by: { $0.dayStart < $1.dayStart }) else { return [] }
        return [JourneyEvent(
            id: "start", date: first.dayStart,
            systemImage: "square.grid.3x3.bottomleft.filled", assetSlug: "grundstein", tintName: .orange,
            title: "Der erste Stein",
            subtitle: "You started building"
        )]
    }

    /// Blueprint events, one per kept check — including "starting from zero" declarations, which
    /// are real dated decisions. The comparison reads against the next-older check, the same
    /// pairing the placement review uses.
    private static func placementEvents(_ attempts: [PlacementAttempt]) -> [JourneyEvent] {
        // Newest first, as the store hands them out.
        attempts.enumerated().map { index, attempt in
            let previous = index + 1 < attempts.count ? attempts[index + 1] : nil
            if attempt.isBeginnerDeclaration {
                return JourneyEvent(
                    id: "placement-\(attempt.id)", date: attempt.takenAt,
                    systemImage: "square.dashed", assetSlug: "bauplan", tintName: .blue,
                    title: "Von null gestartet",
                    subtitle: "No blueprint — building from scratch"
                )
            }
            let level = attempt.result.estimatedLevel.rawValue
            var subtitle = index == attempts.count - 1
                ? "Where you started — the check drew your first blueprint"
                : "The check redrew the blueprint"
            if let previous, !previous.isBeginnerDeclaration,
               previous.result.estimatedLevel != attempt.result.estimatedLevel {
                subtitle = "\(previous.result.estimatedLevel.rawValue) → \(level) since the last check"
            }
            return JourneyEvent(
                id: "placement-\(attempt.id)", date: attempt.takenAt,
                systemImage: "square.dashed", assetSlug: "bauplan", tintName: .blue,
                title: "Bauplan gezeichnet · \(level)",
                subtitle: subtitle
            )
        }
    }

    private static func masteredEvents(_ archived: [some ArchivedMemoryFacts]) -> [JourneyEvent] {
        archived.filter { $0.archiveReason == .mastered }.map { item in
            JourneyEvent(
                id: "mastered-\(item.id)", date: item.archivedAt,
                systemImage: "checkmark.seal", assetSlug: "gemeistert", tintName: .green,
                title: "«\(item.title)» gemeistert",
                subtitle: "You used it correctly — the coach let it go"
            )
        }
    }

    /// Earned Abzeichen. Caveat: the first-ever badge evaluation seeds silently, so anything
    /// earned *before* gamification landed carries the seed date, not the true one.
    private static func badgeEvents(_ badges: [AchievementService.State]) -> [JourneyEvent] {
        badges.compactMap { state in
            guard state.isEarned, let earnedAt = state.earnedAt else { return nil }
            return JourneyEvent(
                id: "badge-\(state.achievement.id)", date: earnedAt,
                systemImage: state.achievement.systemImage, assetSlug: state.achievement.assetSlug,
                tintName: .achievement(state.achievement.accentName),
                title: "\(state.achievement.germanTitle) · Abzeichen",
                subtitle: state.achievement.englishSubtitle
            )
        }
    }

    /// The first story understood per level — one row each, not one per quiz.
    private static func storyEvents<Attempt: StoryQuizFacts>(_ attempts: [Attempt]) -> [JourneyEvent] {
        let passed = attempts.filter { $0.scorePercentage >= PyramidService.storyPassScore }
        return Dictionary(grouping: passed, by: { $0.levelRaw }).compactMap { levelRaw, group in
            guard let first = group.min(by: { $0.date < $1.date }) else { return nil }
            return JourneyEvent(
                id: "story-\(levelRaw)", date: first.date,
                systemImage: "book.pages", assetSlug: "geschichtenA1", tintName: .pink,
                title: "Erste \(levelRaw)-Geschichte verstanden",
                subtitle: "«\(first.storyTitle)» — your first \(levelRaw) story"
            )
        }
    }

    private static func conversationEvent(_ conversations: [(createdAt: Date, summary: ConversationSummary?)]) -> [JourneyEvent] {
        let first = conversations
            .sorted { $0.createdAt < $1.createdAt }
            .first { ConversationQualityService.isWellHeld($0.summary) }
        guard let first else { return [] }
        return [JourneyEvent(
            id: "conversation-first-well-held", date: first.createdAt,
            systemImage: "bubble.left.and.bubble.right.fill", assetSlug: "spitze", tintName: .green,
            title: "Erstes gutes Gespräch",
            subtitle: "A conversation held well — the peak is speaking"
        )]
    }

    /// Streak milestones replayed from the study log: walk the active days in order and emit a
    /// row whenever a consecutive run first reaches a milestone length.
    private static func streakEvents(_ studyDays: [some StudyDayCounts]) -> [JourneyEvent] {
        let calendar = Calendar.current
        let days = studyDays.filter(\.hasActivity).map(\.dayStart).sorted()
        guard !days.isEmpty else { return [] }

        var out: [JourneyEvent] = []
        var reached: Set<Int> = []
        var run = 0
        var previous: Date?
        for day in days {
            if let previous, let next = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(day, inSameDayAs: next) {
                run += 1
            } else {
                run = 1
            }
            previous = day
            for milestone in streakMilestones where run == milestone && !reached.contains(milestone) {
                reached.insert(milestone)
                out.append(JourneyEvent(
                    id: "streak-\(milestone)", date: day,
                    systemImage: "flame.fill", assetSlug: "flamme", tintName: .orange,
                    title: "\(milestone) Tage am Stück",
                    subtitle: "A \(milestone)-day streak, the first time"
                ))
            }
        }
        return out
    }

    /// Level-ups replayed from the study log's XP. Every level would drown a long timeline, so
    /// rows stop at level 10 except where a level starts a new rank (Kenner, Meister, …).
    private static func levelEvents(_ studyDays: [some StudyDayCounts]) -> [JourneyEvent] {
        let days = studyDays.sorted { $0.dayStart < $1.dayStart }
        var out: [JourneyEvent] = []
        var totalXP = 0
        var level = 1
        for day in days {
            totalXP += ExperienceService.xp(for: day)
            while LearnerLevel.threshold(forLevel: level + 1) <= totalXP {
                level += 1
                let rank = LearnerRank.rank(for: level)
                let isRankStart = rank.firstLevel == level
                guard level <= 10 || isRankStart else { continue }
                out.append(JourneyEvent(
                    id: "level-\(level)", date: day.dayStart,
                    systemImage: "star.fill", assetSlug: "rang", tintName: .rank(rank),
                    title: isRankStart ? "Neuer Rang: \(rank.germanName)" : "Level \(level) erreicht",
                    subtitle: isRankStart ? "\(rank.englishName) — level \(level)" : rank.germanName
                ))
            }
        }
        return out
    }

    private static func event(for milestone: RecordedMilestone) -> JourneyEvent {
        let (icon, slug, tint): (String, String?, JourneyTint) = switch milestone.kind {
        case .layerComplete:  ("checkmark.seal.fill", "schicht-fertig", .green)
        case .comebackWord:   ("arrow.uturn.backward.circle", "zurueckgeholt", .indigo)
        case .stillSolid:     ("checkmark.circle.fill", "sitzt-noch", .teal)
        // Its own mark now: it used to borrow the indigo `zurueckgeholt` icon under an orange
        // tint, which the baked accent ignored — the row read as a comeback, not a setback.
        case .backInTraining: ("figure.strengthtraining.traditional", "zurueck-im-training", .orange)
        }
        return JourneyEvent(
            id: "recorded-\(milestone.id)", date: milestone.date,
            systemImage: icon, assetSlug: slug, tintName: tint,
            title: milestone.title, subtitle: milestone.subtitle
        )
    }
}

// MARK: - „Weißt du es noch?"

/// The one-question probe on Dein Weg: a mastered slip, retired at least 30 days, asked at most
/// once a week (throttled on *answer*, so an ignored card just waits). Picked once per visit so
/// the question can't re-roll mid-answer.
struct JourneyProbe {
    let itemID: UUID
    let slip: LexicalSlip
    let choices: [String]
    let months: Int

    /// Eligible = a mastered, unpinned-payload slip at least 30 days retired.
    static func pick(enabled: Bool, document: JourneyDocument, archived: [some ArchivedMemoryFacts],
                     now: Date = Date()) -> JourneyProbe? {
        guard enabled else { return nil }
        if let asked = document.probe?.lastAskedAt,
           now.timeIntervalSince(asked) < 7 * 86_400 { return nil }
        let cutoff = now.addingTimeInterval(-30 * 86_400)
        let eligible = archived.filter {
            $0.archiveReason == .mastered && $0.memoryKind == .slip && $0.archivedAt < cutoff && $0.archivedPayload != nil
        }
        guard let item = eligible.randomElement(),
              let data = item.archivedPayload,
              let slip = try? JSONDecoder().decode(LexicalSlip.self, from: data)
        else { return nil }
        return JourneyProbe(
            itemID: item.id,
            slip: slip,
            choices: [slip.wrong, slip.right].shuffled(),
            months: max(1, Calendar.current.dateComponents([.month], from: item.archivedAt, to: now).month ?? 1)
        )
    }

    private var monthsText: String { "\(months) month\(months == 1 ? "" : "s")" }

    /// The slip's sentence with the word blanked, when it has one.
    var question: String {
        guard let sentence = slip.sentence, let index = slip.blankIndex else { return "Which form is right?" }
        var words = sentence.split(separator: " ").map(String.init)
        guard words.indices.contains(index) else { return "Which form is right?" }
        words[index] = "____"
        return words.joined(separator: " ")
    }

    func isRight(_ choice: String) -> Bool { choice == slip.right }

    func outcomeLine(right: Bool) -> String {
        right
            ? "Sitzt noch! Still «\(slip.right)», \(monthsText) later."
            : "It's «\(slip.right)» — back with the coach, it'll come around again."
    }

    func footer(answered: Bool) -> String {
        answered
            ? "Answering counts as study. The next check comes along in a week or so."
            : "You mastered this \(monthsText) ago. One tap — right keeps it retired, wrong sends it back to training."
    }

    /// The timeline row an answer leaves.
    func milestone(right: Bool, now: Date = Date()) -> RecordedMilestone {
        right
            ? RecordedMilestone(
                kind: .stillSolid, date: now,
                title: "«\(slip.right)» sitzt noch",
                subtitle: "Still solid, \(monthsText) after the coach let it go"
            )
            : RecordedMilestone(
                kind: .backInTraining, date: now,
                title: "«\(slip.wrong) → \(slip.right)» zurück im Training",
                subtitle: "It slipped away again — the coach has it back"
            )
    }
}
