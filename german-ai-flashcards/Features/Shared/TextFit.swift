//
//  TextFit.swift
//  german-ai-flashcards
//
//  Shared with the Android app (DieKarteiAndroid/shared_views.txt). Fits for very big text
//  (UI_POLISH.md Phase 5, "Truncation and wraps"): words wrap whole, never inside the word.
//
//  - `TextFit.isBig`: iOS's accessibility text sizes, Android's font size at 150 % and up.
//  - `WholeWordsText`: a title whose longest word always fits on a line (iOS steps the size down).
//  - `RowOrStack`: a row's icon beside its text, or above it at big text, so the text gets the
//    row's whole width.
//  - `.segmentedOrMenuPicker()`: a segmented picker that becomes a menu on Android at big text.
//

import SwiftUI

/// Whether the text is at the sizes where rows stack (iOS `dynamicTypeSize.isAccessibilitySize`;
/// Android has no dynamic type size, so the system font scale, `BigText`).
enum TextFit {
    static func isBig(_ size: DynamicTypeSize) -> Bool {
        #if os(Android)
        BigText.isOn
        #else
        size.isAccessibilitySize
        #endif
    }
}

/// Text that wraps only between words. At iOS's accessibility sizes one German compound
/// ("Aufbauwortschatz", "Gamification") can be wider than the whole row, and SwiftUI then breaks
/// it inside the word. This steps the text size down until its widest word fits on a line, and as
/// a last resort sets it on one line, scaled to fit. Android's biggest font scale (200 %) stays
/// well inside a row's width, so it is a plain `Text` there.
struct WholeWordsText: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        #if os(Android)
        Text(text)
        #else
        ViewThatFits(in: .horizontal) {
            wrapped
            wrapped.dynamicTypeSize(...DynamicTypeSize.accessibility3)
            wrapped.dynamicTypeSize(...DynamicTypeSize.accessibility1)
            wrapped.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            wrapped.dynamicTypeSize(...DynamicTypeSize.large)
        }
        #endif
    }

    #if !os(Android)
    var words: [String] {
        let parts = text.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
        return parts.isEmpty ? [text] : parts
    }

    /// The text, wrapping as usual, whose ideal width is its widest word's.
    var wrapped: some View {
        WidestWordLayout {
            ForEach(Array(words.enumerated()), id: \.offset) { _, word in
                Text(word).lineLimit(1).fixedSize().hidden()
            }
            Text(text)
        }
    }
    #endif
}

#if !os(Android)
/// Lays out its last child (the text) normally, but reports the widest of the other children (one
/// hidden copy per word) as its ideal width, which is what `ViewThatFits` compares with the room
/// there is. So a text whose words each fit is chosen, and wraps between them.
struct WidestWordLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.last else { return .zero }
        guard let width = proposal.width else {
            let widest = subviews.dropLast().map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
            let height = text.sizeThatFits(ProposedViewSize(width: widest, height: nil)).height
            return CGSize(width: widest, height: height)
        }
        return text.sizeThatFits(ProposedViewSize(width: width, height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.last else { return }
        for word in subviews.dropLast() {
            word.place(at: bounds.origin, proposal: .zero)
        }
        text.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}
#endif

/// A row's leading icon, its words and its trailing marks side by side (an `HStack`), or, at big
/// text (`TextFit.isBig`), the icon and the trailing marks on one line with the words under them
/// at the row's whole width, so long German words stay whole instead of wrapping a few letters at
/// a time in a narrow column.
struct RowOrStack<Leading: View, Content: View, Trailing: View>: View {
    var spacing: CGFloat = 12
    /// A spacer between the words and the trailing marks side by side (off when the words
    /// already fill the row, as a progress bar does).
    var fillsGap = true
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let content: () -> Content
    @ViewBuilder let trailing: () -> Trailing
    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    init(spacing: CGFloat = 12, fillsGap: Bool = true,
         @ViewBuilder leading: @escaping () -> Leading,
         @ViewBuilder content: @escaping () -> Content,
         @ViewBuilder trailing: @escaping () -> Trailing) {
        self.spacing = spacing
        self.fillsGap = fillsGap
        self.leading = leading
        self.content = content
        self.trailing = trailing
    }

    var body: some View {
        if TextFit.isBig(dynamicTypeSize) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: spacing) {
                    leading()
                    Spacer(minLength: 8)
                    trailing()
                }
                content()
            }
        } else {
            HStack(spacing: spacing) {
                leading()
                content()
                if fillsGap { Spacer(minLength: 8) }
                trailing()
            }
        }
    }
}

extension View {
    /// `.pickerStyle(.segmented)`, except on Android at big text (font size 150 % and up), where
    /// Material's segments break their labels inside the word ("Wee k", "Deck s"): a menu picker
    /// there, the selected value with a ▾. iOS caps a segmented control's text size, so it stays.
    @ViewBuilder
    func segmentedOrMenuPicker() -> some View {
        #if os(Android)
        if BigText.isOn {
            pickerStyle(.menu)
        } else {
            pickerStyle(.segmented)
        }
        #else
        pickerStyle(.segmented)
        #endif
    }
}
