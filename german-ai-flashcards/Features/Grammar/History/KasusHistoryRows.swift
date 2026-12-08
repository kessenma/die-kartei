//
//  KasusHistoryRows.swift
//  german-ai-flashcards
//
//  What Verlauf, the round detail, a unit's „Deine Runden“ and the Fortschritt pane share, and
//  Android links: the filter pills' cases, the date and duration formats, what a recorded round
//  reads as (`KasusRoundFacts`: title, detail, step label, score) and the rows (a Kasus round, a
//  der/die/das or preposition round, the icon, the score, the per-case strip and bars). The
//  screens that query the rounds stay per app (iOS: KasusHistoryView.swift).
//

import SwiftUI
#if !os(Android)
import SwiftData
#endif

// MARK: - Filters

/// Which rounds Verlauf lists.
enum GrammarHistoryFilter: String, CaseIterable, Identifiable {
    case alle, faelle, artikel, praepositionen
    /// The reflexive topic's rounds. Its pill shows once there is one.
    case reflexiv

    var id: String { rawValue }

    var label: String {
        switch self {
        case .alle:           "Alle"
        case .faelle:         "Fälle"
        case .artikel:        "Der·Die·Das"
        case .praepositionen: "Präpositionen"
        case .reflexiv:       "Reflexiv"
        }
    }

    /// Always on the row, or only once a round of its kind exists.
    var isAlwaysShown: Bool { self != .reflexiv }
}

// MARK: - Entries

/// A der/die/das or preposition round as Verlauf lists it: its totals and its topic
/// („Goethe A1“). iOS's `ArticleRound`/`PrepositionRound` and Android's records adopt it.
protocol GrammarDrillRoundFacts: GrammarRoundTotals {
    var topic: String { get }
}

/// One Verlauf row, from whichever round model wrote it.
struct GrammarHistoryEntry: Identifiable {
    enum Source {
        case kasus(any KasusRoundFacts)
        case article(any GrammarDrillRoundFacts)
        case preposition(any GrammarDrillRoundFacts)
    }

    /// The stored row's identity (iOS: its persistent id; Android: its record key).
    let id: AnyHashable
    let source: Source

    init(id: AnyHashable, source: Source) {
        self.id = id
        self.source = source
    }

    var date: Date {
        switch source {
        case .kasus(let round):       round.date
        case .article(let round):     round.date
        case .preposition(let round): round.date
        }
    }

    var asked: Int {
        switch source {
        case .kasus(let round):       round.askedCount
        case .article(let round):     round.questionCount
        case .preposition(let round): round.questionCount
        }
    }

    /// A Markieren round counts its class-sheet points (right minus wrong), like its score.
    var firstTry: Int {
        switch source {
        case .kasus(let round):       round.markScore?.points ?? round.firstTryCount
        case .article(let round):     round.firstTryCount
        case .preposition(let round): round.firstTryCount
        }
    }

    var kind: GrammarHistoryFilter {
        switch source {
        case .kasus(let round): round.topic == .reflexiv ? .reflexiv : .faelle
        case .article:          .artikel
        case .preposition:      .praepositionen
        }
    }

    /// Dativ · Endungen, Dativ · Markieren · Akkusativ, Schnellrunde · Dativ, Der · Die · Das.
    /// For the hub's one-line "last round".
    var shortLabel: String {
        switch source {
        case .kasus(let round):
            round.historyShortLabel
        case .article:     "Der · Die · Das"
        case .preposition: "Präpositionen"
        }
    }
}

// MARK: - A round, read for Verlauf

extension KasusRoundFacts {
    /// „Der verlorene Schlüssel“, or Schnellrunde (· Dativ). The title is looked up from the id,
    /// so a retitled story reads right on old rounds; a story the bank doesn't hold asks
    /// `generatedTitle` (a tutor-written one, while it's kept), then falls back on the unit's name.
    func historyTitle(showsUnit: Bool, generatedTitle: (String) -> String? = { _ in nil }) -> String {
        if isQuickRound {
            let name = step?.germanLabel ?? "Schnellrunde"
            guard showsUnit, let topic else { return name }
            return "\(name) · \(topic.germanTitle)"
        }
        // Verstehen: „Rollen · Dativ“, „Wer macht was? · Akkusativ“, „Die Probe · Genitiv“.
        if let step, step.isConcept {
            guard showsUnit, let topic else { return step.germanLabel }
            return "\(step.germanLabel) · \(topic.germanTitle)"
        }
        if let title = KasusStoryBank.bundled.story(id: storyID)?.title { return "„\(title)“" }
        if let title = generatedTitle(storyID) { return "„\(title)“" }
        return topic?.germanTitle ?? "Kasus"
    }

    /// Dativ · Endungen, Dativ · Markieren · Akkusativ, Schnellrunde · Dativ: the hub's one-line
    /// „last round“.
    var historyShortLabel: String {
        isQuickRound || isConceptRound
            ? historyTitle(showsUnit: true)
            : [topic?.germanTitle ?? "Kasus", unitStepLabel].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Endungen · Genus-Hilfe · 3m 12s, Markieren · Dativ · 4m 11s, or 10 Sätze · 1m 5s for a
    /// Schnellrunde. (A row shows „Lösung angezeigt“ as an eye in front.)
    func displayDetail() -> String {
        var parts: [String] = []
        if let step {
            switch step.meta.filing {
            case .lesson:               parts.append("gelesen")
            case .topicDrill, .concept: parts.append("\(askedCount) \(step.meta.countNoun.de)")
            case .story:                parts.append(stepLabel)
            }
        }
        if let hintLevel { parts.append(hintLevel.germanLabel) }
        if durationSeconds > 0 { parts.append(KasusHistoryFormat.duration(durationSeconds)) }
        return parts.joined(separator: " · ")
    }

    /// The step under a line that already names the unit: „Markieren“ when the round asked the
    /// unit's own case, „Markieren · Akkusativ“ when it asked another („Nächster Fall“).
    var unitStepLabel: String {
        guard let step else { return "" }
        if isLegacyStoryRound { return step.legacyGermanLabel }
        if let markCase, markCase != unit?.focusCase { return "\(step.germanLabel) · \(markCase.name)" }
        return step.germanLabel
    }

    /// The score a row shows: Markieren's class-sheet points out of its words, else first tries.
    var rowScore: (right: Int, asked: Int) {
        if let markScore { return (markScore.points, markScore.caseWords) }
        return (firstTryCount, askedCount)
    }
}

enum KasusHistoryFormat {
    /// 45s, 3m 12s: the same clock Ergebnis shows.
    static func duration(_ seconds: Int) -> String {
        seconds >= 60 ? "\(seconds / 60)m \(seconds % 60)s" : "\(seconds)s"
    }

    static func percent(_ firstTry: Int, of asked: Int) -> Int {
        asked > 0 ? Int((Double(firstTry) / Double(asked) * 100).rounded()) : 0
    }

    /// Heute · Today, Gestern · Yesterday, else „Montag, 21. September“.
    static func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return BilingualLabel.text("Heute · Today") }
        if calendar.isDateInYesterday(day) { return BilingualLabel.text("Gestern · Yesterday") }
        var style = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide)
        style.locale = Locale(identifier: "de_DE")
        if !calendar.isDate(day, equalTo: .now, toGranularity: .year) { style = style.year() }
        return day.formatted(style)
    }

    /// today, yesterday, or Sep 21: the hub's one line, and under a score outside Verlauf.
    static func relativeDay(_ date: Date, capitalized: Bool = false) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return capitalized ? "Today" : "today" }
        if calendar.isDateInYesterday(date) { return capitalized ? "Yesterday" : "yesterday" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}

// MARK: - Rows

/// One Kasus round: the unit's symbol, the story (or Schnellrunde), step, hint and time, a tally
/// per case, and the score.
struct KasusRoundRow: View {
    let round: any KasusRoundFacts
    /// Name the unit in a Schnellrunde's title; off on a unit's own screen.
    var showsUnit = true
    /// Under a day header. Otherwise the day stands under the score, in place of the percent.
    var groupedByDay = false

    #if !os(Android)
    /// For a tutor-written story's title (KasusHistoryRows+Platform.swift).
    @Environment(\.modelContext) var modelContext
    #endif

    var body: some View {
        let topic = round.topic
        HStack(spacing: 12) {
            HistoryIcon(symbol: topic?.symbol ?? "checklist", color: topic?.color ?? .secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(round.historyTitle(showsUnit: showsUnit, generatedTitle: generatedStoryTitle))
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Group {
                    if round.revealedAnswers {
                        #if os(Android)
                        // SkipUI draws no image inside a Text: the eye sits beside it.
                        HStack(spacing: 4) {
                            Image(systemName: "eye")
                                .accessibilityHidden(true)
                            Text(round.displayDetail())
                        }
                        .accessibilityLabel("\(round.displayDetail()), \(KasusRoundCopy.answersShown)")
                        #else
                        Text("\(Image(systemName: "eye")) \(round.displayDetail())")
                            .accessibilityLabel("\(round.displayDetail()), \(KasusRoundCopy.answersShown)")
                        #endif
                    } else {
                        Text(round.displayDetail())
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                CaseTallyStrip(perCase: round.perCase)
            }
            Spacer(minLength: 8)
            HistoryScore(firstTry: round.rowScore.right, asked: round.rowScore.asked,
                         caption: groupedByDay ? nil : KasusHistoryFormat.relativeDay(round.date, capitalized: true))
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}

/// A der/die/das or preposition drill round: no answers kept, so no detail.
struct DrillRoundRow: View {
    let title: String
    /// The round's topic („Goethe A1“); may be empty.
    let detail: String
    let counts: String
    let symbol: String
    let firstTry: Int
    let asked: Int

    var body: some View {
        HStack(spacing: 12) {
            HistoryIcon(symbol: symbol, color: nil)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(counts)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            HistoryScore(firstTry: firstTry, asked: asked)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}

/// The 34 pt chip rows lead with: a unit's symbol in its case color, or a tool's in the tint.
struct HistoryIcon: View {
    let symbol: String
    /// Nil takes the tint.
    let color: Color?

    @Environment(\.appTheme) var appTheme

    var body: some View {
        Image(systemName: symbol)
            .font(.body)
            .foregroundStyle(color.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.tint))
            .frame(width: 34, height: 34)
            .background(
                color.map { AnyShapeStyle($0.opacity(0.12)) } ?? AnyShapeStyle(.tint.opacity(0.12)),
                in: RoundedRectangle(cornerRadius: appTheme.innerRadius(8), style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

/// 7/9 over 78% (or over a day), trailing. Plain type, never a right/wrong color.
struct HistoryScore: View {
    let firstTry: Int
    let asked: Int
    /// What stands under the score. Nil: the first-try percent.
    var caption: String? = nil

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text("\(firstTry)/\(asked)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
            Text(caption ?? "\(KasusHistoryFormat.percent(firstTry, of: asked))%")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(firstTry) of \(asked) right first try")
    }
}

/// Nom 5/6 · Akk 9/11 · Dat 7/9, each case name in its case color.
struct CaseTallyStrip: View {
    let perCase: [GrammarCase: KasusCaseTally]

    var body: some View {
        let cases = GrammarCase.allCases.filter { (perCase[$0]?.asked ?? 0) > 0 }
        if !cases.isEmpty {
            // One line when it fits, tighter when it nearly does, two lines of two otherwise
            // (four cases on a narrow phone). Never wraps inside a tally.
            ViewThatFits(in: .horizontal) {
                line(cases, spacing: 10)
                line(cases, spacing: 6)
                VStack(alignment: .leading, spacing: 2) {
                    line(Array(cases.prefix(2)), spacing: 8)
                    line(Array(cases.dropFirst(2)), spacing: 8)
                }
            }
            .font(.caption2)
        }
    }

    private func line(_ cases: [GrammarCase], spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(cases) { kasus in
                let tally = perCase[kasus] ?? .init()
                HStack(spacing: 3) {
                    Text(kasus.short)
                        .fontWeight(.semibold)
                        .foregroundStyle(kasus.color)
                    Text("\(tally.firstTry)/\(tally.asked)")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                .fixedSize()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(kasus.name) \(tally.firstTry) of \(tally.asked)")
            }
        }
    }
}

/// One bar per case: its first-try share in its case color, with the counts. Verlauf's all-time
/// strip and a round's own tallies.
struct CaseTallyBars: View {
    let perCase: [GrammarCase: KasusCaseTally]
    /// The code word after the name (rese · nese · mrmn · srsr), as Ergebnis shows it.
    var showsCodeWord = false

    var body: some View {
        VStack(spacing: 10) {
            ForEach(GrammarCase.allCases) { kasus in
                if let tally = perCase[kasus], tally.asked > 0 {
                    HStack(spacing: 10) {
                        CaseLabel(kasus: kasus, style: .name)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                            .frame(width: 112, alignment: .leading)
                        if showsCodeWord {
                            codeWord(kasus)
                                .font(.subheadline.weight(.heavy))
                                .lineLimit(1)
                                .fixedSize()
                                .frame(width: 54, alignment: .leading)
                        }
                        bar(kasus, share: Double(tally.firstTry) / Double(tally.asked))
                        Text("\(tally.firstTry)/\(tally.asked)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .frame(minWidth: 44, alignment: .trailing)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(kasus.name): \(tally.firstTry) of \(tally.asked) right first try")
                }
            }
        }
    }

    private func bar(_ kasus: GrammarCase, share: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(kasus.color.opacity(0.15))
                Capsule().fill(kasus.color)
                    .frame(width: max(share > 0 ? 6 : 0, geo.size.width * share))
            }
        }
        .frame(height: 6)
    }

    /// The code word with each letter in its column's gender color, as Ergebnis and the endings
    /// table show it.
    private func codeWord(_ kasus: GrammarCase) -> Text {
        var out = AttributedString()
        for (letter, gender) in zip(kasus.code, Gender.allCases) {
            var run = AttributedString(String(letter))
            run.foregroundColor = gender.color
            out += run
        }
        return Text(out)
    }
}

