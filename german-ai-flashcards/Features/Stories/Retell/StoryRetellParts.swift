//
//  StoryRetellParts.swift
//  german-ai-flashcards
//
//  Nacherzählen's pieces: the pictures as numbered cues, the word cues for a story without
//  pictures, and one checked sentence (✓, the fix as a word diff with its short why, or
//  "prüfen" when the tutor wasn't sure).
//

import SwiftUI

/// The story's pictures in order, each numbered, as cues to retell from.
struct StoryRetellPictureStrip: View {
    let records: [StoryImageRecord]
    let storyID: UUID
    let accent: Color
    /// Side of one square picture, in points.
    let side: CGFloat

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(records.enumerated()), id: \.element.fileName) { index, record in
                    StoryIllustrationView(record: record, storyID: storyID, accent: accent,
                                          fit: .banner(height: side))
                        .frame(width: side, height: side)
                        .overlay(alignment: .topLeading) {
                            Text("\(index + 1)")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .frame(minWidth: 22, minHeight: 22)
                                .background(.regularMaterial, in: Circle())
                                .padding(6)
                                .accessibilityHidden(true)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Picture \(index + 1) of \(records.count)")
                }
            }
        }
        .frame(height: side)
    }
}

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
                .accessibilityLabel("Correct")
        case .fix:
            Image(systemName: "pencil").foregroundStyle(.red)
                .accessibilityLabel("Corrected")
        case .unsure:
            Image(systemName: "questionmark").foregroundStyle(.orange).fontWeight(.bold)
                .accessibilityLabel("Unsure: check with your teacher")
        case .skipped:
            Image(systemName: "minus").foregroundStyle(.secondary)
                .accessibilityLabel("Left alone")
        }
    }
}
