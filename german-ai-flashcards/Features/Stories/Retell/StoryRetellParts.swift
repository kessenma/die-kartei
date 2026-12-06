//
//  StoryRetellParts.swift
//  german-ai-flashcards
//
//  Nacherzählen's pieces: the word cues for a story without pictures, and one checked sentence
//  (✓, the fix as a word diff with its short why, or "prüfen" when the tutor wasn't sure). The
//  pictures as numbered cues are `StoryRetellPictureStrip` (iOS: StoryRetellPictureStrip.swift).
//
//  Shared with Android (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).
//

import SwiftUI

/// A story without pictures: the glossary's words in the order the story uses them.
struct StoryRetellWordCues: View {
    let words: [String]

    var body: some View {
        WrapLayout(spacing: 6) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                Text("\(index + 1) · \(word)")
                    .font(.callout)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.tint.opacity(0.12), in: Capsule())
            }
        }
        .padding(.vertical, 4)
    }
}

extension WritingSentenceCheck {
    /// The sentence's row key in the retell list ("sentence-2"), apart from the key points' 0, 1, 2…
    var retellRowKey: String { "sentence-\(index)" }
}

/// One sentence after the check.
struct StoryRetellSentenceRow: View {
    let sentence: WritingSentenceCheck

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            mark
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 4) {
                if sentence.outcome == .fix, let corrected = sentence.corrected {
                    DiffText(original: sentence.original, corrected: corrected)
                } else {
                    Text(sentence.original)
                        .foregroundStyle(sentence.outcome == .skipped ? .secondary : .primary)
                }
                if sentence.outcome == .fix || sentence.outcome == .unsure,
                   let reason = sentence.reason, !reason.isEmpty {
                    Text(reason).font(.caption).foregroundStyle(.secondary)
                }
                if sentence.outcome == .unsure {
                    if let corrected = sentence.corrected {
                        Text("Tutor: \(corrected)").font(.caption).foregroundStyle(.secondary)
                    }
                    Text("prüfen")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .foregroundStyle(.orange)
                        .background(Color.orange.opacity(0.15), in: Capsule())
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var mark: some View {
        switch sentence.outcome {
        case .ok:
            Image(systemName: "checkmark").foregroundStyle(.green).fontWeight(.bold)
                .spokenAs("Correct")
        case .fix:
            Image(systemName: "pencil").foregroundStyle(.red)
                .spokenAs("Corrected")
        case .unsure:
            Image(systemName: "questionmark").foregroundStyle(.orange).fontWeight(.bold)
                .spokenAs("Unsure: check with your teacher")
        case .skipped:
            Image(systemName: "minus").foregroundStyle(.secondary)
                .spokenAs("Left alone")
        }
    }
}
