@testable import DieKarteiCore
@testable import KarteiStore
import SwiftUI

// Verlauf · Your rounds on Android, as iOS's `KasusHistoryView` lists them: the filter pills, the
// all-time per-case strip, then every scored round by day, newest first; a Kasus round opens iOS's
// round detail (`KasusRoundDetailView`, linked). The rows, the entries and the formats are iOS's
// (KasusHistoryRows.swift, linked); this screen reads Android's stores. One difference: SkipUI's
// List draws a `Section` made by a `ForEach` as a plain row, so the days are header rows inside
// one section rather than a section each.

extension ArticleRoundRecord: GrammarDrillRoundFacts {}
extension PrepositionRoundRecord: GrammarDrillRoundFacts {}

extension GrammarHistoryEntry {
    /// Every listed round on this phone, newest first (iOS `GrammarHistoryEntry.all`).
    @MainActor
    static func android(kasus: [KasusRoundRecord], articles: [ArticleRoundRecord],
                        prepositions: [PrepositionRoundRecord]) -> [GrammarHistoryEntry] {
        let entries = kasus.filter(\.isListed).map { GrammarHistoryEntry(id: "kasus-\($0.key)", source: .kasus($0)) }
            + articles.enumerated().map { GrammarHistoryEntry(id: "article-\($0.offset)", source: .article($0.element)) }
            + prepositions.enumerated().map { GrammarHistoryEntry(id: "preposition-\($0.offset)", source: .preposition($0.element)) }
        return entries.sorted { $0.date > $1.date }
    }

    /// The newest one, for the Fortschritt pane's Verlauf row.
    @MainActor
    static var androidLatest: GrammarLastRound? {
        android(kasus: KasusRounds.shared.rounds, articles: ArticleHistory.shared.rounds,
                prepositions: PrepositionHistory.shared.rounds)
            .first.map { GrammarLastRound(shortLabel: $0.shortLabel, firstTry: $0.firstTry, asked: $0.asked, date: $0.date) }
    }
}

struct KasusHistoryView: View {
    /// The label language (Settings ▸ Appearance ▸ Labels): read here so the labels redraw when it changes.
    @AppStorage(LabelLanguage.defaultsKey) var labelMode: LabelLanguage = LabelLanguage.fallback
    /// Set by a unit's „Alle anzeigen“: only that topic's rounds, and no pills.
    var topic: GrammarTopic? = nil

    @Environment(\.appTheme) var appTheme
    @State var rounds = KasusRounds.shared
    @State var articles = ArticleHistory.shared
    @State var prepositions = PrepositionHistory.shared
    @State var filter: GrammarHistoryFilter = .alle

    init(topic: GrammarTopic? = nil) {
        self.topic = topic
    }

    init(unit: KasusUnit) {
        self.init(topic: .kasus(unit))
    }

    var entries: [GrammarHistoryEntry] {
        if let topic {
            return rounds.rounds
                .filter { $0.isListed && $0.unitRaw == topic.key }
                .sorted { $0.date > $1.date }
                .map { GrammarHistoryEntry(id: "kasus-\($0.key)", source: .kasus($0)) }
        }
        let all = GrammarHistoryEntry.android(kasus: rounds.rounds, articles: articles.rounds,
                                              prepositions: prepositions.rounds)
        return filter == .alle ? all : all.filter { $0.kind == filter }
    }

    /// A day's header, then its rounds: one list of lines, newest day first.
    enum Line: Identifiable {
        case day(Date, firstTry: Int, asked: Int)
        case entry(GrammarHistoryEntry)

        var id: String {
            switch self {
            case .day(let day, _, _): "day-\(day.timeIntervalSinceReferenceDate)"
            case .entry(let entry): "round-\(entry.id)"
            }
        }
    }

    func lines(_ entries: [GrammarHistoryEntry]) -> [Line] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).flatMap { day -> [Line] in
            let dayEntries = grouped[day] ?? []
            let head = Line.day(day, firstTry: dayEntries.reduce(0) { $0 + $1.firstTry },
                                asked: dayEntries.reduce(0) { $0 + $1.asked })
            return [head] + dayEntries.map(Line.entry)
        }
    }

    var body: some View {
        let entries = entries
        List {
            if topic == nil {
                Section {
                    filterPills
                }
                .listRowBackground(Color.clear)
            }
            if entries.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        BiText("Noch keine Runden · No rounds yet")
                            .font(.subheadline.weight(.medium))
                        Text(emptyDescription)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                .themedListRow()
            } else {
                summarySection(entries).themedListRow()
                Section {
                    ForEach(lines(entries)) { line in
                        lineView(line)
                    }
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle(topic.map { "Deine Runden · \($0.germanTitle)" } ?? BilingualLabel.text("Verlauf · Your rounds", mode: labelMode))
        .navigationBarTitleDisplayMode(.inline)
    }

    var emptyDescription: String {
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
    var shownFilters: [GrammarHistoryFilter] {
        let present = Set(rounds.rounds.filter(\.isListed).map { GrammarHistoryEntry(id: "", source: .kasus($0)).kind })
        return GrammarHistoryFilter.allCases.filter { $0.isAlwaysShown || present.contains($0) }
    }

    var filterPills: some View {
        let accent = appTheme.accent(model: nil)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(shownFilters) { option in
                    FilterPill(label: option.label, tint: accent, isOn: filter == option,
                               showsClearGlyph: false) {
                        filter = option
                    }
                }
            }
        }
    }

    // MARK: Summary

    func summarySection(_ entries: [GrammarHistoryEntry]) -> some View {
        let asked = entries.reduce(0) { $0 + $1.asked }
        let firstTry = entries.reduce(0) { $0 + $1.firstTry }
        // The case path only: a reflexive pick (sich, uns, euch) can't demonstrate a case.
        var perCase: [GrammarCase: KasusCaseTally] = [:]
        for entry in entries {
            guard case .kasus(let round) = entry.source, round.unit != nil else { continue }
            for (kasus, tally) in round.perCase {
                perCase[kasus, default: .init()].asked += tally.asked
                perCase[kasus, default: .init()].firstTry += tally.firstTry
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

    // MARK: Lines

    @ViewBuilder
    func lineView(_ line: Line) -> some View {
        switch line {
        case .day(let day, let firstTry, let asked):
            // A day header as a row (see the note at the top): iOS's header type.
            HStack {
                Text(KasusHistoryFormat.dayTitle(day))
                Spacer()
                Text("\(firstTry)/\(asked)")
                    .monospacedDigit()
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
        case .entry(let entry):
            row(entry)
        }
    }

    @ViewBuilder
    func row(_ entry: GrammarHistoryEntry) -> some View {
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
    func drillRow(_ family: GrammarDrillFamily, detail: String, asked: Int, firstTry: Int, seconds: Int) -> some View {
        let counts = seconds > 0
            ? "\(asked) \(family.countNoun) · \(KasusHistoryFormat.duration(seconds))"
            : "\(asked) \(family.countNoun)"
        return DrillRoundRow(title: family.germanTitle, detail: detail, counts: counts, symbol: family.symbol,
                             firstTry: firstTry, asked: asked)
    }
}
