//
//  VerbPrepositionReviewView.swift
//  german-ai-flashcards
//
//  Wiederholen: the verb pairs' spaced-repetition review. Due pairs first, then a handful of new
//  ones (VerbPrepositionService.reviewQueue), each on the verb card: „warten ___“ with its scene
//  frozen, then flipped to „auf + Akkusativ“ with the scene playing, then rated with the same
//  four buttons and interval previews as the card player's Anki mode.
//
//  Its own screen rather than a card-player session because the player shows the German side
//  verbatim (the answer would sit on the card's face) and has no per-deck front side. The
//  scheduling is the app's: `SpacedRepetitionService` on the synced review box, so due pairs
//  also surface on Today.
//
//  The box is read and rated through `VerbReviewBox` (VerbPrepositionService+Rounds.swift):
//  `makeBox()` in VerbPrepositionReviewView+Platform.swift gives each app's store, so this
//  screen is compiled into the Android app too.
//

import SwiftUI
#if !os(Android)
import SwiftData
#endif

struct VerbPrepositionReviewView: View {
    #if !os(Android)
    @Environment(\.modelContext) var modelContext
    #endif
    @Environment(\.appTheme) var appTheme
    @Environment(\.dismiss) var dismiss
    @AppStorage(PrepositionPictureMode.defaultsKey) var pictureModeRaw = PrepositionPictureMode.on.rawValue

    /// Verbs in play order. A pair rated „Didn't know“ comes back once at the end.
    @State var queue: [String] = []
    /// The review box this screen reads and rates (`makeBox()`), made on the first start.
    @State var box: (any VerbReviewBox)?
    @State var position = 0
    @State var isFlipped = false
    @State var ratings = 0
    @State var missed: [String] = []
    @State var startedAt = Date()
    @State var phase: Phase = .loading

    enum Phase { case loading, reviewing, finished, empty }

    private static let pairs = Dictionary(
        VerbPrepositionService.all().map { ($0.verb, $0) }, uniquingKeysWith: { first, _ in first }
    )

    private var currentPair: VerbPreposition? {
        queue.indices.contains(position) ? Self.pairs[queue[position]] : nil
    }

    private var showsPictures: Bool {
        (PrepositionPictureMode(rawValue: pictureModeRaw) ?? .on).showsSceneOnQuestion
    }

    var body: some View {
        Group {
            switch phase {
            case .loading:
                ProgressView()
            case .empty:
                caughtUp
            case .finished:
                summary
            case .reviewing:
                if let pair = currentPair { reviewer(pair) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if appTheme != .klar { ThemedBackground().ignoresSafeArea() }
        }
        .navigationTitle("Wiederholen")
        .navigationBarTitleDisplayMode(.inline)
        .task { if phase == .loading { start() } }
    }

    // MARK: - Session

    private func start() {
        let box = self.box ?? makeBox()
        self.box = box
        queue = box.openSession()
        position = 0
        isFlipped = false
        ratings = 0
        missed = []
        startedAt = Date()
        phase = queue.isEmpty ? .empty : .reviewing
    }

    private func rate(_ rating: AnkiRating) {
        guard queue.indices.contains(position), let box else { return }
        let verb = queue[position]
        box.rate(verb, rating)
        ratings += 1
        // One second look at a miss, the way the card player re-queues; not an endless loop.
        if rating == .again, !missed.contains(verb) {
            missed.append(verb)
            queue.append(verb)
        }
        isFlipped = false
        position += 1
        if position >= queue.count { finish() }
    }

    private func finish() {
        box?.logSession(ratings: ratings, seconds: Int(Date().timeIntervalSince(startedAt)))
        phase = .finished
    }

    // MARK: - Reviewing

    private func reviewer(_ pair: VerbPreposition) -> some View {
        VStack(spacing: 0) {
            Text("\(min(position + 1, queue.count)) / \(queue.count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.top, 8)

            GeometryReader { geo in
                // No scene, no slot (every pair has one here; the Android app has none yet).
                let hasScene = showsPictures && PrepositionScene.exists(for: pair.sceneKey)
                let scene = hasScene ? min(300, max(130, geo.size.height * 0.4)) : 0
                VStack(spacing: 0) {
                    if hasScene {
                        PrepositionSceneView(word: pair.sceneKey,
                                             mode: isFlipped ? .resolved(pair.governs) : .neutral)
                            .frame(height: scene)
                            .animation(.easeInOut(duration: 0.3), value: isFlipped)
                    }
                    VerbPrepositionCard(pair: pair, height: max(240, geo.size.height - scene - 24),
                                        isFlipped: $isFlipped)
                        .padding(.vertical, 12)
                        // A fresh card per pair, so a flip never carries over from the last one.
                        .id(position)
                }
            }

            controls
                .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private var controls: some View {
        if isFlipped, queue.indices.contains(position), let box {
            let previews = box.previewIntervals(for: queue[position])
            VStack(spacing: 8) {
                Text("Only Didn't know counts as a miss. Hard, Good and Easy all mean you knew it.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 12) {
                    ForEach(AnkiRating.allCases, id: \.rawValue) { rating in
                        Button { rate(rating) } label: {
                            VStack(spacing: 4) {
                                Text(rating.label).font(.subheadline.weight(.medium))
                                Text(previews.first { $0.rating == rating }?.label ?? "")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Self.color(rating).opacity(0.08)))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Self.color(rating).opacity(0.2), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Self.color(rating))
                    }
                }
            }
            .padding(.horizontal)
        } else {
            Button {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { isFlipped = true }
            } label: {
                Text("Show answer")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal)
        }
    }

    /// The card player's rating colors (CardDeckView+Anki), so the two reviews read alike.
    private static func color(_ rating: AnkiRating) -> Color {
        switch rating {
        case .again: .red
        case .hard: .orange
        case .good: .green
        case .easy: .blue
        }
    }

    // MARK: - End states

    private var nextDue: Date? { box?.nextDue }

    private var newLeft: Int { box?.newLeft ?? 0 }

    private var summary: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("Fertig")
                .font(.title2.weight(.bold))
            Text("\(ratings) reviews" + (missed.isEmpty ? ", none missed." : "."))
                .foregroundStyle(.secondary)
            if !missed.isEmpty {
                VStack(spacing: 4) {
                    Text("Worth another look")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(missed, id: \.self) { verb in
                        if let pair = Self.pairs[verb] {
                            Text("\(pair.verb) · \(pair.answerLine)")
                                .font(.subheadline)
                                .foregroundStyle(pair.governs.color)
                        }
                    }
                }
            }
            if let nextDue {
                Text("Next review \(nextDue.formatted(.relative(presentation: .named)))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            VStack(spacing: 10) {
                if newLeft > 0 {
                    Button {
                        start()
                    } label: {
                        Text("\(min(newLeft, VerbPrepositionService.newPerSession)) more new pairs")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                }
                Button("Done") { dismiss() }
                    .buttonStyle(.bordered)
            }
            .padding(.horizontal, 40)
            .padding(.top, 8)
        }
        .padding()
    }

    private var caughtUp: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("Nothing due")
                .font(.title3.weight(.semibold))
            Text(nextDue.map { "All 42 pairs are in. The next one comes back \($0.formatted(.relative(presentation: .named)))." }
                 ?? "All 42 pairs are in.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Done") { dismiss() }
                .buttonStyle(.bordered)
                .padding(.top, 4)
        }
        .padding(32)
    }
}

// The preview is in VerbPrepositionReviewView+Platform.swift (it needs iOS's SwiftData store).
