//
//  CardSetupLayout.swift
//  german-ai-flashcards
//
//  PROTOTYPE (UI_POLISH.md Phase 8b, branch ui-polish-phase8-proto): the flashcard setup screen
//  as option A, behind one key so Kyle can compare without a rebuild. Shared with the Android app
//  (DieKarteiAndroid/shared_views.txt). Today's screen stays the default.
//
//  iOS: launch with `-cards.setupLayout compact`. Android: a `cards.setupLayout` string in
//  shared_prefs/defaults.xml.
//
//  Compact = the deck, Start, and an "Options" row that opens today's choices. The study mode and
//  the examples side are remembered per deck at Start (the front side, shuffle and auto-advance
//  are app-wide settings already, so they carry over by themselves).
//

import SwiftUI

/// Which flashcard setup screen a deck opens on.
enum CardSetupLayout: String, CaseIterable, Identifiable {
    /// Today's screen: the card-stack picture, every choice, then Start.
    case classic
    /// Option A: deck, Start, and the choices behind an "Options" row; remembered per deck.
    case compact

    static let key = "cards.setupLayout"

    var id: String { rawValue }

    static var current: CardSetupLayout {
        CardSetupLayout(rawValue: SharedDefaults.store.string(forKey: key) ?? "") ?? .classic
    }
}

/// A deck's last setup choices, kept on this device (`SharedDefaults.store`, both apps).
enum CardSetupMemory {
    static func styleKey(_ deck: UUID) -> String { "cards.setup.\(deck.uuidString).style" }
    static func examplesKey(_ deck: UUID) -> String { "cards.setup.\(deck.uuidString).examplesOnGerman" }

    /// The study mode last started on this deck, if any.
    static func style(_ deck: UUID?) -> FlashcardStyle? {
        guard let deck, let raw = SharedDefaults.store.string(forKey: styleKey(deck)) else { return nil }
        return FlashcardStyle(rawValue: raw)
    }

    /// The examples side last started with on this deck, if any.
    static func examplesOnGerman(_ deck: UUID?) -> Bool? {
        guard let deck, SharedDefaults.store.object(forKey: examplesKey(deck)) != nil else { return nil }
        return SharedDefaults.store.bool(forKey: examplesKey(deck))
    }

    static func remember(_ deck: UUID?, style: FlashcardStyle, examplesOnGerman: Bool) {
        guard let deck else { return }
        SharedDefaults.store.set(style.rawValue, forKey: styleKey(deck))
        SharedDefaults.store.set(examplesOnGerman, forKey: examplesKey(deck))
    }

    /// "Anki · German first · shuffled": what Start will do, on the collapsed Options row.
    static func summary(style: FlashcardStyle, germanFirst: Bool, shuffle: Bool, autoAdvance: Bool) -> String {
        var parts = [style.rawValue, germanFirst ? "German first" : "English first"]
        parts.append(shuffle ? "shuffled" : "deck order")
        if autoAdvance { parts.append("auto-advance") }
        return parts.joined(separator: " · ")
    }
}

/// The compact setup's "Options" row: what Start will do, and a disclosure for the choices.
struct FlashcardOptionsRow: View {
    let summary: String
    @Binding var isExpanded: Bool

    @Environment(\.appTheme) var theme

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Options")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: theme.innerRadius(12), style: .continuous)
                    .fill(ThemeSystemColor.tertiaryFill)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(Text(isExpanded ? "Shown" : "Hidden"))
    }
}
