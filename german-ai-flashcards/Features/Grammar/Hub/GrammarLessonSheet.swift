//
//  GrammarLessonSheet.swift
//  german-ai-flashcards
//
//  A 30-second explanation for a grammar structure — the just-in-time mini-lesson.
//  Presented from Today, the coach surfaces and the hub's rooms for structures that
//  have no ready-made drill; reuses `GrammarFocus.explanation`.
//

import SwiftUI

struct GrammarLessonSheet: View {
    let focus: GrammarFocus

    @Environment(\.dismiss) var dismiss
    @Environment(\.appTheme) var appTheme

    /// Case lessons carry the endings table with their own row lit.
    private var kasus: GrammarCase? { GrammarCase(focus: focus) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let kasus {
                            Label(focus.germanLabel, decorativeSystemImage: kasus.symbol)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(kasus.color)
                        } else {
                            Text(focus.germanLabel)
                                .font(.title2.weight(.bold))
                        }
                        Text(focus.englishLabel)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Text(focus.explanation)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)

                    if let kasus {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(kasus.question)
                                .font(.subheadline.weight(.medium))
                            CaseEndingsTable(highlight: kasus)
                        }
                        .padding()
                        .themedCard()
                    }

                    Label("Try to use it in your next conversation — the coach is watching for it.", decorativeSystemImage: "lightbulb")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background {
                if appTheme != .klar { ThemedBackground().ignoresSafeArea() }
            }
            .navigationTitle("Quick lesson")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
