@testable import DieKarteiCore
import GermanVoice
import SwiftUI

/// The Wortschatz deck with spaced repetition: what's due, then a few new words (the shared
/// `WortschatzSessionPlan`). Start opens the card player full screen, as iOS's Wortschatz hub
/// opens its session: Anki's four ratings, scheduled by the shared SM-2 code, run by the core's
/// `DeckSession`, with a result on the Wortschatz deck when it ends. The full hub is task 5.3.
struct KartenView: View {
    @AppStorage("level") var levelRaw = GoetheLevel.a1.rawValue
    @State var store = StudyStore.shared
    @State var playing: CardPlayerDeck?

    var level: GoetheLevel { GoetheLevel(rawValue: levelRaw) ?? .a1 }

    var body: some View {
        let stats = store.stats(for: level)
        let plan = store.plan(for: level)
        let ready = plan.due.count + plan.fresh.count
        return VStack(spacing: 16) {
            Picker("Niveau", selection: $levelRaw) {
                ForEach(GoetheLevel.allCases) { level in
                    Text(level.rawValue).tag(level.rawValue)
                }
            }
            .pickerStyle(.segmented)

            Text("\(stats.seen) von \(stats.total) gelernt · \(stats.due) fällig")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Spacer()

            ZStack {
                Image(systemName: "rectangle.stack.fill")
                    .font(.system(size: 150))
                    .foregroundStyle(Color.accentColor.opacity(0.15))
                    .accessibilityHidden(true)
                VStack(spacing: 6) {
                    Text("Goethe \(level.rawValue)")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text("\(ready) cards ready")
                        .font(.title2)
                        .fontWeight(.semibold)
                }
            }
            Text("\(plan.due.count) due · \(plan.fresh.count) new")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button { start() } label: {
                Label("Start Review", decorativeSystemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: 200)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(ready == 0)
            if ready == 0 {
                Text("Nichts fällig.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .padding()
        .navigationTitle("Karteikarten")
        .fullScreenCover(item: $playing) { deck in
            NavigationStack {
                CardPlayerView(deck: deck, autoStart: true, initialStyle: .anki, keepsPause: false) {
                    playing = nil
                }
            }
        }
    }

    /// As iOS's Wortschatz session: the plan's cards, its result labelled with what it held.
    func start() {
        let session = store.sessionCards(for: level)
        let scope = WortschatzScope(levels: [level], wordTypes: WortschatzScope.all.wordTypes)
        let store = store
        playing = CardPlayerDeck(
            deckID: SyncSingletonDecks.wortschatzDeckID, topic: "Goethe \(level.rawValue)", cards: session.cards,
            leitnerSession: 0, subDeckLabel: "\(session.due) due · \(session.fresh) new · \(scope.summary)",
            applyAnki: { store.rate($0, $1) },
            // Wortschatz studies with Anki on Android; Leitner comes with the hub (5.3).
            applyLeitner: { card, _ in card },
            noteAnswer: { _, _ in })
    }
}
