@testable import DieKarteiCore
import SwiftUI

/// Zahlen-Diktat from the Hören room: hear a number, type it. The drill is iOS's own
/// `ZahlenDiktatView` (linked into SharedViews: one play circle, replays counted, "Nicht ganz"
/// with your answer struck through, the summary), presented over everything as iOS does. It plays
/// through the core's `HoerenPlayer` on Android's voice. The level, playback and kind picked here
/// stand in for iOS's `ZahlenSetupView`, which also mixes kinds and has "In a sentence" and the
/// round size.
struct HoerenView: View {
    @AppStorage("hoerenLevel") var levelRaw = CEFRLevel.a1.rawValue
    /// iOS's setup starts on single pass each time too.
    @State var playback: HoerenPlayback = .singlePass
    @State var running: ZahlenConfig?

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
            Section {
                Picker("Playback", selection: $playback) {
                    ForEach(HoerenPlayback.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text(playback.detail)
            }
            Section("Zahlen-Diktat") {
                ForEach(HoerenNumberKind.kinds(for: level)) { kind in
                    Button {
                        start(kind)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(kind.germanLabel).foregroundStyle(.primary)
                                Text(kind.englishLabel).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle("Hören")
        .fullScreenCover(item: $running) { config in
            NavigationStack {
                // Keyed per round: Skip keeps a cover's @State between presentations.
                ZahlenDiktatView(config: config).id(config.id)
            }
        }
    }

    /// As iOS's setup builds a round: ten numbers of the one kind, bare (not in a sentence).
    func start(_ kind: HoerenNumberKind) {
        var rng = SystemRandomNumberGenerator()
        let items = HoerenNumberGenerator.round(kinds: [kind], level: level, mode: .bare, count: 10, rng: &rng)
        running = ZahlenConfig(level: level, kinds: [kind], mode: .bare, playback: playback, items: items)
    }
}
