//
//  JournalEntryParts.swift
//  german-ai-flashcards
//
//  The editor's pieces both apps show above the writing (JournalEntryView on iOS, Android's
//  typed editor): the date, level and word line, and the essay's prompt card with the bank's
//  sentence starters. Moved out of JournalEntryView unchanged.
//

import SwiftUI

/// "Mo., 21. Sept. · A2 … 42 · Ziel 60–110".
struct JournalEntryHeader: View {
    let entry: any JournalEntryFacts
    /// The draft's words, which run ahead of the saved text while typing.
    let wordCount: Int

    var body: some View {
        HStack(spacing: 8) {
            Label(entry.dateLine, decorativeSystemImage: entry.kind.systemImage)
                .labelStyle(.titleAndIcon)
            Text("·")
            Text(entry.level.rawValue)
            Spacer()
            Text(wordLine)
                .monospacedDigit()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private var wordLine: String {
        if entry.hasTarget {
            return "\(wordCount) · Ziel \(entry.targetMin)–\(entry.targetMax)"
        }
        return "\(wordCount) \(wordCount == 1 ? "word" : "words")"
    }
}

/// The essay's question, its English, and the bank's sentence starters, which type themselves
/// into the text. Folds to one line once the learner is writing.
struct JournalPromptCard: View {
    let entry: any JournalEntryFacts
    @Binding var expanded: Bool
    /// Starters are offered while typing (not on the Pencil page).
    let showsStarters: Bool
    /// The text a tapped starter types in (`insertion(for:)`).
    let onStarter: (String) -> Void

    var body: some View {
        let scaffold = entry.promptID.flatMap(WritingPromptBank.find(id:))?.scaffold ?? []
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(.easeInOut(duration: 0.15)) { expanded.toggle() }
            } label: {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "quote.opening").accessibilityHidden(true)
                        .font(.caption).foregroundStyle(SchreibenTile.tint).padding(.top, 3)
                    Text(entry.promptDE ?? "")
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.leading)
                        .lineLimit(expanded ? nil : 1)
                    Spacer(minLength: 4)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").accessibilityHidden(true)
                        .font(.caption2).foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)
            if expanded {
                if let en = entry.promptEN, !en.isEmpty {
                    Text(en).font(.caption).foregroundStyle(.secondary)
                }
                if !scaffold.isEmpty, showsStarters {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(scaffold, id: \.self) { starter in
                                Button(starter) {
                                    onStarter(Self.insertion(for: starter))
                                }
                                .font(.caption)
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }
                }
            }
        }
        .padding(10)
        .background(SchreibenTile.tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    /// "Am Wochenende…" types "Am Wochenende"; a whole starter gets a space after it.
    static func insertion(for starter: String) -> String {
        starter.hasSuffix("…") ? String(starter.dropLast()) : starter + " "
    }
}

extension JournalKind {
    /// The empty editor's hint.
    var editorPlaceholder: String {
        switch self {
        case .tagebuch: BilingualLabel.text("Wie war's heute? · How did it go today? German, English or both.")
        case .aufsatz: BilingualLabel.text("Schreib deinen Aufsatz · Write your essay here.")
        }
    }
}
