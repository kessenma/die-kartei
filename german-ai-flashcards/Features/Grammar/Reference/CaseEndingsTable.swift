//
//  CaseEndingsTable.swift
//  german-ai-flashcards
//
//  The case-endings table and the chips around it (`CaseLabel`, `GenderTag`), moved out of
//  CaseEndingsView.swift so the Android app can compile them (DieKarteiAndroid/shared_views.txt).
//

import SwiftUI

/// A word with its ending in the gender color and bold, e.g. de**r**, mein**em**.
func ending(_ stem: String, _ ending: String, _ gender: Gender) -> AttributedString {
    var tail = AttributedString(ending)
    tail.foregroundColor = gender.color
    tail.inlinePresentationIntent = .stronglyEmphasized
    return AttributedString(stem) + tail
}

func plain(_ s: String) -> AttributedString { AttributedString(s) }

/// The code word with each letter in its column's gender color.
func codeText(_ kasus: GrammarCase) -> Text {
    var out = AttributedString()
    for (letter, gender) in zip(kasus.code, Gender.allCases) {
        var run = AttributedString(String(letter))
        run.foregroundColor = gender.color
        out += run
    }
    return Text(out)
}

// MARK: - Case label

/// A case's symbol and name in its color: the chip every case lesson uses.
struct CaseLabel: View {
    let kasus: GrammarCase
    var style: Style = .short

    enum Style { case short, name }

    var body: some View {
        Label(style == .short ? kasus.short : kasus.name, decorativeSystemImage: kasus.symbol)
            .foregroundStyle(kasus.color)
    }
}

// MARK: - Gender tag

/// A noun's gender as a teacher's table writes it (m, f, n, pl) on its gender color. Stands in
/// for the article wherever „der Hund“ would give the answer away.
struct GenderTag: View {
    let gender: Gender

    @Environment(\.appTheme) var appTheme

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: gender.symbol)
                .accessibilityHidden(true)
                .font(.caption2)
            Text(gender.columnLabel)
                .font(.caption.weight(.bold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(gender.color, in: RoundedRectangle(cornerRadius: appTheme.innerRadius(6), style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(gender.genderName)
    }
}

// MARK: - The table

/// The endings table on its own, so the reference screen and the quick lesson share one layout.
/// With `highlight`, the other rows fade back so one case stands out.
///
/// `compact` is Endungen's version inside the story player's tray: smaller type, no code word and
/// no noun-ending line, and each form split where Endungen splits it (d·**em**, ein·**em**), so
/// the table reads like the ending buttons under it. `highlightCell` (Lernhilfe) rings one cell,
/// the gap's case row × gender column, and lets the rest step back.
struct CaseEndingsTable: View {
    /// How the table is read: the forms, each with its plain-English job (the / acts on / to /
    /// of, with the Mandarin particles as an overlay), or as four chantable beats.
    enum Lens: String, CaseIterable, Identifiable {
        case plain, particle, rhythm
        var id: String { rawValue }
        var label: String {
            switch self {
            case .plain:    BilingualLabel.text("Formen · Forms")
            case .particle: BilingualLabel.text("Sinn · Meaning")
            case .rhythm:   BilingualLabel.text("Takt · Rhythm")
            }
        }
    }

    var cases: [GrammarCase] = GrammarCase.allCases
    var highlight: GrammarCase?
    var lens: Lens = .plain
    /// With the meaning lens: 把 bǎ (acts on), 给 gěi (to), 的 de (of) next to the English, for a
    /// learner who reads Mandarin. Never the default.
    var chineseOverlay = false
    /// The rhythm lens taps a beat per form when a row is tapped.
    @State var beat = 0
    var highlightCell: KasusTableCell? = nil
    var compact = false
    /// The pinned reference shows whole definite articles, without extra ending rows.
    var articlesOnly = false
    /// The reference table's 3D pick: the ringed cell, nothing dimmed.
    var selectedCell: KasusTableCell? = nil
    /// Set, every full cell is a button (the reference table builds the tapped form in 3D).
    var onSelectCell: ((KasusTableCell) -> Void)? = nil

    @Environment(\.appTheme) var appTheme

    var body: some View {
        if lens == .rhythm, !compact, !articlesOnly {
            rhythmRows
        } else {
            grid
        }
    }

    /// The job each case does, in a word: what the meaning lens writes under a form.
    static func particle(_ kasus: GrammarCase, chinese: Bool) -> String {
        switch kasus {
        case .nominativ: chinese ? "the one · —" : "the one"
        case .akkusativ: chinese ? "acts on · 把 bǎ" : "acts on"
        case .dativ:     chinese ? "to / for · 给 gěi" : "to / for"
        case .genitiv:   chinese ? "of · 的 de" : "of"
        }
    }

    /// The four chantable beats, one row per case, each tap a beat on the haptics. The headline
    /// is honest: three of the four Akkusativ forms are the Nominativ's.
    private var rhythmRows: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(kasusRich: "**Nur der zuckt · Only der flinches:** three of four {akk:Akkusativ} forms are the {nom:Nominativ}'s. Tap a row and say it to its beat.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(cases) { kasus in
                Button {
                    beat += Gender.allCases.count
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(kasus.short)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(kasus.color)
                            codeText(kasus)
                                .font(.headline.weight(.heavy))
                        }
                        .frame(width: 62, alignment: .leading)
                        ForEach(Gender.allCases) { gender in
                            Text(kasus.article(gender))
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(gender.color)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(kasus.name): " + Gender.allCases.map { kasus.article($0) }.joined(separator: ", "))
                .accessibilityHint("Taps the four beats")
            }
        }
        .sensoryFeedback(.lightTap, trigger: beat)
    }

    private var grid: some View {
        Grid(alignment: .center, horizontalSpacing: compact ? 4 : 6, verticalSpacing: compact ? 3 : 14) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(Gender.allCases) { gender in
                    HStack(spacing: 3) {
                        Image(systemName: gender.symbol)
                            .accessibilityHidden(true)
                            .font(.caption2)
                        Text(gender.columnLabel)
                            .font(compact ? .caption.weight(.bold) : .subheadline.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: compact ? 20 : 26)
                    .background(gender.color, in: RoundedRectangle(cornerRadius: appTheme.innerRadius(6), style: .continuous))
                    .opacity(highlightCell == nil || highlightCell?.genus == gender ? 1 : 0.45)
                    .accessibilityLabel(gender.genderName)
                }
            }
            ForEach(cases) { kasus in
                GridRow {
                    VStack(alignment: .leading, spacing: 2) {
                        // Not `CaseLabel`: inside a List a Label takes the row's wide icon slot,
                        // and „Nom“ truncated to „N…“ in this 62-point column. At the largest
                        // text sizes the icon goes first, then the word shrinks, so it never
                        // breaks into one letter per line.
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 3) {
                                Image(systemName: kasus.symbol)
                                    .accessibilityHidden(true)
                                Text(kasus.short)
                            }
                            Text(kasus.short)
                            Text(kasus.short)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(kasus.color)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(kasus.name)
                        if !compact {
                            codeText(kasus)
                                .font(.title3.weight(.heavy))
                        }
                    }
                    .frame(width: compact ? 50 : 62, alignment: .leading)
                    .opacity(highlightCell == nil || highlightCell?.kasus == kasus ? 1 : 0.45)
                    ForEach(Gender.allCases) { gender in
                        if articlesOnly {
                            Text(kasus.article(gender))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(gender.color)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 3)
                                .accessibilityLabel("\(kasus.name), \(gender.genderName): \(kasus.article(gender))")
                        } else if compact {
                            compactCell(kasus, gender)
                        } else if let onSelectCell {
                            // Borderless: a List row holding many buttons hands each its own tap.
                            Button {
                                onSelectCell(KasusTableCell(kasus: kasus, genus: gender))
                            } label: {
                                selectable(cell(kasus, gender), kasus: kasus, gender: gender)
                            }
                            .buttonStyle(.borderless)
                            .tint(.primary)
                        } else {
                            cell(kasus, gender)
                        }
                    }
                }
                .opacity(highlight == nil || highlight == kasus ? 1 : 0.3)
            }
        }
    }

    private func cell(_ kasus: GrammarCase, _ gender: Gender) -> some View {
        let article = kasus.article(gender)
        let einEnding = kasus.einEnding(gender)
        let nounEnding: String? = switch (kasus, gender) {
        case (.dativ, .plural):                 "+ n"
        case (.genitiv, .der), (.genitiv, .das): "+ s"
        default:                                nil
        }
        return VStack(spacing: 3) {
            Text(ending(String(article.dropLast()), String(article.suffix(1)), gender))
                .font(.subheadline)
            Text(ending(gender == .plural ? "mein" : "(m)ein", einEnding, gender))
                .font(.caption)
                .foregroundStyle(.secondary)
            if let nounEnding {
                Text(nounEnding)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(gender.color)
            }
            if lens == .particle {
                Text(Self.particle(kasus, chinese: chineseOverlay))
                    .font(.caption2)
                    .foregroundStyle(kasus.color)
                    .minimumScaleFactor(0.6)
            }
        }
        .frame(maxWidth: .infinity)
        .minimumScaleFactor(0.8)
        .lineLimit(1)
    }

    /// The tapped cell, ringed and washed in its case color like Endungen's highlighted one.
    private func selectable(_ content: some View, kasus: GrammarCase, gender: Gender) -> some View {
        let isSelected = selectedCell == KasusTableCell(kasus: kasus, genus: gender)
        let shape = RoundedRectangle(cornerRadius: appTheme.innerRadius(6), style: .continuous)
        return content
            .padding(.vertical, 3)
            .background(isSelected ? kasus.color.opacity(0.16) : .clear, in: shape)
            .overlay {
                if isSelected { shape.strokeBorder(kasus.color, lineWidth: 2) }
            }
            .contentShape(shape)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? .isSelected : .noTraits)
            .accessibilityHint("Builds this form in 3D")
    }

    /// d·**em** over ein·**em**; the plural, which has no ein, shows (k)ein·**e**. No ending
    /// reads ein**–**, like Endungen's „–“ button. The highlighted cell is ringed and washed in
    /// its case color with its ending bold.
    private func compactCell(_ kasus: GrammarCase, _ gender: Gender) -> some View {
        let article = kasus.article(gender)
        let einEnding = kasus.einEnding(gender)
        let isLit = highlightCell == KasusTableCell(kasus: kasus, genus: gender)
        let dimmed = highlightCell != nil && !isLit
        let shape = RoundedRectangle(cornerRadius: appTheme.innerRadius(6), style: .continuous)
        return VStack(spacing: 1) {
            Text(ending("d", String(article.dropFirst()), gender))
                .font(.footnote)
            Text(ending(gender == .plural ? "(k)ein" : "ein", einEnding.isEmpty ? "–" : einEnding, gender))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity)
        .background(isLit ? kasus.color.opacity(0.16) : .clear, in: shape)
        .overlay {
            if isLit { shape.strokeBorder(kasus.color, lineWidth: 2) }
        }
        .opacity(dimmed ? 0.4 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isLit ? .isSelected : .noTraits)
    }
}
