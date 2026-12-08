//
//  WortschatzHubSections.swift
//  german-ai-flashcards
//
//  The Wortschatz hub's sections, apart from the screen that owns the box: Fällig heute (a paused
//  session, the box's one number and Start), Heute, the scope chips, Der Karteikasten and the
//  options. Each app's `WortschatzHubView` reads its own store and hands these the counts, so the
//  hub looks and reads the same on iOS and Android (this file is compiled into both).
//

import SwiftUI

// MARK: - Fällig heute

struct WortschatzHeroSection: View {
    let summary: WortschatzService.Summary
    let scopeSummary: String
    let newPerDay: Int
    /// A session left half done, offered above Start.
    let paused: DeckSessionProgress?
    let onStart: () -> Void
    /// Offered when today's budget is spent but the box still has unseen words.
    var onLearnMore: (() -> Void)? = nil
    var onResume: () -> Void = {}

    var body: some View {
        Section {
            if let paused {
                WortschatzPausedRow(progress: paused, onResume: onResume)
            }
            WortschatzHeroRow(
                summary: summary,
                scopeSummary: scopeSummary,
                onStart: onStart,
                onLearnMore: onLearnMore
            )
        } header: {
            Text(verbatim: BilingualLabel.text("Fällig heute · Due today")).themedSectionHeader()
        } footer: {
            Text("Reviews come first, then up to \(newPerDay) new words a day. Every rating is saved as you go, so stopping early is fine.")
                .font(.caption2)
        }
        .themedListRow()
    }
}

struct WortschatzPausedRow: View {
    let progress: DeckSessionProgress
    let onResume: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "pause.circle.fill")
                .font(.title2)
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Paused session")
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text("Card \(progress.cardIndex + 1) of \(progress.cardGermanWords?.count ?? 0)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Resume") { onResume() }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Heute

/// What you went through today, word by word: right or missed, and when it comes back.
struct WortschatzTodaySection: View {
    /// The words rated today, missed ones first (`WortschatzService.todaysCards`).
    let cards: [any WortschatzCard]
    let today: WortschatzService.TodaySummary
    let scope: WortschatzScope
    let style: FlashcardStyle
    let leitnerSession: Int
    var previewCount = 6

    var body: some View {
        Section {
            ForEach(Array(cards.prefix(previewCount)), id: \.germanWord) { card in
                if let word = GoetheVocabService.index[card.germanWord] {
                    WortschatzTodayRow(word: word, card: card, style: style, leitnerSession: leitnerSession)
                }
            }
            if cards.count > previewCount {
                NavigationLink {
                    WortschatzBrowseView(initialScope: scope, style: style, initialStatus: .today)
                } label: {
                    Text("See all \(cards.count) from today")
                        .font(.subheadline)
                }
            }
        } header: {
            HStack {
                Text(verbatim: BilingualLabel.text("Heute · Today")).themedSectionHeader()
                Spacer()
                Text("\(today.right) right · \(today.missed) missed" + (today.met > 0 ? " · \(today.met) new" : ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            Text("Every word you rated today, missed ones first. Missed words come back tomorrow; the rest when their bar says.")
                .font(.caption2)
        }
        .themedListRow()
    }
}

/// One word from today's session: the word, its meaning, how it went, and when it is back.
struct WortschatzTodayRow: View {
    let word: GoetheWord
    let card: any WortschatzCard
    let style: FlashcardStyle
    let leitnerSession: Int

    @Environment(\.appTheme) var theme

    private var wasRight: Bool { card.lastReviewWasCorrect ?? true }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: wasRight ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(wasRight ? .green : .red)
                .font(.title3)
                .spokenAs(wasRight ? "Right" : "Missed")
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text.gendered(word.word, article: word.article)
                        .font(.subheadline.weight(.medium))
                    if WortschatzService.metToday(card) {
                        Text("new")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.blue)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color.blue.opacity(0.12), in: theme.pillShape)
                    }
                }
                if let translation = word.translation {
                    Text(translation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            Text(WortschatzService.badgeText(card, style: style, leitnerSession: leitnerSession))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Scope

struct WortschatzScopeSection: View {
    @Binding var scope: WortschatzScope
    /// Words in scope.
    let total: Int

    var body: some View {
        Section {
            WortschatzScopeChips(scope: $scope)
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 0))
        } header: {
            HStack {
                Text("Scope").themedSectionHeader()
                Spacer()
                Text("\(total) words")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            Text("Progress on a level you switch off is kept; its words simply wait.")
                .font(.caption2)
        }
        .themedListRow()
    }
}

// MARK: - Der Karteikasten

struct WortschatzKarteikastenSection: View {
    let buckets: [WortschatzService.Bucket]
    let style: FlashcardStyle
    let known: Int
    let total: Int

    var body: some View {
        Section {
            KarteikastenChart(buckets: buckets)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 4, trailing: 16))
        } header: {
            Text(verbatim: BilingualLabel.text("Der Karteikasten · Your word box")).themedSectionHeader()
        } footer: {
            Text(style == .leitner
                 ? "Each bar is a box. Right moves a word up a box, wrong sends it back to Box 1. Known: \(known) of \(total) in scope."
                 : "Each bar is how many days until those words come up again. A word counts as known after three weeks of spacing or three correct reviews in a row. Known: \(known) of \(total) in scope.")
                .font(.caption2)
        }
        .themedListRow()
    }
}

// MARK: - Options

/// Study with, the daily and per-session sizes, the front side and the der/die/das question,
/// all on the box's own settings keys.
struct WortschatzOptionsSection: View {
    /// "More in Settings ▸ Cards", where the app has that page.
    var onMoreSettings: (() -> Void)? = nil

    @AppStorage(WortschatzPrefs.styleKey) var styleRaw = FlashcardStyle.anki.rawValue
    @AppStorage(WortschatzPrefs.newPerDayKey) var newPerDay = WortschatzPrefs.newPerDayDefault
    @AppStorage(WortschatzPrefs.sessionCapKey) var sessionCap = WortschatzPrefs.sessionCapDefault
    @AppStorage(CardStudyPrefs.germanFirstKey) var germanFirst = true
    @AppStorage(CardStudyPrefs.articleQuizKey) var articleQuiz = true

    @State var isExpanded = false

    private var style: FlashcardStyle {
        guard let s = FlashcardStyle(rawValue: styleRaw), s != .default else { return .anki }
        return s
    }

    private var summary: String {
        "\(style.rawValue) · \(newPerDay) new a day · \(sessionCap) per session"
    }

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $isExpanded) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Study with")
                    Picker("Study with", selection: $styleRaw) {
                        Text(FlashcardStyle.anki.rawValue).tag(FlashcardStyle.anki.rawValue)
                        Text(FlashcardStyle.leitner.rawValue).tag(FlashcardStyle.leitner.rawValue)
                    }
                    .pickerStyle(.segmented)
                    Text(style.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 8) {
                    Text("New words per day")
                    Picker("New words per day", selection: $newPerDay) {
                        ForEach(WortschatzPrefs.newPerDayOptions, id: \.self) { n in
                            Text("\(n)").tag(n)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Cards per session")
                    Picker("Cards per session", selection: $sessionCap) {
                        ForEach(WortschatzPrefs.sessionCapOptions, id: \.self) { n in
                            Text("\(n)").tag(n)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)

                Picker("Front side", selection: $germanFirst) {
                    Text("German").tag(true)
                    Text("English").tag(false)
                }

                Toggle("Ask der / die / das first", isOn: $articleQuiz)

                if let onMoreSettings {
                    Button {
                        onMoreSettings()
                    } label: {
                        Label("More in Settings ▸ Cards", decorativeSystemImage: "slider.horizontal.3")
                            .font(.subheadline)
                    }
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Options")
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .themedListRow()
    }
}

// MARK: - Hero row

/// The box's one number and one button: how much is waiting today, and Start. Same shape as the
/// Today plan's hero pick, so the loudest button in both places is the same button.
struct WortschatzHeroRow: View {
    let summary: WortschatzService.Summary
    let scopeSummary: String
    let onStart: () -> Void
    /// Offered when today's budget is spent but the box still has unseen words.
    var onLearnMore: (() -> Void)? = nil

    @Environment(\.appTheme) var theme

    private var allDone: Bool { summary.todo == 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("\(summary.todo)")
                    .themedNumber(44)
                    .font(.system(size: 44, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(allDone ? .secondary : .primary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(allDone ? "All done for today" : "\(summary.due) reviews + \(summary.new) new")
                        .themedLabel(.headline, size: 17)
                        .foregroundStyle(.primary)
                    Text(scopeSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            if allDone {
                if let onLearnMore {
                    Button(action: onLearnMore) {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                                .accessibilityHidden(true)
                            Text("Learn \(WortschatzPrefs.bonusStep) more new words")
                        }
                        .themedLabel(.subheadline.weight(.semibold), size: 15)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .overlay(theme.pillShape.stroke(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundStyle(.secondary))
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("Nothing is due and every word in scope has been seen. Come back tomorrow, or widen the scope.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Button(action: onStart) {
                    HStack(spacing: 6) {
                        Text("Start")
                        Image(systemName: "arrow.right")
                            .accessibilityHidden(true)
                    }
                    .themedLabel(.subheadline.weight(.semibold), size: 16)
                    .textCase(theme.uppercaseSectionHeaders ? .uppercase : nil)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.blue, in: theme.pillShape)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 8)
    }
}
