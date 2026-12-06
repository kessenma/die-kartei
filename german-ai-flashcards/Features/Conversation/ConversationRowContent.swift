//
//  ConversationRowContent.swift
//  german-ai-flashcards
//
//  One saved chat's row, drawn from `ConversationRowFacts` (Models/LibraryRowFacts.swift).
//  Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews):
//  iOS's `ConversationRow` and Android's Library chats draw the same row.
//

import SwiftUI

struct ConversationRowContent: View {
    let facts: ConversationRowFacts

    @Environment(\.appTheme) var appTheme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: facts.symbolName)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 32, height: 32)
                .background(Color.accentColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: appTheme.innerRadius(8)))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(facts.title)
                    .font(.body)
                    .lineLimit(1)
                Text(facts.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text(facts.createdAt.formatted(date: .abbreviated, time: .shortened))
                    Label(facts.durationLabel, decorativeSystemImage: "clock")
                        .labelStyle(.titleAndIcon)
                    if facts.hintsUsed > 0 {
                        Label("\(facts.hintsUsed)", decorativeSystemImage: "lightbulb.fill")
                            .labelStyle(.titleAndIcon)
                            .foregroundStyle(.yellow)
                    }
                    if facts.translationsUsed > 0 {
                        Label("\(facts.translationsUsed)", decorativeSystemImage: "character.book.closed.fill")
                            .labelStyle(.titleAndIcon)
                    }
                    if facts.typed {
                        Label("Typed", decorativeSystemImage: "keyboard.fill")
                            .labelStyle(.iconOnly)
                            .accessibilityLabel("Typed")
                    }
                    if facts.hasReport {
                        Label("Report", decorativeSystemImage: "checkmark.seal.fill")
                            .labelStyle(.iconOnly)
                            .foregroundStyle(.indigo)
                            .accessibilityLabel("Report")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            Spacer()

            if let model = facts.model {
                model.logoImage.resizable().scaledToFit()
                    .frame(width: 22, height: 22)
                    .clipShape(RoundedRectangle(cornerRadius: appTheme.innerRadius(5)))
                    .accessibilityHidden(true)
            }
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 2)
    }
}
