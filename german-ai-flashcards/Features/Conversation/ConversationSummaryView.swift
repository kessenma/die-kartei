import SwiftUI

/// The end-of-session coaching report: stats, strengths, areas to improve, a recurring
/// pattern, vocabulary used, and a one-tap "build a flashcard deck" action.
///
/// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews): the
/// chat comes in as `ChatReportFacts`, and the deck builder as `ReviewDeckDestination`, which each
/// app makes in its `ConversationSummaryView+Platform.swift` (iOS keeps its old initializer there).
struct ConversationSummaryView: View {
    let conversation: ChatReportFacts
    let summary: ConversationSummary
    /// The deck builder the last section opens.
    var deckBuilder: ReviewDeckDestination
    var onDone: () -> Void

    var body: some View {
        NavigationStack {
            List {
                statsSection.themedListRow()

                if !summary.strengths.isEmpty {
                    section("What you did well", systemImage: "hand.thumbsup.fill", tint: .green, items: summary.strengths).themedListRow()
                }
                if !summary.improvements.isEmpty {
                    section("Room to improve", systemImage: "arrow.up.forward.circle.fill", tint: .orange, items: summary.improvements).themedListRow()
                }
                if !summary.patternNote.isEmpty {
                    Section {
                        Text(summary.patternNote).font(.callout)
                    } header: {
                        Text("Pattern noticed").themedSectionHeader()
                    }
                    .themedListRow()
                }
                if let raw = summary.rawText, summary.strengths.isEmpty, summary.improvements.isEmpty {
                    Section {
                        Text(raw).font(.callout)
                    } header: {
                        Text("Coach's notes").themedSectionHeader()
                    }
                    .themedListRow()
                }

                if let reviews = summary.spacedReviews, !reviews.isEmpty {
                    Section {
                        FlowChips(items: reviews)
                    } header: {
                        Label("Reviewed in conversation (\(reviews.count))", decorativeSystemImage: "arrow.triangle.2.circlepath")
                            .themedSectionHeader()
                    } footer: {
                        Text("You used these due words correctly, so their flashcard review has been pushed further out — spaced repetition, straight from the chat.")
                            .font(.caption2)
                    }
                    .themedListRow()
                }

                if !summary.wordsPracticed.isEmpty {
                    Section {
                        FlowChips(items: summary.wordsPracticed)
                    } header: {
                        Text("Vocabulary you used").themedSectionHeader()
                    }
                    .themedListRow()
                }

                if !conversation.savedVocab.isEmpty {
                    Section {
                        ForEach(conversation.savedVocab) { item in
                            HStack {
                                Text(item.german)
                                Spacer()
                                Text(item.english).foregroundStyle(.secondary)
                            }
                            .font(.callout)
                        }
                    } header: {
                        Label("Words you saved (\(conversation.savedVocab.count))", decorativeSystemImage: "bookmark.fill")
                            .themedSectionHeader()
                    } footer: {
                        Text("Add these to a deck below.")
                            .font(.caption2)
                    }
                    .themedListRow()
                }

                deckSection.themedListRow()
            }
            .themedListScreen()
            .navigationTitle("Your report")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDone() }
                }
            }
        }
    }

    // MARK: - Sections

    private var statItems: [(value: String, label: String)] {
        var items: [(value: String, label: String)] = [
            ("\(summary.turnCount)", "Your turns"),
            (conversation.durationLabel, "Duration"),
            ("\(summary.correctionCount)", "Corrections"),
        ]
        // Only surface self-corrections when the learner actually repaired some (Nudge me mode).
        if let selfFixed = summary.selfCorrections, selfFixed > 0 {
            items.append(("\(selfFixed)", "Self-fixed"))
        }
        items.append(contentsOf: [
            ("\(summary.hintsUsed ?? 0)", "Hints used"),
            ("\(summary.translationsUsed ?? 0)", "Translations"),
            ("\(summary.phraseHelperUsed ?? 0)", "Phrase helps"),
        ])
        if let streak = summary.bestUnaidedStreak, streak > 0 {
            items.append(("\(streak)", "On your own"))
        }
        return items
    }

    #if os(Android)
    /// `statItems` three to a row.
    var statRows: [[(value: String, label: String)]] {
        stride(from: 0, to: statItems.count, by: 3).map { Array(statItems[$0..<min($0 + 3, statItems.count)]) }
    }
    #endif

    private var statsSection: some View {
        Section {
            #if os(Android)
            // SkipUI draws nothing for a LazyVGrid in a List row: the same three columns as rows.
            VStack(spacing: 16) {
                ForEach(Array(statRows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 0) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, item in
                            stat(value: item.value, label: item.label)
                        }
                        ForEach(0..<(3 - row.count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
            #else
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 16) {
                ForEach(Array(statItems.enumerated()), id: \.offset) { _, item in
                    stat(value: item.value, label: item.label)
                }
            }
            .padding(.vertical, 4)
            #endif
        } header: {
            Text(conversation.createdAt.formatted(date: .abbreviated, time: .shortened))
                .themedSectionHeader()
        } footer: {
            if summary.unaidedStreakIsRecord == true, let streak = summary.bestUnaidedStreak {
                Text("\(streak) turn\(streak == 1 ? "" : "s") in a row without hints or translations. Your best yet.")
                    .font(.caption2)
            }
        }
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.weight(.semibold))
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func section(_ title: String, systemImage: String, tint: Color, items: [String]) -> some View {
        Section {
            // Keyed by section and place: SkipUI's List keys every row of the screen together, so
            // two sections' rows numbered from 0 would clash on Android.
            ForEach(Array(items.enumerated()).map { (key: "\(title)-\($0.offset)", item: $0.element) }, id: \.key) { row in
                let item = row.item
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: systemImage).foregroundStyle(tint).font(.caption)
                        .padding(.top, 3)
                        .accessibilityHidden(true)
                    Text(item).font(.callout).fixedSize(horizontal: false, vertical: true)
                }
            }
        } header: {
            Text(title).themedSectionHeader()
        }
    }

    @ViewBuilder private var deckSection: some View {
        Section {
            NavigationLink {
                deckBuilder
            } label: {
                Label("Build a flashcard deck from this chat", decorativeSystemImage: "rectangle.stack.badge.plus")
            }
            .disabled(!deckBuilder.isAvailable)
        } footer: {
            Text("Pick which words to keep and how many, then start a new deck or merge them into one you already have.")
                .font(.caption2)
        }
    }
}
