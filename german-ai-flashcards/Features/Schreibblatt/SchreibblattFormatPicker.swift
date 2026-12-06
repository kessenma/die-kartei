//
//  SchreibblattFormatPicker.swift
//  german-ai-flashcards
//
//  A sheet's shape, chosen with a picture of it: Hochformat, Querformat, Endlos or Einzeln; for an
//  endless sheet how the tables sit (a list, two to four across, or one long row), and for
//  Einzeln (one table at a time) whether the Vorlage sits above the table or beside it. The setup
//  screen uses it for a new sheet; a sheet's Format screen uses it to turn or rearrange one.
//  Shared with Android, which offers the two paper formats only (`offersScreenOnly`, per platform
//  in `SchreibblattFormatPicker+Platform.swift`): a phone has no sheet to write an endless one on.
//
//  The pictures are drawn from a real `SchreibblattLayout` of the same word count and passes, so
//  what is shown is what will be built, never a sketch that drifts from it.
//

import SwiftUI

struct SchreibblattFormatPicker: View {
    @Binding var format: SchreibblattFormat
    let wordCount: Int
    let repetitions: Int
    var accent: Color = SchreibblattTile.tint

    enum Kind: Hashable {
        case portrait, landscape, endless, single
    }

    private var kind: Binding<Kind> {
        Binding {
            if format.arrangement.isEndless { return .endless }
            if format.arrangement.isSingle { return .single }
            return format.orientation == .portrait ? .portrait : .landscape
        } set: { kind in
            switch kind {
            case .portrait: format = SchreibblattFormat(orientation: .portrait, arrangement: .pages)
            case .landscape: format = SchreibblattFormat(orientation: .landscape, arrangement: .pages)
            case .endless:
                if !format.arrangement.isEndless { format.arrangement = .list }
            case .single:
                if !format.arrangement.isSingle { format.arrangement = .single }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Format", selection: kind) {
                Label("Hochformat", decorativeSystemImage: "rectangle.portrait").tag(Kind.portrait)
                Label("Querformat", decorativeSystemImage: "rectangle").tag(Kind.landscape)
                // Sheets written on the screen only: none where nothing writes on one (Android).
                if Self.offersScreenOnly {
                    Label("Endlos", decorativeSystemImage: "infinity").tag(Kind.endless)
                    Label("Einzeln", decorativeSystemImage: "square.stack").tag(Kind.single)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if format.arrangement.isScreenOnly {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(format.arrangement.isSingle ? SchreibblattArrangement.singles
                                                            : SchreibblattArrangement.endless) { arrangement in
                            arrangementOption(arrangement)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }

            SchreibblattFormatPreview(layout: layout(for: format), accent: accent)
                .frame(height: 190)
                .frame(maxWidth: .infinity)
                .animation(.easeInOut(duration: 0.25), value: format)
                .accessibilityHidden(true)

            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func arrangementOption(_ arrangement: SchreibblattArrangement) -> some View {
        let chosen = format.arrangement == arrangement
        return Button {
            format.arrangement = arrangement
        } label: {
            VStack(spacing: 6) {
                SchreibblattFormatPreview(
                    layout: layout(for: SchreibblattFormat(orientation: format.orientation, arrangement: arrangement)),
                    accent: accent, compact: true)
                    .frame(width: 76, height: 50)
                Text(arrangement.title)
                    .font(.caption2.weight(chosen ? .semibold : .regular))
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(chosen ? accent.opacity(0.14) : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(chosen ? accent : Color.secondary.opacity(0.25), lineWidth: chosen ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(arrangement.title)
        .accessibilityAddTraits(chosen ? .isSelected : .noTraits)
    }

    private func layout(for format: SchreibblattFormat) -> SchreibblattLayout {
        let words = max(1, wordCount)
        let placeholders = (0..<words).map { _ in SchreibblattWord(german: "", english: "") }
        return SchreibblattLayout(words: placeholders, repetitions: repetitions, prefillEnglish: true,
                                  paper: format.paper(wordCount: words, repetitions: repetitions))
    }

    private var caption: String {
        let sheet = layout(for: format)
        let tables = sheet.tables.count
        if format.arrangement.isEndless {
            return "One endless sheet, \(tables) tables \(format.arrangement == .row ? "in a row" : "in a grid"). "
                + "Written on the iPad only: endless sheets are not printed or shared."  // android-copy-ok: not offered on Android
        }
        if format.arrangement.isSingle {
            let passes = sheet.writingTables.count
            return "One table at a time, \(passes == 1 ? "1 table" : "\(passes) tables"), the Vorlage "
                + (format.arrangement == .singleBeside ? "beside it" : "above it")
                + ". Weiter brings the next. Written on the iPad only: not printed or shared."  // android-copy-ok: not offered on Android
        }
        let pages = sheet.pageCount == 1 ? "1 page" : "\(sheet.pageCount) pages"
        return format.orientation == .portrait
            ? "\(pages), the tables one under another."
            : "\(pages) on their side, the tables two by two."
    }
}

/// A sheet in miniature: the first page, or the whole endless sheet, with its tables. The Vorlage
/// is filled in, the writing tables are outlines.
struct SchreibblattFormatPreview: View {
    let layout: SchreibblattLayout
    var accent: Color = SchreibblattTile.tint
    var compact = false

    var body: some View {
        Canvas { context, size in
            // The sheet as plain numbers (`SchreibblattLayout.preview`): Android's SwiftUI has
            // CG types of its own beside Foundation's.
            let sheet = layout.preview
            guard sheet.width > 0, sheet.height > 0 else { return }
            let pageWidth = CGFloat(sheet.width), pageHeight = CGFloat(sheet.height)
            let inset: CGFloat = compact ? 2 : 8
            let scale = min((size.width - inset * 2) / pageWidth, (size.height - inset * 2) / pageHeight)
            let originX = (size.width - pageWidth * scale) / 2
            let originY = (size.height - pageHeight * scale) / 2
            func place(_ box: SchreibblattLayout.PreviewBox) -> CGRect {
                CGRect(x: originX + CGFloat(box.x) * scale, y: originY + CGFloat(box.y) * scale,
                       width: CGFloat(box.width) * scale, height: CGFloat(box.height) * scale)
            }

            let paper = Path(roundedRect: CGRect(x: originX, y: originY, width: pageWidth * scale,
                                                 height: pageHeight * scale),
                             cornerRadius: compact ? 2 : 4)
            context.fill(paper, with: .color(.white))
            context.stroke(paper, with: .color(.black.opacity(0.18)), lineWidth: 1)

            for table in sheet.tables {
                let frame = place(table)
                let box = Path(roundedRect: frame, cornerRadius: 1)
                if table.isVorlage {
                    context.fill(box, with: .color(accent.opacity(0.28)))
                }
                context.stroke(box, with: .color(accent.opacity(0.75)), lineWidth: compact ? 0.75 : 1)
                if !compact {
                    var divider = Path()
                    let x = originX + CGFloat(table.dividerX) * scale
                    divider.move(to: CGPoint(x: x, y: frame.minY))
                    divider.addLine(to: CGPoint(x: x, y: frame.maxY))
                    context.stroke(divider, with: .color(accent.opacity(0.4)), lineWidth: 0.75)
                }
            }
        }
        .shadow(color: .black.opacity(compact ? 0.05 : 0.1), radius: compact ? 1 : 4, y: 1)
    }
}

// MARK: - A sheet's format

/// A sheet's format, chosen with a picture of it. A blank sheet changes in place; a written one is
/// told it gets a blank copy instead (the screen asks once more before making it).
struct SchreibblattFormatSheet: View {
    let current: SchreibblattFormat
    let wordCount: Int
    let repetitions: Int
    let isBlank: Bool
    let onApply: (SchreibblattFormat) -> Void

    @Environment(\.dismiss) var dismiss
    @State var format: SchreibblattFormat

    init(current: SchreibblattFormat, wordCount: Int, repetitions: Int, isBlank: Bool,
         onApply: @escaping (SchreibblattFormat) -> Void) {
        self.current = current
        self.wordCount = wordCount
        self.repetitions = repetitions
        self.isBlank = isBlank
        self.onApply = onApply
        _format = State(initialValue: current)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    SchreibblattFormatPicker(format: $format, wordCount: wordCount, repetitions: repetitions)
                        .padding(.vertical, 4)
                } footer: {
                    Text(isBlank
                         ? "Nothing is written yet, so the sheet changes in place."
                         : "Your writing stays on this sheet. A new format starts a blank copy with the same words.")
                }
                .themedListRow()
            }
            .themedListScreen()
            .navigationTitle("Format")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Übernehmen") {
                        dismiss()
                        // After the sheet is down, so a confirmation can show over the screen.
                        DispatchQueue.main.async { onApply(format) }
                    }
                    .disabled(format == current)
                }
            }
        }
        .presentationDetents([.large])
    }
}
