//
//  LautpaareView.swift
//  german-ai-flashcards
//
//  Hören ▸ Lautpaare · Sound pairs (docs/ON_DEVICE_AI.md ▸ 4): the start screen. Progress per
//  contrast (percent right, rounds), which contrasts lead today's round (the weakest), Runde
//  starten, and how many German voices this device has (a link to Settings ▸ Voice when it's
//  few). The pure part (content, round planner, voice plan, stats) is `Lautpaare.swift`, shared
//  with Android. This file is linked into the Android app too (shared_views.txt): the rounds and
//  the Voice screen come from `LautpaareView` in LautpaareView+Platform.swift, one per platform.
//

import SwiftUI

struct LautpaareStartView: View {
    /// The saved Lautpaare rounds (date and items), newest first.
    let history: [(date: Date, items: [HoerenItem])]
    /// Settings ▸ Voice of this app.
    let voiceSettings: AnyView

    @AppStorage(LautpaarePrefs.shownKey) var shown = LautpaarePrefs.shownDefault
    @Environment(\.dismiss) var dismiss

    @State var running: LautpaareSetup?
    @State var voices: [DiktatVoiceOption] = []

    private let content = LautpaareContent.bundled

    var body: some View {
        let stats = LautpaareStats.contrasts(history)
        let focus = LautpaareStats.focus(content: content, stats: stats)
        List {
            if content.pairs.isEmpty {
                ContentUnavailableView("No pairs", systemImage: "ear",
                                       description: Text("The pair list didn't load. Please report this."))
            } else {
                Section {
                    ForEach(content.activeContrasts) { contrast in
                        LautpaareContrastRow(contrast: contrast, stat: stats[contrast.id],
                                             examples: examples(contrast))
                    }
                } header: {
                    Text("Kontraste · Contrasts").themedSectionHeader()
                }
                .themedListRow()

                Section {
                    NavigationLink {
                        voiceSettings
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Stimmen · Voices")
                                Text("Add or download German voices").font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "person.wave.2").foregroundStyle(HoerenTile.tint).accessibilityHidden(true)
                        }
                    }
                } footer: {
                    Text(voices.count < 2
                         ? "With one voice every word sounds the same. More voices help your ear carry over to real speakers. " + DiktatDevice.moreVoicesHint
                         : "A new voice for every word: more voices, better transfer to real speakers.")
                }
                .themedListRow()
            }

            Section {
                Button {
                    shown = false
                    dismiss()
                } label: {
                    Label("Aus Hören ausblenden · Hide from Hören", decorativeSystemImage: "eye.slash")
                }
                .foregroundStyle(.secondary)
            } footer: {
                Text("To bring it back: the ⋯ menu at the top of Hören.")
            }
            .themedListRow()
        }
        .themedListScreen()
        .safeAreaInset(edge: .bottom) {
            if !content.pairs.isEmpty {
                startBar(focus: focus, stats: stats)
            }
        }
        .navigationTitle(HoerenRoundKind.lautpaare.germanLabel)
        .onAppear { voices = DiktatDevice.voices() }
        .task {
            // Android's speech engine lists its voices once it is up (iOS has them at once).
            var tries = 0
            while voices.isEmpty && tries < 8 {
                try? await Task.sleep(nanoseconds: 600_000_000)
                voices = DiktatDevice.voices()
                tries += 1
            }
        }
        .fullScreenCover(item: $running) { setup in
            NavigationStack {
                LautpaareDrillView(setup: setup).id(setup.id)
            }
        }
    }

    private func examples(_ contrast: LautpaareContrast) -> String {
        content.pairs(in: contrast.id).prefix(2).map { "\($0.a.text) · \($0.b.text)" }.joined(separator: ", ")
    }

    private func start(stats: [String: LautpaareContrastStat]) {
        var rng = SystemRandomNumberGenerator()
        running = LautpaareSetup.make(content: content, history: history, voices: voices, rng: &rng)
    }

    @ViewBuilder
    private func todayNote(focus: [LautpaareContrast], stats: [String: LautpaareContrastStat]) -> some View {
        let text: Text = {
            if focus.isEmpty {
                return Text("\(Text("Erste Runde:").bold()) a bit of every contrast. After it, your weakest come first.")
            }
            let names = focus.map(\.label).joined(separator: " and ")
            let anyNew = focus.contains { (stats[$0.id]?.asked ?? 0) == 0 }
            let why = anyNew ? "they're new or your weakest" : "they're your weakest"
            return Text("\(Text("Heute:").bold()) \(names) come first; \(why).")
        }()
        text
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(HoerenTile.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// Pinned under the list: today's note, Runde starten, the voices in one line.
    private func startBar(focus: [LautpaareContrast], stats: [String: LautpaareContrastStat]) -> some View {
        VStack(spacing: 8) {
            todayNote(focus: focus, stats: stats)
            Button {
                start(stats: stats)
            } label: {
                Text("Runde starten · \(LautpaarePrefs.roundSize) Paare")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(HoerenTile.tint)
            HStack(spacing: 4) {
                Text(voicesLine).foregroundStyle(.secondary)
                Text("·").foregroundStyle(.secondary)
                NavigationLink {
                    voiceSettings
                } label: {
                    Text("add voices").foregroundStyle(HoerenTile.tint)
                }
                .buttonStyle(.plain)
            }
            .font(.caption)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .readableWidth(560)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private var voicesLine: String {
        switch voices.count {
        case 0: "No German voice: the app's voice reads"
        case 1: "Only 1 German voice installed"
        default: "\(voices.count) German voices installed"
        }
    }
}

/// One contrast's line: its name, percent and rounds, two example pairs, a bar.
struct LautpaareContrastRow: View {
    let contrast: LautpaareContrast
    let stat: LautpaareContrastStat?
    let examples: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(contrast.label).font(.body.weight(.semibold))
                Spacer()
                Text(figures).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            Text(examples).font(.caption).foregroundStyle(.secondary)
            LautpaareBar(share: stat?.share)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var figures: String {
        guard let stat, let percent = stat.percent else { return "neu · new" }
        return "\(percent)% · \(stat.rounds) \(stat.rounds == 1 ? "Runde" : "Runden")"
    }
}

/// A thin progress bar: green from 70 %, orange below, empty before the first round.
struct LautpaareBar: View {
    let share: Double?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.18))
                if let share {
                    Capsule().fill(share >= 0.7 ? Color.green : Color.orange)
                        .frame(width: max(6, geo.size.width * share))
                }
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// A round ready to play: its items and the voices it uses.
struct LautpaareSetup: Identifiable {
    let id = UUID()
    let content: LautpaareContent
    var items: [LautpaareItem]
    /// The installed German voices, for names and „Stimme 3 von 5“.
    let voices: [DiktatVoiceOption]
    /// DEBUG: a state to show at once („answered“, „right“, „midway“, „finish“).
    var debugStage: String? = nil

    static func make<R: RandomNumberGenerator>(content: LautpaareContent, history: [(date: Date, items: [HoerenItem])],
                                               voices: [DiktatVoiceOption], rng: inout R) -> LautpaareSetup {
        let items = LautpaarePlanner.round(content: content, stats: LautpaareStats.contrasts(history),
                                           pairStats: LautpaareStats.pairs(history),
                                           voices: voices.map(\.id), rng: &rng)
        return LautpaareSetup(content: content, items: items, voices: voices)
    }
}
