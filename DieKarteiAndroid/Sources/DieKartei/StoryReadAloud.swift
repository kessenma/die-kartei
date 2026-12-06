@testable import DieKarteiCore
import SwiftUI

/// Vorlesen & mitlesen, as iOS's `StoryReadAloudView`: the story read sentence by sentence by the
/// app's voice, the spoken word marked as it's read, the current sentence tinted and kept in view,
/// a tap on a sentence reads from there, and a bar with skip back, play/pause, skip on and
/// Langsam. The player is the core's `StoryReadAloudPlayer`; Android's voice (`GermanVoice`)
/// reports each word's range as Google's engine speaks it.
///
/// In a Dialogue or E-Mail story each speaker reads in their role's voice (Settings ▸ Voice ▸
/// Dialogue Voices, `StorySpeakerVoices`). The voice button opens the voice list (iOS's reading-voice
/// sheet); the sentence being read starts again in the new voice.
///
/// Not here (iOS has them): word lookups and saving phrases, pictures, the lock screen.
struct StoryReadAloudView: View {
    let title: String
    let accent: Color
    @State var player: StoryReadAloudPlayer
    @State var showVoices = false
    @State var voiceName = ReadAloudVoiceLabel.current()
    /// Each sentence row's height and the list's, for keeping the spoken sentence near the middle
    /// (`ReadAloudScroll`).
    @State var rowHeights: [Int: CGFloat] = [:]
    @State var listHeight: CGFloat = 0
    @Environment(\.dismiss) var dismiss
    @Environment(\.appTheme) var appTheme

    init(title: String, text: String, accent: Color, speakers: StorySpeakerVoices? = nil) {
        self.title = title
        self.accent = accent
        _player = State(initialValue: StoryReadAloudPlayer(text: text, voice: AppVoice.player, speakers: speakers))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                storyScroll
                Divider()
                transportBar
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
        .tint(accent)
        .onDisappear { player.stop() }
        .sheet(isPresented: $showVoices, onDismiss: {
            voiceName = ReadAloudVoiceLabel.current()
            player.voiceChanged()
        }) {
            NavigationStack {
                VoiceSettingsView()
                    .navigationTitle("Reading voice")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showVoices = false }
                        }
                    }
            }
        }
    }

    // MARK: - Story text

    var storyScroll: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(Array(player.segments.enumerated()), id: \.offset) { index, segment in
                    Text(attributed(segment.text, highlight: player.highlight(for: index)))
                        .font(.title3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: appTheme.innerRadius(12), style: .continuous)
                                .fill(index == player.currentIndex && player.isPlaying ? accent.opacity(0.10) : Color.clear)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture { player.start(at: index) }
                        .accessibilityAddTraits(.isButton)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowHeights[index] = $0 }
                        .id(index)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
            .onChange(of: player.currentIndex) { _, index in
                // SkipUI ignores `anchor` and puts the row it scrolls to at the top, so scroll to the
                // row that puts the spoken one near the middle, as iOS's `.center` does.
                let top = ReadAloudScroll.topRow(centering: index, heights: rowHeights, viewport: listHeight)
                withAnimation(.easeInOut(duration: 0.3)) {
                    proxy.scrollTo(top, anchor: .top)
                }
            }
        }
    }

    /// The sentence with the spoken word in the accent colour, bold.
    func attributed(_ text: String, highlight: NSRange?) -> AttributedString {
        var attributed = AttributedString(text)
        if let highlight, let range = Range(highlight, in: attributed) {
            attributed[range].foregroundColor = accent
            attributed[range].font = .title3.bold()
        }
        return attributed
    }

    // MARK: - Transport

    var transportBar: some View {
        VStack(spacing: 14) {
            HStack(spacing: 40) {
                Button { player.previous() } label: {
                    Image(systemName: "backward.fill").font(.title2)
                        .spokenAs("Previous sentence")
                }
                .disabled(player.segments.isEmpty)

                Button { player.playPause() } label: {
                    Image(systemName: playIcon)
                        .font(.system(size: 30, weight: .semibold))
                        .frame(width: 68, height: 68)
                        .background(accent, in: Circle())
                        .foregroundStyle(.white)
                        .spokenAs(player.isPlaying && !player.isPaused ? "Pause" : "Play")
                }
                .disabled(player.segments.isEmpty)

                Button { player.next() } label: {
                    Image(systemName: "forward.fill").font(.title2)
                        .spokenAs("Next sentence")
                }
                .disabled(player.segments.isEmpty)
            }
            .tint(.primary)

            HStack(spacing: 16) {
                Button { showVoices = true } label: {
                    Label(voiceName, decorativeSystemImage: "person.wave.2.fill")
                        .font(.subheadline)
                        .lineLimit(1)
                }
                .buttonStyle(.bordered)
                Spacer(minLength: 8)
                Toggle(isOn: Binding(get: { player.slow }, set: { player.setSlow($0) })) {
                    Label("Langsam", decorativeSystemImage: "tortoise.fill")
                        .font(.subheadline)
                }
                .fixedSize()
                .tint(accent)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 20)
    }

    var playIcon: String {
        if !player.isPlaying { return "play.fill" }
        return player.isPaused ? "play.fill" : "pause.fill"
    }
}

/// The read-aloud bar's voice button: the app's voice by its plain name (iOS shows the voice's name).
@MainActor
enum ReadAloudVoiceLabel {
    static func current() -> String {
        guard let id = VoiceChoice.selectedID else { return "Voice" }
        return VoiceChoice.voices().first { $0.id == id }.map { SystemVoiceCatalog.name(for: $0) } ?? "Voice"
    }
}

/// Which sentence row to scroll to the top so the spoken one sits near the middle of the list.
/// SkipUI's `scrollTo` ignores the anchor (`LazyListState.animateScrollToItem(index)`, the row at
/// the top), so iOS's `anchor: .center` is rebuilt from the rows' measured heights: the row whose
/// top placement brings the spoken row's centre closest to the list's middle. UI_POLISH.md Phase M5.
enum ReadAloudScroll {
    /// SkipUI's plain List pads every row by 8 dp above and below (List.swift `verticalItemInset`),
    /// outside the row's own frame.
    static let rowInsets: CGFloat = 16
    /// A row not measured yet (never on screen) counts as the measured ones' average.
    static let fallbackHeight: CGFloat = 44

    static func topRow(centering index: Int, heights: [Int: CGFloat], viewport: CGFloat) -> Int {
        guard index > 0, viewport > 0 else { return max(index, 0) }
        let average = heights.isEmpty ? fallbackHeight : heights.values.reduce(0, +) / CGFloat(heights.count)
        func pitch(_ row: Int) -> CGFloat { (heights[row] ?? average) + rowInsets }
        let target = viewport / 2
        var best = index
        var centre = pitch(index) / 2  // the spoken row's centre with itself at the top
        var bestDistance = abs(centre - target)
        var top = index
        while top > 0 {
            top -= 1
            centre += pitch(top)
            let distance = abs(centre - target)
            if distance < bestDistance {
                best = top
                bestDistance = distance
            }
            if centre > target { break }
        }
        return best
    }
}
