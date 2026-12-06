//
//  WriteAnswerFace.swift
//  german-ai-flashcards
//
//  Schreiben · Write the answer: the face a card shows in Default, Anki and Leitner when
//  `CardStudyPrefs.writeFaceKey` is on (off by default). The card asks (`WriteRecallPrompt`: the
//  English cue, a gap in its example sentence, or a gap in a phrase card's own words), the
//  learner writes, then Aufdecken shows the answer and the deck screen turns the card so its own
//  rating row appears (`CardDeckView.answerWrite`). That rating is the one SRS write.
//
//  - Typed (iPhone, Mac, and an iPad set to the keyboard; Scribble writes into the field too):
//    `WrittenAnswerCheck` gives a verdict and the screen pre-selects a rating from it. The learner
//    still taps it.
//  - Ink (an iPad with the Pencil): self-checked. The answer is shown beside the ink to compare,
//    and the learner rates it (docs/WRITING_RECALL.md, decision 2). With "Zeigen, was der Stift
//    gelesen hat" on, a line says what the device read (`WriteInkReader`): display only.
//  - The pad is taller than the first strip, and can be moved and resized by its grip and corner
//    handle only (no drag starts on the paper), its place kept for every deck (`WritePadFrame`).
//  - After a miss, "Nochmal schreiben" clears the field or pad to write it again with the answer
//    in view: not scored, and Schreib es doesn't open on top (Q5).
//  - The first-letter hint, or Aufdecken with nothing written, makes the answer assisted: it is
//    pre-selected as Didn't know.
//  - An ungeprüft sentence (`ExampleTrust`) is labelled and never called wrong.
//  - Nothing in the view or its accessibility labels names the answer before Aufdecken.
//

import SwiftUI
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

/// A revealed answer, kept by the player for the current card so the other view of it (the full
/// screen, or the player behind it) shows the same answer instead of asking again.
struct WriteFaceAnswer: Equatable {
    var typed: String
    var usedHint: Bool
    var result: WrittenAnswerResult?
    var outcome: WriteFaceOutcome
    /// Written with the Pencil: the ink stays on the pad it was written on.
    var ink: Bool
}

enum WriteFaceInput: String {
    case pencil, keyboard
}

struct WriteAnswerFace: View {
    let prompt: WriteRecallPrompt
    var accent: Color = .accentColor
    /// The text field took or gave up the keyboard.
    var onTyping: (Bool) -> Void = { _ in }
    /// This card's answer revealed in the other view (`WriteFaceAnswer`): shown as revealed, without
    /// asking again or calling `onReveal`.
    var answered: WriteFaceAnswer? = nil
    /// The answer, for the player to hand to the other view.
    var onAnswer: (WriteFaceAnswer) -> Void = { _ in }
    /// Look–cover–write (`WriteFaceRules.looksFirst`): this showing starts with the word in view.
    var lookFirst: Bool = false
    /// The word was covered here, so the other view of the card doesn't show it again.
    var onCovered: () -> Void = {}
    /// Passt auch (docs/ON_DEVICE_AI.md ▸ 1): when a tutor is ready to score, asks it whether the
    /// learner's other word fits the gap sentence too (`TutorScorer.alsoFitsWord` decides when to
    /// ask). Nil: no scorer, today's verdict.
    var alsoFits: ((WrittenAnswerResult) async -> TutorScorer.AlsoFits?)? = nil
    /// Called once, when the learner reveals the answer.
    let onReveal: (WriteFaceOutcome) -> Void

    @AppStorage(CardStudyPrefs.writeFaceInputKey) private var inputRaw = WriteFaceInput.pencil.rawValue
    /// The Schreibblatt's paper choice, so the pad looks like the learner's other writing.
    @AppStorage("schreibblatt.paper") private var paper: SchreibblattPaperStyle = .white
    @State private var typed = ""
    @State private var revealed = false
    @State private var usedHint = false
    @State private var result: WrittenAnswerResult?
    @State private var outcome: WriteFaceOutcome?
    @State private var board = PencilBoard()
    /// A debug script types its answer, so it needs the field even on an iPad set to the Pencil.
    @State private var forceKeyboard = false
    /// Revealed from `answered`: whatever was written is in the other view, so no pad here.
    @State private var restored = false
    /// Look–cover–write: the word is in view, nothing to write yet.
    @State private var looking = false
    /// The word was shown first: whatever is written counts as assisted (`WriteFaceRules.afterLook`).
    @State private var lookedFirst = false
    @FocusState private var fieldFocused: Bool
    @Environment(\.appTheme) private var appTheme
    @Environment(\.colorScheme) private var colorScheme

    @AppStorage(CardStudyPrefs.writeFaceSlipKey) private var slipRaw = WriteSlipRule.standard.rawValue
    @AppStorage(CardStudyPrefs.writeFaceShowReadingKey) private var showReading = true
    @AppStorage(CardStudyPrefs.writeFacePadFrameKey) private var padFrameRaw = ""
    /// What the device read from the ink after Aufdecken (display only), and whether it is reading.
    @State private var reading: WriteInkReading?
    @State private var isReading = false
    /// Nochmal schreiben: the field or pad is open again after the reveal (not scored).
    @State private var rewriting = false
    @State private var rewriteTyped = ""
    /// The second writing checked: right or not (nil before the learner checks it).
    @State private var rewriteResult: WrittenAnswerResult?
    /// The pad while its grip is dragged (moved live) and the outline while its corner is dragged.
    @State private var movingRect: PadRect?
    @State private var resizingRect: PadRect?
    /// Ink a debug script drew on the pad (the simulator has no Pencil).
    @State private var debugInk: Data?
    /// The tutor is scoring the learner's word (a moment between Aufdecken and the verdict).
    @State private var checkingFit = false
    /// What the scorer said, for the numbers readout (Settings ▸ Developer).
    @State private var fitReadout: String?
    @AppStorage(TutorScorerPrefs.showScoresKey) private var showScores = false

    #if DEBUG
    /// `-cards.debugOpen writeRevealed|…`: what the first face on screen types and whether it
    /// reveals by itself, so the verdict can be screenshotted (`WriteFaceDebugOpen`).
    static var debugScript: WriteFaceDebugScript?
    #endif

    private var usesPencil: Bool {
        CardStudyPrefs.writeFacePencilAvailable && inputRaw == WriteFaceInput.pencil.rawValue && !forceKeyboard
    }

    /// The pad's paper is drawn at this zoom: exercise-book lines about 39 points apart on screen,
    /// as in Schreib es.
    static let padZoom: CGFloat = 1.4
    /// The grip bar over the paper (move, Undo, Clear, Zurücksetzen).
    static let padBarHeight: CGFloat = 36

    /// The pad is on screen and takes the room the player has (`WritePadFrame`).
    private var padShows: Bool { usesPencil && !looking && !restored }
    private var slip: WriteSlipRule { WriteSlipRule(rawValue: slipRaw) ?? .standard }

    var body: some View {
        VStack(spacing: 14) {
            card
                .frame(maxWidth: 520)
            if looking {
                lookControls
            } else {
                if usesPencil {
                    if !restored { padArea }
                    if revealed, rewriting {
                        Text("Write it again with the answer in view. Practice only: your rating stays as it is.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                } else if !revealed {
                    field
                        .frame(maxWidth: 520)
                } else if rewriting {
                    rewriteField
                        .frame(maxWidth: 520)
                }
                if !revealed {
                    actions
                } else if offersRewrite, !rewriting {
                    rewriteButton
                }
                if CardStudyPrefs.writeFacePencilAvailable, !revealed { inputPicker }
            }
        }
        .frame(maxWidth: padShows ? .infinity : 520, maxHeight: padShows ? .infinity : nil)
        // The pad takes the player's free room rather than sharing it with the spacers.
        .layoutPriority(padShows ? 1 : 0)
        .padding(.horizontal)
        .padding(.bottom, 6)
        .onChange(of: paper, initial: true) { board.darkPaper = paper.isDark }
        .onAppear {
            if lookFirst, answered == nil, !revealed, !lookedFirst { looking = true }
            restore()
            runDebugScript()
        }
        .onChange(of: answered) { restore() }
        .onChange(of: fieldFocused) { _, focused in onTyping(focused) }
        .onDisappear { onTyping(false) }
    }

    // MARK: - The card

    private var card: some View {
        VStack(spacing: 12) {
            if looking {
                lookContent
            } else if rewriting, !usesPencil {
                rewriteContent
            } else {
                question
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 150)
        .background {
            let shape = RoundedRectangle(cornerRadius: appTheme.innerRadius(16), style: .continuous)
            shape.fill(cardColor)
                .overlay(shape.stroke(appTheme.cardBorderWidth > 0 ? appTheme.cardBorderColor : accent.opacity(0.35),
                                      lineWidth: appTheme.cardBorderWidth > 0 ? appTheme.cardBorderWidth : 1))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(looking ? lookAccessibilityLabel
                            : revealed ? revealedAccessibilityLabel : questionAccessibilityLabel)
    }

    // MARK: - Look–cover–write

    /// The word the look step shows: the card's German as the answer would show it.
    private var lookWord: String { prompt.kind == .cue ? prompt.expected.display : prompt.cardGerman }

    /// A new card's word in view, before it is covered and written: an exception to invariant 6
    /// the learner switched on, and the answer then counts as assisted.
    private var lookContent: some View {
        VStack(spacing: 10) {
            Text(prompt.english)
                .font(.headline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            WriteCoverWord(german: lookWord, covered: false)
                .foregroundStyle(accent)
            Text(WriteFaceRules.lookInstruction)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var lookAccessibilityLabel: String {
        "New word: \(lookWord), \(prompt.english). Look at it, then cover it and write it."
    }

    private var lookControls: some View {
        HStack(spacing: 12) {
            Button {
                SpeechService.shared.speak(lookWord)
            } label: {
                Label("Listen", systemImage: "speaker.wave.2.fill")
                    .font(.footnote.weight(.semibold))
            }
            .buttonStyle(.bordered)
            WriteCoverButton(covered: false, action: cover)
        }
        .tint(accent)
    }

    private func cover() {
        guard looking else { return }
        withAnimation(.easeOut(duration: 0.15)) { looking = false }
        lookedFirst = true
        onCovered()
    }

    // MARK: - The question

    @ViewBuilder
    private var question: some View {
        switch prompt.kind {
        case .cue:
            Text(prompt.english)
                .font(.title2.weight(.semibold))
                .multilineTextAlignment(.center)
            Text(cueLine)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        case .sentence, .phrase:
            Text(sentence)
                .font(.system(.title2, design: .serif))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(prompt.english)
                .font(.headline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if prompt.trust == .ungeprueft {
                Label(prompt.trust.label, systemImage: "questionmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        if revealed {
            revealedPart
        } else if usedHint {
            Text(prompt.hint)
                .font(.title3.weight(.semibold))
                .foregroundStyle(accent)
                .accessibilityLabel("Starts with \(String(prompt.hint.dropLast()))")
        } else {
            Text(instruction)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // The words are shared with Android (`WriteFaceRules`, core).
    private var cueLine: String { Self.cueLine(for: prompt) }
    static func cueLine(for prompt: WriteRecallPrompt) -> String { WriteFaceRules.cueLine(for: prompt) }
    private var instruction: String { WriteFaceRules.instruction(for: prompt) }
    private var questionAccessibilityLabel: String { Self.questionLabel(for: prompt) }
    /// What a screen reader hears before Aufdecken: never the answer.
    static func questionLabel(for prompt: WriteRecallPrompt) -> String { WriteFaceRules.questionLabel(for: prompt) }

    private var revealedAccessibilityLabel: String {
        "\(WriteFaceRules.revealedAnswer(for: prompt)). \(prompt.english). \(verdictLine.title)"
    }

    /// The sentence with the gap, or once revealed with the answer in place and marked.
    private var sentence: AttributedString {
        guard let gap = prompt.gap else { return AttributedString(prompt.cardGerman) }
        var out = AttributedString(gap.before)
        var word = AttributedString(revealed ? gap.answer : "_____")
        word.foregroundColor = accent
        word.font = .system(.title2, design: .serif).weight(.bold)
        if revealed { word.underlineStyle = .single }
        out += word
        out += AttributedString(gap.after)
        return out
    }

    // MARK: - After Aufdecken

    @ViewBuilder
    private var revealedPart: some View {
        VStack(spacing: 8) {
            if prompt.kind == .cue {
                Text(prompt.expected.display)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(accent)
                    .multilineTextAlignment(.center)
            } else if prompt.kind == .sentence {
                Text(prompt.cardGerman)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if let result, !result.typed.isEmpty {
                typedLine(result)
            }
            let line = verdictLine
            VStack(spacing: 2) {
                Label(line.title, systemImage: Self.symbol(for: line.cause))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(line.good ? accent : .primary)
                if let detail = line.detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.top, 4)
            if showScores, let fitReadout {
                TutorScoreReadout(text: fitReadout)
            }
            if isReading || reading != nil { readingLine }
            Button {
                SpeechService.shared.speak(WriteFaceRules.spokenAnswer(for: prompt))
            } label: {
                Label("Listen", systemImage: "speaker.wave.2.fill").font(.subheadline)
            }
            .buttonStyle(.plain)
            .foregroundStyle(accent)
        }
    }

    /// The verdict line's icon (iOS only: Android shows the words alone).
    static func symbol(for cause: WriteVerdictLine.Cause) -> String {
        switch cause {
        case .hint: "lightbulb"
        case .shownBeforeWriting: "eye"
        case .ink: "pencil.and.scribble"
        case .unchecked: "questionmark.circle"
        case .alsoFits: "checkmark.circle"
        case .verdict(let verdict):
            switch verdict {
            case .right: "checkmark.circle.fill"
            case .capitalOnly: "textformat"
            case .umlautEszett: "character"
            case .ending: "text.word.spacing"
            case .spelling: "character.cursor.ibeam"
            case .articleMissing: "questionmark.square"
            case .articleWrong: "arrow.left.arrow.right"
            case .differentWord: "xmark.circle"
            case .unsure: "questionmark.circle"
            case .empty: "eye"
            }
        }
    }

    /// Plain words for what happened (`WriteFaceRules.verdictLine`, shared with Android).
    private var verdictLine: WriteVerdictLine {
        WriteFaceRules.verdictLine(prompt: prompt, result: result, usedHint: usedHint,
                                   assisted: outcome?.assisted == true, shownFirst: outcome?.shownFirst == true,
                                   slip: slip, alsoFits: outcome?.alsoFits == true)
    }

    /// "You wrote: …" with the letters that differ from the card marked (Q3): wrong letters
    /// underlined, extra ones struck through, missing ones dotted, in colour and named in words
    /// under it, so colour isn't the only sign. Only on a scored answer that came close.
    @ViewBuilder
    private func typedLine(_ result: WrittenAnswerResult) -> some View {
        if prompt.isScored, let parts = WrittenAnswerDiff.forResult(result, expected: prompt.expected) {
            let summary = WrittenAnswerDiff.summary(parts)
            VStack(spacing: 2) {
                Text(Self.diffText(parts, prefix: "You wrote: "))
                    .font(.subheadline)
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("You wrote \(result.typed). \(summary).")
        } else {
            Text("You wrote: \(result.typed)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    /// The marked answer: same letters plain, wrong ones red, bold and underlined, extra ones red
    /// and struck through, missing ones green with a dotted underline.
    static func diffText(_ parts: [LetterDiffPart], prefix: String) -> AttributedString {
        var out = AttributedString(prefix)
        out.foregroundColor = .secondary
        for part in parts {
            var run = AttributedString(part.text)
            switch part.kind {
            case .same:
                break
            case .wrong:
                run.foregroundColor = .red
                run.font = .subheadline.bold()
                run.underlineStyle = Text.LineStyle(pattern: .solid, color: .red)
            case .extra:
                run.foregroundColor = .red
                run.strikethroughStyle = Text.LineStyle(pattern: .solid, color: .red)
            case .missing:
                run.foregroundColor = .green
                run.font = .subheadline.bold()
                run.underlineStyle = Text.LineStyle(pattern: .dot, color: .green)
            }
            out += run
        }
        return out
    }

    /// "Gelesen · Read: …": what the device read from the ink, with the reader's name. A spinner
    /// while it reads. Display only (never a verdict).
    @ViewBuilder
    private var readingLine: some View {
        if let reading {
            Label(reading.line, systemImage: "text.viewfinder")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .accessibilityHint("What the iPad read from your writing. It doesn't grade it.")
        } else {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Lesen … · Reading …").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Nochmal schreiben (Q5)

    /// After a miss: write it again with the answer in view. Never scored.
    private var offersRewrite: Bool {
        guard let outcome, !restored else { return false }
        return WriteFaceRules.offersRewrite(outcome, ink: usesPencil)
    }

    private var rewriteButton: some View {
        Button {
            startRewrite()
        } label: {
            Label("Nochmal schreiben · Write it again", systemImage: "arrow.counterclockwise")
                .font(.subheadline)
        }
        .buttonStyle(.bordered)
        .tint(accent)
        .accessibilityHint("Write it once more with the answer in view. It doesn't change the rating.")
    }

    private func startRewrite() {
        rewriteResult = nil
        rewriteTyped = ""
        withAnimation(.easeOut(duration: 0.15)) { rewriting = true }
        if usesPencil {
            board.isLocked = false
            board.clear()
        } else {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                fieldFocused = true
            }
        }
    }

    /// The card while the answer is written again: short, so the field and the keyboard fit on a
    /// phone. The answer in view, and the second writing's result once checked.
    private var rewriteContent: some View {
        VStack(spacing: 8) {
            Text(prompt.english)
                .font(.headline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text(WriteFaceRules.revealedAnswer(for: prompt))
                .font(prompt.kind == .sentence ? .system(.title3, design: .serif).weight(.semibold) : .title2.weight(.semibold))
                .foregroundStyle(accent)
                .multilineTextAlignment(.center)
            if let rewriteResult { rewriteLine(rewriteResult) }
        }
    }

    private var rewriteField: some View {
        VStack(spacing: 8) {
            TextField("Nochmal schreiben · Write it again", text: $rewriteTyped)
                .textFieldStyle(.plain)
                .font(.title3)
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($fieldFocused)
                .onSubmit(checkRewrite)
                .padding(12)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                    shape.fill(cardColor).overlay(shape.strokeBorder(accent.opacity(0.45)))
                }
            HStack(spacing: 6) {
                ForEach(WriteFaceRules.umlautKeys, id: \.self) { letter in
                    Button(letter) { rewriteTyped.append(letter) }
                        .font(.body.weight(.medium))
                        .buttonStyle(.bordered)
                        .accessibilityLabel("Type \(letter)")
                }
            }
            Button("Prüfen · Check", action: checkRewrite)
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .disabled(rewriteTyped.trimmingCharacters(in: .whitespaces).isEmpty)
            Text("Practice only: your rating stays as it is.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func checkRewrite() {
        fieldFocused = false
        let checked = WrittenAnswerCheck.check(rewriteTyped, against: prompt.expected)
        guard !checked.typed.isEmpty else { return }
        withAnimation(.easeOut(duration: 0.15)) { rewriteResult = checked }
    }

    /// The second writing's result, under the first one's verdict.
    @ViewBuilder
    private func rewriteLine(_ checked: WrittenAnswerResult) -> some View {
        if checked.verdict == .right || checked.verdict == .capitalOnly {
            Label("Nochmal: richtig · Again: right", systemImage: "checkmark.circle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(accent)
        } else if let parts = WrittenAnswerDiff.forResult(checked, expected: prompt.expected) {
            let summary = WrittenAnswerDiff.summary(parts)
            VStack(spacing: 2) {
                Text(Self.diffText(parts, prefix: "Again: "))
                    .font(.subheadline)
                Text(summary).font(.caption).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Again: \(checked.typed). \(summary).")
        } else {
            Text("Again: \(checked.typed). Compare it with the card.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Writing

    /// The room under the card where the pad sits: the pad at its kept place (`WritePadFrame`),
    /// moved by its grip and resized by its corner handle. Nothing on the paper itself starts a
    /// drag, so writing never moves it.
    private var padArea: some View {
        GeometryReader { geo in
            let areaW = Double(geo.size.width), areaH = Double(geo.size.height)
            let kept = WritePadFrame.rect(stored: padFrameRaw.isEmpty ? nil : padFrameRaw,
                                          areaWidth: areaW, areaHeight: areaH)
            let shown = movingRect ?? kept
            padBlock(kept: kept, areaW: areaW, areaH: areaH)
                .frame(width: CGFloat(shown.width), height: CGFloat(shown.height))
                .position(x: CGFloat(shown.x + shown.width / 2), y: CGFloat(shown.y + shown.height / 2))
            if let outline = resizingRect {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .frame(width: CGFloat(outline.width), height: CGFloat(outline.height))
                    .position(x: CGFloat(outline.x + outline.width / 2), y: CGFloat(outline.y + outline.height / 2))
                    .allowsHitTesting(false)
            }
        }
        .frame(minHeight: 160)
    }

    /// The pad: a grip bar (move, Undo, Clear, Zurücksetzen) over exercise-book paper, with a
    /// resize handle in its bottom-right corner.
    private func padBlock(kept: PadRect, areaW: Double, areaH: Double) -> some View {
        let canvasW = CGFloat(kept.width), canvasH = max(CGFloat(kept.height) - Self.padBarHeight, 40)
        let sheet = CGSize(width: (canvasW / Self.padZoom).rounded(), height: (canvasH / Self.padZoom).rounded())
        return VStack(spacing: 0) {
            padBar(kept: kept, areaW: areaW, areaH: areaH)
            PencilPadCanvas(ink: debugInk, size: sheet, style: paper, lines: true, fit: .width, board: board) { _ in }
                .id(debugInk == nil ? "pad" : "pad-debug")
                .frame(width: canvasW, height: canvasH)
                .overlay(alignment: .bottomTrailing) {
                    resizeHandle(kept: kept, areaW: areaW, areaH: areaH)
                }
                .accessibilityLabel(revealed && !rewriting ? "Your writing" : "Writing pad. Write the answer with the Apple Pencil.")
        }
        .background(cardColor)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(.quaternary))
    }

    private func padBar(kept: PadRect, areaW: Double, areaH: Double) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 44, height: Self.padBarHeight)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 2, coordinateSpace: .global)
                        .onChanged { drag in
                            movingRect = WritePadFrame.moved(kept, dx: Double(drag.translation.width),
                                                             dy: Double(drag.translation.height),
                                                             areaWidth: areaW, areaHeight: areaH)
                        }
                        .onEnded { _ in
                            if let movingRect { keep(movingRect, areaW: areaW, areaH: areaH) }
                            movingRect = nil
                        }
                )
                .accessibilityLabel("Move the writing pad")
                .accessibilityHint("Drag to place the pad. Zurücksetzen puts it back.")
            Spacer(minLength: 0)
            if !revealed || rewriting {
                Button {
                    board.undo()
                } label: {
                    Label("Rückgängig · Undo", systemImage: "arrow.uturn.backward")
                }
                .disabled(!board.canUndo)
                Button {
                    board.clear()
                } label: {
                    Label("Löschen · Clear", systemImage: "trash")
                }
                .disabled(board.strokeCount == 0)
            }
            Spacer(minLength: 0)
            if !padFrameRaw.isEmpty {
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { padFrameRaw = "" }
                } label: {
                    Label("Zurücksetzen · Reset", systemImage: "arrow.counterclockwise")
                        .labelStyle(.iconOnly)
                }
                .accessibilityLabel("Zurücksetzen · Reset the pad's place and size")
                .padding(.trailing, 10)
            } else {
                Color.clear.frame(width: 44, height: 1)
            }
        }
        .font(.footnote)
        .labelStyle(.titleAndIcon)
        .buttonStyle(.borderless)
        .frame(height: Self.padBarHeight)
        .background(.quaternary.opacity(0.6))
    }

    private func resizeHandle(kept: PadRect, areaW: Double, areaH: Double) -> some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(Circle().fill(accent.opacity(0.85)))
            .padding(6)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2, coordinateSpace: .global)
                    .onChanged { drag in
                        resizingRect = WritePadFrame.resized(kept, dw: Double(drag.translation.width),
                                                             dh: Double(drag.translation.height),
                                                             areaWidth: areaW, areaHeight: areaH)
                    }
                    .onEnded { _ in
                        if let resizingRect { keep(resizingRect, areaW: areaW, areaH: areaH) }
                        resizingRect = nil
                    }
            )
            .accessibilityLabel("Resize the writing pad")
            .accessibilityHint("Drag to make the pad bigger or smaller.")
    }

    /// The pad's new place, kept for every deck as fractions of the room it has.
    private func keep(_ rect: PadRect, areaW: Double, areaH: Double) {
        padFrameRaw = WritePadFrame.normalised(rect, areaWidth: areaW, areaHeight: areaH).stored
    }

    private var field: some View {
        VStack(spacing: 8) {
            TextField(WriteFaceRules.placeholder(for: prompt), text: $typed)
                .textFieldStyle(.plain)
                .font(.title3)
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($fieldFocused)
                .onSubmit(reveal)
                .disabled(checkingFit)
                .padding(12)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                    shape.fill(cardColor).overlay(shape.strokeBorder(accent.opacity(0.45)))
                }
            HStack(spacing: 6) {
                ForEach(WriteFaceRules.umlautKeys, id: \.self) { letter in
                    Button(letter) { typed.append(letter) }
                        .font(.body.weight(.medium))
                        .buttonStyle(.bordered)
                        .accessibilityLabel("Type \(letter)")
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 12) {
            if !usedHint, !lookedFirst, !checkingFit, !prompt.hint.isEmpty {
                Button {
                    usedHint = true
                } label: {
                    Label("Tipp · Hint", systemImage: "lightbulb")
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Shows the first letter. A hinted answer counts as Didn't know.")
            }
            if checkingFit {
                // The tutor scores the word (a fraction of a second on a Mac; bounded by the player).
                ProgressView()
                    .controlSize(.small)
                Text("Prüfe … · Checking")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Button(action: reveal) {
                    Label("Aufdecken · Show", systemImage: "eye")
                        .font(.headline)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .tint(accent)
    }

    private var inputPicker: some View {
        Picker("Answer with", selection: $inputRaw) {
            Label("Stift · Pencil", systemImage: "applepencil").tag(WriteFaceInput.pencil.rawValue)
            Label("Tastatur · Keyboard", systemImage: "keyboard").tag(WriteFaceInput.keyboard.rawValue)
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 320)
        .accessibilityHint("The Pencil is checked by you, the keyboard by the app.")
    }

    // MARK: - Revealing

    private func reveal() {
        guard !revealed, !checkingFit else { return }
        fieldFocused = false
        // Shared with Android (`WriteFaceRules`), so both grade the same.
        var outcome: WriteFaceOutcome
        if usesPencil {
            outcome = WriteFaceRules.revealInk(wrote: board.strokeCount > 0, usedHint: usedHint)
            board.isLocked = true
            if showReading, board.strokeCount > 0 { readInk() }
        } else {
            let revealed = WriteFaceRules.revealTyped(typed, prompt: prompt, usedHint: usedHint, slip: slip)
            outcome = revealed.outcome
            result = revealed.result
            // Passt auch: another word in a scored gap sentence goes to the tutor first. Only
            // "not the card's word" is ever asked, so nothing right today can turn wrong.
            if let alsoFits, let checked = revealed.result, !lookedFirst, !outcome.countsAssisted,
               TutorScorer.alsoFitsWord(prompt: prompt, result: checked) != nil {
                checkingFit = true
                let asked = outcome
                Task { @MainActor in
                    let fit = await alsoFits(checked)
                    fitReadout = fit?.readout
                    checkingFit = false
                    finishReveal(fit?.fits == true ? WriteFaceRules.alsoFits(asked) : asked)
                }
                return
            }
        }
        // Look–cover–write: shown first, so assisted whatever was written (Didn't know chosen).
        if lookedFirst { outcome = WriteFaceRules.afterLook(outcome) }
        finishReveal(outcome)
    }

    private func finishReveal(_ outcome: WriteFaceOutcome) {
        self.outcome = outcome
        withAnimation(.easeOut(duration: 0.2)) { revealed = true }
        onAnswer(WriteFaceAnswer(typed: typed, usedHint: usedHint, result: result, outcome: outcome, ink: usesPencil))
        onReveal(outcome)
    }

    /// "Gelesen · Read: …" (display only): the device reads the ink off the main actor while the
    /// face stays live. Never a verdict, never a rating (invariant 4).
    private func readInk() {
        #if canImport(PencilKit) && os(iOS)
        guard let drawing = board.currentDrawing, !drawing.strokes.isEmpty else { return }
        isReading = true
        Task { @MainActor in
            let read = await WriteInkReader.read(drawing)
            withAnimation(.easeOut(duration: 0.15)) {
                reading = read
                isReading = false
            }
            #if DEBUG
            print("[cards] ink read: \(read.line)")
            #endif
        }
        #endif
    }

    /// Shows an answer revealed in the other view of this card. The rating was pre-selected there.
    private func restore() {
        guard !revealed, let answered else { return }
        typed = answered.typed
        usedHint = answered.usedHint
        result = answered.result
        outcome = answered.outcome
        restored = true
        board.isLocked = true
        fieldFocused = false
        revealed = true
    }

    private func runDebugScript() {
        #if DEBUG
        guard let script = Self.debugScript else { return }
        Self.debugScript = nil
        // With look–cover–write on, the script covers the word first, as the learner would.
        if looking { cover() }
        #if canImport(PencilKit) && os(iOS)
        if let ink = script.ink, usesPencil {
            // Glyph outlines as pen strokes on the pad (the ink probe's stand-in for a hand).
            debugInk = InkProbeDebugInk.drawing(ink, size: 44, origin: CGPoint(x: 20, y: 70)).dataRepresentation()
            guard script.reveal else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(2))
                reveal()
            }
            return
        }
        #endif
        forceKeyboard = true
        typed = script.typed
        guard script.reveal else {
            // Typing, with the keyboard up: how the face sits above it.
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                fieldFocused = true
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(script.revealDelay))
            reveal()
            // Nochmal schreiben: open it and write the answer right, then check.
            guard let again = script.rewrite else { return }
            try? await Task.sleep(for: .seconds(1))
            startRewrite()
            try? await Task.sleep(for: .seconds(0.8))
            rewriteTyped = again
            checkRewrite()
        }
        #endif
    }

    /// The flip card's paper, so the face sits in the same deck.
    private var cardColor: Color {
        if appTheme != .klar { return appTheme.surface }
        return colorScheme == .dark
            ? Color(red: 0.18, green: 0.18, blue: 0.20)
            : Color(red: 0.98, green: 0.96, blue: 0.93)
    }
}
