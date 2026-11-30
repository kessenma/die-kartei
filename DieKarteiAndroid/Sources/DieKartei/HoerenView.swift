@testable import DieKarteiCore
import SwiftUI

/// Zahlen-Diktat from the Hören room: hear a number, type it. The round, the spelling and the
/// answer check are the iOS engine's (HoerenNumberGenerator, HoerenNumberAnswer), and it plays
/// through iOS's `HoerenPlayer` (plays, replays, stop) on Android's voice (`GermanVoicePlayer`).
struct HoerenView: View {
    @AppStorage("hoerenLevel") var levelRaw = CEFRLevel.a1.rawValue
    @State var kind: HoerenNumberKind = .small

    var level: CEFRLevel { CEFRLevel(rawValue: levelRaw) ?? .a1 }

    var body: some View {
        List {
            Section {
                Picker("Niveau", selection: $levelRaw) {
                    ForEach([CEFRLevel.a1, .a2, .b1]) { level in
                        Text(level.rawValue).tag(level.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            }
            Section("Zahlen-Diktat") {
                ForEach(HoerenNumberKind.kinds(for: level)) { kind in
                    NavigationLink {
                        ZahlenDiktatView(kind: kind, level: level)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(kind.germanLabel)
                            Text(kind.englishLabel).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Hören")
    }
}

struct ZahlenDiktatView: View {
    let kind: HoerenNumberKind
    let level: CEFRLevel
    @State var items: [HoerenNumberItem] = []
    @State var index = 0
    @State var right = 0
    @State var typed = ""
    @State var verdict: Bool?
    @State var player = HoerenPlayer()
    /// Logged at the end, or on leaving with an answer, as iOS saves a Hören round.
    @State var studyRound = StudyRound(minimumItems: 1) { .hoeren(max(1, $0)) }

    var body: some View {
        VStack(spacing: 18) {
            if index < items.count {
                let item = items[index]
                ScoreLine(done: index, right: right, total: items.count)
                HStack(spacing: 12) {
                    Button {
                        if player.isPlaying { player.stop() } else { player.play(item.spoken) }
                    } label: {
                        // SkipUI tints symbols with foregroundStyle (else Color.primary), not with
                        // the prominent button's content colour, so set it as iOS draws it.
                        Label(player.isPlaying ? "Stopp" : "Anhören",
                              decorativeSystemImage: player.isPlaying ? "stop.fill" : "play.fill")
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    Button { player.play(item.spoken, slow: true) } label: {
                        Text("Langsam").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }
                TextField("Was hast du gehört?", text: $typed)
                    .textFieldStyle(.roundedBorder)
                    .font(.title2)
                    .disabled(verdict != nil)
                if let verdict {
                    VStack(spacing: 6) {
                        Text(verdict ? "Richtig!" : "Gehört: \(item.written)")
                            .font(.headline)
                            .foregroundStyle(verdict ? Color.green : Color.red)
                        Text(item.spelled).font(.footnote).multilineTextAlignment(.center)
                        Button("Weiter") { next() }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    Button("Prüfen") { check(item) }
                        .buttonStyle(.borderedProminent)
                        .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } else {
                Text("\(right) von \(items.count) richtig").font(.title2)
                Button("Neue Runde") { newRound() }.buttonStyle(.borderedProminent)
            }
            Spacer()
        }
        .padding()
        .navigationTitle(kind.germanLabel)
        .onAppear { if items.isEmpty { newRound() } }
        .onDisappear {
            player.stop()
            studyRound.finish()
        }
    }

    func check(_ item: HoerenNumberItem) {
        let ok = HoerenNumberAnswer.parse(typed, kind: kind)
            .map { HoerenNumberAnswer.matches($0, expected: item.value, kind: kind) } ?? false
        if ok { right += 1 }
        verdict = ok
    }

    func next() {
        // An item heard and answered counts, right or wrong (iOS: listening is the work).
        if verdict != nil { studyRound.add() }
        typed = ""
        verdict = nil
        player.reset()
        index += 1
        if index < items.count { player.play(items[index].spoken) } else { studyRound.finish() }
    }

    func newRound() {
        studyRound.start()
        var rng = SystemRandomNumberGenerator()
        items = HoerenNumberGenerator.round(kinds: [kind], level: level, mode: .bare, count: 10, rng: &rng)
        index = 0
        right = 0
        typed = ""
        verdict = nil
        player.reset()
        if let first = items.first { player.play(first.spoken) }
    }
}
