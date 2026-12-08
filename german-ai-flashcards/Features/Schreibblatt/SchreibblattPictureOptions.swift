//
//  SchreibblattPictureOptions.swift
//  german-ai-flashcards
//
//  Bilder · Pictures on the Schreibblatt's setup screen (iOS and Mac; Android has none yet): the
//  switch, the live settings (the same keys as the gear ▸ Blatt and the Spickzettel's picture
//  button), the knobs a new sheet freezes (Bildspalte; on Abruf the prompt), how many of the words
//  have a picture, and "Fehlende Bilder machen", which draws the missing card pictures through the
//  app's own deck run (`DeckIllustrationService`, the learner's picture source). Never by itself:
//  cloud pictures cost the learner money. docs/SCHREIBBLATT.md ▸ Bilder.
//

import SwiftData
import SwiftUI

struct SchreibblattPictureOptions: View {
    let words: [SchreibblattWord]
    let hideGerman: Bool

    @Environment(\.modelContext) private var modelContext
    /// Optional: a debug sheet shown without the shell has no service, and then nothing is drawn.
    @Environment(MLXGenerationService.self) private var mlxService: MLXGenerationService?

    @AppStorage(SchreibblattPictureKeys.enabled) private var enabled = false
    @AppStorage(SchreibblattPictureKeys.spot) private var spot: SchreibblattPictureSpot = .auto
    @AppStorage(SchreibblattPictureKeys.size) private var size: SchreibblattPictureSize = .medium
    @AppStorage(SchreibblattPictureKeys.timing) private var timing: SchreibblattPictureTiming = .beforeRow
    @AppStorage(SchreibblattPictureKeys.column) private var column = false
    @AppStorage(SchreibblattPictureKeys.recallCue) private var cue: SchreibblattRecallCue = .english

    @State private var summary: SchreibblattPictureLookup.Summary?
    @State private var confirming = false

    private var illustrator: DeckIllustrationService { .shared }

    var body: some View {
        Section {
            Toggle(isOn: $enabled) {
                twoLines(String.bi("Bilder beim Schreiben · Pictures while writing"),
                         enabled ? "A picture of each word while you write it"
                                 : "Off: no pictures on the sheet")
            }
            if enabled {
                if hideGerman {
                    pickerRow(String.bi("Hinweis · Prompt"),
                              cue == .english ? "Each row shows the English to recall from"
                                  : cue == .pictureOnly ? "Each row shows the picture; a word without one keeps its English"
                                  : "Each row shows the picture and the English") {
                        Picker(bi: "Hinweis · Prompt", selection: $cue) {
                            ForEach(SchreibblattRecallCue.allCases) { Text($0.title).tag($0) }
                        }
                    }
                } else {
                    pickerRow(String.bi("Wo · Where"), spotCaption) {
                        Picker(bi: "Wo · Where", selection: $spot) {
                            ForEach(SchreibblattPictureSpot.allCases) { Text($0.title).tag($0) }
                        }
                    }
                    pickerRow(String.bi("Größe · Size"), "How big the picture is on the screen") {
                        Picker(bi: "Größe · Size", selection: $size) {
                            ForEach(SchreibblattPictureSize.allCases) { Text($0.title).tag($0) }
                        }
                    }
                    pickerRow(String.bi("Wann · When"), timing == .beforeRow
                              ? "Before the row: the next picture comes when you finish a word and lift the pen"
                              : "While writing: the picture comes with your first stroke in the row") {
                        Picker(bi: "Wann · When", selection: $timing) {
                            ForEach(SchreibblattPictureTiming.allCases) { Text($0.title).tag($0) }
                        }
                    }
                    Toggle(isOn: $column) {
                        twoLines(String.bi("Bildspalte · Picture column"),
                                 "A small picture beside each word in the Vorlage, on the screen and in the PDF. Set when the sheet is made")
                    }
                }
                availability
            }
        } header: {
            BiText("Bilder · Pictures").themedSectionHeader()
        } footer: {
            if enabled {
                Text(hideGerman
                     ? "The prompt is set when the sheet is made, on the screen and on paper. A picture never shows the German."
                     : "Where, size and when change any time: in the gear ▸ Blatt, or the picture button on the Spickzettel.")
            }
        }
        .themedListRow()
        .task(id: words.map(\.id)) { recount() }
        .onChange(of: illustrator.isRunning) { _, running in
            if !running { recount() }
        }
        .confirmationDialog(drawTitle, isPresented: $confirming, titleVisibility: .visible) {
            Button { draw() } label: {
                let count = summary?.makeableCount ?? 0
                BiText(both: "Bilder machen · Draw \(count)", de: "Bilder machen (\(count))", en: "Draw \(count)")
            }
        } message: {
            Text(drawMessage)
        }
    }

    private var spotCaption: String {
        switch spot {
        case .auto: "Beside the row when the paper there has room on this screen, else in the Spickzettel"
        case .crib: "At the top of the Spickzettel (it has to be open)"
        case .margin: "Beside the row, smaller in a narrow margin; with no room, in the Spickzettel"
        case .both: "Beside the row and in the Spickzettel"
        }
    }

    // MARK: How many have a picture

    @ViewBuilder
    private var availability: some View {
        if let summary, summary.total > 0 {
            let line = SchreibblattPictureSource.countLine(withPicture: summary.withPicture, of: summary.total)
            VStack(alignment: .leading, spacing: 1) {
                Label(line.german, systemImage: summary.withPicture == summary.total ? "photo.stack.fill" : "photo.stack")
                Text(line.english + (summary.unmakeable > 0
                                     ? ". \(summary.unmakeable) can only get one in Zeichnen ▸ Bildermappe."
                                     : ""))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if summary.makeableCount > 0 {
                if illustrator.isRunning {
                    HStack(spacing: 10) {
                        ProgressView(value: illustrator.progress)
                        BiText(both: "Bilder werden gemacht · Drawing \(illustrator.completedCount) of \(illustrator.totalCount)",
                               de: "Bilder werden gemacht: \(illustrator.completedCount) von \(illustrator.totalCount)",
                               en: "Drawing \(illustrator.completedCount) of \(illustrator.totalCount)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else if PictureEngine.isReady, mlxService != nil {
                    Button {
                        confirming = true
                    } label: {
                        twoLines(String.bi("Fehlende Bilder machen · Make missing pictures"),
                                 "\(summary.makeableCount) card \(summary.makeableCount == 1 ? "picture" : "pictures"), drawn \(PictureEngine.drawnWherePhrase)",
                                 systemImage: "wand.and.stars")
                    }
                } else {
                    twoLines(String.bi("Fehlende Bilder machen · Make missing pictures"),
                             "Choose a picture source first: Settings ▸ Model (the picture model, or OpenRouter).",
                             systemImage: "wand.and.stars")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var drawTitle: String {
        let count = summary?.makeableCount ?? 0
        return count == 1 ? "Ein Bild machen?" : "\(count) Bilder machen?"
    }

    private var drawMessage: String {
        let count = summary?.makeableCount ?? 0
        var text = "Draws \(count == 1 ? "a picture" : "\(count) pictures") for the cards of these words \(PictureEngine.drawnWherePhrase), like Illustrate on a deck. "
        if PictureSource.current == .cloud {
            text += "Cloud pictures are billed to your OpenRouter account (about 1¢ each with Muse Image). "
        }
        text += "It runs in the background; you can stop it from the picture pill."
        return text
    }

    private func recount() {
        summary = SchreibblattPictureLookup.summary(for: words, in: modelContext)
    }

    private func draw() {
        guard let mlxService, let groups = summary?.makeable, !groups.isEmpty else { return }
        SchreibblattPictureMaker.draw(groups, modelContext: modelContext, mlxService: mlxService)
    }

    /// A choice with its caption: the caption wraps in its own column and the value stays at the
    /// trailing edge. A Picker labelled with both would drop its value under a long caption.
    private func pickerRow(_ title: String, _ caption: String, @ViewBuilder picker: () -> some View) -> some View {
        HStack(spacing: 12) {
            twoLines(title, caption)
                .frame(maxWidth: .infinity, alignment: .leading)
            picker()
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
        }
    }

    private func twoLines(_ title: String, _ caption: String, systemImage: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Draws a sheet's missing card pictures: one deck run at a time (`DeckIllustrationService` runs one
/// deck), only those cards, the next deck after the one before ends. A stopped run, or one that
/// stopped on credit or a key, stops the rest too. Never writes a goethe-srs card's picture: those
/// are not in the groups (`SchreibblattPictureLookup.summary`).
@MainActor
enum SchreibblattPictureMaker {
    static func draw(_ groups: [SchreibblattPictureLookup.Summary.Group], modelContext: ModelContext,
                     mlxService: MLXGenerationService) {
        guard let first = groups.first, !DeckIllustrationService.shared.isRunning else { return }
        let rest = Array(groups.dropFirst())
        DeckIllustrationService.launch(
            deckUUID: first.deckID, topic: first.topic, modelContext: modelContext, mlxService: mlxService,
            only: Set(first.cardIDs),
            onFinish: {
                let service = DeckIllustrationService.shared
                guard !rest.isEmpty, !service.wasStopped, service.lastReport?.stopReason == nil else { return }
                // On the next turn: the run that just ended is still unwinding.
                Task { @MainActor in draw(rest, modelContext: modelContext, mlxService: mlxService) }
            })
    }
}
