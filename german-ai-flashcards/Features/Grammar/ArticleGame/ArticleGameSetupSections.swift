//
//  ArticleGameSetupSections.swift
//  german-ai-flashcards
//
//  The der/die/das launcher's sections, shared with the Android app (linked into
//  DieKarteiAndroid/Sources/DieKartei/SharedViews): Your Progress, the round options, and the
//  noun sources (Goethe lists, the dictionary shuffle, the coach's words, your decks). Each app's
//  `ArticleGameSetupView` reads its own store, owns the launch, and adds what only it has (iOS:
//  the AI topic).
//

import SwiftUI

/// Your Progress: rounds played, first-try accuracy over the last ten, the tricky nouns, and
/// „Drill your tricky nouns“ once there are enough of them for a round.
struct ArticleProgressSection: View {
    let rounds: Int
    let accuracy: Int?
    let trickyCount: Int
    var onDrillTricky: () -> Void

    var body: some View {
        Section {
            HStack(spacing: 0) {
                progressStat("\(rounds)", rounds == 1 ? "round" : "rounds")
                if let accuracy {
                    Divider().padding(.vertical, 6)
                    progressStat("\(accuracy)%", "first-try, last 10")
                }
                Divider().padding(.vertical, 6)
                progressStat("\(trickyCount)", trickyCount == 1 ? "tricky noun" : "tricky nouns")
            }

            if trickyCount >= ArticleGameService.minQuestions {
                Button(action: onDrillTricky) {
                    Label(
                        "Drill your tricky nouns",
                        decorativeSystemImage: "exclamationmark.arrow.trianglehead.2.clockwise.rotate.90"
                    )
                    .font(.subheadline)
                }
            }
        } header: {
            Text("Your Progress")
        }
    }

    func progressStat(_ value: String, _ caption: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline.monospacedDigit())
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Nouns per round and „Bring back tricky nouns“ (iOS's `articleGame.*` settings).
struct ArticleOptionsSection: View {
    @Binding var questionCount: Int
    @Binding var trickyFirst: Bool

    static let questionCountOptions = [5, 10, 15, 20]

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("Nouns per round")
                Picker("Nouns per round", selection: $questionCount) {
                    ForEach(Self.questionCountOptions, id: \.self) { n in
                        Text("\(n)").tag(n)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(.vertical, 4)

            Toggle("Bring back tricky nouns", isOn: $trickyFirst)
        } footer: {
            Text("With tricky nouns on, up to half of each round re-asks words you've missed before.")
        }
    }
}

/// The bundled Goethe lists, one row per level.
struct ArticleGoetheSection: View {
    var onPick: (GoetheLevel) -> Void

    var body: some View {
        Section {
            ForEach(GoetheLevel.allCases) { level in
                Button {
                    onPick(level)
                } label: {
                    ArticleSourceRow(title: "Goethe \(level.rawValue) Nouns", subtitle: level.examName,
                                     icon: "text.book.closed")
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Goethe Vocabulary")
        } footer: {
            Text("Exam-list nouns with their articles — the words certification levels expect you to know.")
        }
    }
}

/// Random nouns from the on-device dictionary (where the app ships it).
struct ArticleDictionarySection: View {
    var onShuffle: () -> Void

    var body: some View {
        Section {
            Button(action: onShuffle) {
                ArticleSourceRow(title: "Dictionary Shuffle", subtitle: "Random nouns from the on-device dictionary",
                                 icon: "shuffle")
            }
            .buttonStyle(.plain)
        } header: {
            Text("Wiktionary")
        } footer: {
            Text("93,000+ nouns offline — expect surprises beyond the textbook.")
        }
    }
}

/// Nouns the coach has seen the learner working on.
struct ArticleLearnerSection: View {
    let nounCount: Int
    var onPick: () -> Void

    var body: some View {
        Section {
            Button(action: onPick) {
                ArticleSourceRow(title: "Words You're Learning", subtitle: "\(nounCount) nouns from your practice",
                                 icon: "brain.head.profile")
            }
            .buttonStyle(.plain)
        } header: {
            Text("From Your Coach")
        } footer: {
            Text("Nouns the coach has seen you working on, with articles checked against the dictionary.")
        }
    }
}

/// One saved deck's nouns with articles, ready for a round.
struct ArticleDeckPool: Identifiable {
    let id: UUID
    let topic: String
    let questions: [ArticleQuestion]
}

/// The learner's own decks that hold enough nouns with articles.
struct ArticleDeckSection: View {
    let pools: [ArticleDeckPool]
    var onPick: (ArticleDeckPool) -> Void

    var body: some View {
        Section("Your Decks") {
            ForEach(pools) { pool in
                Button {
                    onPick(pool)
                } label: {
                    ArticleSourceRow(title: pool.topic, subtitle: "\(pool.questions.count) nouns with articles",
                                     icon: "rectangle.stack")
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// A source row: tinted icon tile, title and subtitle, chevron.
struct ArticleSourceRow: View {
    let title: String
    let subtitle: String
    let icon: String
    @Environment(\.appTheme) var appTheme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 34, height: 34)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: appTheme.innerRadius(8), style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
