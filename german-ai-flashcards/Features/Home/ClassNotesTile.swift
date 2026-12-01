//
//  ClassNotesTile.swift
//  german-ai-flashcards
//
//  The second wide card under the six category tiles, beneath Job prep. A German course the
//  learner takes elsewhere is, like a job search, a goal that borrows from every skill rather than
//  a seventh one, so it sits below the grid as a full-width row. Styled like `JobPrepTile`: same
//  emblem logic, same title face, same card surface. Shared with Android.
//

import SwiftUI

struct ClassNotesTile: View {
    static let title = "Deutschkurs"
    static let subtitle = "Class notes, handouts, homework"
    static let systemImage = "graduationcap.fill"
    /// Grundform's geometric mark: a ruled square, the Bauhaus set's nearest thing to a notebook page.
    static let glyph = "▤"
    /// Brown: the six category colors and Job prep's teal are taken, and brown reads as paper.
    static let tint: Color = .brown

    @Environment(\.appTheme) var theme

    var body: some View {
        HStack(spacing: 12) {
            emblem
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.title)
                    .themedLabel(.headline, size: 19)
                    .textCase(theme.uppercaseSectionHeaders ? .uppercase : nil)
                    .tracking(theme.uppercaseSectionHeaders ? 0.8 : 0)
                    .foregroundStyle(.primary)
                Text(Self.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .accessibilityHidden(true)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .padding(13)
        .themedCard()
        .contentShape(Rectangle())
    }

    /// Mirrors `ActivityCategoryTile.emblem`: the geometric mark on a solid block for Grundform,
    /// the SF Symbol on a tinted chip everywhere else.
    @ViewBuilder
    private var emblem: some View {
        if theme == .grundform {
            Text(Self.glyph)
                .font(.system(size: 22))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Self.tint)
        } else {
            Image(systemName: Self.systemImage)
                .accessibilityHidden(true)
                .font(.title3)
                .foregroundStyle(Self.tint)
                .frame(width: 40, height: 40)
                .background(Self.tint.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: theme.innerRadius(10), style: .continuous))
        }
    }
}

// Previews: ClassNotesTile+Platform.swift (iOS; they show the tile beside iOS-only ones).
