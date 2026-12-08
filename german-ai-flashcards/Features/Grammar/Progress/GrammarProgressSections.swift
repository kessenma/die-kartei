//
//  GrammarProgressSections.swift
//  german-ai-flashcards
//
//  Grammatik ▸ Fortschritt's sections, each its own `Section`-bodied view so both apps' lists
//  draw them (Android links this file): nothing yet, Grammatik-Tage, Zeit pro Übung, Pro Fall,
//  and the Verlauf row. They show a `GrammarProgress` (and the latest round); each app's owner
//  reads the rounds (iOS: `GrammarProgressPane`).
//

import SwiftUI

/// The newest listed round, as the Verlauf row names it.
struct GrammarLastRound {
    let shortLabel: String
    let firstTry: Int
    let asked: Int
    let date: Date
}

/// No rounds yet.
struct GrammarProgressEmptySection: View {
    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: BilingualLabel.text("Noch keine Runden · No rounds yet"))
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text("Play a story, a Schnellrunde or any exercise and your time, your days and your accuracy per case show up here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 6)
        }
        .themedListRow()
    }

}

/// Grammatik-Tage: 13 weeks of grammar days, shaded by time.
struct GrammarDaysSection: View {
    let progress: GrammarProgress
    /// How far back the day strip looks. Thirteen weeks is a quarter, and the width the strip
    /// fits without scrolling on a phone.
    var weeks = 13

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text(dayLine(progress))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                GrammarDayStrip(weeks: weeks, metrics: progress.dayMetrics())
                    // 91 cells would be 91 VoiceOver stops; the rounds themselves are in Verlauf.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spokenDays(progress))
            }
            .padding(.vertical, 6)
        } header: {
            Text(verbatim: BilingualLabel.text("Grammatik-Tage · Grammar days"))
                .themedSectionHeader()
        } footer: {
            Text("Darker is longer. Grammar only — Home's calendar counts every kind of study.")
                .themedSectionFooter()
        }
        .themedListRow()
    }

    /// „4 h 20 min · 23 Tage · 61 Runden“
    func dayLine(_ progress: GrammarProgress) -> String {
        [StudyTimeFormat.long(progress.totalSeconds),
         "\(progress.activeDays) \(progress.activeDays == 1 ? "Tag" : "Tage")",
         "\(progress.rounds) \(progress.rounds == 1 ? "Runde" : "Runden")"]
            .joined(separator: " · ")
    }

    func spokenDays(_ progress: GrammarProgress) -> String {
        "\(weeks) weeks of grammar: \(StudyTimeFormat.long(progress.totalSeconds)) over \(progress.activeDays) days"
    }

}

/// Zeit pro Übung: one row per exercise, longest first.
struct GrammarExercisesSection: View {
    let progress: GrammarProgress

    var body: some View {
        Section {
            ForEach(progress.exercises) { row in
                GrammarShelfRow(title: title(for: row.id), subtitle: subtitle(row)) {
                    HistoryIcon(symbol: symbol(for: row.id), color: color(for: row.id))
                } trailing: {
                    // A read lesson asks nothing, so a score would read „0/0 · 0 %“.
                    if row.firstTryPercent == nil {
                        Text(StudyTimeFormat.short(row.seconds))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                    } else {
                        HistoryScore(firstTry: row.firstTry, asked: row.answers,
                                     caption: StudyTimeFormat.short(row.seconds))
                    }
                }
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Zeit pro Übung · Time per exercise"))
                .themedSectionHeader()
        } footer: {
            Text("Longest first. Counted from the rounds themselves, so these minutes can differ a little from the grammar time on Home.")
                .themedSectionFooter()
        }
        .themedListRow()
    }

    /// „Dativ · Endungen“, „Der · Die · Das“.
    func title(for id: GrammarExerciseID) -> String {
        switch id {
        case .kasus(let stepRaw, let topicKey):
            let step = KasusRoundStep(rawValue: stepRaw)?.meta.germanTitle ?? stepRaw
            guard let topic = GrammarTopic(key: topicKey) else { return step }
            return "\(topic.germanTitle) · \(step)"
        case .family(let family):
            return family.germanTitle
        }
    }

    /// „14 Runden · zuletzt heute“.
    func subtitle(_ row: GrammarProgress.ExerciseTotals) -> String {
        let rounds = "\(row.rounds) \(row.rounds == 1 ? "Runde" : "Runden")"
        return "\(rounds) · zuletzt \(KasusHistoryFormat.relativeDay(row.lastPlayed))"
    }

    /// The step's retrospective symbol — `meta.art` is the launcher's drawing, not a history row's.
    func symbol(for id: GrammarExerciseID) -> String {
        switch id {
        case .kasus(let stepRaw, _):
            KasusRoundStep(rawValue: stepRaw)?.meta.symbol ?? "checklist"
        case .family(let family):
            family.symbol
        }
    }

    func color(for id: GrammarExerciseID) -> Color? {
        switch id {
        case .kasus(_, let topicKey): GrammarTopic(key: topicKey)?.color
        case .family:                 nil
        }
    }

}

/// Pro Fall: rounds · answers · first-try share, one bar per case.
struct GrammarCaseSection: View {
    let progress: GrammarProgress

    var body: some View {
        Section {
            GrammarCaseSummary(rounds: progress.rounds, answers: progress.answers,
                               firstTry: progress.firstTry, perCase: progress.perCase)
        } header: {
            Text(verbatim: BilingualLabel.text("Pro Fall · Per case"))
                .themedSectionHeader()
        } footer: {
            if progress.perCase.isEmpty {
                Text("The bars fill once you have played a round on the case path.")
                    .themedSectionFooter()
            } else {
                Text("First tries per case, over every round you have played. A reflexive pronoun can't show a case, so those rounds count above but not in the bars.")
                    .themedSectionFooter()
            }
        }
        .themedListRow()
    }

}

/// The row into Verlauf, with the latest round. Both apps have a `KasusHistoryView()`.
struct GrammarHistoryRowSection: View {
    let latest: GrammarLastRound?

    var body: some View {
        Section {
            NavigationLink {
                KasusHistoryView()
            } label: {
                GrammarShelfRow(title: BilingualLabel.text("Verlauf · Your rounds"),
                                subtitle: latest.map(lastRoundLine) ?? "Every scored round, day by day") {
                    GrammarRowChip(symbol: "clock.arrow.circlepath")
                } trailing: {
                    if let latest {
                        HistoryScore(firstTry: latest.firstTry, asked: latest.asked)
                    }
                }
            }
        }
        .themedListRow()
    }

    /// Last: Dativ · Endungen · today
    func lastRoundLine(_ entry: GrammarLastRound) -> String {
        "Last: \(entry.shortLabel) · \(KasusHistoryFormat.relativeDay(entry.date))"
    }
}
