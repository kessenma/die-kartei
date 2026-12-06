//
//  HoerenStatsList.swift
//  german-ai-flashcards
//
//  The Hören room's shared pieces (docs/HOEREN.md): an exercise row of the hub, one stored round
//  (Zuletzt, Verlauf) and the Statistik list. They read rounds through `HoerenRoundFacts`, so iOS
//  passes its SwiftData `HoerenRound`s and Android its `HoerenRoundRecord`s. Shared with the
//  Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).
//

import SwiftUI

/// One exercise of the hub: its icon, both names and what it asks of you.
struct HoerenExerciseRow: View {
    let kind: HoerenRoundKind

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: kind.systemImage)
                .font(.title3)
                .foregroundStyle(HoerenTile.tint)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(kind.germanLabel) · \(kind.englishLabel)").font(.body.weight(.medium)).foregroundStyle(.primary)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    var subtitle: String {
        switch kind {
        case .zahlen: "Prices, times, dates and phone numbers, heard once. You type the digits."
        case .diktat: "Hear a sentence, write it, and see which endings you missed."
        case .gist:   "Guess the words first, listen to a story, then say what it was about."
        case .lautpaare: "Hear one word, pick which of two it was. A new voice each time."
        }
    }
}

/// One stored round: the room, the level, its summary line and the day.
struct HoerenRoundRow: View {
    let round: any HoerenRoundFacts

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: round.kind?.systemImage ?? "headphones")
                .foregroundStyle(HoerenTile.tint)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(round.rowTitle).font(.callout.weight(.medium))
                Text(round.summaryLine).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(round.date, format: .dateTime.day().month(.abbreviated))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    /// Rows for a `ForEach`, keyed by a section name and their place (Android's List keys every
    /// row of a screen together, so two sections can't both use the offset alone).
    struct Keyed: Identifiable {
        let id: String
        let round: any HoerenRoundFacts
    }

    static func keyed(_ rounds: some Sequence<any HoerenRoundFacts>, _ section: String) -> [Keyed] {
        rounds.enumerated().map { Keyed(id: "\(section)-\($0.offset)", round: $0.element) }
    }
}

/// What the ear does well and where it slips, from every stored round (newest first). iOS's
/// `HoerenStatsView` passes its SwiftData rounds, Android's its records.
struct HoerenStatsList: View {
    let rounds: [any HoerenRoundFacts]

    var body: some View {
        let stats = HoerenStats(rounds: Array(rounds.prefix(200)))
        List {
            if stats.isEmpty {
                ContentUnavailableView("Nothing heard yet", systemImage: "headphones",
                                       description: Text("Finish a Zahlen-Diktat or a Diktat and the numbers show up here."))
            }
            if !stats.kinds.isEmpty {
                Section {
                    ForEach(stats.kinds) { line in
                        HStack {
                            Label(line.kind.germanLabel, decorativeSystemImage: line.kind.systemImage)
                            Spacer()
                            VStack(alignment: .trailing, spacing: 1) {
                                Text("\(percent(line.right, line.asked)) right").monospacedDigit()
                                Text("\(percent(line.firstPass, line.asked)) first pass")
                                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                            }
                        }
                    }
                    if stats.bareAsked > 0 && stats.carrierAsked > 0 {
                        HStack {
                            Text("Alone vs. in a sentence")
                            Spacer()
                            Text("\(percent(stats.bareRight, stats.bareAsked)) · \(percent(stats.carrierRight, stats.carrierAsked))")
                                .monospacedDigit()
                        }
                    }
                } header: {
                    Text("Zahlen").themedSectionHeader()
                }
                .themedListRow()
            }
            if !stats.pairs.isEmpty {
                Section {
                    ForEach(stats.pairs) { pair in
                        HStack {
                            Text(pair.expected).monospacedDigit()
                            Image(systemName: "arrow.right").font(.caption).foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                            Text(pair.typed).monospacedDigit().foregroundStyle(.red)
                            Spacer()
                            Text("×\(pair.count)").foregroundStyle(.secondary)
                        }
                        .accessibilityLabel("\(pair.expected) heard as \(pair.typed), \(pair.count) times")
                    }
                } header: {
                    Text("Verwechslungen · Mix-ups").themedSectionHeader()
                } footer: {
                    Text(stats.confusions.sorted { $0.value > $1.value }.prefix(2).map { "\($0.key.label): \($0.value)" }.joined(separator: " · "))
                }
                .themedListRow()
            }
            if stats.diktatWords > 0 {
                Section {
                    HStack {
                        Text("Words heard right")
                        Spacer()
                        Text(percent(stats.diktatRight, stats.diktatWords)).monospacedDigit()
                    }
                    ForEach(DiktatClass.allCases.filter { $0 != .right && (stats.diktatMisses[$0] ?? 0) > 0 }, id: \.self) { cls in
                        HStack {
                            Text(label(cls))
                            Spacer()
                            Text("\(stats.diktatMisses[cls] ?? 0)").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                    if stats.readAloudSentences > 0 {
                        // Verstanden?: its own line, never part of the Diktat numbers above.
                        HStack {
                            Text("Laut gelesen · Read aloud")
                            Spacer()
                            Text("\(stats.readAloudSentences) · \(percent(stats.readAloudUnderstood, stats.readAloudWords)) understood")
                                .foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                    ForEach(stats.endingByFocus.sorted { $0.value > $1.value }, id: \.key) { focus, n in
                        HStack {
                            Text("Endings · \(focus.germanLabel)").font(.callout)
                            Spacer()
                            Text("\(n)").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                } header: {
                    Text("Diktat").themedSectionHeader()
                }
                .themedListRow()
            }
            if !stats.numbersByLevel.isEmpty || !stats.wordsByLevel.isEmpty || stats.deckWords > 0 {
                Section {
                    ForEach(["A1", "A2", "B1"], id: \.self) { level in
                        let n = stats.numbersByLevel[level], w = stats.wordsByLevel[level]
                        if n != nil || w != nil {
                            HStack {
                                Text(level).font(.headline).frame(width: 36, alignment: .leading)
                                Spacer()
                                VStack(alignment: .trailing, spacing: 1) {
                                    if let n { Text("Numbers \(percent(n.right, n.asked)) of \(n.asked)").monospacedDigit() }
                                    if let w { Text("Diktat words \(percent(w.right, w.total)) of \(w.total)").monospacedDigit() }
                                }
                                .font(.callout)
                            }
                        }
                    }
                    if stats.deckWords > 0 {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Aus deinen Decks").font(.headline)
                                Text("Diktat ▸ Wörter").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("Words \(percent(stats.deckRight, stats.deckWords)) of \(stats.deckWords)")
                                .monospacedDigit()
                                .font(.callout)
                        }
                    }
                } header: {
                    Text("Hörprofil · By level").themedSectionHeader()
                } footer: {
                    Text("What you hear right at each level you have practised, and words from your own decks. The app names no listening level from this yet.")
                }
                .themedListRow()
            }
            if !stats.checks.isEmpty {
                Section {
                    ForEach(stats.checks, id: \.date) { check in
                        HStack {
                            Text(check.date, format: .dateTime.day().month().year())
                            Spacer()
                            Text([check.numbers.map { "Zahlen \(Int(($0 * 100).rounded()))%" },
                                  check.words.map { "Diktat \(Int(($0 * 100).rounded()))%" }].compactMap { $0 }.joined(separator: " · "))
                                .monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Hör-Checks").themedSectionHeader()
                } footer: {
                    Text("The short check Today offers every four weeks.")
                }
                .themedListRow()
            }
            if stats.gistRounds > 0 {
                Section {
                    HStack {
                        Text("Stories summarised")
                        Spacer()
                        Text("\(stats.gistRounds)").monospacedDigit()
                    }
                    if stats.predictionsMade > 0 {
                        HStack {
                            Text("Predicted words that came up")
                            Spacer()
                            Text("\(stats.predictionsHit) of \(stats.predictionsMade)").monospacedDigit()
                        }
                    }
                } header: {
                    Text("Worum geht's?").themedSectionHeader()
                }
                .themedListRow()
            }
            if stats.lautpaareAsked > 0 {
                Section {
                    HStack {
                        Text("Words told apart")
                        Spacer()
                        Text("\(percent(stats.lautpaareRight, stats.lautpaareAsked)) of \(stats.lautpaareAsked)").monospacedDigit()
                    }
                } header: {
                    Text("Lautpaare").themedSectionHeader()
                }
                .themedListRow()
            }
            if !rounds.isEmpty {
                Section {
                    ForEach(HoerenRoundRow.keyed(rounds.prefix(30), "verlauf")) { HoerenRoundRow(round: $0.round) }
                } header: {
                    Text("Verlauf · History").themedSectionHeader()
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Statistik")
    }

    private func percent(_ part: Int, _ whole: Int) -> String {
        whole == 0 ? "–" : "\(Int((Double(part) / Double(whole) * 100).rounded()))%"
    }

    private func label(_ cls: DiktatClass) -> String {
        switch cls {
        case .right: "Right"
        case .capital: "Capital letter only"
        case .typo: "Tippfehler · Typo (counted as heard)"
        case .umlautEszett: "Umlaut or ß"
        case .ending: "Ending only"
        case .word: "Word missed"
        case .extra: "Extra words"
        }
    }
}
