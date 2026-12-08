//
//  ConversationQualityList.swift
//  german-ai-flashcards
//
//  Fortschritt ▸ Gespräche's list: the learner's conversation numbers and how many conversations
//  would count at each candidate bar (ConversationQualityService). Both apps draw it; each reads
//  its own conversations (iOS: ConversationQualityView).
//

import SwiftUI

struct ConversationQualityList: View {
    let stats: ConversationQualityService.Distribution

    var body: some View {
        List {
            if stats.isEmpty {
                Section {
                    Text("No finished conversations yet. Hold a few chats and this fills in.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .themedListRow()
            } else {
                summarySection(stats)
                barsSection(stats)
            }
        }
        .navigationTitle(BilingualLabel.text("Gespräche · Conversations"))
        .navigationBarTitleDisplayMode(.inline)
        .themedListScreen()
    }

    private func summarySection(_ stats: ConversationQualityService.Distribution) -> some View {
        Section {
            row("Conversations", "\(stats.total)")
            row("Long enough to judge", "\(stats.judged)")
            if stats.tooShort > 0 {
                row("Too short (under \(ConversationQualityService.minimumTurns) turns)", "\(stats.tooShort)")
            }
            if let lower = stats.lowerQuartile, let median = stats.median, let upper = stats.upperQuartile {
                row("Corrections per turn", "\(fmt(lower)) · \(fmt(median)) · \(fmt(upper))")
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Deine Zahlen · Your Numbers")).themedSectionHeader()
        } footer: {
            Text("Corrections per turn shown as lower quartile · median · upper quartile. Lower is better held.")
                .font(.caption2)
        }
        .themedListRow()
    }

    private func barsSection(_ stats: ConversationQualityService.Distribution) -> some View {
        Section {
            ForEach(stats.clearing, id: \.bar) { entry in
                HStack {
                    Text("≤ \(fmt(entry.bar)) per turn")
                        .font(.subheadline)
                        .fontWeight(entry.bar == ConversationQualityService.qualityDensityBar ? .semibold : .regular)
                    Spacer()
                    Text("\(entry.count) of \(stats.judged)")
                        .font(.subheadline)
                        .foregroundStyle(entry.bar == ConversationQualityService.qualityDensityBar ? .primary : .secondary)
                }
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Mögliche Messlatte · Candidate Bars")).themedSectionHeader()
        } footer: {
            Text("The Spitze currently counts a conversation as well held at ≤ \(fmt(ConversationQualityService.qualityDensityBar)) corrections per turn, and asks for \(ConversationQualityService.qualityGoal) of them. If that reads too strict or too easy against your own numbers above, it's one constant in ConversationQualityService.")
                .font(.caption2)
        }
        .themedListRow()
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.subheadline)
            Spacer()
            Text(value).font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func fmt(_ value: Double) -> String { String(format: "%.2f", value) }
}
