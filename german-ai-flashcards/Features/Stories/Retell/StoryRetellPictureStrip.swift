//
//  StoryRetellPictureStrip.swift
//  german-ai-flashcards
//
//  Nacherzählen's picture cues on iOS: the story's pictures in order, numbered (moved out of
//  StoryRetellParts.swift, which Android shares; Android stories have no pictures).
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
