//
//  HandsFreeBar.swift
//  german-ai-flashcards
//
//  Above the mic in a chat with hands-free turns on (docs/SPRECHSPIELE.md ▸ B): what the loop is
//  doing („listening, a pause sends it“, „the mic opens when the tutor is done“) and the way out,
//  Pause (Go on after it). Shared with the Android app (linked into SharedViews).
//

import SwiftUI

struct HandsFreeBar: View {
    let caption: String
    let paused: Bool
    let listening: Bool
    var tint: Color = .accentColor
    let onPause: () -> Void
    let onResume: () -> Void

    var symbol: String {
        if paused { return "pause.circle.fill" }
        return listening ? "waveform" : "ear"
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(caption)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer(minLength: 4)
            Button(paused ? "Go on" : "Pause") {
                if paused { onResume() } else { onPause() }
            }
            .font(.footnote.weight(.semibold))
            .buttonStyle(.bordered)
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 4)
        .background(tint.opacity(0.10), in: Capsule())
        .padding(.horizontal, 24)
    }
}
