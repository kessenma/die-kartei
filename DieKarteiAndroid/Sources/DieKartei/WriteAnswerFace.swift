import SwiftUI
import GermanVoice
@testable import DieKarteiCore

/// Schreiben · Write the answer, Android's face (iOS `WriteAnswerFace`, docs/WRITING_RECALL.md).
/// The card asks (`WriteRecallPrompt`: the English cue, a gap in its example sentence, or a gap in
/// a phrase card's own words), the learner types, then Aufdecken shows the answer and the player
/// turns the card so its rating row appears with the checker's suggestion chosen. That rating,
/// tapped by the learner, is the one SRS write.
///
/// Keyboard only (no stylus pad on Android): a text field with the ä ö ü ß strip. The rules and the
/// words are the shared `WriteFaceRules`, so a typed answer gets the same verdict and pre-selection
/// as on iOS. Nothing on screen or in the semantics names the answer before Aufdecken: the
/// revealed part isn't built until then, and the card reads as `WriteFaceRules.questionLabel`.
struct WriteAnswerFace: View {
    let prompt: WriteRecallPrompt
    var accent: Color = Color.accentColor
    /// The text field took or gave up the keyboard.
    var onTyping: (Bool) -> Void = { _ in }
    /// Passt auch (docs/ON_DEVICE_AI.md ▸ 1): when a tutor is ready to score, asks it whether the
    /// learner's other word fits the gap sentence too (`TutorScorer.alsoFitsWord` decides when to
    /// ask). Nil: no scorer, today's verdict.
    var alsoFits: ((WrittenAnswerResult) async -> TutorScorer.AlsoFits?)? = nil
    /// Called once, when the learner reveals the answer.
    let onReveal: (WriteFaceOutcome) -> Void

    @Environment(\.colorScheme) var scheme
    @State var typed = ""
    @State var revealed = false
    @State var usedHint = false
    @State var result: WrittenAnswerResult?
    @State var outcome: WriteFaceOutcome?
    /// The tutor is scoring the learner's word (a moment between Aufdecken and the verdict).
    @State var checkingFit = false
    /// What the scorer said, for the numbers readout (Settings ▸ Developer).
    @State var fitReadout: String?
    @AppStorage(TutorScorerPrefs.showScoresKey) var showScores = false
    @FocusState var fieldFocused: Bool

    var body: some View {
        VStack(spacing: 14) {
            card
            if revealed {
                Button {
                    GermanVoice.shared.speak(WriteFaceRules.spokenAnswer(for: prompt), slow: false)
                } label: {
                    Label("Anhören · Listen", decorativeSystemImage: "speaker.wave.2.fill")
                        .font(.subheadline)
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
            } else {
                field
                actions
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 6)
        .onChange(of: fieldFocused) { _, focused in onTyping(focused) }
        .onDisappear { onTyping(false) }
    }

    // MARK: - The card

    var card: some View {
        VStack(spacing: 12) {
            if prompt.kind == .cue {
                Text(prompt.english)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .multilineTextAlignment(.center)
                Text(WriteFaceRules.cueLine(for: prompt))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text(sentence)
                    .font(.system(size: 22, design: .serif))
                    .multilineTextAlignment(.center)
                Text(prompt.english)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if prompt.trust == .ungeprueft {
                    Text(prompt.trust.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if revealed {
                revealedPart
            } else if usedHint {
                Text(prompt.hint)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundStyle(accent)
            } else {
                Text(WriteFaceRules.instruction(for: prompt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 150)
        // The shadow sits on the shape, never on content (SkipUI draws a shadowed view twice).
        .background(RoundedRectangle(cornerRadius: 16).fill(paper))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(accent.opacity(0.35), lineWidth: 1))
        // One node for the screen reader, worded without the answer until Aufdecken (the blank
        // would otherwise be read as underscores, the hint as a lone letter).
        .spokenAs(revealed ? revealedLabel : questionLabel)
    }

    var questionLabel: String {
        WriteFaceRules.questionLabel(for: prompt)
            + (usedHint ? " Starts with \(String(prompt.hint.dropLast()))." : "")
    }

    var revealedLabel: String {
        let line = verdictLine
        return "\(WriteFaceRules.revealedAnswer(for: prompt)). \(prompt.english). \(line.title). \(line.detail ?? "")"
    }

    /// The sentence with the gap, or once revealed with the answer in place, bold in the tint.
    var sentence: AttributedString {
        guard let gap = prompt.gap else { return AttributedString(prompt.cardGerman) }
        var out = AttributedString(gap.before)
        var word = AttributedString(revealed ? gap.answer : "_____")
        word.foregroundColor = accent
        word.inlinePresentationIntent = .stronglyEmphasized
        out += word
        out += AttributedString(gap.after)
        return out
    }

    var paper: Color {
        scheme == .dark ? Color(red: 0.18, green: 0.18, blue: 0.20) : Color(red: 0.98, green: 0.96, blue: 0.93)
    }

    // MARK: - After Aufdecken

    var revealedPart: some View {
        let line = verdictLine
        return VStack(spacing: 8) {
            if prompt.kind == .cue {
                Text(prompt.expected.display)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(accent)
                    .multilineTextAlignment(.center)
            } else if prompt.kind == .sentence {
                Text(prompt.cardGerman)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
            }
            if let result, !result.typed.isEmpty {
                Text("You wrote: \(result.typed)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Text(line.title)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(line.good ? accent : Color.primary)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
            if let detail = line.detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if showScores, let fitReadout {
                TutorScoreReadout(text: fitReadout)
            }
        }
    }

    var verdictLine: WriteVerdictLine {
        WriteFaceRules.verdictLine(prompt: prompt, result: result, usedHint: usedHint,
                                   assisted: outcome?.assisted == true, alsoFits: outcome?.alsoFits == true)
    }

    // MARK: - Writing

    var field: some View {
        VStack(spacing: 8) {
            // Plain: Material's own outline would draw a second box inside ours.
            TextField(WriteFaceRules.placeholder(for: prompt), text: $typed)
                .textFieldStyle(.plain)
                .font(.title3)
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($fieldFocused)
                .onSubmit { reveal() }
                .disabled(checkingFit)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(paper))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.45), lineWidth: 1))
            HStack(spacing: 6) {
                ForEach(WriteFaceRules.umlautKeys, id: \.self) { letter in
                    Button { typed.append(letter) } label: {
                        Text(letter)
                            .font(.body)
                            .fontWeight(.medium)
                            .frame(minWidth: 36, minHeight: 40)
                            .spokenAs("Type \(letter)")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    var actions: some View {
        HStack(spacing: 12) {
            if !usedHint, !checkingFit, !prompt.hint.isEmpty {
                Button { usedHint = true } label: {
                    Label("Tipp · Hint", decorativeSystemImage: "lightbulb")
                }
                .buttonStyle(.bordered)
            }
            if checkingFit {
                // The tutor scores the word (bounded by `DeckScorer.alsoFitsTimeout`).
                ProgressView()
                Text("Prüfe … · Checking")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Button { reveal() } label: {
                    Label("Aufdecken · Show", decorativeSystemImage: "eye")
                        .font(.headline)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .tint(accent)
    }

    // MARK: - Revealing

    func reveal() {
        guard !revealed, !checkingFit else { return }
        fieldFocused = false
        // Shared with iOS (`WriteFaceRules`), so both grade the same.
        let answer = WriteFaceRules.revealTyped(typed, prompt: prompt, usedHint: usedHint)
        result = answer.result
        // Passt auch: another word in a scored gap sentence goes to the tutor first. Only „not the
        // card's word“ is ever asked, so nothing right today can turn wrong (iOS's order).
        if let alsoFits, let checked = answer.result, !answer.outcome.countsAssisted,
           TutorScorer.alsoFitsWord(prompt: prompt, result: checked) != nil {
            checkingFit = true
            let asked = answer.outcome
            Task { @MainActor in
                let fit = await alsoFits(checked)
                fitReadout = fit?.readout
                checkingFit = false
                finishReveal(fit?.fits == true ? WriteFaceRules.alsoFits(asked) : asked)
            }
            return
        }
        finishReveal(answer.outcome)
    }

    func finishReveal(_ outcome: WriteFaceOutcome) {
        self.outcome = outcome
        withAnimation(.easeOut(duration: 0.2)) { revealed = true }
        onReveal(outcome)
    }
}
