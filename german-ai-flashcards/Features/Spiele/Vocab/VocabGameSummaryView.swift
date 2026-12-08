//
//  VocabGameSummaryView.swift
//  german-ai-flashcards
//
//  The end of a Popper or Runner round: the score (and whether it beat the best), the words
//  cleared, the best streak, why it ended, and the words that got away with their meanings.
//  Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).
//

import SwiftUI

struct VocabGameSummaryView: View {
    let model: VocabGamePlayModel
    let onAgain: () -> Void
    let onDone: () -> Void

    var missed: [SpieleWordOutcome] {
        (model.result?.outcomes ?? []).filter { !$0.solved }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(model.endReason == .outOfLives ? "Drei Fehler · Three mistakes" : "Zeit! · Time's up")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("\(model.score)")
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                Text("Punkte · points")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if model.isNewBest {
                    Label("Neuer Rekord · New best", decorativeSystemImage: "trophy.fill")
                        .font(.headline)
                        .foregroundStyle(Color.orange)
                } else if model.previousBest > 0 {
                    Text("Rekord · Best: \(max(model.previousBest, model.score))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    stat("\(model.uniqueWords)", model.mode == .speak ? "Wörter gehört" : "Wörter getroffen")
                    stat("\(model.bestStreak)", "beste Serie")
                    stat("\(model.result?.durationSeconds ?? 0) s", "gespielt")
                }

                if !missed.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Noch üben · Still to practise")
                            .font(.subheadline.weight(.semibold))
                        ForEach(missed) { outcome in
                            HStack {
                                Text(outcome.word.display).font(.body.weight(.semibold))
                                Spacer()
                                Text(outcome.word.english).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.gray.opacity(0.12)))
                }

                Text("Counted as games practice. Your review schedule is unchanged.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                VStack(spacing: 10) {
                    Button(action: onAgain) {
                        Text("Nochmal · Play again").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    Button(action: onDone) {
                        Text("Fertig · Done").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .themedScreen()
    }

    func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.weight(.bold))
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.gray.opacity(0.12)))
    }
}
