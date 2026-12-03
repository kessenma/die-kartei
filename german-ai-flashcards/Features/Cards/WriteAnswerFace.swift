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

/// How the learner answered, for the rating the deck screen pre-selects.
struct WriteFaceOutcome: Equatable {
    var suggestion: WrittenSuggestion
    /// The checker's verdict for a typed answer; nil for ink or nothing written.
    var verdict: WrittenVerdict?
    var assisted: Bool
}

enum WriteFaceInput: String {
    case pencil, keyboard
}

struct WriteAnswerFace: View {
    let prompt: WriteRecallPrompt
    var accent: Color = .accentColor
    /// The text field took or gave up the keyboard.
    var onTyping: (Bool) -> Void = { _ in }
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
            if usesPencil {
                pad
            } else if !revealed {
                field
            }
            if !revealed { actions }
            if CardStudyPrefs.writeFacePencilAvailable, !revealed { inputPicker }
        }
        .frame(maxWidth: 520)
        .padding(.horizontal)
        .padding(.bottom, 6)
        .onChange(of: paper, initial: true) { board.darkPaper = paper.isDark }
        .onAppear(perform: runDebugScript)
        .onChange(of: fieldFocused) { _, focused in onTyping(focused) }
        .onDisappear { onTyping(false) }
    }

    // MARK: - The card

    private var card: some View {
        VStack(spacing: 12) {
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
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 150)
        .background {
            let shape = RoundedRectangle(cornerRadius: appTheme.innerRadius(16), style: .continuous)
            shape.fill(cardColor)
                .overlay(shape.stroke(appTheme.cardBorderWidth > 0 ? appTheme.cardBorderColor : accent.opacity(0.35),
                                      lineWidth: appTheme.cardBorderWidth > 0 ? appTheme.cardBorderWidth : 1))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(revealed ? revealedAccessibilityLabel : questionAccessibilityLabel)
    }

    private var cueLine: String { Self.cueLine(for: prompt) }

    /// "Nomen · mit Artikel": what kind of answer the cue wants.
    static func cueLine(for prompt: WriteRecallPrompt) -> String {
        let type = prompt.wordType?.lowercased() ?? ""
        if prompt.asksArticle { return "Nomen, mit Artikel · noun, with der / die / das" }
        switch type {
        case "verb": return "Verb · verb"
        case "adjective": return "Adjektiv · adjective"
        case CardKind.phrase: return "Wortgruppe · phrase"
        case "noun": return "Nomen · noun"
        default: return type.isEmpty ? "Auf Deutsch · in German" : type.capitalized
        }
    }

    private var instruction: String {
        switch prompt.kind {
        case .cue: "Write the German, then show it."
        case .sentence, .phrase: "Write only the missing word."
        }
    }

    private var questionAccessibilityLabel: String { Self.questionLabel(for: prompt) }

    /// What a screen reader hears before Aufdecken: never the answer.
    static func questionLabel(for prompt: WriteRecallPrompt) -> String {
        switch prompt.kind {
        case .cue: "Write the German for: \(prompt.english). \(cueLine(for: prompt))."
        case .sentence, .phrase:
            "Fill the gap: \(prompt.gap?.blanked("blank") ?? ""). \(prompt.english)."
                + (prompt.trust == .ungeprueft ? " Unchecked sentence." : "")
        }
    }

    private var revealedAccessibilityLabel: String {
        let answer = prompt.kind == .cue ? prompt.expected.display : (prompt.gap?.sentence ?? prompt.cardGerman)
        return "\(answer). \(prompt.english). \(verdictLine.title)"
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
                Label(line.title, systemImage: line.symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(line.good ? accent : .primary)
                if let detail = line.detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.top, 4)
            Button {
                SpeechService.shared.speak(prompt.kind == .sentence ? (prompt.gap?.sentence ?? prompt.cardGerman) : prompt.cardGerman)
            } label: {
                Label("Listen", systemImage: "speaker.wave.2.fill").font(.subheadline)
            }
            .buttonStyle(.plain)
            .foregroundStyle(accent)
        }
    }

    private struct VerdictLine {
        var title: String
        var detail: String?
        var symbol: String
        var good: Bool
    }

    /// Plain words for what happened. Never "wrong German": the card's word is the yardstick.
    private var verdictLine: VerdictLine {
        if usedHint {
            return VerdictLine(title: "With the hint", detail: "A hinted answer counts as Didn't know.",
                               symbol: "lightbulb", good: false)
        }
        guard let result else {
            if outcome?.assisted == true {
                return VerdictLine(title: "Shown before writing", detail: "Counts as Didn't know. Try it again next time.",
                                   symbol: "eye", good: false)
            }
            return VerdictLine(title: "Compare your writing", detail: "Check it letter by letter, then rate it.",
                               symbol: "pencil.and.scribble", good: true)
        }
        if !prompt.isScored, result.verdict != .right {
            return VerdictLine(title: "The card's word is \(prompt.expected.forms.first ?? "")",
                               detail: "This sentence is unchecked (ungeprüft), so another word may fit too. Rate it yourself.",
                               symbol: "questionmark.circle", good: false)
        }
        let article = prompt.expected.article ?? ""
        var line: VerdictLine
        switch result.verdict {
        case .right: line = VerdictLine(title: "Richtig · Right", symbol: "checkmark.circle.fill", good: true)
        case .capitalOnly: line = VerdictLine(title: "Right word, check the capital letter", symbol: "textformat", good: true)
        case .umlautEszett: line = VerdictLine(title: "Almost: ä, ö, ü and ß are letters of their own", symbol: "character", good: false)
        case .ending: line = VerdictLine(title: "Right word, another ending", symbol: "text.word.spacing", good: false)
        case .spelling: line = VerdictLine(title: "Almost: a letter or two off", symbol: "character.cursor.ibeam", good: false)
        case .articleMissing: line = VerdictLine(title: "The article is missing: \(article)", symbol: "questionmark.square", good: false)
        case .articleWrong:
            line = VerdictLine(title: "It's \(article), not \(result.typedArticle ?? "")", symbol: "arrow.left.arrow.right", good: false)
        case .differentWord:
            line = VerdictLine(title: "Not the card's word", detail: "If yours means the same, rate it yourself.",
                               symbol: "xmark.circle", good: false)
        case .unsure:
            line = VerdictLine(title: "Can't check this one exactly", detail: "Compare it with the card and rate it yourself.",
                               symbol: "questionmark.circle", good: false)
        case .empty:
            line = VerdictLine(title: "Nothing written", detail: "Counts as Didn't know.", symbol: "eye", good: false)
        }
        if [.articleMissing, .articleWrong].contains(result.verdict), result.wordVerdict != .right {
            line.detail = "The word itself is close but not quite: check it letter by letter."
        }
        return line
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
            TextField(prompt.asksArticle ? "der, die or das + the word" : "Write it here", text: $typed)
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
                ForEach(["ä", "ö", "ü", "ß", "Ä", "Ö", "Ü"], id: \.self) { letter in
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
            if !usedHint, !prompt.hint.isEmpty {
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
        let outcome: WriteFaceOutcome
        if usesPencil {
            let wrote = board.strokeCount > 0
            outcome = WriteFaceOutcome(suggestion: usedHint || !wrote ? .didntKnow : .yourCall, verdict: nil,
                                       assisted: usedHint || !wrote)
            board.isLocked = true
        } else {
            let checked = WrittenAnswerCheck.check(typed, against: prompt.expected)
            let assisted = usedHint || checked.verdict == .empty
            if !checked.typed.isEmpty { result = checked }
            outcome = WriteFaceOutcome(
                suggestion: assisted ? .didntKnow : WriteRecallPlanner.suggestion(for: checked, in: prompt),
                verdict: checked.verdict, assisted: assisted)
        }
        self.outcome = outcome
        withAnimation(.easeOut(duration: 0.2)) { revealed = true }
        onReveal(outcome)
    }

    private func runDebugScript() {
        #if DEBUG
        guard let script = Self.debugScript else { return }
        Self.debugScript = nil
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
