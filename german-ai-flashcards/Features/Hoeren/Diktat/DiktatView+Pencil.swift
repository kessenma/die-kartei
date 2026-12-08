//
//  DiktatView+Pencil.swift
//  german-ai-flashcards
//
//  The iPad's writing area for the shared `DiktatView` (docs/HOEREN.md ▸ Diktat ▸ Writing on the
//  iPad): a panel over the drill that the learner moves by its bar and resizes by its corner,
//  kept for every round (`DiktatPadFrame`, `DiktatPrefs.padKey`). Inside, by the options:
//
//  - Schreiben und verblassen (`DiktatInk.fade`, the default): a text view the Pencil writes into
//    with Scribble; the writing turns into text and the app checks it as typing.
//  - Tinte bleibt (`.stays`): the shared Pencil pad (`PencilPadCanvas` on a `PencilBoard`, the
//    Schreibblatt's paper). Nothing reads ink (docs/WRITING_RECALL.md invariant 4): Aufdecken shows
//    the sentence and the learner marks the words they missed.
//
//  Each of the two writing areas (the answer, then the second try) has its own undo stack: the
//  pads' canvases each keep their own (`PencilCanvasView`), and the text view overrides
//  `undoManager` (`DiktatTextView`). A shared stack let Undo in the second try take back the first
//  answer's writing too.
//
//  iOS and the Mac (where `DiktatDevice.pencilAvailable` is false, so none of it shows). Android's
//  `DiktatView+Platform.swift` gives the same names empty bodies.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

extension DiktatView {
    /// Whether the panel is up: before the answer is checked, and for an open second try.
    var pencilPanelShowing: Bool { usesPencil && (result == nil || secondTryOpen) }

    /// Room in the scroll so nothing has to sit under the panel: below the content when the panel
    /// is in the lower half, above it otherwise.
    func pencilInsets(in size: CGSize) -> (top: Double, bottom: Double) {
        guard pencilPanelShowing, size.width > 0, size.height > 0 else { return (0, 0) }
        let r = DiktatPadFrame(raw: padRaw).rect(in: (Double(size.width), Double(size.height)))
        if r.y + r.height / 2 > Double(size.height) / 2 {
            return (0, max(0, Double(size.height) - r.y))
        }
        return (r.y + r.height, 0)
    }

    func lockFirstPad() {
        pads.first.isLocked = true
    }

    @ViewBuilder
    func pencilPanel(_ sentence: DiktatSentence, in size: CGSize) -> some View {
        if size.width > 0, size.height > 0 {
            let second = result != nil
            DiktatPencilPanel(title: second ? String.bi("Nochmal schreiben · Write it again")
                                            : (inkChecking ? String.bi("Deine Schrift · Your writing") : String.bi("Schreib, was du hörst · Write what you hear")),
                              answer: second ? sentence.text : nil,
                              frameRaw: $padRaw, container: size) {
                if inkStays {
                    DiktatInkPad(board: second ? pads.second : pads.first, ink: second ? nil : debugInk(sentence))
                        .id(second ? "second-\(pads.id)" : "first-\(pads.id)")
                } else {
                    DiktatScribbleField(text: second ? $secondTyped : $typed,
                                        placeholder: second ? "Write it once more with the Pencil"
                                                            : (isWords ? "Write the word with the Pencil" : "Write the sentence with the Pencil"),
                                        fontSize: 30)
                        .id(second ? "second-\(pads.id)" : "first-\(pads.id)")
                }
            } footer: {
                pencilFooter(sentence, second: second)
            }
        }
    }

    /// Simulator screenshots (`debugStage` "ink"): the sentence as glyph-outline strokes, since the
    /// simulator can't be written on.
    private func debugInk(_ sentence: DiktatSentence) -> Data? {
        #if DEBUG && canImport(PencilKit) && os(iOS)
        guard debugStage == "ink" else { return nil }
        return InkProbeDebugInk.drawing(sentence.text, size: 34, origin: CGPoint(x: 20, y: 60)).dataRepresentation()
        #else
        return nil
        #endif
    }

    @ViewBuilder
    private func pencilFooter(_ sentence: DiktatSentence, second: Bool) -> some View {
        HStack(spacing: 10) {
            if inkChecking {
                Text("Mark the words you missed above, then Fertig.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            } else if inkStays {
                let board = second ? pads.second : pads.first
                Button {
                    board.undo()
                } label: {
                    Label("Rückgängig", systemImage: "arrow.uturn.backward")
                }
                .disabled(!board.canUndo)
                Button {
                    board.clear()
                } label: {
                    Label("Löschen", systemImage: "trash")
                }
                .disabled(board.strokeCount == 0)
                Spacer(minLength: 0)
                if second {
                    Button {
                        board.isLocked = true
                        finishSecondInk()
                    } label: {
                        BiText("Fertig · Done").font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(board.strokeCount == 0)
                } else {
                    Button {
                        beginInkCheck()
                    } label: {
                        BiText("Aufdecken · Show").font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(player.plays == 0)
                }
            } else {
                letterStrip { letter in
                    if second { secondTyped.append(letter) } else { typed.append(letter) }
                }
                .controlSize(.small)
                Spacer(minLength: 0)
                if second {
                    Button {
                        checkSecond(sentence)
                    } label: {
                        BiText("Vergleichen · Compare").font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(secondTyped.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } else {
                    Button {
                        check(sentence)
                    } label: {
                        BiText("Prüfen · Check").font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || player.plays == 0)
                }
            }
        }
        .labelStyle(.iconOnly)
        .tint(HoerenTile.tint)
    }
}

// MARK: - The panel

/// A card over the drill: a bar to move it by (with its title, and the answer for the second
/// try), the writing area, a row of buttons, and a corner to resize it by. The frame is stored as
/// fractions of the drill (`DiktatPadFrame`) when a drag ends.
struct DiktatPencilPanel<Content: View, Footer: View>: View {
    let title: String
    /// The sentence to copy, shown on the bar for the second try.
    let answer: String?
    @Binding var frameRaw: String
    let container: CGSize
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer

    @State private var move = CGSize.zero
    @State private var grow = CGSize.zero

    private var space: (width: Double, height: Double) { (Double(container.width), Double(container.height)) }

    /// The writing area's ground: the system's page colour, white in light mode.
    static var paper: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemBackground)
        #else
        Color(nsColor: .textBackgroundColor)
        #endif
    }

    var body: some View {
        let stored = DiktatPadFrame(raw: frameRaw)
        let live = stored.moved(dx: Double(move.width), dy: Double(move.height), in: space)
            .resized(dx: Double(grow.width), dy: Double(grow.height), in: space)
        let r = live.rect(in: space)
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        VStack(spacing: 0) {
            bar(stored)
            Divider()
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Self.paper)
                .clipped()
            Divider()
            footer()
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
        }
        .frame(width: CGFloat(r.width), height: CGFloat(r.height))
        .background(shape.fill(ThemeSystemColor.materialCard).shadow(color: .black.opacity(0.18), radius: 14, y: 4))
        .clipShape(shape)
        .overlay(shape.strokeBorder(HoerenTile.tint.opacity(0.35)))
        .overlay(alignment: .bottomTrailing) { grip(stored) }
        .position(x: CGFloat(r.x + r.width / 2), y: CGFloat(r.y + r.height / 2))
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Make the writing area bigger") {
            frameRaw = stored.resized(dx: 80, dy: 60, in: space).raw
        }
        .accessibilityAction(named: "Make the writing area smaller") {
            frameRaw = stored.resized(dx: -80, dy: -60, in: space).raw
        }
        .accessibilityAction(named: "Put the writing area back") {
            frameRaw = DiktatPadFrame.standard.raw
        }
    }

    private func bar(_ stored: DiktatPadFrame) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Capsule()
                    .fill(Color.secondary.opacity(0.5))
                    .frame(width: 36, height: 5)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            if let answer {
                Text(answer)
                    .font(.title3)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("The answer: \(answer)")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HoerenTile.tint.opacity(0.08))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 3, coordinateSpace: .global)
                .onChanged { move = $0.translation }
                .onEnded { value in
                    frameRaw = stored.moved(dx: Double(value.translation.width), dy: Double(value.translation.height), in: space).raw
                    move = .zero
                }
        )
        .accessibilityHint("Drag to move the writing area")
    }

    private func grip(_ stored: DiktatPadFrame) -> some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(HoerenTile.tint)
            .frame(width: 30, height: 30)
            .background(Circle().fill(ThemeSystemColor.materialCard))
            .overlay(Circle().strokeBorder(HoerenTile.tint.opacity(0.4)))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            // Just outside the corner, clear of the footer's buttons.
            .offset(x: 16, y: 16)
            .gesture(
                DragGesture(minimumDistance: 2, coordinateSpace: .global)
                    .onChanged { grow = $0.translation }
                    .onEnded { value in
                        frameRaw = stored.resized(dx: Double(value.translation.width), dy: Double(value.translation.height), in: space).raw
                        grow = .zero
                    }
            )
            .accessibilityLabel("Resize the writing area")
    }
}

// MARK: - Ink that stays

/// The shared Pencil pad on the Schreibblatt's paper, as big as the panel lets it be.
struct DiktatInkPad: View {
    let board: PencilBoard
    /// Ink to start with (simulator screenshots only).
    var ink: Data? = nil
    @AppStorage("schreibblatt.paper") var paper: SchreibblattPaperStyle = .white

    var body: some View {
        GeometryReader { geo in
            // Paper in 40-point steps, so a resize lays the ink on a new sheet once, not per frame.
            let w = max(320, (geo.size.width / 40).rounded(.up) * 40)
            let h = max(120, (geo.size.height / 40).rounded(.up) * 40)
            PencilPadCanvas(ink: ink, size: CGSize(width: w, height: h), style: paper, lines: true, fit: .width,
                            board: board) { _ in }
                .accessibilityLabel(board.isLocked ? "Your writing" : "Writing pad. Write the answer with the Apple Pencil.")
        }
        .onChange(of: paper, initial: true) { board.darkPaper = paper.isDark }
    }
}

// MARK: - Schreiben und verblassen

#if canImport(UIKit)
/// A text view with its own undo stack: Undo (the Scribble palette's, a keyboard's ⌘Z, three
/// fingers) takes back only what was written here, not another field's writing.
final class DiktatTextView: UITextView {
    private let ownUndo = UndoManager()
    override var undoManager: UndoManager? { ownUndo }
}

/// The field the Pencil writes into with Scribble (and a finger can type into): large, no
/// autocorrect or auto-capitals, which would fix the learner's spelling.
struct DiktatScribbleField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    var fontSize: CGFloat = 30

    final class Coordinator: NSObject, UITextViewDelegate {
        var text: Binding<String>
        weak var placeholderLabel: UILabel?

        init(text: Binding<String>) { self.text = text }

        func textViewDidChange(_ textView: UITextView) {
            text.wrappedValue = textView.text
            placeholderLabel?.isHidden = !textView.text.isEmpty
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeUIView(context: Context) -> DiktatTextView {
        let view = DiktatTextView()
        view.font = UIFont.systemFont(ofSize: fontSize)
        view.adjustsFontForContentSizeCategory = true
        view.autocorrectionType = .no
        view.autocapitalizationType = .none
        view.spellCheckingType = .no
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.smartInsertDeleteType = .no
        view.inlinePredictionType = .no
        view.backgroundColor = .clear
        view.textContainerInset = UIEdgeInsets(top: 14, left: 12, bottom: 14, right: 12)
        view.delegate = context.coordinator
        view.text = text
        view.accessibilityLabel = placeholder

        let label = UILabel()
        label.text = placeholder
        label.font = UIFont.systemFont(ofSize: fontSize * 0.7)
        label.textColor = .placeholderText
        label.translatesAutoresizingMaskIntoConstraints = false
        label.isHidden = !text.isEmpty
        label.isAccessibilityElement = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.frameLayoutGuide.leadingAnchor, constant: 17),
            label.topAnchor.constraint(equalTo: view.frameLayoutGuide.topAnchor, constant: 18),
            label.trailingAnchor.constraint(lessThanOrEqualTo: view.frameLayoutGuide.trailingAnchor, constant: -12),
        ])
        context.coordinator.placeholderLabel = label
        return view
    }

    func updateUIView(_ view: DiktatTextView, context: Context) {
        context.coordinator.text = $text
        if view.text != text {
            view.text = text
            context.coordinator.placeholderLabel?.isHidden = !text.isEmpty
        }
    }
}
#else
/// The Mac has no Pencil: a plain field (never shown, `DiktatDevice.pencilAvailable` is false).
struct DiktatScribbleField: View {
    @Binding var text: String
    let placeholder: String
    var fontSize: CGFloat = 30

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .font(.system(size: fontSize))
            .padding(12)
    }
}
#endif
