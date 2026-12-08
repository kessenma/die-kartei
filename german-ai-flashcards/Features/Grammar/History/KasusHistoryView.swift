//
//  KasusHistoryView.swift
//  german-ai-flashcards
//
//  Verlauf · Your rounds: every scored grammar round, newest first and grouped by day, so a
//  round's result is still there after its Ergebnis has closed.
//
//    Fälle            Markieren, Endungen and Schnellrunde (`KasusRound`, and the older Finden and
//                     Einsetzen); a tap opens the answers
//    Der · Die · Das  the article game (`ArticleRound`): score and count
//    Präpositionen    the Kasus drill (`PrepositionRound`): score and count
//
//  Filter pills on top (Alle · Fälle · Der · Die · Das · Präpositionen · Reflexiv), then an all-time strip
//  with the first-try share per case. A unit screen's "Alle anzeigen" opens it for that unit only,
//  without the pills. The hub's Verlauf row and the unit screen's "Deine Runden" reuse the rows.
//

import SwiftUI
import SwiftData

// MARK: - Entries

/// iOS's rows: the SwiftData models, keyed by their persistent ids.
extension GrammarHistoryEntry {
    init(_ round: KasusRound) {
        self.init(id: round.persistentModelID, source: .kasus(round))
    }

    /// Every listed round, newest first.
    static func all(kasus: [KasusRound], articles: [ArticleRound],
                    prepositions: [PrepositionRound]) -> [GrammarHistoryEntry] {
        let entries = kasus.filter(\.isListed).map { GrammarHistoryEntry($0) }
            + articles.map { GrammarHistoryEntry(id: $0.persistentModelID, source: .article($0)) }
            + prepositions.map { GrammarHistoryEntry(id: $0.persistentModelID, source: .preposition($0)) }
        return entries.sorted { $0.date > $1.date }
    }
}

extension ArticleRound: GrammarDrillRoundFacts {}
extension PrepositionRound: GrammarDrillRoundFacts {}

extension KasusRound {
    /// „Der verlorene Schlüssel“, or Schnellrunde (· Dativ) (`historyTitle`, KasusHistoryRows.swift).
    /// A tutor-written story's title comes from the store when a context is given, while the story
    /// is kept; after it's deleted, the unit's name.
    @MainActor func displayTitle(showsUnit: Bool, in context: ModelContext? = nil) -> String {
        historyTitle(showsUnit: showsUnit) { id in context.flatMap { KasusStoryStore.title(id: id, in: $0) } }
    }
}

// MARK: - Verlauf

struct KasusHistoryView: View {
    /// Set by a unit or topic screen's "Alle anzeigen": only that topic's rounds, and no pills.
    var topic: GrammarTopic? = nil

    init(topic: GrammarTopic? = nil) {
        self.topic = topic
    }

    init(unit: KasusUnit) {
        self.init(topic: .kasus(unit))
    }

    @Query(sort: \KasusRound.date, order: .reverse) private var kasusRounds: [KasusRound]
    @Query(sort: \ArticleRound.date, order: .reverse) private var articleRounds: [ArticleRound]
    @Query(sort: \PrepositionRound.date, order: .reverse) private var prepositionRounds: [PrepositionRound]
    @Environment(\.appTheme) private var appTheme
    @Environment(\.modelTheme) private var modelTheme

    @State private var filter: GrammarHistoryFilter = .alle

    private var entries: [GrammarHistoryEntry] {
        if let topic {
            return kasusRounds
                .filter { $0.isListed && $0.unitRaw == topic.key }
                .map { GrammarHistoryEntry($0) }
        }
        let all = GrammarHistoryEntry.all(kasus: kasusRounds, articles: articleRounds,
                                          prepositions: prepositionRounds)
        return filter == .alle ? all : all.filter { $0.kind == filter }
    }

    /// The entries by calendar day, newest day first.
    private func days(_ entries: [GrammarHistoryEntry]) -> [(day: Date, entries: [GrammarHistoryEntry])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0] ?? []) }
    }

    var body: some View {
        let entries = entries
        List {
            if topic == nil {
                Section {
                    filterPills
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                .listSectionSpacing(.compact)
            }
            if entries.isEmpty {
                Section {
                    ContentUnavailableView(
                        String.bi("Noch keine Runden · No rounds yet"),
                        systemImage: "clock.arrow.circlepath",
                        description: Text(emptyDescription)
                    )
                }
                .themedListRow()
            } else {
                summarySection(entries).themedListRow()
                ForEach(days(entries), id: \.day) { day in
                    daySection(day.day, entries: day.entries).themedListRow()
                }
            }
        }
        .themedListScreen()
        .navigationTitle(topic.map { "Deine Runden · \($0.germanTitle)" } ?? String.bi("Verlauf · Your rounds"))
        .navigationBarTitleDisplayMode(.inline)
        .contentMargins(.top, 8, for: .scrollContent)
    }

    private var emptyDescription: String {
        switch (topic, filter) {
        case (.some, _):        "Play a story or the Schnellrunde. Every scored round shows up here with its answers."
        case (nil, .artikel):   "Rounds of der · die · das show up here."
        case (nil, .praepositionen): "Rounds of the preposition drill show up here."
        case (nil, .reflexiv):  "Rounds of the reflexive verbs show up here."
        default:                "Play a story, a Schnellrunde, der · die · das or the preposition drill. Every scored round shows up here."
        }
    }

    // MARK: Pills

    /// A topic's pill shows once a round of its kind exists.
    private var shownFilters: [GrammarHistoryFilter] {
        let present = Set(kasusRounds.filter(\.isListed).map { GrammarHistoryEntry($0).kind })
        return GrammarHistoryFilter.allCases.filter { $0.isAlwaysShown || present.contains($0) }
    }

    private var filterPills: some View {
        let accent = appTheme.accent(model: modelTheme)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(shownFilters) { option in
                    FilterPill(label: option.label, tint: accent, isOn: filter == option,
                               showsClearGlyph: false) {
                        filter = option
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: Summary

    private func summarySection(_ entries: [GrammarHistoryEntry]) -> some View {
        let asked = entries.reduce(0) { $0 + $1.asked }
        let firstTry = entries.reduce(0) { $0 + $1.firstTry }
        // The case path only: a reflexive pick (sich, uns, euch) can't demonstrate a case.
        let perCase = entries.reduce(into: [GrammarCase: KasusCaseTally]()) { totals, entry in
            guard case .kasus(let round) = entry.source, round.unit != nil else { return }
            for (kasus, tally) in round.perCase {
                totals[kasus, default: .init()].asked += tally.asked
                totals[kasus, default: .init()].firstTry += tally.firstTry
            }
        }
        return Section {
            GrammarCaseSummary(rounds: entries.count, answers: asked, firstTry: firstTry, perCase: perCase)
        } header: {
            BiText("Insgesamt · All time")
                .themedSectionHeader()
        } footer: {
            if !perCase.isEmpty {
                Text("The bars count first tries per case, over every story and Schnellrunde in this list.")
            }
        }
    }

    // MARK: Days

    private func daySection(_ day: Date, entries: [GrammarHistoryEntry]) -> some View {
        let asked = entries.reduce(0) { $0 + $1.asked }
        let firstTry = entries.reduce(0) { $0 + $1.firstTry }
        return Section {
            ForEach(entries) { entry in
                row(entry)
            }
        } header: {
            HStack {
                Text(KasusHistoryFormat.dayTitle(day))
                Spacer()
                Text("\(firstTry)/\(asked)")
                    .monospacedDigit()
            }
            .themedSectionHeader()
        }
    }

    @ViewBuilder
    private func row(_ entry: GrammarHistoryEntry) -> some View {
        switch entry.source {
        case .kasus(let round):
            NavigationLink {
                KasusRoundDetailView(round: round)
            } label: {
                KasusRoundRow(round: round, showsUnit: topic == nil, groupedByDay: true)
            }
        case .article(let round):
            drillRow(.article, detail: round.topic, asked: round.questionCount,
                     firstTry: round.firstTryCount, seconds: round.durationSeconds)
        case .preposition(let round):
            drillRow(.preposition, detail: round.topic, asked: round.questionCount,
                     firstTry: round.firstTryCount, seconds: round.durationSeconds)
        }
    }

    /// 10 nouns · 1m 1s
    /// A round of one of the two drills that keep their own model. The name and symbol come from
    /// `GrammarDrillFamily`, so Verlauf and the Fortschritt pane never name the same drill twice.
    private func drillRow(_ family: GrammarDrillFamily, detail: String, asked: Int,
                          firstTry: Int, seconds: Int) -> some View {
        DrillRoundRow(
            title: family.germanTitle,
            detail: detail,
            counts: drillCounts(asked, noun: family.countNoun, seconds: seconds),
            symbol: family.symbol,
            firstTry: firstTry, asked: asked
        )
    }

    private func drillCounts(_ count: Int, noun: String, seconds: Int) -> String {
        seconds > 0 ? "\(count) \(noun) · \(KasusHistoryFormat.duration(seconds))" : "\(count) \(noun)"
    }
}

// MARK: - DEBUG

#if DEBUG
/// `-kasus.debugOpen history|round|round-mark`: Verlauf, the newest Kasus round's detail, or the
/// newest Markieren round's, since this simulator can't tap its way there. Pair with
/// `-kasus.debugSeedRounds 1` on a fresh store.
enum KasusHistoryDebugScreen: String, Identifiable {
    case history, round
    case roundMark = "round-mark"

    var id: String { rawValue }

    static func fromLaunchArguments(_ defaults: UserDefaults = .standard) -> KasusHistoryDebugScreen? {
        defaults.string(forKey: "kasus.debugOpen").flatMap { KasusHistoryDebugScreen(rawValue: $0.lowercased()) }
    }
}

/// What the debug sheet shows: Verlauf, the newest round that kept its answers, or the newest
/// Markieren round that did (one with a miss or a wrong mark first, so there is something to see).
struct KasusHistoryDebugView: View {
    let screen: KasusHistoryDebugScreen

    @Query(sort: \KasusRound.date, order: .reverse) private var rounds: [KasusRound]

    var body: some View {
        switch screen {
        case .history:
            KasusHistoryView()
        case .round:
            detail(rounds.first(where: { $0.isListed && $0.itemsData != nil }) ?? rounds.first)
        case .roundMark:
            let marking = rounds.filter { $0.isListed && $0.isMarkingRound && $0.itemsData != nil }
            detail(marking.first { $0.firstTryCount < $0.askedCount || $0.wrongCount > 0 } ?? marking.first)
        }
    }

    @ViewBuilder
    private func detail(_ round: KasusRound?) -> some View {
        if let round {
            KasusRoundDetailView(round: round)
        } else {
            ContentUnavailableView("No Kasus rounds", systemImage: "clock.arrow.circlepath",
                                   description: Text("Launch with -kasus.debugSeedRounds 1 first."))
        }
    }
}
#endif

// MARK: - Previews

#Preview("Verlauf · 4 themes") {
    let container = KasusHistoryPreview.container()
    return TabView {
        ForEach(AppTheme.allCases) { theme in
            NavigationStack {
                KasusHistoryView()
            }
            .environment(\.appTheme, theme)
            .tabItem { Text(theme.label) }
        }
    }
    .modelContainer(container)
}

#Preview("Verlauf · empty") {
    NavigationStack {
        KasusHistoryView()
    }
    .inMemoryModelContainer(for: [KasusRound.self, ArticleRound.self, PrepositionRound.self, GeneratedKasusStory.self])
}

/// A small in-memory history for the previews: two story steps, a Schnellrunde, and one round of
/// each drill.
enum KasusHistoryPreview {
    static func container() -> ModelContainer {
        let container = try! ModelContainer(
            for: KasusRound.self, ArticleRound.self, PrepositionRound.self,
            LearnerProfile.self, StudyDay.self, GeneratedKasusStory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        let context = container.mainContext
        let now = Date()
        context.insert(KasusRound(
            storyID: "ks-dat-a2-schluessel", unitRaw: KasusUnit.dativ.rawValue, stepRaw: KasusRoundStep.fill.rawValue,
            hintLevelRaw: KasusHintLevel.genus.rawValue, askedCount: 9, firstTryCount: 7, durationSeconds: 192,
            perCase: [.dativ: .init(asked: 9, firstTry: 7)], items: sampleItems,
            date: now.addingTimeInterval(-3_600)
        ))
        context.insert(KasusRound(
            storyID: "ks-dat-a2-schluessel", unitRaw: KasusUnit.dativ.rawValue, stepRaw: KasusRoundStep.find.rawValue,
            askedCount: 26, firstTryCount: 20, durationSeconds: 245,
            perCase: [.nominativ: .init(asked: 6, firstTry: 6), .akkusativ: .init(asked: 11, firstTry: 8),
                      .dativ: .init(asked: 9, firstTry: 6)],
            date: now.addingTimeInterval(-4_200)
        ))
        context.insert(KasusRound(
            storyID: "quick-nominativ", unitRaw: KasusUnit.nominativ.rawValue, stepRaw: KasusRoundStep.quick.rawValue,
            askedCount: 10, firstTryCount: 9, durationSeconds: 74,
            perCase: [.nominativ: .init(asked: 10, firstTry: 9)],
            date: now.addingTimeInterval(-90_000)
        ))
        let article = ArticleRound(topic: "Goethe A1", questionCount: 10, firstTryCount: 8, durationSeconds: 61)
        article.date = now.addingTimeInterval(-93_000)
        context.insert(article)
        let preposition = PrepositionRound(topic: "Akkusativ or Dativ", questionCount: 10, firstTryCount: 7,
                                           durationSeconds: 88)
        preposition.date = now.addingTimeInterval(-180_000)
        context.insert(preposition)
        return container
    }

    /// Three answers from the Dativ story: a gender slip, a case miss and a right one.
    static let sampleItems: [KasusRoundItem] = [
        KasusRoundItem(sentence: "Der Schlüssel ist nicht in der Tasche.", phraseStart: 28, phrase: "der Tasche",
                       answer: "der", pick: "dem", kasus: .dativ, genus: .die, outcome: .genderSlip,
                       explanation: "Right case, wrong gender: {m:dem} is *masculine* {dat:Dativ}. „Tasche“ is feminine, so {f:der}."),
        KasusRoundItem(sentence: "Der Hund schläft zufrieden auf dem Boden.", phraseStart: 31, phrase: "dem Boden",
                       answer: "dem", pick: "der", kasus: .dativ, genus: .der, outcome: .caseMiss,
                       explanation: "„auf“ with a place (**Wo?**) takes the {dat:Dativ}. Masculine {dat:Dativ} in „{m:m}{f:r}{n:m}{pl:n}“ is {m:m}: {m:dem}.",
                       targetIndex: 24),
        KasusRoundItem(sentence: "Er spielt mit dem Schlüssel!", phraseStart: 14, phrase: "dem Schlüssel",
                       answer: "dem", pick: "dem", kasus: .dativ, genus: .der, outcome: .right,
                       explanation: "„mit“ always takes the {dat:Dativ}. Masculine {dat:Dativ} in „{m:m}{f:r}{n:m}{pl:n}“ is {m:m}: {m:dem}."),
    ]
}
