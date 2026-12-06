//
//  StoryRetellDebug.swift
//  german-ai-flashcards
//
//  DEBUG: Nacherzählen's states without a tutor or taps (the simulator can run neither MLX nor,
//  reliably, idb). `-stories.debugRetell <state>` seeds the debug story (`StoryDebugSeeder`),
//  gives it key points if it has none, and opens the retell screen full screen (add
//  `-stories.debugRetellSheet 1` for a sheet the size of an iPhone: the compact layout at 393 pt).
//
//  write       a four-sentence retelling typed in
//  peek        the same, holding "kurz zeigen"
//  spoken      two sentences typed, a spoken transcript waiting to be confirmed
//  checking    the check running ("Checking sentences 1 of 4…"; the canned tutor waits)
//  checked     the check done: ✓ ✓ fix ? and the key points to tick
//  ticked      the same with the key points ticked
//  text        ticked, with Text zeigen pressed
//  nopictures  the word cues (the story's pictures hidden)
//  notutor     no tutor on the device: "Key points only"
//  pencil      the iPad's Pencil sheet
//  entry       with `-stories.debugOpen 1`: the story screen scrolled to the Nacherzählen row
//  settings    Settings ▸ Stories in a sheet, with the Nacherzählen switch
//
//  The canned tutor answers in the check's own line format, so its reply goes through the real
//  parser and gates.
//

#if DEBUG
import Foundation
import SwiftData

enum StoryRetellDebug {
    enum State: String {
        case write, peek, spoken, checking, checked, ticked, text, nopictures, notutor, pencil
        /// With `-stories.debugOpen 1`: the story screen scrolled to its Nacherzählen row.
        case entry
        /// Settings ▸ Stories, with the Nacherzählen switch.
        case settings
    }

    static let launchKey = "stories.debugRetell"
    static let sheetKey = "stories.debugRetellSheet"

    static var state: State? {
        UserDefaults.standard.string(forKey: launchKey).flatMap { State(rawValue: $0.lowercased()) }
    }

    static var inSheet: Bool { UserDefaults.standard.bool(forKey: sheetKey) }

    /// A learner's retelling of the debug story („Ein Tag in Berlin“): one article slip, one
    /// long sentence the canned tutor is unsure of.
    static let retelling = """
    Anna fährt mit dem Zug nach Berlin. Sie besucht ihre Freundin Mira. Sie gehen in der Zoo und essen eine Currywurst. Am Abend gehen sie ins Theater, und um Mitternacht fährt Anna zurück.
    """

    static let spokenStart = "Anna fährt mit dem Zug nach Berlin. Sie besucht ihre Freundin Mira."
    static let spokenTranscript = "Sie gehen in der Zoo und essen eine Currywurst"

    static let keyPoints = [
        "Anna takes the train to Berlin to visit her friend Mira",
        "They go to the zoo and eat a currywurst",
        "In the evening they see a play at the theatre",
        "Anna travels home at midnight and falls asleep",
    ]

    /// The seeded story, with key points.
    @MainActor
    static func story(in context: ModelContext) -> StudyStory? {
        guard let story = StoryDebugSeeder.seed(in: context) else { return nil }
        if story.keyPoints.isEmpty {
            story.keyPoints = keyPoints
            try? context.save()
        }
        return story
    }

    @MainActor
    static func cannedTutor() -> WritingTutor? {
        guard let state else { return nil }
        return StoryRetellCannedTutor(delay: state == .checking ? .seconds(600) : .milliseconds(300))
    }
}

/// Answers the retelling check from a script: a fix for the article slip, „unsicher“ for a
/// sentence with a comma, „richtig“ for the rest.
@MainActor
final class StoryRetellCannedTutor: WritingTutor {
    let delay: Duration
    init(delay: Duration) { self.delay = delay }

    var modelID: String { "debug/retell" }

    func prepare() async -> String? { nil }

    static let fixes: [String: (corrected: String, reason: String, category: String)] = [
        "Sie gehen in der Zoo und essen eine Currywurst.":
            ("Sie gehen in den Zoo und essen eine Currywurst.", "der Zoo, and in + movement takes Akkusativ: den", "wechselpraepositionen"),
    ]

    func reply(system: String, user: String, maxTokens: Int) async throws -> String {
        try await Task.sleep(for: delay)
        if system == WritingTutorCheck.commentSystem {
            return "A clear retelling in the right order; watch the article after in when someone goes somewhere."
        }
        var out: [String] = []
        for line in user.components(separatedBy: .newlines) {
            guard let dot = line.firstIndex(of: "."), let n = Int(line[line.startIndex..<dot]) else { continue }
            let sentence = line[line.index(after: dot)...].trimmingCharacters(in: .whitespaces)
            if let fix = Self.fixes[sentence] {
                out.append("\(n): falsch ; \(fix.corrected) ; \(fix.reason) ; \(fix.category)")
            } else if sentence.contains(",") {
                out.append("\(n): unsicher ; - ; not sure about the word order after und ; wortstellung")
            } else {
                out.append("\(n): richtig ; - ; - ; -")
            }
        }
        return out.joined(separator: "\n")
    }
}

extension StoryRetellView {
    /// Puts the screen into the launch argument's state, a moment after it appears.
    func applyDebugState() {
        guard let state = StoryRetellDebug.state else { return }
        switch state {
        case .spoken:
            text = StoryRetellDebug.spokenStart
            heard = StoryRetellDebug.spokenTranscript
            return
        case .nopictures:
            debugHidesPictures = true
        case .notutor:
            debugNoTutor = true
        default:
            break
        }
        text = StoryRetellDebug.retelling
        switch state {
        case .peek:
            peeking = true
        case .pencil:
            Task {
                try? await Task.sleep(for: .seconds(1))
                showPencil = true
            }
        case .checking, .checked, .ticked, .text:
            runCheck()
            guard state == .ticked || state == .text else { return }
            Task {
                try? await Task.sleep(for: .seconds(2))
                let marks = [2, 2, 1, 0]
                for (index, value) in marks.enumerated() where index < story.keyPoints.count {
                    step.tick(index, value, points: story.keyPoints.count)
                }
                if state == .text { step.textShown = true } else { scrollTarget = "keypoints" }
            }
        default:
            break
        }
    }
}
#endif

#if DEBUG
import SwiftUI

/// `-stories.debugRetell <state>`: seeds the debug story and opens the retell screen over the
/// app, full screen (regular width on an iPad) or, with `-stories.debugRetellSheet 1`, in a
/// sheet the size of an iPhone (393 × 820 points, compact width).
struct StoryRetellDebugPresenter: ViewModifier {
    let modelManager: MLXModelManager
    let mlxService: MLXGenerationService

    @Environment(\.modelContext) private var modelContext
    @State private var coverStory: StudyStory?
    @State private var sheetStory: StudyStory?
    @State private var opened = false
    @State private var showSettings = false

    func body(content: Content) -> some View {
        content
            .task {
                guard let state = StoryRetellDebug.state, state != .entry, !opened else { return }
                opened = true
                try? await Task.sleep(for: .seconds(1))
                if state == .settings {
                    showSettings = true
                    return
                }
                guard let story = StoryRetellDebug.story(in: modelContext) else {
                    print("[stories] retell: no debug story (sync running?)")
                    return
                }
                if StoryRetellDebug.inSheet { sheetStory = story } else { coverStory = story }
            }
            .fullScreenCover(item: $coverStory) { story in screen(story) { coverStory = nil } }
            .sheet(isPresented: $showSettings) {
                NavigationStack {
                    List { StorySettingsView(modelManager: modelManager) }
                        .themedListScreen()
                        .navigationTitle("Stories")
                }
            }
            // An iPhone's size inside the iPad's sheet: the compact layout at 393 points.
            .sheet(item: $sheetStory) { story in
                screen(story) { sheetStory = nil }
                    .frame(width: 393, height: 820)
                    .presentationSizing(.fitted)
            }
    }

    private func screen(_ story: StudyStory, close: @escaping () -> Void) -> some View {
        NavigationStack {
            StoryRetellView(story: story, modelManager: modelManager, mlxService: mlxService)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Geschichte", action: close)
                    }
                }
        }
    }
}
#endif
