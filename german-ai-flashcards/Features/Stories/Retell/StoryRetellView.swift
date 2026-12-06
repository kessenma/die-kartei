//
//  StoryRetellView.swift
//  german-ai-flashcards
//
//  Nacherzählen · Retell the story (docs/ON_DEVICE_AI.md ▸ 5). The story's text hides (a
//  press-and-hold "kurz zeigen" peeks), its pictures stay as cues in order, and the learner
//  retells it in a few German sentences: typed, spoken (the transcript is confirmed first) or,
//  on an iPad, by Pencil (read with "Read my handwriting" and confirmed line by line). "Prüfen"
//  runs the Schreiben check (`WritingCheckRunner`, the Aufsatz gates) on the sentences; then the
//  story's key points are ticked Ja · Teilweise · Nein by the learner, and "Text zeigen" brings
//  the story back to compare. Fertig credits the day and hands one-word fixes to the coach (when
//  stories feed the coach), as the story quiz's written answers do.
//
//  The rules are in StoryRetell.swift (core, tested); this screen only shows them. Nothing of
//  the attempt is kept with the story; the draft is kept on this device until Fertig.
//

import SwiftData
import SwiftUI

struct StoryRetellView: View {
    @Bindable var story: StudyStory
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appTheme) private var appTheme
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State var text = ""
    @State var step = StoryRetell.Step()
    @State var runner = WritingCheckRunner()
    @State var peeking = false
    @State var scrollTarget: String?
    @State private var startedAt = Date()
    @State private var restored = false
    @FocusState private var editorFocused: Bool

    // Spoken: the recognizer's transcript waits in `heard` until the learner takes it.
    @State var recognizer = SpeechRecognitionService()
    @State var heard: String?
    @State var speechError: String?

    // Pencil (iPad): the ink lives here while the screen is up, never on disk.
    @State var showPencil = false
    @State var pencilInk: Data?

    #if DEBUG
    /// `-stories.debugRetell nopictures`: the word cues on the seeded (illustrated) story.
    @State var debugHidesPictures = false
    /// `-stories.debugRetell notutor`: the screen as on a device with no tutor.
    @State var debugNoTutor = false
    #endif

    private var draft: StoryRetell.Draft { StoryRetell.draft(text) }
    private var points: [String] { story.keyPoints }

    private var theme: ModelTheme {
        StoryStudyService.followUpModel(wrote: story.model, fallback: modelManager.selectedStoryModel).theme
    }

    private var cues: StoryRetell.Cues {
        var images = story.images
        #if DEBUG
        if debugHidesPictures { images = [] }
        #endif
        return StoryRetell.cues(images: images, glossary: story.glossary, storyText: story.storyText)
    }

    var body: some View {
        ScrollViewReader { proxy in
        List {
            headerSection.themedListRow()
            cueSection
            if step.phase == .writing {
                writingSection.themedListRow()
                checkSection.themedListRow()
            } else {
                sentencesSection.themedListRow()
                keyPointsSection.themedListRow().id("keypoints")
                if step.textShown { storyTextSection.themedListRow().id("storytext") }
                finishSection
            }
        }
        // Text zeigen brings the story into view; the DEBUG states scroll to what they show.
        .onChange(of: scrollTarget) { _, target in
            guard let target else { return }
            withAnimation { proxy.scrollTo(target, anchor: .top) }
            scrollTarget = nil
        }
        .onChange(of: step.textShown) { _, shown in
            if shown { scrollTarget = "storytext" }
        }
        }
        .tint(appTheme.accent(model: theme))
        .themedListScreen()
        .navigationTitle("Nacherzählen")
        .navigationBarTitleDisplayMode(.inline)
        .memoryContext("Story retell")
        .toolbar {
            if step.phase == .checked {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig", action: finish)
                }
            }
        }
        .overlay { if peeking { peekOverlay } }
        .animation(.easeOut(duration: 0.15), value: peeking)
        .sheet(isPresented: $showPencil) {
            StoryRetellPencilSheet(ink: $pencilInk, typedText: text, accent: theme.accent) { taken in
                text = taken
            } onCheck: {
                runCheck()
            }
            .presentationSizing(.page)
        }
        .onAppear {
            SyncInUse.begin(story.id)
            restoreDraft()
            #if DEBUG
            applyDebugState()
            #endif
        }
        .onDisappear {
            SyncInUse.end(story.id)
            recognizer.cancel()
            runner.cancel()
        }
        .onChange(of: text) { _, newValue in saveDraft(newValue) }
    }

    // MARK: - Header and peek

    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(story.title)
                    .font(.title3.weight(.bold))
                HStack(spacing: 8) {
                    CEFRLevelChip(level: story.level)
                    ViewThatFits(in: .horizontal) {
                        Text(step.textShown ? "Text gezeigt · shown" : "Text verborgen · hidden")
                        Text(step.textShown ? "Text gezeigt" : "Text verborgen")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    Spacer(minLength: 4)
                    if !step.textShown { peekButton }
                }
            }
            .padding(.vertical, 2)
        }
    }

    /// Hold to see the text; it hides again on letting go.
    private var peekButton: some View {
        Label("kurz zeigen", systemImage: "eye")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.tint.opacity(0.12), in: Capsule())
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: .infinity, maximumDistance: 80, perform: {}, onPressingChanged: { pressing in
                if pressing, !peeking { step.peeks += 1 }
                peeking = pressing
            })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Kurz zeigen: hold to see the story")
            .accessibilityAction(named: "Show the story for a moment") {
                step.peeks += 1
                peeking = true
                Task {
                    try? await Task.sleep(for: .seconds(4))
                    peeking = false
                }
            }
    }

    private var peekOverlay: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Kurz gezeigt · Let go to hide it", systemImage: "eye")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(story.storyText)
                .font(sizeClass == .regular ? .body : .callout)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: 700, maxHeight: .infinity, alignment: .top)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 18, y: 6)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .allowsHitTesting(false)
        .transition(.opacity)
    }

    // MARK: - Cues

    @ViewBuilder
    private var cueSection: some View {
        switch cues {
        case .pictures(let records):
            Section {
                StoryRetellPictureStrip(records: records, storyID: story.id, accent: theme.accent,
                                        side: sizeClass == .regular ? 150 : 96)
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
            } header: {
                Text("Bilder · Pictures, in order").themedSectionHeader()
            }
            .themedListRow()
        case .words(let words):
            Section {
                StoryRetellWordCues(words: words)
            } header: {
                Text("Wörter · Words from the story, in order").themedSectionHeader()
            }
            .themedListRow()
        case .none:
            EmptyView()
        }
    }

    // MARK: - Writing

    private var writingSection: some View {
        Section {
            TextField("Erzähl die Geschichte nach …", text: $text, axis: .vertical)
                .lineLimit(sizeClass == .regular ? 6...14 : 4...14)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.sentences)
                .focused($editorFocused)
                .padding(.vertical, 4)
            if let hint = draft.hint {
                Text(hint).font(.caption).foregroundStyle(.secondary)
            }
            if recognizer.isRecording {
                recordingCard
            } else if heard != nil {
                heardCard
            }
            if let speechError {
                Text(speechError).font(.caption).foregroundStyle(.orange)
            }
            inputButtons
        } header: {
            Text("Deine Nacherzählung · \(StoryRetell.targetSentences.lowerBound)–\(StoryRetell.targetSentences.upperBound) Sätze").themedSectionHeader()
        }
    }

    private var inputButtons: some View {
        HStack(spacing: 10) {
            Button(action: toggleSpeech) {
                Label(recognizer.isRecording ? "Stopp" : "Sprechen",
                      systemImage: recognizer.isRecording ? "stop.circle.fill" : "mic")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .foregroundStyle(recognizer.isRecording ? Color.red : Color.primary)
                    .background(Color(.tertiarySystemFill), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(runner.phase.isRunning)
            if ThisDevice.kind == .iPad {
                Button {
                    editorFocused = false
                    showPencil = true
                } label: {
                    Label("Stift", systemImage: "pencil")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .foregroundStyle(Color.primary)
                        .background(Color(.tertiarySystemFill), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(runner.phase.isRunning || recognizer.isRecording)
            }
        }
        .padding(.vertical, 2)
    }

    private var recordingCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Hört zu · Listening", systemImage: "waveform")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.red)
            Text(recognizer.transcript.isEmpty ? "Sprich jetzt …" : recognizer.transcript)
                .font(.callout)
                .foregroundStyle(recognizer.transcript.isEmpty ? .secondary : .primary)
            RecordingControls(
                onPeriod: { recognizer.appendPunctuation(".") },
                onQuestion: { recognizer.appendPunctuation("?") },
                onComma: { recognizer.appendPunctuation(",") },
                onRestart: { recognizer.restart() }
            )
            .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 4)
    }

    /// The transcript, to fix before it joins the text: the recognizer is never told the story,
    /// so it hears what was said, not what should have been.
    private var heardCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Gehört · Heard. Fix it, then add it", systemImage: "text.bubble")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tint)
            TextField("", text: Binding(get: { heard ?? "" }, set: { heard = $0 }), axis: .vertical)
                .lineLimit(2...6)
                .autocorrectionDisabled()
                .padding(8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            HStack(spacing: 10) {
                Button {
                    text = StoryRetell.appending(heard ?? "", to: text)
                    heard = nil
                } label: {
                    Label("Übernehmen · Add it", systemImage: "text.append")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled((heard ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Verwerfen") { heard = nil }
                    .buttonStyle(.bordered)
            }
        }
        .padding(.vertical, 4)
    }

    private var checkSection: some View {
        Section {
            if tutorAvailable {
                VStack(alignment: .leading, spacing: 8) {
                    Button(action: runCheck) {
                        HStack(spacing: 8) {
                            if runner.phase.isRunning { ProgressView().tint(.white) }
                            Text(runner.phase.isRunning ? "Prüft … · Checking" : draft.buttonTitle)
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .background(theme.linear, in: RoundedRectangle(cornerRadius: appTheme.innerRadius(14), style: .continuous))
                        .opacity(canCheck || runner.phase.isRunning ? 1 : 0.45)
                    }
                    .buttonStyle(.plain)
                    // Not `.disabled` while running: that would dim the running check.
                    .disabled(!canCheck && !runner.phase.isRunning)
                    Group {
                        if let status = runner.statusText {
                            Text(status)
                        } else if heard != nil {
                            Text("Add or drop what you said first.")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No tutor is downloaded here, so your sentences can't be checked. You can still tick the key points and compare with the text.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Ohne Prüfung weiter · Key points only") {
                        editorFocused = false
                        step.skipCheck(points: points.count)
                    }
                    .buttonStyle(.bordered)
                    .disabled(!draft.canCheck)
                }
            }
        } footer: {
            Text("The tutor checks your German sentence by sentence, as in Aufsatz; it never judges whether the story is right. Spoken or handwritten text is shown to you to fix first.")
                .font(.caption2)
        }
    }

    // MARK: - After the check

    private var sentencesSection: some View {
        Section {
            if let check = step.check {
                ForEach(check.sentences) { sentence in
                    StoryRetellSentenceRow(sentence: sentence)
                }
                if draft.leftOut > 0 {
                    Text("\(draft.leftOut) more \(draft.leftOut == 1 ? "sentence was" : "sentences were") not checked.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text(text)
                    .font(.callout)
                Text("Not checked: no tutor here.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Button("Ändern · Edit my text") { step.edit() }
                .font(.caption.weight(.medium))
        } header: {
            Text("Deine Sätze · Your sentences").themedSectionHeader()
        } footer: {
            if let check = step.check {
                VStack(alignment: .leading, spacing: 4) {
                    Text(StoryRetell.summary(check))
                    if let comment = check.comment { Text(comment).italic() }
                }
                .font(.caption2)
            }
        }
    }

    private var keyPointsSection: some View {
        Section {
            if points.isEmpty {
                Text("This story has no key points. Compare with the text instead.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                KeyPointTicks(points: points, ticks: Binding(
                    get: { step.ticks },
                    set: { new in
                        for (index, value) in new.enumerated() {
                            if let value, step.ticks.indices.contains(index) ? step.ticks[index] != value : true {
                                step.tick(index, value, points: points.count)
                            }
                        }
                    }
                ), disabled: step.phase == .done)
            }
        } header: {
            HStack {
                Text("Kernpunkte · Did you cover them?").themedSectionHeader()
                Spacer()
                if step.ticks.contains(where: { $0 != nil }) {
                    Text("\(HoerenStats.halfString(step.halves)) of \(points.count)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                }
            }
        } footer: {
            if !points.isEmpty {
                Text("You tick these; the tutor doesn't. A point you told differently still counts.")
                    .font(.caption2)
            }
        }
    }

    private var storyTextSection: some View {
        Section {
            Text(story.storyText)
                .font(.callout)
                .textSelection(.enabled)
        } header: {
            Text("Die Geschichte · The story").themedSectionHeader()
        }
    }

    private var finishSection: some View {
        Section {
            HStack(spacing: 12) {
                Button {
                    step.textShown.toggle()
                } label: {
                    Text(step.textShown ? "Text verbergen" : "Text zeigen")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: appTheme.innerRadius(14), style: .continuous))
                }
                .buttonStyle(.plain)
                Button(action: finish) {
                    Text("Fertig")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .background(theme.linear, in: RoundedRectangle(cornerRadius: appTheme.innerRadius(14), style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!step.canFinish)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        } footer: {
            Text(coachFooter).font(.caption2)
        }
    }

    private var coachFooter: String {
        let fixes = StoryRetell.coachCorrections(step.check).count
        guard modelManager.storyFeedsCoach, fixes > 0 else {
            return "Fertig counts your sentences as writing for today."
        }
        return "Fertig counts your sentences as writing for today, and \(fixes == 1 ? "the one-word fix goes" : "the \(fixes) one-word fixes go") to the coach, as in Aufsatz."
    }

    // MARK: - Actions

    private var tutorModel: MLXModel? {
        StoryRetell.preferredTutor(story: story.model, allowed: WritingTutorPick.options,
                                   fallback: WritingTutorPick.current(modelManager))
    }

    var tutorAvailable: Bool {
        #if DEBUG
        if debugNoTutor { return false }
        if StoryRetellDebug.state != nil || WritingCannedTutor.isRequested { return true }
        #endif
        return tutorModel != nil
    }

    private func makeTutor() -> WritingTutor? {
        #if DEBUG
        if debugNoTutor { return nil }
        if let canned = StoryRetellDebug.cannedTutor() { return canned }
        if WritingCannedTutor.isRequested { return WritingCannedTutor() }
        #endif
        return tutorModel.map { WritingMLXTutor(service: mlxService, model: $0) }
    }

    private var canCheck: Bool {
        draft.canCheck && tutorAvailable && !runner.phase.isRunning && !recognizer.isRecording && heard == nil
    }

    func runCheck() {
        guard draft.canCheck, !runner.phase.isRunning, let tutor = makeTutor() else { return }
        editorFocused = false
        heard = nil
        let entry = StoryRetell.checkEntry(title: story.title, level: story.level, text: text)
        let pointCount = points.count
        let context = modelContext
        Task {
            await runner.run(entry: entry, tutor: tutor,
                             memoryHint: { LearnerMemoryService.correctionHint(in: context) }) { check, checked in
                step.checked(check, text: checked, points: pointCount)
            }
        }
    }

    private func toggleSpeech() {
        if recognizer.isRecording {
            recognizer.stop()
            return
        }
        editorFocused = false
        speechError = nil
        Task {
            guard await recognizer.requestAuthorization() else {
                switch recognizer.availability {
                case .denied(let why), .unavailable(let why): speechError = why
                default: speechError = "Speech recognition isn't available."
                }
                return
            }
            recognizer.start { final in
                heard = final.isEmpty ? nil : final
            }
            if case .unavailable(let why) = recognizer.availability { speechError = why }
        }
    }

    /// Credits the day and hands the one-word fixes to the coach, once, then leaves.
    private func finish() {
        guard step.finish() else { return }
        recognizer.cancel()
        StoryRetellRecorder.finish(check: step.check,
                                   text: step.check == nil ? text : draft.checkedText,
                                   seconds: Int(Date().timeIntervalSince(startedAt)),
                                   feedsCoach: modelManager.storyFeedsCoach, in: modelContext)
        clearDraft()
        dismiss()
    }

    // MARK: - The draft (this device only)

    private static let draftStoryKey = "stories.retellDraft.storyID"
    private static let draftTextKey = "stories.retellDraft.text"

    private func restoreDraft() {
        guard !restored else { return }
        restored = true
        let defaults = UserDefaults.standard
        if defaults.string(forKey: Self.draftStoryKey) == story.id.uuidString,
           let saved = defaults.string(forKey: Self.draftTextKey), text.isEmpty {
            text = saved
        }
    }

    private func saveDraft(_ value: String) {
        guard restored, step.phase != .done else { return }
        let defaults = UserDefaults.standard
        if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if defaults.string(forKey: Self.draftStoryKey) == story.id.uuidString { clearDraft() }
            return
        }
        defaults.set(story.id.uuidString, forKey: Self.draftStoryKey)
        defaults.set(value, forKey: Self.draftTextKey)
    }

    private func clearDraft() {
        UserDefaults.standard.removeObject(forKey: Self.draftStoryKey)
        UserDefaults.standard.removeObject(forKey: Self.draftTextKey)
    }
}
