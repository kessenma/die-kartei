//
//  WortschatzBrowseList.swift
//  german-ai-flashcards
//
//  Every Goethe word with its status. Search German or English, narrow by level, word class, and
//  what the box knows about the word (new, due, difficult, known). Each app's
//  `WortschatzBrowseView` reads its own store and hands this list the per-word joins
//  (`WortschatzBrowseLookup`); this file is compiled into both apps.
//

import SwiftUI

/// The browse list's status chips.
enum WortschatzStatusFilter: String, CaseIterable, Identifiable {
    case today, new, due, difficult, known

    var id: String { rawValue }

    var label: String {
        switch self {
        case .today: "Today"
        case .new: "New"
        case .due: "Due"
        case .difficult: "Tricky"
        case .known: "Known"
        }
    }

    var systemImage: String {
        switch self {
        case .today: "calendar"
        case .new: "sparkle"
        case .due: "clock"
        case .difficult: "exclamationmark.triangle"
        case .known: "checkmark.seal"
        }
    }

    var tint: Color {
        switch self {
        case .today: .blue
        case .new: .gray
        case .due: .orange
        case .difficult: .red
        case .known: .green
        }
    }
}

/// What the list knows about each word: its card in the box, and whether the der/die/das and
/// matching games keep catching it. Built once per body pass by the owner, not once per row.
struct WortschatzBrowseLookup {
    let card: (GoetheWord) -> (any WortschatzCard)?
    let articleTricky: (GoetheWord) -> Bool
    let matchingTricky: (GoetheWord) -> Bool
}

struct WortschatzBrowseList: View {
    /// The hub's scope on arrival; the word-class chips start from it, the level chips from "all".
    let initialScope: WortschatzScope
    let style: FlashcardStyle
    /// The status chip to start on (the hub's "See all from today" link).
    let initialStatus: WortschatzStatusFilter?
    let leitnerSession: Int
    let lookup: WortschatzBrowseLookup
    /// A tapped word (iOS opens its history sheet). Nil: rows aren't buttons.
    var onSelect: ((GoetheWord) -> Void)? = nil

    @State var searchText = ""
    @State var level: GoetheLevel? = nil
    @State var wordTypes: Set<GoetheWordType> = []
    @State var status: WortschatzStatusFilter? = nil

    var body: some View {
        let words = filteredWords()

        List {
            Section {
                WortschatzLevelChips(level: $level)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 4, trailing: 0))
                typeChips
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 0))
                statusChips
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 0))
            }
            .themedListRow()

            Section {
                ForEach(words) { word in
                    if let onSelect {
                        Button {
                            onSelect(word)
                        } label: {
                            row(word)
                        }
                        .buttonStyle(.plain)
                    } else {
                        row(word)
                    }
                }
            } header: {
                Text("\(words.count) words").themedSectionHeader()
            }
            .themedListRow()
        }
        .themedListScreen()
        .searchable(text: $searchText, prompt: "Search words or translations")
        .navigationTitle("All Words")
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            if wordTypes.isEmpty {
                wordTypes = initialScope.wordTypes
                status = initialStatus
            }
        }
    }

    private func row(_ word: GoetheWord) -> some View {
        let card = lookup.card(word)
        return GoetheEntryRow(
            word: word,
            badge: card.map { WortschatzService.badgeText($0, style: style, leitnerSession: leitnerSession) } ?? "new",
            badgeColor: card.map { WortschatzService.badgeColor($0, style: style, leitnerSession: leitnerSession) } ?? .gray
        )
    }

    // MARK: - Chips

    private var typeChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(GoetheWordType.allCases) { type in
                    FilterPill(label: type.label, tint: .purple, isOn: wordTypes.contains(type), showsClearGlyph: false) {
                        withAnimation(Motion.snappy(duration: 0.25)) {
                            if wordTypes.contains(type) {
                                if wordTypes.count > 1 { wordTypes.remove(type) }
                            } else {
                                wordTypes.insert(type)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private var statusChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(WortschatzStatusFilter.allCases) { candidate in
                    FilterPill(label: candidate.label, systemImage: candidate.systemImage,
                               tint: candidate.tint, isOn: status == candidate) {
                        withAnimation(Motion.snappy(duration: 0.25)) {
                            status = status == candidate ? nil : candidate
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Filtering

    private func filteredWords() -> [GoetheWord] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return GoetheVocabService.orderedWords.filter { word in
            if let level, !word.levels.contains(level) { return false }
            guard wordTypes.contains(word.wordType) else { return false }
            if !query.isEmpty,
               !word.word.localizedCaseInsensitiveContains(query),
               !(word.translation?.localizedCaseInsensitiveContains(query) ?? false) {
                return false
            }
            guard let status else { return true }
            let card = lookup.card(word)
            switch status {
            case .today:
                guard let card else { return false }
                return WortschatzService.reviewedToday(card)
            case .new:
                return card.map { WortschatzService.isNew($0) } ?? true
            case .due:
                guard let card else { return false }
                return WortschatzService.isDue(card, style: style, leitnerSession: leitnerSession)
            case .difficult:
                guard let card else { return false }
                return WortschatzService.isDifficult(
                    card,
                    articleTricky: lookup.articleTricky(word),
                    matchingTricky: lookup.matchingTricky(word)
                )
            case .known:
                guard let card else { return false }
                return WortschatzService.isKnown(card)
            }
        }
    }
}
