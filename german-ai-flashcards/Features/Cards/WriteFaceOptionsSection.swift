//
//  WriteFaceOptionsSection.swift
//  german-ai-flashcards
//
//  "Schreiben options" on a deck's start screen, under the Schreiben switch while it is on
//  (Kyle, 2026-12-04: the look-first switch was buried in Settings). The same @AppStorage keys as
//  Settings ▸ Flashcards, so both stay in step. iOS and the Mac; Android passes no section.
//

import SwiftUI

struct WriteFaceOptionsSection: View {
    /// How many cards Start would ask with the card filter; nil when nothing is filtered.
    var filteredCount: Int?
    /// How many Start would deal without the filter (the due ones in Anki and Leitner).
    var totalCount: Int
    /// The deck is saved (only saved cards know whether they were ever reviewed).
    var hasSavedCards: Bool = true

    @AppStorage(CardStudyPrefs.writeFaceOptionsOpenKey) private var open = false
    @AppStorage(CardStudyPrefs.writeFaceLookFirstKey) private var lookFirst = false
    @AppStorage(CardStudyPrefs.writeFaceSlipKey) private var slipRaw = WriteSlipRule.standard.rawValue
    @AppStorage(CardStudyPrefs.writeFaceCardsKey) private var cardsRaw = WriteCardFilter.all.rawValue
    @AppStorage(CardStudyPrefs.writeFaceShowReadingKey) private var showReading = true
    @AppStorage(CardStudyPrefs.writeFacePadFrameKey) private var padFrame = ""
    @AppStorage(WriteFaceLayout.key) private var layoutRaw = WriteFaceLayout.oneCard.rawValue

    private var filter: WriteCardFilter { WriteCardFilter(rawValue: cardsRaw) ?? .all }
    private var slip: WriteSlipRule { WriteSlipRule(rawValue: slipRaw) ?? .standard }

    var body: some View {
        VStack(spacing: 6) {
            DisclosureGroup(isExpanded: $open) {
                VStack(alignment: .leading, spacing: 16) {
                    if CardStudyPrefs.writeFacePencilAvailable { layoutRow }
                    lookFirstRow
                    slipRow
                    cardsRow
                    if CardStudyPrefs.writeFacePencilAvailable { pencilRows }
                }
                .padding(.top, 10)
            } label: {
                Label("Schreiben options", systemImage: "pencil.line")
                    .font(.subheadline.weight(.semibold))
            }
            // An empty filter says so even with the section closed.
            if !open, filteredCount == 0 { emptyLine }
        }
        .frame(maxWidth: 320)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.quaternary.opacity(0.5)))
    }

    /// iPad: one card at a time, or the round as a list (`WriteFaceLayout`).
    private var layoutRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            BiText("Ansicht · Layout")
                .font(.subheadline)
            Picker("Layout", selection: $layoutRaw) {
                ForEach(WriteFaceLayout.allCases, id: \.self) { layout in
                    Text(layout.label).tag(layout.rawValue)
                }
            }
            .pickerStyle(.segmented)
            caption(WriteFaceLayout.caption)
        }
    }

    private var lookFirstRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(bi: "Neue Wörter erst zeigen · Show new words first", isOn: $lookFirst)
            caption("A card you have never reviewed shows its word first: look, cover it, then write it from memory. That answer counts as Didn't know.")
        }
    }

    private var slipRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            BiText("Ein Buchstabe falsch · One letter off")
                .font(.subheadline)
            Picker("One letter off", selection: $slipRaw) {
                ForEach(WriteSlipRule.allCases, id: \.self) { rule in
                    Text(rule.label).tag(rule.rawValue)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            caption("A typed word with one small slip, like i for e. \(slip.caption)")
        }
    }

    private var cardsRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            BiText("Welche Karten · Which cards")
                .font(.subheadline)
            Picker("Which cards", selection: $cardsRaw) {
                Text("Alle").tag(WriteCardFilter.all.rawValue)
                Text("Phrasen").tag(WriteCardFilter.phrases.rawValue)
                Text("Neue Wörter").tag(WriteCardFilter.newWords.rawValue)
            }
            .pickerStyle(.segmented)
            .accessibilityHint("All cards, phrase cards only, or only cards you have never reviewed.")
            if let filteredCount {
                if filteredCount == 0 {
                    emptyLine
                } else {
                    caption("This session asks \(WriteCardFilter.countLine(filteredCount, of: totalCount)).")
                }
            } else {
                caption(filter == .newWords && !hasSavedCards
                        ? "Only saved decks know which words are new."
                        : "Alle: every card. Phrasen: phrase cards only. Neue Wörter: cards you have never reviewed.")
            }
        }
    }

    @ViewBuilder
    private var pencilRows: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(bi: "Zeigen, was der Stift gelesen hat · Show what the Pencil read", isOn: $showReading)
            caption("After Aufdecken, a line shows what the iPad read from your writing. For testing: it never grades or picks a rating.")
        }
        if !padFrame.isEmpty {
            Button {
                padFrame = ""
            } label: {
                Label(bi: "Schreibfeld zurücksetzen · Reset the writing pad", systemImage: "arrow.counterclockwise")
                    .font(.subheadline)
            }
            .buttonStyle(.borderless)
        }
    }

    private var emptyLine: some View {
        Label(filter.emptyMessage, systemImage: "exclamationmark.circle")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
