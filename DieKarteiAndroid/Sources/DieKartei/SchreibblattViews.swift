import Foundation
import SwiftUI
@testable import DieKarteiCore

/// The Schreibblatt hub on Android, as iOS's `SchreibblattHubView`: a new sheet (Wörter wählen ▸
/// setup ▸ the sheet, iOS's shared screens), the sheets still being written, and the finished
/// ones. A set of parts is one row that opens its parts. Sheets stay on this phone, as on iOS.
/// The deck chips and the filter strip of iOS's rows aren't here yet.
struct SchreibblattHubView: View {
    /// Meins ▸ + ▸ Schreibblatt: Neues Blatt starts once the hub is on screen.
    var startsAdding = false
    @State var shelf = SchreibblattShelf.shared
    @State var flow = SchreibblattFlow.shared
    /// A swipe on a set with writing on it, waiting for a yes.
    @State var pendingDelete: [SchreibblattHubItem] = []

    var items: [SchreibblattHubItem] { SchreibblattHubItem.items(shelf.sheets) }

    var body: some View {
        let items = items
        let inProgress = items.filter { !$0.isFinished }
        let finished = items.filter { $0.isFinished }
        List {
            Section {
                Button {
                    flow.picking = true
                } label: {
                    Label("Neues Blatt", decorativeSystemImage: "plus.circle.fill")
                }
            } header: {
                // As iOS: the hub's first section is Starten (Schreiben names the room).
                BiSectionHeader("Starten", "Start")
            } footer: {
                Text("Pick your words, choose how many times to write each one, then share the tables as a PDF and write them out on paper.")
            }
            .themedListRow()

            if !inProgress.isEmpty {
                Section {
                    ForEach(inProgress) { item in
                        NavigationLink {
                            destination(item)
                        } label: {
                            SchreibblattHubRow(item: item)
                        }
                    }
                    .onDelete { delete(at: $0, in: inProgress) }
                } header: {
                    Text("Deine Blätter").themedSectionHeader()
                } footer: {
                    if finished.isEmpty {
                        Text("Sheets stay on this phone.")
                    }
                }
                .themedListRow()
            }

            if !finished.isEmpty {
                Section {
                    ForEach(finished) { item in
                        NavigationLink {
                            destination(item)
                        } label: {
                            SchreibblattHubRow(item: item)
                        }
                    }
                    .onDelete { delete(at: $0, in: finished) }
                } header: {
                    Text("Fertig").themedSectionHeader()
                } footer: {
                    Text("Sheets stay on this phone.")
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle(SchreibblattTile.title)
        .onAppear { shelf.reload() }
        .startsOnce(startsAdding) { flow.picking = true }
        .alert(Text("Delete every part?"), isPresented: Binding(get: { !pendingDelete.isEmpty },
                                                                set: { if !$0 { pendingDelete = [] } })) {
            Button("Delete \(pendingDelete.reduce(0) { $0 + $1.sheets.count }) sheets", role: .destructive) {
                shelf.delete(pendingDelete.flatMap(\.sheets))
                pendingDelete = []
            }
            Button("Cancel", role: .cancel) { pendingDelete = [] }
        } message: {
            Text("This set's sheets go together.")
        }
        // Finishing a sheet made from here leaves Wörter wählen and its setup screen too.
        .navigationDestination(isPresented: $flow.picking) {
            SchreibblattWortwahlView()
        }
    }

    @ViewBuilder
    func destination(_ item: SchreibblattHubItem) -> some View {
        if let series = item.seriesID {
            SchreibblattSeriesView(seriesID: series)
        } else if let sheet = item.sheets.first {
            SchreibblattSheetView(sheet: sheet)
        }
    }

    /// A set goes as a whole; one with writing on it (finished parts) asks first.
    func delete(at offsets: IndexSet, in list: [SchreibblattHubItem]) {
        let chosen = offsets.map { list[$0] }
        if chosen.contains(where: { $0.seriesID != nil && $0.sheets.contains { $0.strokeCount > 0 || $0.isFinished } }) {
            pendingDelete = chosen
        } else {
            shelf.delete(chosen.flatMap(\.sheets))
        }
    }
}

/// Whether the hub has Wörter wählen ▸ setup ▸ sheet pushed: the way back past them (iOS's
/// `schreibblattLeave`) is setting it false.
@MainActor
@Observable
final class SchreibblattFlow {
    static let shared = SchreibblattFlow()
    var picking = false
}

/// A hub row: a sheet on its own, or every part of a set (iOS's `SchreibblattHubView.Item`).
struct SchreibblattHubItem: Identifiable {
    let id: UUID
    /// Set for a set of parts.
    let seriesID: UUID?
    let sheets: [SchreibblattSheet]
    /// Every sheet of it is done (read when the rows are made).
    let isFinished: Bool

    /// Sheets on their own and sets, each set where its most recently touched part would be.
    @MainActor
    static func items(_ sheets: [SchreibblattSheet]) -> [SchreibblattHubItem] {
        var out: [SchreibblattHubItem] = []
        var seen = Set<UUID>()
        for sheet in sheets {   // newest first
            guard let series = sheet.seriesID else {
                out.append(SchreibblattHubItem(id: sheet.id, seriesID: nil, sheets: [sheet], isFinished: sheet.isFinished))
                continue
            }
            guard seen.insert(series).inserted else { continue }
            let parts = sheets.filter { $0.seriesID == series }.sorted { $0.partIndex < $1.partIndex }
            out.append(SchreibblattHubItem(id: series, seriesID: series, sheets: parts,
                                           isFinished: parts.allSatisfy { $0.isFinished }))
        }
        return out
    }
}

/// A hub row's text, as iOS's `details`: the title, the summary and Fertig's date; for a set, how
/// far through it and a bar.
struct SchreibblattHubRow: View {
    let item: SchreibblattHubItem

    var body: some View {
        if item.seriesID != nil {
            let parts = item.sheets
            let done = parts.filter { $0.isFinished }
            let wordsDone = done.reduce(0) { $0 + $1.writtenWords.count }
            let wordsAll = parts.reduce(0) { $0 + $1.writtenWords.count }
            VStack(alignment: .leading, spacing: 4) {
                Label(parts.first?.seriesTitle ?? "Schreibblatt", decorativeSystemImage: "square.stack.3d.up")
                    .font(.body.weight(.medium))
                Text(seriesLine(parts: parts, done: done, wordsDone: wordsDone, wordsAll: wordsAll))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ProgressView(value: parts.isEmpty ? 0 : Double(done.count) / Double(parts.count))
                    .tint(SchreibblattTile.tint)
                    .frame(maxWidth: 240)
                    .accessibilityLabel("\(done.count) of \(parts.count) parts done")
            }
        } else if let sheet = item.sheets.first {
            VStack(alignment: .leading, spacing: 2) {
                Text(sheet.title).font(.body.weight(.medium))
                HStack(spacing: 6) {
                    Text(sheet.summary)
                    if let finishedAt = sheet.finishedAt {
                        Text("·")
                        Label("Fertig \(finishedAt.formatted(.dateTime.day().month(.abbreviated)))",
                              decorativeSystemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    func seriesLine(parts: [SchreibblattSheet], done: [SchreibblattSheet], wordsDone: Int, wordsAll: Int) -> String {
        var line = "\(parts.count) Teile · \(wordsDone) von \(wordsAll) Wörtern"
        if done.count == parts.count, let last = done.compactMap { $0.finishedAt }.max() {
            line += " · Fertig \(last.formatted(.dateTime.day().month(.abbreviated)))"
        } else if let next = parts.first(where: { !$0.isFinished }) {
            line += " · weiter mit Teil \(next.partIndex + 1)"
        }
        return line
    }
}

/// A set of parts, as iOS's `SchreibblattSeriesView`: how far through it, the part to write next,
/// the words written so far as flashcards, and every part.
struct SchreibblattSeriesView: View {
    let seriesID: UUID

    @State var shelf = SchreibblattShelf.shared
    @State var opened: SchreibblattSheet?
    @State var existing: Set<UUID> = []
    @State var playing: CardPlayerDeck?

    var parts: [SchreibblattSheet] {
        shelf.sheets.filter { $0.seriesID == seriesID }.sorted { $0.partIndex < $1.partIndex }
    }

    var body: some View {
        let parts = parts
        let done = parts.filter { $0.isFinished }
        let facts = parts.map {
            SchreibblattParts.Part(index: $0.partIndex,
                                   wordIDs: $0.writtenWords.map(\.id).filter(existing.contains),
                                   isFinished: $0.isFinished)
        }
        let next = SchreibblattParts.nextPart(parts: facts, after: -1)
            .flatMap { index in parts.first { $0.partIndex == index } }
        let options = done.last.map { SchreibblattParts.practiceOptions(parts: facts, current: $0.partIndex) } ?? []
        let summary = SchreibblattParts.checkpointSummary(
            isPart: true, partLabel: "", sheetWords: 0,
            parts: parts.map { .init(words: $0.writtenWords.count, isFinished: $0.isFinished) }, practised: false)

        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(summary.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    ProgressView(value: summary.progress ?? 0)
                        .tint(SchreibblattTile.tint)
                        .accessibilityLabel("Parts done")
                }
                .padding(.vertical, 4)
                if let next {
                    Button {
                        opened = next
                    } label: {
                        Label("Schreiben: \(next.partLabel)", decorativeSystemImage: "arrow.right.circle.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(SchreibblattTile.tint)
                    }
                } else if !parts.isEmpty {
                    Label("Alle Teile fertig", decorativeSystemImage: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                }
            } header: {
                BiSectionHeader("Fortschritt · Progress")
            }
            .themedListRow()

            if !options.isEmpty {
                Section {
                    ForEach(options) { option in
                        Button {
                            playing = shelf.practiceDeck(
                                cardIDs: option.wordIDs, topic: parts.first?.seriesTitle ?? "Schreibblatt",
                                label: "Schreibblatt · \(SchreibblattParts.words(option.wordIDs.count))",
                                sessionID: seriesID)
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(option.title).font(.body.weight(.medium)).foregroundStyle(.primary)
                                    Text(option.detail).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "rectangle.on.rectangle.angled")
                                    .foregroundStyle(SchreibblattTile.tint)
                                    .accessibilityHidden(true)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    BiSectionHeader("Karten üben · Practice")
                } footer: {
                    Text("From the parts you've finished. Only these words go into the flashcards.")
                }
                .themedListRow()
            }

            Section {
                ForEach(parts) { part in
                    NavigationLink {
                        SchreibblattSheetView(sheet: part)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(part.partLabel).font(.body.weight(.medium))
                            Text(part.writtenWords.map { ArticleGameService.bareNoun($0.german) }.joined(separator: ", "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Text(part.finishedAt.map { "\(part.summary) · Fertig \($0.formatted(.dateTime.day().month(.abbreviated)))" }
                                 ?? part.summary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                BiSectionHeader("Teile · Parts")
            } footer: {
                Text("Sheets stay on this phone.")
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle(parts.first?.seriesTitle ?? "Schreibblatt")
        .navigationDestination(item: $opened) { SchreibblattSheetView(sheet: $0) }
        .fullScreenCover(item: $playing) { deck in
            NavigationStack {
                CardPlayerView(deck: deck, initialStyle: .default, keepsPause: false, doneCloses: true) { playing = nil }
            }
        }
        .onAppear {
            existing = shelf.existingCardIDs(parts.flatMap { $0.writtenWords.map(\.id) })
        }
    }
}

/// One sheet, or the part of a set being written: "Weiter" swaps the page for the next part
/// rather than pushing it (iOS's `SchreibblattSheetView`).
struct SchreibblattSheetView: View {
    let sheet: SchreibblattSheet
    @State var shown: SchreibblattSheet?

    var body: some View {
        let current = shown ?? sheet
        SchreibblattSheetPage(sheet: current, openPart: { shown = $0 })
            .id(current.id)
    }
}

/// A sheet on the phone: iOS's iPhone screen (the shared `SchreibblattSheetDetails`), with Fertig,
/// the PDF in the share sheet, the "…" options, the checkpoint (shared), the flashcards in the
/// card player, and the finish screen (shared, with the scene's still).
struct SchreibblattSheetPage: View {
    let sheet: SchreibblattSheet
    let openPart: (SchreibblattSheet) -> Void

    @State var shelf = SchreibblattShelf.shared
    @Environment(\.dismiss) var dismiss

    /// The sheet's words that still have a flashcard; empty hides every practice offer.
    @State var practiceIDs: [UUID] = []
    @State var nextPart: SchreibblattSheet?
    @State var checkpoint: SchreibblattCheckpoint?
    @State var checkpointChoice: SchreibblattCheckpoint.Choice?
    @State var playing: CardPlayerDeck?
    /// The cards that round held: back from it, the checkpoint offers more of their decks.
    @State var practisedIDs: [UUID] = []
    @State var finishScreen: SchreibblattFinish?
    @State var leaveAfterFinish = false
    @State var choosingFormat = false
    /// A sheet with something on it asked for another format: the copy it would make instead.
    @State var reformatting: SchreibblattFormat?
    @State var copy: SchreibblattSheet?
    @State var shareFailed = false

    var canPractice: Bool { !practiceIDs.isEmpty }
    var setIsDone: Bool { sheet.isFinished && nextPart == nil }
    /// iOS changes a blank sheet's format in place; here every sheet is blank (it is written on
    /// paper) until it is marked Fertig.
    var isBlank: Bool { !sheet.isFinished }

    var body: some View {
        SchreibblattSheetDetails(
            sheet: sheet,
            nextPartLabel: nextPart?.partLabel,
            setIsDone: setIsDone,
            canPractice: canPractice,
            onFinish: finish,
            onOpenNext: { if let next = nextPart { openPart(next) } },
            onCelebrate: celebrate,
            onPractice: practiceOrAsk,
            onReopen: { setFinished(false) },
            onWriteAgain: { writeAgain(sheet.format) },
            onMark: { row, right in markRecall(row: row, right: right) })
        .navigationTitle(sheet.title)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !sheet.isFinished {
                    Button {
                        finish()
                    } label: {
                        Text("Fertig")
                    }
                    .accessibilityHint("Marks this sheet done")
                }
                if sheet.layout.pageCount > 0, sheet.canExport {
                    shareButton
                }
                Menu {
                    options
                } label: {
                    Image(systemName: "ellipsis.circle").spokenAs("Sheet options")
                }
            }
        }
        .sheet(item: $checkpoint, onDismiss: actOnCheckpoint) { checkpoint in
            SchreibblattCheckpointSheet(checkpoint: checkpoint) { checkpointChoice = $0 }
        }
        .sheet(isPresented: $choosingFormat) {
            SchreibblattFormatSheet(current: sheet.format, wordCount: sheet.layout.wordCount,
                                    repetitions: sheet.repetitions, isBlank: isBlank) { format in
                reformat(to: format)
            }
        }
        .fullScreenCover(item: $playing, onDismiss: cardsClosed) { deck in
            NavigationStack {
                CardPlayerView(deck: deck, initialStyle: .default, keepsPause: false, doneCloses: true) { playing = nil }
            }
        }
        .fullScreenCover(item: $finishScreen, onDismiss: {
            guard leaveAfterFinish else { return }
            leaveAfterFinish = false
            leave()
        }) { finish in
            SchreibblattCelebration(finish: finish) {
                leaveAfterFinish = true
                // SkipUI can run the cover's onDismiss before this (inside `dismiss()`): leave
                // once it is down if that already happened.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    guard leaveAfterFinish else { return }
                    leaveAfterFinish = false
                    leave()
                }
            }
        }
        .alert(Text("Change the format?"), isPresented: Binding(get: { reformatting != nil },
                                                                set: { if !$0 { reformatting = nil } }),
               presenting: reformatting) { format in
            Button("Neues Blatt: \(format.title)") { writeAgain(format) }
            Button("Cancel", role: .cancel) { reformatting = nil }
        } message: { format in
            Text("This sheet is done, so it stays as it is. A new sheet with the same words starts blank: \(format.title).")
        }
        .alert(Text("The PDF couldn't be made"), isPresented: $shareFailed) {
            Button("OK", role: .cancel) {}
        }
        .navigationDestination(item: $copy) { SchreibblattSheetView(sheet: $0) }
        .onAppear { findPracticeCards() }
    }

    /// The PDF as the sheet looks, and without the ruling when it has some (for printing plain).
    @ViewBuilder
    var shareButton: some View {
        if sheet.notebookLines {
            Menu {
                Button("PDF mit Heftlinien") { share(lines: true) }
                Button("PDF ohne Linien") { share(lines: false) }
            } label: {
                Image(systemName: "square.and.arrow.up").spokenAs("Share as PDF")
            }
        } else {
            Button {
                share(lines: false)
            } label: {
                Image(systemName: "square.and.arrow.up").spokenAs("Share as PDF")
            }
        }
    }

    /// iOS's "…" menu, as buttons (a Toggle in a SkipUI menu draws as a full switch).
    @ViewBuilder
    var options: some View {
        Button("Format: \(sheet.format.title)") { choosingFormat = true }
        Button(sheet.notebookLines ? "✓ Heftlinien" : "Heftlinien") {
            sheet.notebookLines.toggle()
            shelf.save(sheet)
        }
        Button("Nochmal schreiben") { writeAgain(sheet.format) }
        if canPractice {
            Button(sheet.isPart ? "Karten üben…" : "Karten üben") { practiceOrAsk() }
        }
        if let next = nextPart {
            Button("Weiter: \(next.partLabel)") { openPart(next) }
        }
        if sheet.isFinished {
            Button("Wieder öffnen") { setFinished(false) }
        }
    }

    func share(lines: Bool) {
        if !shelf.share(sheet, lines: lines) { shareFailed = true }
    }

    func setFinished(_ finished: Bool) {
        shelf.setFinished(sheet, finished)
        findPracticeCards()
    }

    /// Abruf on paper: the learner's own ✓/✗ for a word (nil takes it back). Kept on the sheet;
    /// a ✗ feeds Braucht Übung, never the flashcard schedule.
    func markRecall(row: Int, right: Bool?) {
        var marks = sheet.recallMarks
        marks.set(right, table: SchreibblattRecallMarks.paperTable, row: row)
        sheet.recallMarksData = marks.encoded
        sheet.updatedAt = Date()
        shelf.save(sheet)
    }

    func reformat(to format: SchreibblattFormat) {
        guard format != sheet.format else { return }
        if isBlank {
            sheet.format = format
            sheet.updatedAt = Date()
            shelf.save(sheet)
        } else {
            reformatting = format
        }
    }

    func writeAgain(_ format: SchreibblattFormat) {
        let made = sheet.blankCopy(format: format)
        shelf.insert([made])
        copy = made
    }

    // MARK: Fertig, the cards, the next part and the finish (iOS's flow on `SchreibblattSheetPage`)

    /// Fertig: mark the sheet done, then offer its words as flashcards (and, for a part, the rest
    /// of the set so far and the next part; at the end, the last round and the finish).
    func finish() {
        setFinished(true)
        checkpoint = makeCheckpoint()
    }

    /// The words that still have a card, and the next part, read again whenever the page shows.
    func findPracticeCards() {
        let ids = sheet.writtenWords.map(\.id)
        let existing = shelf.existingCardIDs(ids)
        practiceIDs = ids.filter(existing.contains)
        nextPart = nil
        if sheet.isPart, sheet.isFinished {
            let parts = shelf.parts(of: sheet)
            if let next = SchreibblattParts.nextPart(parts: partFacts(parts, existing: nil), after: sheet.partIndex) {
                nextPart = parts.first { $0.partIndex == next }
            }
        }
    }

    func partFacts(_ parts: [SchreibblattSheet], existing: Set<UUID>?) -> [SchreibblattParts.Part] {
        parts.map { part in
            let ids = part.writtenWords.map(\.id)
            return SchreibblattParts.Part(index: part.partIndex,
                                          wordIDs: existing.map { set in ids.filter(set.contains) } ?? ids,
                                          isFinished: part.isFinished)
        }
    }

    func makeCheckpoint(practised: Bool = false) -> SchreibblattCheckpoint {
        let parts = shelf.parts(of: sheet)
        let existing = shelf.existingCardIDs(parts.flatMap { $0.writtenWords.map(\.id) })
        let facts = partFacts(parts, existing: existing)
        let options = SchreibblattParts.practiceOptions(parts: facts, current: sheet.partIndex)
        let next = SchreibblattParts.nextPart(parts: facts, after: sheet.partIndex)
            .flatMap { index in parts.first { $0.partIndex == index } }
        let more = practised ? shelf.moreCards(parts: parts, base: practisedIDs.isEmpty ? practiceIDs : practisedIDs) : nil
        let summary = SchreibblattParts.checkpointSummary(
            isPart: sheet.isPart, partLabel: sheet.partLabel, sheetWords: sheet.writtenWords.count,
            parts: parts.map { .init(words: $0.writtenWords.count, isFinished: $0.isFinished) },
            practised: practised)
        // An Abruf sheet leads with its check, as on iOS.
        let recall = sheet.recallSummary
        let ownRecall = recall != nil && !sheet.isPart
        return SchreibblattCheckpoint(
            title: ownRecall ? SchreibblattRecall.checkpointTitle(practised: practised) : summary.title,
            subtitle: ownRecall && !practised
                ? SchreibblattRecall.checkpointSubtitle(words: sheet.writtenWords.count, passes: sheet.repetitions,
                                                        shuffled: sheet.isRecallTable)
                : summary.subtitle,
            progress: summary.progress,
            options: options, next: sheet.isPart ? next : nil, practised: practised,
            stats: shelf.stats(), more: more, recall: recall)
    }

    /// A sheet on its own goes straight to its cards; a part asks how much of the set.
    func practiceOrAsk() {
        if sheet.isPart {
            checkpoint = makeCheckpoint()
        } else {
            practice(practiceIDs)
        }
    }

    func actOnCheckpoint() {
        guard let choice = checkpointChoice else { return }
        checkpointChoice = nil
        switch choice {
        case .practice(let option): practice(option.wordIDs)
        case .practiceCards(let ids): practice(ids)
        case .next(let part): openPart(part)
        case .finish: celebrate()
        case .recallAgain(let words):
            // Abruf's "nur diese N": a new Abruf sheet of the misses (iOS's `recallAgain`).
            guard !words.isEmpty else { return }
            let made = sheet.recallCopy(of: words)
            shelf.insert([made])
            copy = made
        }
    }

    /// These words, and only these, in the card player.
    func practice(_ ids: [UUID]) {
        let topic = sheet.isPart && !sheet.seriesTitle.isEmpty ? sheet.seriesTitle : sheet.title
        guard let deck = shelf.practiceDeck(cardIDs: ids, topic: topic,
                                            label: "Schreibblatt · \(SchreibblattParts.words(ids.count))",
                                            sessionID: sheet.id) else { return }
        practisedIDs = ids
        playing = deck
    }

    /// The cards are down: on a finished sheet, the checkpoint again, now leading with the way on
    /// (iOS's player offers it as its own last button; Android's player has none yet).
    func cardsClosed() {
        guard sheet.isFinished else { return }
        findPracticeCards()
        checkpoint = makeCheckpoint(practised: true)
    }

    /// The finish screen, then out of the flow.
    func celebrate() {
        let parts = shelf.parts(of: sheet)
        let text = SchreibblattParts.finishSummary(
            isPart: sheet.isPart, words: parts.reduce(0) { $0 + $1.writtenWords.count },
            parts: parts.count, repetitions: sheet.repetitions)
        finishScreen = SchreibblattFinish(title: text.title, subtitle: text.subtitle, stats: shelf.stats())
    }

    /// Back to the hub past Wörter wählen and the setup screen when the sheet was made there;
    /// else the list it was opened from.
    func leave() {
        if SchreibblattFlow.shared.picking {
            popToHub(step: 0)
        } else {
            dismiss()
        }
    }

    /// SkipUI pops a destination by its binding only when it is on top, so the screens above the
    /// hub go one back at a time until Wörter wählen's binding (`picking`) is reset by its pop.
    func popToHub(step: Int) {
        guard SchreibblattFlow.shared.picking, step < 8 else { return }
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { popToHub(step: step + 1) }
    }
}
