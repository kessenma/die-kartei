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
//  - Ink (an iPad with the Pencil): nothing reads the handwriting. The answer is shown beside the
//    ink to compare, and the learner rates it (docs/WRITING_RECALL.md, decision 2).
//  - The first-letter hint, or Aufdecken with nothing written, makes the answer assisted: it is
//    pre-selected as Didn't know.
//  - An ungeprüft sentence (`ExampleTrust`) is labelled and never called wrong.
//  - Nothing in the view or its accessibility labels names the answer before Aufdecken.
//

import SwiftUI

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

    #if DEBUG
    /// `-cards.debugOpen writeRevealed|…`: what the first face on screen types and whether it
    /// reveals by itself, so the verdict can be screenshotted (`WriteFaceDebugOpen`).
    static var debugScript: (typed: String, reveal: Bool)?
    #endif

    private var usesPencil: Bool {
        CardStudyPrefs.writeFacePencilAvailable && inputRaw == WriteFaceInput.pencil.rawValue && !forceKeyboard
    }

    /// The pad's paper: a strip of exercise-book lines, fitted to the face's width.
    static let padSize = CGSize(width: 420, height: 28 * 5)

    var body: some View {
        VStack(spacing: 14) {
            card
            if looking {
                lookControls
            } else {
                if usesPencil {
                    if !restored { pad }
                } else if !revealed {
                    field
                }
                if !revealed { actions }
                if CardStudyPrefs.writeFacePencilAvailable, !revealed { inputPicker }
            }
        }
        .frame(maxWidth: 520)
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
                Text("You wrote: \(result.typed)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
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
                                   assisted: outcome?.assisted == true, shownFirst: outcome?.shownFirst == true)
    }

    // MARK: - Writing

    @ViewBuilder
    private var pad: some View {
        VStack(spacing: 6) {
            PencilPadCanvas(ink: nil, size: Self.padSize, style: paper, lines: true, fit: .width,
                            board: board) { _ in }
                .aspectRatio(Self.padSize.width / Self.padSize.height, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(.quaternary))
                .accessibilityLabel(revealed ? "Your writing" : "Writing pad. Write the answer with the Apple Pencil.")
            if !revealed {
                HStack(spacing: 16) {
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
                .font(.footnote)
                .buttonStyle(.borderless)
            }
        }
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
            if !usedHint, !lookedFirst, !prompt.hint.isEmpty {
                Button {
                    usedHint = true
                } label: {
                    Label("Tipp · Hint", systemImage: "lightbulb")
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Shows the first letter. A hinted answer counts as Didn't know.")
            }
            Button(action: reveal) {
                Label("Aufdecken · Show", systemImage: "eye")
                    .font(.headline)
            }
            .buttonStyle(.borderedProminent)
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
        guard !revealed else { return }
        fieldFocused = false
        // Shared with Android (`WriteFaceRules`), so both grade the same.
        var outcome: WriteFaceOutcome
        if usesPencil {
            outcome = WriteFaceRules.revealInk(wrote: board.strokeCount > 0, usedHint: usedHint)
            board.isLocked = true
        } else {
            let revealed = WriteFaceRules.revealTyped(typed, prompt: prompt, usedHint: usedHint)
            outcome = revealed.outcome
            result = revealed.result
        }
        // Look–cover–write: shown first, so assisted whatever was written (Didn't know chosen).
        if lookedFirst { outcome = WriteFaceRules.afterLook(outcome) }
        self.outcome = outcome
        withAnimation(.easeOut(duration: 0.2)) { revealed = true }
        onAnswer(WriteFaceAnswer(typed: typed, usedHint: usedHint, result: result, outcome: outcome, ink: usesPencil))
        onReveal(outcome)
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
        forceKeyboard = true
        // With look–cover–write on, the script covers the word first, as the learner would.
        if looking { cover() }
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
            try? await Task.sleep(for: .seconds(1.5))
            reveal()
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
