//
//  TutorScoreReadout.swift
//  german-ai-flashcards
//
//  The tutor as a scorer (docs/ON_DEVICE_AI.md ▸ 1): its raw numbers under a verdict or a gap,
//  shown with Settings ▸ Developer ▸ „Scorer: show the numbers“. Linked into the Android app
//  (DieKarteiAndroid/shared_views.txt).
//

import SwiftUI

/// The scorer's raw numbers under a verdict or a gap (Settings ▸ Developer ▸ show the numbers).
struct TutorScoreReadout: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2.monospaced())
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.yellow.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
            .accessibilityLabel("Scorer numbers: \(text)")
    }
}
