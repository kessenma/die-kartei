//
//  FilterPill.swift
//  german-ai-flashcards
//
//  The shared pill used by every filter strip in the app. Extracted from `StoryListFilterBar`, the
//  first screen to grow one, when the placement review needed the same control — the strips differ
//  (each speaks its own screen's vocabulary), but the pill itself is a general control and shouldn't
//  be re-typed per screen.
//

import SwiftUI

/// One filter pill: tinted when off, filled when on, with an ✕ that reads as "tap to clear".
struct FilterPill: View {
    let label: String
    var systemImage: String?
    let tint: Color
    let isOn: Bool
    /// The ✕ on a selected pill reads as "tap to clear" — right for single-choice filters, wrong
    /// for a multi-select strip where tapping just toggles. Off there; the fill alone says selected.
    var showsClearGlyph: Bool = true
    let action: () -> Void

    // Not private: this file is also built into the Android app, and Skip can\'t bridge private view state.

    @Environment(\.appTheme) var appTheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                // The icons are decoration: the label says what the pill is and `.isSelected` says
                // it's on. (Android's screen reader would otherwise read the symbols' file names.)
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(label)
                if isOn && showsClearGlyph {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.bold))
                        .accessibilityHidden(true)
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(isOn ? .white : tint)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(isOn ? tint : tint.opacity(0.12), in: appTheme.pillShape)
        }
        .buttonStyle(.plain)
        // `union`, not an `[.isButton, .isSelected]` literal: on Android, SkipFuseUI's
        // AccessibilityTraits builds a literal through an `init()` that is itself `[]`, which
        // recurses until the stack overflows. Same traits on iOS.
        .accessibilityAddTraits(isOn ? .isButton.union(.isSelected) : .isButton)
    }
}
