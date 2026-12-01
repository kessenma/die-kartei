@testable import DieKarteiCore
@testable import KarteiStore
import SwiftUI

/// iOS's „Dein Weg" (Fortschritt ▸ Dein Weg): then and now, the comeback words, the timeline by
/// month and „Weißt du es noch?" are iOS's sections (JourneySections.swift) over the rules in the
/// core (`JourneyService`, `JourneyProbe`). iOS draws die Figur climbing a live 3D mountain at the
/// top; Android draws her still on a flat switchback (live 3D is task 9.x).
struct JourneyView: View {
    @State var settings = LearnerSettings.shared
    @State var coach = CoachMemory.shared
    @State var log = StudyLog.shared
    @State var inputs = JourneyInputs()
    /// The journey file lives outside the database; probe writes bump this to re-read.
    @State var journeyRevision = 0
    // „Weißt du es noch?" — picked once per visit so the question can't re-roll mid-answer.
    @State var probe: JourneyProbe?
    @State var probeOutcome: Bool?

    var body: some View {
        let days = log.days
        let document = inputs.document
        List {
            Section {
                JourneyFigurHeader()
                    .frame(height: 195)
                    .frame(maxWidth: .infinity)
            }
            .themedListRow()

            if let probe {
                JourneyProbeSection(probe: probe, outcome: probeOutcome) { answerProbe($0) }
            }
            JourneyThenNowSection(
                start: JourneyService.startAnchor(attempts: inputs.attempts, studyDays: days),
                now: JourneyService.nowAnchor(studyDays: days, document: document),
                trend: JourneyService.trendLine(document: document)
            )
            JourneyComebackSection(words: inputs.comebackWords)
            JourneyTimelineSections(months: inputs.months)
        }
        .navigationTitle("Dein Weg")
        .navigationBarTitleDisplayMode(.inline)
        .themedListScreen()
        .onAppear {
            inputs = JourneyInputs.read()
            if probe == nil {
                probe = JourneyProbe.pick(enabled: settings.gamificationRememberProbeEnabled,
                                          document: inputs.document, archived: coach.archive)
            }
        }
    }

    /// iOS's `answerProbe`: right leaves a „sitzt noch" row; wrong sends the slip back to the coach
    /// and takes it off the mastered list. Either way it counts as one card of study.
    func answerProbe(_ choice: String) {
        guard let probe, probeOutcome == nil,
              let item = coach.archive.first(where: { $0.id == probe.itemID })
        else { return }
        let right = probe.isRight(choice)
        probeOutcome = right
        if !right {
            coach.noteSlips([probe.slip])
            coach.forget(item)
        }
        ProgressSnapshotStore.appendMilestone(probe.milestone(right: right))
        ProgressSnapshotStore.markProbeAsked()
        log.record(.cards(1))
        inputs = JourneyInputs.read()
    }
}

/// What Dein Weg reads on Android, once per appearance (the cards come from the database).
@MainActor
struct JourneyInputs {
    var document = JourneyDocument()
    var attempts: [PlacementAttempt] = []
    var months: [JourneyMonth] = []
    var comebackWords: [String] = []

    @MainActor
    static func read() -> JourneyInputs {
        let document = ProgressSnapshotStore.document()
        let attempts = PlacementAttemptStore.attempts()
        let events = JourneyService.events(
            studyDays: StudyLog.shared.days,
            attempts: attempts,
            archived: CoachMemory.shared.archive,
            badges: AchievementService.states(),
            storyAttempts: StoryLibrary.shared.attempts,
            conversations: ChatHistory.shared.chats.map {
                (createdAt: $0.createdAt, summary: try? $0.summary?.decoded(as: ConversationSummary.self))
            },
            recorded: document.milestones
        )
        var inputs = JourneyInputs()
        inputs.document = document
        inputs.attempts = attempts
        inputs.months = JourneyService.months(events)
        inputs.comebackWords = JourneyService.comebackWords(
            cards: AppDatabase.records?.records(CardRecord.self) ?? [])
        return inputs
    }
}

/// Android's stand-in for iOS's `JourneyHeaderScene` (a RealityKit climb): die Figur's rendered
/// still walking up a flat switchback, three ramps drawn as bars. Reduce Motion holds her still.
struct JourneyFigurHeader: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var walking = false

    static let ramp = Color(light: 0x8E8E93, dark: 0x5A5A60)

    var body: some View {
        ZStack {
            // The switchback: three ramps, alternating slope, the lowest one hers.
            rampBar(angle: -8).offset(y: -75)
            rampBar(angle: 8).offset(y: 0)
            rampBar(angle: -8).offset(y: 75)
            // The still is wrapped so the slide moves the stack, not the catalog image (SkipUI
            // applies a named image's own modifiers twice).
            ZStack {
                Image(FigurScene.still, bundle: .module)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 70, height: 70)
            }
            // Feet on the lowest ramp: it rises 0.14 per point to the right; the still's feet sit
            // 20 points below its centre.
            .offset(x: walking ? 96 : -96, y: walking ? 38 : 65)
            .animation(reduceMotion ? nil : .linear(duration: 8).repeatForever(autoreverses: true), value: walking)
        }
        .frame(height: 195)
        .clipped()
        .onAppear {
            if !reduceMotion { walking = true }
        }
        .accessibilityHidden(true)
    }

    func rampBar(angle: Double) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(Self.ramp)
            .frame(width: 250, height: 8)
            .rotationEffect(.degrees(angle))
    }
}
