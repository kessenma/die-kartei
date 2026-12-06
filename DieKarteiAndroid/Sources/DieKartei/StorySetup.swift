@testable import DieKarteiCore
import GermanVoice
import SwiftUI

/// Home ▸ Reading ▸ Short Stories ▸ New Story, as iOS's `StorySetupView`: which tutor writes, then
/// iOS's form (StorySetupSections.swift, linked: topic, style and level, questions, translation,
/// Nacherzählen, Write My Story), the story written by the phone's tutor with iOS's steps (`StoryWriter`, shared)
/// under iOS's overlay (`GeneratingStoryView`, linked), and the finished story opened.
///
/// Android has one tutor for everything (Settings ▸ Model & Downloads), so the tutor row links
/// there instead of a story-only picker. Not here: pictures (no picture engine on Android).
/// „Add to Batch Queue instead“ hands the same settings to `StoryQueue`. The run holds the tutor's
/// foreground service, so it keeps going with the screen off; a story is saved only once it's
/// complete, so a stopped or failed run leaves nothing. A finished or failed story posts iOS's notice.
struct StorySetupView: View {
    @State var settings = LearnerSettings.shared
    @State var tutors = TutorStore.shared
    @State var library = StoryLibrary.shared
    @State var writer: StoryWriter?
    @State var topic = ""
    /// This story's level, seeded from the learner's level once (a harder level for one story
    /// doesn't move the app-wide one).
    @State var level: CEFRLevel = .a2
    @State var didLoadLevel = false
    @State var easyReading = false
    /// The story just written; pushes its reader.
    @State var finishedStoryID: UUID?
    @State var showStarters = false
    @State var showStyleSheet = false
    /// Briefly true after „Add to Batch Queue“, to flash the confirmation.
    @State var justQueued = false
    @FocusState var topicFocused: Bool
    /// Nacherzählen · Retell after the story (iOS: also in Settings ▸ Stories, not on Android yet).
    @AppStorage(StoryRetell.settingKey) var retellOn = StoryRetell.settingDefault
    @Environment(\.appTheme) var appTheme

    static let workID = "story"

    var storyModel: MLXModel? { tutors.available }
    var theme: ModelTheme { (storyModel ?? tutors.selected ?? .gemma4_E4B_german).theme }
    var trimmedTopic: String { topic.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        Form {
            if let model = storyModel {
                modelSection(model)
                StoryTopicSection(topic: $topic, topicFocused: $topicFocused) { showStarters = true }
                    .themedListRow()
                StoryStyleLevelSection(genre: settings.storyGenre, level: $level, easyReading: $easyReading,
                                       germanLevel: settings.germanLevel) { showStyleSheet = true }
                    .themedListRow()
                StoryQuestionSetupSection(
                    count: Binding(get: { settings.storyQuestionCount }, set: { settings.storyQuestionCount = $0 }),
                    kinds: Binding(get: { settings.storyQuestionKinds }, set: { settings.storyQuestionKinds = $0 })
                )
                .themedListRow()
                StoryTranslationSetupSection(isOn: Binding(
                    get: { settings.storyTranslationEnabled },
                    set: { settings.storyTranslationEnabled = $0 }
                ))
                .themedListRow()
                StoryRetellSetupSection(isOn: $retellOn, pictures: false, settingsHasIt: false)
                    .themedListRow()
                StoryWriteSection(isDisabled: trimmedTopic.isEmpty || writer?.isRunning == true, theme: theme,
                                  onWrite: generate) {
                    // Same settings, but queued for later (Short Stories ▸ Batch Queue), as iOS.
                    Button(action: addToQueue) {
                        Label(justQueued ? "Added to the Batch Queue" : "Add to Batch Queue instead",
                              decorativeSystemImage: justQueued ? "checkmark.circle.fill" : "text.badge.plus")
                            .font(.subheadline)
                    }
                    .disabled(trimmedTopic.isEmpty || justQueued)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                }
                if case .failed(let message) = writer?.phase {
                    Section {
                        Label(message, decorativeSystemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red)
                    }
                    .themedListRow()
                }
            } else {
                modelNeededSection.themedListRow()
            }
        }
        .tint(appTheme.accent(model: theme))
        .themedListScreen()
        .navigationTitle("New Story")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if let writer, writer.isRunning {
                GeneratingStoryView(
                    phase: writer.phase,
                    progress: writer.progress,
                    tokenCount: writer.streamingTokenCount,
                    accent: theme.accent,
                    onStop: { writer.stop() }
                )
            }
        }
        .navigationDestination(isPresented: Binding(get: { finishedStoryID != nil },
                                                    set: { if !$0 { finishedStoryID = nil } })) {
            if let finishedStoryID {
                StoryDetailView(storyID: finishedStoryID)
            }
        }
        .sheet(isPresented: $showStarters) {
            StoryStarterBrowseSheet(accent: theme.accent) { picked in
                topic = picked
            }
        }
        .sheet(isPresented: $showStyleSheet) {
            StoryStyleSheet(selected: Binding(get: { settings.storyGenre }, set: { settings.storyGenre = $0 }))
        }
        .onAppear {
            tutors.refreshFiles()
            if !didLoadLevel {
                didLoadLevel = true
                level = settings.germanLevel
            }
        }
    }

    /// Which tutor writes; changed on Model & Downloads.
    func modelSection(_ model: MLXModel) -> some View {
        Section {
            NavigationLink {
                TutorModelView()
            } label: {
                HStack(spacing: 12) {
                    model.logoImage
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.displayName)
                        Text("Writes the story and grades your answers, fully on-device.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listRowBackground(theme.linear.opacity(0.12))
        }
    }

    /// No tutor on the phone yet (iOS's „Model Needed“).
    var modelNeededSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Stories are written and graded by a German Tutor, fine-tuned on German for this app. Download one once and it runs fully on-device.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                NavigationLink {
                    TutorModelView()
                } label: {
                    Label("Choose a tutor", decorativeSystemImage: "arrow.down.circle.fill")
                        .font(.headline)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Model Needed").themedSectionHeader()
        }
    }

    // MARK: - Generation

    /// iOS's `addToQueue`: a regular story with these settings, written later by the batch queue.
    func addToQueue() {
        topicFocused = false
        StoryQueue.shared.add(topic: trimmedTopic, level: level, genre: settings.storyGenre,
                              questionCount: settings.storyQuestionCount, kinds: settings.storyQuestionKinds)
        justQueued = true
        topic = ""
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            justQueued = false
        }
    }

    func generate() {
        guard let model = storyModel, writer?.isRunning != true else { return }
        topicFocused = false
        var record = StudyStoryRecord(topic: trimmedTopic, level: level, genre: settings.storyGenre)
        record.easyReading = easyReading
        let draft = StoryRecordDraft(record)
        let library = self.library
        // Kept only once complete (iOS deletes a stopped or failed story; here it's never saved).
        let run = StoryWriter(tutor: tutors, model: model) { library.saveWritten(draft.record) }
        writer = run
        let questionCount = settings.storyQuestionCount
        let kinds = settings.storyQuestionKinds
        let translateAfter = settings.storyTranslationEnabled

        Task {
            let work = BackgroundWork.shared
            _ = work.beginTutorWork(Self.workID, title: "Writing your story")
            // For the „story ready“ notice (iOS asks at the same moment); a „no“ changes nothing.
            await TutorStore.shared.askForNotificationsOnce()
            let pump = Task {
                while !Task.isCancelled {
                    work.updateTutorWork(Self.workID, text: run.statusText)
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
            let written = await run.writeText(for: draft, questionCount: questionCount, kinds: kinds)
            pump.cancel()
            if written {
                run.finish()
                finishedStoryID = draft.id
                GenerationNotices.post(.storyReady(title: draft.record.title))
                // The story is on screen by now; the English is written behind the reader, which
                // picks it up when it's saved.
                if translateAfter, !run.stopRequested {
                    work.updateTutorWork(Self.workID, text: "Translating")
                    _ = await run.translateIfNeeded(for: draft)
                }
            } else if case .failed(let message) = run.phase {
                logger.error("New story failed: \(message)")
                GenerationNotices.post(.storyFailed)
            }
            work.endTutorWork(Self.workID)
        }
    }
}
