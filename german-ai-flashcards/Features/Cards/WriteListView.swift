//
//  WriteListView.swift
//  german-ai-flashcards
//
//  Schreiben as a list (iPad, Ansicht · Layout ▸ Liste; docs/WRITING_RECALL.md ▸ Liste): the
//  round's cards as rows under each other, like an endless Schreibblatt. Each row: the cue on the
//  left, a ruled writing strip (its own Pencil canvas, or a text field with the keyboard chosen),
//  and at the row's end Tipp and the eye. The eye shows the German under the ink, lined up with
//  it, and the mode's own rating chips across the row. A tapped chip counts once the learner
//  moves on (`WriteListRound`); the row then folds to one line. Cards rated Didn't know come back
//  under "Kommt wieder"; the round's summary sits at the end of the list.
//
//  Nothing names a row's answer before its eye is tapped, on screen or to VoiceOver: a row's
//  German is only built once it is revealed (invariant 6).
//

import SwiftUI
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

/// Per-row ink, boards and typed text, kept while rows scroll out of the lazy stack and back.
@MainActor
@Observable
final class WriteListInk {
    /// Each row's Pencil board (undo, lock, stroke count). Made on first use.
    @ObservationIgnored private var boards: [Int: PencilBoard] = [:]
    /// Each row's ink as `PKDrawing` bytes, for a canvas made again and the folded row's picture.
    @ObservationIgnored var ink: [Int: Data] = [:]
    /// Bumped when a debug script puts ink on a row: its canvas is made again with it.
    var generation: [Int: Int] = [:]
    var typed: [Int: String] = [:]
    /// A typed row's check, after Aufdecken.
    var results: [Int: WrittenAnswerResult] = [:]
    /// The ink's bounds in the paper's points, after Aufdecken (where the German goes).
    var inkBounds: [Int: CGRect] = [:]
    /// "Gelesen · Read" (display only) and the rows still being read.
    var readings: [Int: WriteInkReading] = [:]
    var reading: Set<Int> = []
    #if canImport(UIKit)
    @ObservationIgnored private var pictures: [Int: UIImage] = [:]
    #endif

    func board(_ row: Int) -> PencilBoard {
        if let board = boards[row] { return board }
        let board = PencilBoard()
        boards[row] = board
        return board
    }

    #if canImport(PencilKit) && os(iOS)
    /// The row's ink as it is now: the live canvas when it is on screen, else the kept bytes.
    func drawing(_ row: Int) -> PKDrawing? {
        if let live = boards[row]?.currentDrawing, !live.strokes.isEmpty { return live }
        return ink[row].flatMap { try? PKDrawing(data: $0) }
    }

    /// The folded row's picture of the ink (made once).
    func picture(_ row: Int) -> UIImage? {
        if let made = pictures[row] { return made }
        guard let drawing = drawing(row), !drawing.strokes.isEmpty else { return nil }
        let image = drawing.image(from: drawing.bounds.insetBy(dx: -2, dy: -2), scale: 2)
        pictures[row] = image
        return image
    }
    #endif
}

struct WriteListView<Summary: View>: View {
    @Binding var round: WriteListRound
    /// Each card's question, by card index (`WriteRecallPlanner`).
    let prompts: [Int: WriteRecallPrompt]
    var accent: Color = .accentColor
    /// "Liste · 3 von 12 bewertet".
    let header: String
    let timer: String
    /// A chip's small line for a card (interval, box), before it is rated.
    let captions: (_ card: Int, _ chip: WriteListChip) -> String
    /// A folded row's chip line, as it was when the rating was applied.
    let committedCaptions: [Int: String]
    /// The round is over: the summary shows at the end.
    let finished: Bool
    let onCommits: ([WriteListCommit]) -> Void
    let onFinish: () -> Void
    @ViewBuilder var summary: Summary

    @AppStorage(CardStudyPrefs.writeFaceInputKey) private var inputRaw = WriteFaceInput.pencil.rawValue
    @AppStorage("schreibblatt.paper") private var paper: SchreibblattPaperStyle = .white
    @AppStorage(CardStudyPrefs.writeFaceSlipKey) private var slipRaw = WriteSlipRule.standard.rawValue
    @AppStorage(CardStudyPrefs.writeFaceShowReadingKey) private var showReading = true
    @State private var ink = WriteListInk()
    @State private var finishing = false
    @FocusState private var focusedRow: Int?

    #if DEBUG
    /// `-cards.debugOpen writeList…`: rows the list writes, shows and rates by itself
    /// (`WriteFaceDebugOpen`), since the simulator can't write.
    static var debugScript: WriteListDebugScript? {
        get { WriteListDebugScript.pending }
        set { WriteListDebugScript.pending = newValue }
    }
    #endif

    private var usesPencil: Bool {
        CardStudyPrefs.writeFacePencilAvailable && inputRaw == WriteFaceInput.pencil.rawValue
    }
    private var slip: WriteSlipRule { WriteSlipRule(rawValue: slipRaw) ?? .standard }

    static var cueColor: Color { .writeListCue }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Text(header)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(timer)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, 6)

            GeometryReader { geo in
                let rowWidth = min(geo.size.width - 32, WriteListLayout.maxRowWidth)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(round.rows.enumerated()), id: \.element.id) { index, row in
                                if round.startsReturns(at: index) { returnsLine }
                                if let prompt = prompts[row.card] {
                                    rowView(row, prompt: prompt, width: rowWidth)
                                        .id(row.id)
                                }
                            }
                            footer
                                .id("footer")
                            if finished {
                                summary
                                    .id("summary")
                            }
                        }
                        .frame(width: rowWidth)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.bottom, 80)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: round.rows.count) { old, new in
                        // Finishing brought missed cards back: go to them.
                        guard finishing, new > old, round.rows.indices.contains(old) else { return }
                        finishing = false
                        withAnimation { proxy.scrollTo(round.rows[old].id, anchor: .top) }
                    }
                    .onChange(of: finished) { _, done in
                        guard done else { return }
                        finishing = false
                        withAnimation { proxy.scrollTo("summary", anchor: .bottom) }
                    }
                    .task { await runDebugScript(proxy: proxy) }
                }
            }
        }
        .onChange(of: focusedRow) { _, row in
            if let row { send(round.work(in: row)) }
        }
    }

    // MARK: - Rows

    private var returnsLine: some View {
        HStack(spacing: 8) {
            BiText("Kommt wieder · Again")
                .font(.footnote.weight(.semibold))
            Text("Didn't know comes back at the end")
                .font(.footnote)
            Rectangle().fill(.quaternary).frame(height: 1)
        }
        .foregroundStyle(.secondary)
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func rowView(_ row: WriteListRow, prompt: WriteRecallPrompt, width: CGFloat) -> some View {
        let state = round.state(row.id)
        let tall = WriteListLayout.isTall(kind: prompt.kind, isPhrase: prompt.wordType == CardKind.phrase)
        let isActive = round.active == row.id && !state.isCommitted
        Group {
            if state.isCommitted {
                foldedRow(row, prompt: prompt, state: state, tall: tall, width: width)
            } else {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        cueCell(row, prompt: prompt, state: state)
                            .frame(width: WriteListLayout.cueWidth)
                            .frame(maxHeight: .infinity)
                            .background(Self.cueColor)
                        Rectangle().fill(.quaternary).frame(width: 1)
                        stripCell(row, prompt: prompt, state: state, tall: tall, width: width)
                        Rectangle().fill(.quaternary).frame(width: 1)
                        endCell(row, prompt: prompt, state: state)
                            .frame(width: WriteListLayout.endWidth - 2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    if state.isRevealed {
                        Rectangle().fill(.quaternary).frame(height: 1)
                        ratingBand(row, prompt: prompt, state: state)
                    }
                }
            }
        }
        .background(paperColor)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isActive ? accent : accent.opacity(0.3), lineWidth: isActive ? 2 : 1)
        }
    }

    // MARK: Cue

    @ViewBuilder
    private func cueCell(_ row: WriteListRow, prompt: WriteRecallPrompt, state: WriteListRowState) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            switch prompt.kind {
            case .cue:
                Text(prompt.english)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(WriteFaceRules.cueLine(for: prompt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            case .sentence, .phrase:
                Text(sentence(prompt, revealed: state.isRevealed))
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                Text(prompt.english)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if prompt.kind == .sentence { trustTag(prompt.trust) }
            }
            if state.usedHint, !state.isRevealed {
                Text(prompt.hint)
                    .font(.headline)
                    .foregroundStyle(accent)
                    .accessibilityLabel("Starts with \(String(prompt.hint.dropLast()))")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(state.isRevealed ? revealedLabel(prompt) : WriteFaceRules.questionLabel(for: prompt))
    }

    private func revealedLabel(_ prompt: WriteRecallPrompt) -> String {
        "\(WriteFaceRules.revealedAnswer(for: prompt)). \(prompt.english)."
    }

    /// The sentence with its gap; once shown, the answer in place.
    private func sentence(_ prompt: WriteRecallPrompt, revealed: Bool) -> AttributedString {
        guard let gap = prompt.gap else { return AttributedString(prompt.cardGerman) }
        var out = AttributedString(gap.before)
        var word = AttributedString(revealed ? gap.answer : "_____")
        if revealed {
            word.foregroundColor = accent
            word.font = .body.bold()
        }
        out += word
        out += AttributedString(gap.after)
        return out
    }

    private func trustTag(_ trust: ExampleTrust) -> some View {
        let short = trust.label.components(separatedBy: " · ").first ?? trust.label
        return Label(short, systemImage: trust == .ungeprueft ? "questionmark.circle" : "checkmark.seal")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.secondary.opacity(0.12)))
            .accessibilityLabel(trust.label)
    }

    // MARK: Writing strip

    @ViewBuilder
    private func stripCell(_ row: WriteListRow, prompt: WriteRecallPrompt, state: WriteListRowState,
                           tall: Bool, width: CGFloat) -> some View {
        let stripW = WriteListLayout.stripWidth(rowWidth: width)
        let stripH = WriteListLayout.height(tall: tall)
        let german = answerText(prompt)
        let slot = WriteListLayout.answerSlot(inkBounds: usesPencil ? ink.inkBounds[row.id] : nil,
                                              stripSize: CGSize(width: stripW, height: stripH),
                                              answerWidth: estimatedWidth(german))
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if usesPencil {
                    pencilStrip(row, state: state, size: CGSize(width: stripW, height: stripH))
                } else {
                    typedStrip(row, prompt: prompt, state: state)
                        .frame(width: stripW, height: stripH)
                }
            }
            .overlay(alignment: .topLeading) {
                if state.isRevealed, let band = slot.band {
                    answerLabel(german)
                        .frame(height: WriteListLayout.bandHeight)
                        .offset(x: slot.x, y: CGFloat(band) * WriteListLayout.bandHeight)
                }
            }
            if state.isRevealed, slot.band == nil {
                answerLabel(german)
                    .padding(.leading, slot.x)
                    .frame(width: stripW, height: WriteListLayout.answerBand, alignment: .leading)
            }
        }
        .frame(width: stripW)
    }

    private func answerText(_ prompt: WriteRecallPrompt) -> String {
        prompt.kind == .cue ? prompt.expected.display : (prompt.gap?.answer ?? prompt.cardGerman)
    }

    /// Wide enough to keep the German inside the strip (the title3 font's letters, roughly).
    private func estimatedWidth(_ text: String) -> CGFloat { CGFloat(text.count) * 11.5 + 8 }

    private func answerLabel(_ text: String) -> some View {
        Text(text)
            .font(.title3.weight(.semibold))
            .foregroundStyle(accent)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityLabel("Answer: \(text)")
    }

    @ViewBuilder
    private func pencilStrip(_ row: WriteListRow, state: WriteListRowState, size: CGSize) -> some View {
        if state.isRevealed {
            revealedInk(row, size: size)
        } else {
            liveStrip(row, state: state, size: size)
        }
    }

    /// A shown row's ink, locked: the picture of the strokes where they were written, on the same
    /// ruled paper. (A live canvas made for a row that was locked before it ever showed drew no
    /// ink on the simulator; a picture can't do that, and it is lighter than a canvas.)
    @ViewBuilder
    private func revealedInk(_ row: WriteListRow, size: CGSize) -> some View {
        let sheet = WriteListLayout.sheetSize(strip: size)
        let zoom = sheet.width > 0 ? size.width / sheet.width : WriteListLayout.zoom
        ZStack(alignment: .topLeading) {
            ruledPaper(size: size, sheetHeight: sheet.height, zoom: zoom)
            #if canImport(PencilKit) && os(iOS)
            if let picture = ink.picture(row.id), let bounds = ink.drawing(row.id)?.bounds {
                Image(uiImage: picture)
                    .resizable()
                    .frame(width: (bounds.width + 4) * zoom, height: (bounds.height + 4) * zoom)
                    .offset(x: (bounds.minX - 2) * zoom, y: (bounds.minY - 2) * zoom)
            }
            #endif
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .accessibilityElement()
        .accessibilityLabel("Your writing")
    }

    /// The paper's exercise-book lines, as `PencilBlankPaper` rules them.
    private func ruledPaper(size: CGSize, sheetHeight: CGFloat, zoom: CGFloat) -> some View {
        let palette = paper.palette
        return Canvas { context, canvasSize in
            context.fill(Path(CGRect(origin: .zero, size: canvasSize)), with: .color(Color(cgColor: palette.page)))
            var y = WriteListLayout.lineSpacing
            var path = Path()
            while y <= sheetHeight - WriteListLayout.lineSpacing {
                path.move(to: CGPoint(x: 0, y: y * zoom))
                path.addLine(to: CGPoint(x: canvasSize.width, y: y * zoom))
                y += WriteListLayout.lineSpacing
            }
            context.stroke(path, with: .color(Color(cgColor: palette.notebookLine)), lineWidth: 0.5 * zoom)
        }
        .frame(width: size.width, height: size.height)
    }

    @ViewBuilder
    private func liveStrip(_ row: WriteListRow, state: WriteListRowState, size: CGSize) -> some View {
        let board = ink.board(row.id)
        WriteListRowCanvas(ink: ink.ink[row.id], size: WriteListLayout.sheetSize(strip: size), style: paper,
                           board: board) { data in
            ink.ink[row.id] = data
        }
        .id("canvas-\(row.id)-\(ink.generation[row.id] ?? 0)")
        .frame(width: size.width, height: size.height)
        .overlay(alignment: .topTrailing) {
            if !state.isRevealed, board.canUndo {
                Button {
                    board.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.footnote.weight(.semibold))
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(String.bi("Rückgängig · Undo"))
            }
        }
        .accessibilityLabel(state.isRevealed ? "Your writing" : "Writing space. Write the answer with the Apple Pencil.")
        .onChange(of: board.lastStroke) { _, stroke in
            // A new pen stroke in this row: writing here is moving on from any other row.
            guard stroke != nil, !round.state(row.id).isRevealed else { return }
            send(round.noteWriting(row.id, wrote: true))
        }
        .onChange(of: board.strokeCount) { _, count in
            // Undo or clear down to nothing (only while this row's canvas is attached).
            guard count == 0, board.currentDrawingAttached, !round.state(row.id).isRevealed else { return }
            send(round.noteWriting(row.id, wrote: false))
        }
        .onChange(of: paper, initial: true) { board.darkPaper = paper.isDark }
    }

    private func typedStrip(_ row: WriteListRow, prompt: WriteRecallPrompt, state: WriteListRowState) -> some View {
        let text = Binding(get: { ink.typed[row.id] ?? "" }, set: { value in
            ink.typed[row.id] = value
            send(round.noteWriting(row.id, wrote: !value.trimmingCharacters(in: .whitespaces).isEmpty))
        })
        return TextField(WriteFaceRules.placeholder(for: prompt), text: text)
            .textFieldStyle(.plain)
            .font(.title2)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused($focusedRow, equals: row.id)
            .onSubmit { reveal(row, prompt: prompt) }
            .disabled(state.isRevealed)
            .padding(.horizontal, 16)
            .frame(maxHeight: .infinity, alignment: .center)
            .background(alignment: .bottom) {
                Rectangle().fill(accent.opacity(0.25)).frame(height: 1).padding(.horizontal, 12).padding(.bottom, 24)
            }
    }

    // MARK: Row end

    @ViewBuilder
    private func endCell(_ row: WriteListRow, prompt: WriteRecallPrompt, state: WriteListRowState) -> some View {
        VStack(spacing: 6) {
            if state.isRevealed {
                Button {
                    SpeechService.shared.speak(WriteFaceRules.spokenAnswer(for: prompt))
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.title3)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(accent.opacity(0.12)))
                        Text("Listen").font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Listen")
            } else {
                if !state.usedHint, !prompt.hint.isEmpty {
                    Button {
                        send(round.useHint(row.id))
                    } label: {
                        Image(systemName: "lightbulb")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(accent)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(accent.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String.bi("Tipp · Hint"))
                    .accessibilityHint("Shows the first letter. A hinted answer counts as Didn't know.")
                }
                Button {
                    reveal(row, prompt: prompt)
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "eye")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(state.wrote ? Color.white : Color.secondary)
                            .frame(width: 46, height: 46)
                            .background(Circle().fill(state.wrote ? accent : Color.clear))
                            .overlay(Circle().stroke(state.wrote ? accent : Color.secondary.opacity(0.5), lineWidth: 1.5))
                        Text("Aufdecken")
                            .font(.caption2.weight(state.wrote ? .semibold : .regular))
                            .foregroundStyle(state.wrote ? accent : .secondary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String.bi("Aufdecken · Show the answer"))
                .accessibilityHint(state.wrote ? "Shows this row's answer under your writing."
                                   : "Nothing written yet: showing it counts as Didn't know.")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: Rating

    @ViewBuilder
    private func ratingBand(_ row: WriteListRow, prompt: WriteRecallPrompt, state: WriteListRowState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(round.mode == .anki
                 ? "Compare with your writing, then rate it. Only Didn't know counts as a miss."
                 : "Compare with your writing, then rate it.")
                .font(.caption)
                .foregroundStyle(.secondary)
            verdict(row, prompt: prompt, state: state)
            if let suggested = state.suggested, state.chosen == nil {
                Label("Vorgewählt · Suggested: \(suggested.label(in: round.mode)). Tap a rating to count it.",
                      systemImage: "hand.tap")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            chipRow(row, state: state)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.05))
    }

    /// What happened, in the face's words: the checker's verdict for a typed row (with the letters
    /// marked), the hint or an empty reveal, and for ink what the iPad read (display only).
    @ViewBuilder
    private func verdict(_ row: WriteListRow, prompt: WriteRecallPrompt, state: WriteListRowState) -> some View {
        let result = ink.results[row.id]
        let outcome = state.outcome
        if !usesPencil || outcome?.countsAssisted == true {
            let line = WriteFaceRules.verdictLine(prompt: prompt, result: result, usedHint: state.usedHint,
                                                  assisted: outcome?.assisted == true, slip: slip)
            VStack(alignment: .leading, spacing: 2) {
                Label(line.title, systemImage: WriteAnswerFace.symbol(for: line.cause))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(line.good ? accent : .primary)
                if let result, prompt.isScored, let parts = WrittenAnswerDiff.forResult(result, expected: prompt.expected) {
                    let summary = WrittenAnswerDiff.summary(parts)
                    Text(WriteAnswerFace.diffText(parts, prefix: "You wrote: "))
                        .font(.subheadline)
                        .accessibilityLabel("You wrote \(result.typed). \(summary).")
                    Text(summary).font(.caption).foregroundStyle(.secondary)
                } else if let detail = line.detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        if usesPencil {
            if let reading = ink.readings[row.id] {
                Label(reading.line, systemImage: "text.viewfinder")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityHint("What the iPad read from your writing. It doesn't grade it.")
            } else if ink.reading.contains(row.id) {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    BiText("Lesen … · Reading …").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func chipRow(_ row: WriteListRow, state: WriteListRowState) -> some View {
        HStack(spacing: 10) {
            ForEach(WriteListChip.chips(for: round.mode), id: \.self) { chip in
                chipButton(row, chip: chip, state: state)
            }
        }
    }

    private func chipColor(_ chip: WriteListChip) -> Color {
        round.mode == .anki ? RatingPalette.color(chip.ankiRating) : accent
    }

    private func chipButton(_ row: WriteListRow, chip: WriteListChip, state: WriteListRowState) -> some View {
        let chosen = state.chosen == chip
        let suggested = state.chosen == nil && state.suggested == chip
        let caption = captions(row.card, chip)
        let color = chipColor(chip)
        return Button {
            round.choose(chip, for: row.id)
        } label: {
            VStack(spacing: 2) {
                Text(chip.label(in: round.mode))
                    .font(.subheadline.weight(chosen ? .bold : .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if !caption.isEmpty {
                    Text(caption).font(.caption2)
                }
            }
            .ratingTile(color, chosen: chosen)
            .background(RoundedRectangle(cornerRadius: 10).fill(suggested ? color.opacity(0.14) : .clear))
            .overlay(alignment: .topTrailing) {
                if suggested {
                    Image(systemName: "sparkle")
                        .font(.caption2)
                        .foregroundStyle(color)
                        .padding(4)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(caption.isEmpty ? chip.label(in: round.mode) : "\(chip.label(in: round.mode)), \(caption)")
        .accessibilityHint(suggested ? "Suggested. Tap to count it." : "")
        .accessibilityChoice(selected: chosen)
    }

    // MARK: Folded

    @ViewBuilder
    private func foldedRow(_ row: WriteListRow, prompt: WriteRecallPrompt, state: WriteListRowState,
                           tall: Bool, width: CGFloat) -> some View {
        let height = WriteListLayout.foldedHeight(tall: tall)
        let german = answerText(prompt)
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                if prompt.kind == .cue {
                    Text(prompt.english).font(.subheadline.weight(.semibold)).lineLimit(2)
                    Text(WriteFaceRules.cueLine(for: prompt)).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                } else {
                    Text(sentence(prompt, revealed: true)).font(.subheadline).lineLimit(3)
                    Text(prompt.english).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .padding(.horizontal, 16)
            .frame(width: WriteListLayout.cueWidth, alignment: .leading)
            .frame(maxHeight: .infinity)
            .background(Self.cueColor)
            Rectangle().fill(.quaternary).frame(width: 1)
            HStack(spacing: 12) {
                foldedWriting(row, height: height - 20, maxWidth: WriteListLayout.stripWidth(rowWidth: width) * 0.55)
                Spacer(minLength: 8)
                Text(german)
                    .font(.headline)
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            Rectangle().fill(.quaternary).frame(width: 1)
            if let chip = state.committed {
                VStack(spacing: 1) {
                    Text(chip.label(in: round.mode))
                        .font(.caption.weight(.bold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    if let caption = committedCaptions[row.id], !caption.isEmpty {
                        Text(caption).font(.caption2)
                    }
                }
                .ratingTile(chipColor(chip), chosen: chip.isMiss)
                .padding(6)
                .frame(width: WriteListLayout.endWidth - 2)
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(prompt.english): \(WriteFaceRules.revealedAnswer(for: prompt)). Rated \(state.committed?.label(in: round.mode) ?? "").")
    }

    @ViewBuilder
    private func foldedWriting(_ row: WriteListRow, height: CGFloat, maxWidth: CGFloat) -> some View {
        if usesPencil {
            #if canImport(PencilKit) && os(iOS)
            if let picture = ink.picture(row.id) {
                let size = WriteListLayout.foldedInkSize(ink: CGSize(width: picture.size.width, height: picture.size.height),
                                                         maxWidth: maxWidth, maxHeight: height)
                Image(uiImage: picture)
                    .resizable()
                    .frame(width: size.width, height: size.height)
                    .accessibilityHidden(true)
            } else {
                Text("—").foregroundStyle(.tertiary)
            }
            #endif
        } else if let typed = ink.typed[row.id], !typed.isEmpty {
            Text(typed).font(.title3).lineLimit(1).minimumScaleFactor(0.6)
        } else {
            Text("—").foregroundStyle(.tertiary)
        }
    }

    // MARK: Footer

    @ViewBuilder
    private var footer: some View {
        if !finished, !round.rows.isEmpty {
            VStack(spacing: 12) {
                let open = round.unrevealedCount
                let unrated = round.unrated
                if open > 0 {
                    Text("Noch \(open) \(open == 1 ? "Zeile" : "Zeilen") · \(open) to go")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else if !unrated.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("\(unrated.count) \(unrated.count == 1 ? "Zeile" : "Zeilen") nicht bewertet · \(unrated.count) not rated yet",
                              systemImage: "exclamationmark.circle")
                            .font(.subheadline.weight(.semibold))
                        Text("Tap a rating on each one: nothing is rated for you.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        ForEach(unrated) { row in
                            if let prompt = prompts[row.card] {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("\(prompt.english) · \(answerText(prompt))")
                                        .font(.subheadline)
                                    chipRow(row, state: round.state(row.id))
                                }
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
                }
                if round.canFinish {
                    Button {
                        finishing = true
                        focusedRow = nil
                        onFinish()
                    } label: {
                        Label(bi: "Runde abschließen · Finish the round", systemImage: "checkmark")
                            .font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(accent)
                    .accessibilityHint("Counts the ratings you tapped. Cards you didn't know come back first.")
                }
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Acting

    private func send(_ commits: [WriteListCommit]) {
        guard !commits.isEmpty else { return }
        withAnimation(.easeOut(duration: 0.2)) { onCommits(commits) }
    }

    /// Aufdecken on a row: ink is self-checked (nothing read grades it), typed text is checked by
    /// the shared checker; a hint or nothing written pre-selects Didn't know. Nothing is applied.
    private func reveal(_ row: WriteListRow, prompt: WriteRecallPrompt) {
        let state = round.state(row.id)
        guard !state.isRevealed else { return }
        if focusedRow == row.id { focusedRow = nil }
        let outcome: WriteFaceOutcome
        if usesPencil {
            outcome = WriteFaceRules.revealInk(wrote: state.wrote, usedHint: state.usedHint)
            let board = ink.board(row.id)
            board.isLocked = true
            #if canImport(PencilKit) && os(iOS)
            if let drawing = ink.drawing(row.id), !drawing.strokes.isEmpty {
                ink.ink[row.id] = drawing.dataRepresentation()
                ink.inkBounds[row.id] = drawing.bounds
                if showReading { read(row.id, drawing) }
            }
            #endif
        } else {
            let typed = ink.typed[row.id] ?? ""
            let checked = WriteFaceRules.revealTyped(typed, prompt: prompt, usedHint: state.usedHint, slip: slip)
            outcome = checked.outcome
            ink.results[row.id] = checked.result
        }
        withAnimation(.easeOut(duration: 0.2)) {
            send(round.reveal(row.id, outcome: outcome))
        }
    }

    #if canImport(PencilKit) && os(iOS)
    /// "Gelesen · Read" for the row (display only, invariant 4), off the main actor.
    private func read(_ row: Int, _ drawing: PKDrawing) {
        ink.reading.insert(row)
        Task { @MainActor in
            let result = await WriteInkReader.read(drawing)
            ink.readings[row] = result
            ink.reading.remove(row)
        }
    }
    #endif

    private var paperColor: Color {
        paper.isDark ? Color(white: 0.12) : Color(light: 0xFFFFFF, dark: 0x1C1C1E)
    }

    // MARK: - Debug

    private func runDebugScript(proxy: ScrollViewProxy) async {
        #if DEBUG
        guard let script = WriteListDebugScript.pending else { return }
        WriteListDebugScript.pending = nil
        try? await Task.sleep(for: .seconds(2))
        func act(_ step: WriteListDebugScript.Step, row id: Int) async {
            guard let row = round.row(id), let prompt = prompts[row.card] else { return }
            if let text = step.text {
                write(text == "*" ? answerText(prompt) : text, row: id)
                try? await Task.sleep(for: .milliseconds(250))
            }
            if step.hint { send(round.useHint(id)) }
            if step.reveal {
                reveal(row, prompt: prompt)
                try? await Task.sleep(for: .milliseconds(250))
            }
            if let chip = step.chip {
                // Leitner and the quiz have no Hard or Easy: those mean knew it there.
                round.choose(WriteListChip.chips(for: round.mode).contains(chip) ? chip : .knew, for: id)
            }
        }
        for (index, step) in script.steps.enumerated() where round.rows.indices.contains(index) {
            await act(step, row: round.rows[index].id)
        }
        if script.scrollToEnd {
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation { proxy.scrollTo("footer", anchor: .bottom) }
        }
        guard script.finish else { return }
        try? await Task.sleep(for: .milliseconds(400))
        // Missed cards came back during the round and at Finish: the returns' steps go to them.
        finishing = true
        onFinish()
        try? await Task.sleep(for: .milliseconds(600))
        let returns = round.rows.filter { $0.pass > 0 && !round.state($0.id).isRevealed }.map(\.id)
        for (step, id) in zip(script.returns, returns) {
            await act(step, row: id)
        }
        if script.finishReturns, !returns.isEmpty, round.canFinish {
            try? await Task.sleep(for: .milliseconds(400))
            onFinish()
        }
        #endif
    }

    #if DEBUG
    /// The simulator can't write: the word goes on the row as glyph-outline strokes (the ink
    /// probe's stand-in for a hand), or into the field with the keyboard chosen.
    private func write(_ text: String, row id: Int) {
        if usesPencil {
            #if canImport(PencilKit) && os(iOS)
            let drawing = InkProbeDebugInk.drawing(text, size: 30, origin: CGPoint(x: 12, y: 50))
            ink.ink[id] = drawing.dataRepresentation()
            ink.generation[id, default: 0] += 1
            send(round.noteWriting(id, wrote: true))
            #endif
        } else {
            ink.typed[id] = text
            send(round.noteWriting(id, wrote: !text.isEmpty))
        }
    }
    #endif
}

#if DEBUG
/// What `-cards.debugOpen writeList…` does by itself on the list (`WriteFaceDebugOpen.listScript`).
struct WriteListDebugScript {
    struct Step {
        /// Written on the row (ink, or typed with the keyboard chosen); nil writes nothing.
        var text: String?
        var hint = false
        var reveal = true
        var chip: WriteListChip?
    }

    /// One step per row from the top.
    var steps: [Step]
    /// Then "Runde abschließen", the returns' steps, and (`finishReturns`) the end.
    var finish = false
    var returns: [Step] = []
    var finishReturns = false
    /// Scroll to the list's end afterwards.
    var scrollToEnd = false

    static var pending: WriteListDebugScript?
}
#endif

extension Color {
    /// The list's cue cell: the flip card's cream paper.
    static var writeListCue: Color { Color(light: 0xF8F3EA, dark: 0x2B2927) }
}

extension PencilBoard {
    /// A canvas is attached (its stroke count is the row's own, not the 0 of a detached board).
    var currentDrawingAttached: Bool {
        #if canImport(PencilKit) && os(iOS)
        currentDrawing != nil
        #else
        false
        #endif
    }
}

// MARK: - A row's canvas

#if canImport(UIKit)
/// A row's writing strip: `PencilSurface` on ruled paper, fitted to the strip's width, that never
/// scrolls or zooms by itself, so a finger's drag scrolls the list (with the wrist guard on).
struct WriteListRowCanvas: UIViewRepresentable {
    let ink: Data?
    let size: CGSize
    let style: PencilPaperStyle
    let board: PencilBoard
    let onSave: (Data?) -> Void

    final class Coordinator {
        var surface: PencilSurface?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PencilSurface.Container {
        let save = onSave
        let surface = PencilSurface(
            paper: PencilBlankPaper(size: size, style: style, lines: true, lineSpacing: WriteListLayout.lineSpacing),
            ink: ink.flatMap { try? PKDrawing(data: $0) },
            fit: .width,
            saveDelay: .milliseconds(400),
            onSave: { drawing in save(drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()) }
        )
        surface.attach(board)
        surface.canvas.isScrollEnabled = false
        surface.canvas.pinchGestureRecognizer?.isEnabled = false
        surface.canvas.alwaysBounceVertical = false
        context.coordinator.surface = surface
        return surface.container
    }

    func updateUIView(_ view: PencilSurface.Container, context: Context) {
        guard let surface = context.coordinator.surface else { return }
        if surface.paper.sheetSize != size {
            surface.replace(with: PencilBlankPaper(size: size, style: style, lines: true,
                                                   lineSpacing: WriteListLayout.lineSpacing))
        }
        surface.canvas.isScrollEnabled = false
        surface.canvas.pinchGestureRecognizer?.isEnabled = false
    }

    static func dismantleUIView(_ view: PencilSurface.Container, coordinator: Coordinator) {
        coordinator.surface?.detach()
        coordinator.surface?.flush()
    }
}
#else
/// The Mac has no Pencil canvas; the list is iPad only.
struct WriteListRowCanvas: View {
    let ink: Data?
    let size: CGSize
    let style: PencilPaperStyle
    let board: PencilBoard
    let onSave: (Data?) -> Void

    var body: some View { Color.clear }
}
#endif
