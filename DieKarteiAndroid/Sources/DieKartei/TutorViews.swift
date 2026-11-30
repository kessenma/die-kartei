@testable import DieKarteiCore
import GermanVoice
import SwiftUI

// The tutor screens on Android, on the iOS app's own prompts and parsers (ConversationPrompts):
// the same system prompts, the same FIX/WHY format, the same echo guard. Only the runtime differs.

// MARK: - Settings ▸ Tutor Model

struct TutorModelView: View {
    @State var store = TutorStore.shared

    var body: some View {
        List {
            Section {
                ForEach(MLXModel.ggufTutors) { model in
                    row(model)
                }
            } footer: {
                Text("Models download from Hugging Face once, then run on the phone, offline. Pick the largest one your phone has the memory for.")
            }
            Section("Engine") {
                Button("Load the model") {
                    Task { _ = await store.ensureLoaded() }
                }
                .disabled(store.available == nil || store.state == .loading)
                if store.state == .loading {
                    // iOS's loading panel (shared, over `TutorStatus`): the tutor's ring, what's
                    // happening, elapsed time, Cancel.
                    ModelLoadingPanel(mlxService: store, showsHeader: true, headerModel: store.selected)
                } else {
                    Text(stateText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if store.threads > 0 {
                    Text("\(store.threads) threads, on the fast cores")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if let stats = store.lastStats {
                    Text("Last answer: \(stats.caption)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Tutor Model")
        .onAppear { store.refreshFiles() }
    }

    @ViewBuilder
    func row(_ model: MLXModel) -> some View {
        let onPhone = store.isOnDevice(model)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Image(model.logoName, bundle: .module)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 34, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.displayName)
                        .foregroundStyle(Color.primary)
                    Text(detail(model))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if onPhone && store.selectedID == model.rawValue {
                    Image(systemName: "checkmark")
                        .spokenAs("In use")
                }
            }
            if case .running(let bytes) = store.downloads[model], let total = model.gguf?.bytes {
                ProgressView(value: Double(bytes), total: Double(total))
                HStack {
                    Text(String(format: "%.1f of %.1f GB", Double(bytes) / 1e9, Double(total) / 1e9))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Stop") { store.cancelDownload(model) }
                        .buttonStyle(.borderless)
                }
            } else if case .waiting(let saved, let retryIn) = store.downloads[model], let total = model.gguf?.bytes {
                ProgressView(value: Double(saved), total: Double(total))
                HStack {
                    Text(String(format: "No connection. Trying again in %d s · %.1f of %.1f GB saved", retryIn,
                                Double(saved) / 1e9, Double(total) / 1e9))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Stop") { store.cancelDownload(model) }
                        .buttonStyle(.borderless)
                }
            } else if onPhone {
                HStack(spacing: 20) {
                    if store.selectedID != model.rawValue {
                        Button("Use") { store.selectedID = model.rawValue }
                    }
                    Button("Delete") { store.delete(model) }
                        .foregroundStyle(Color.red)
                }
                .buttonStyle(.borderless)
            } else {
                if case .failed(let message) = store.downloads[model] {
                    Text(message).font(.caption).foregroundStyle(Color.red)
                }
                let saved = store.partialBytes(model)
                if saved > 0, let total = model.gguf?.bytes {
                    Text(String(format: "Paused · %.1f of %.1f GB saved", Double(saved) / 1e9, Double(total) / 1e9))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button(saved > 0 ? "Resume download" : "Download") { store.download(model) }
                    .buttonStyle(.borderless)
            }
        }
    }

    func detail(_ model: MLXModel) -> String {
        let size = Double(model.gguf?.bytes ?? 0) / 1e9
        let where_ = store.isOnDevice(model) ? " · on this phone" : ""
        return String(format: "%.1f GB", size) + " · \(model.minimumRAMGB) GB RAM or more" + where_
    }

    var stateText: String {
        switch store.state {
        case .idle: store.available == nil ? "No model on this phone yet." : "Not loaded."
        case .loading: "Loading…"
        case .ready: "Loaded and ready."
        case .failed(let message): message
        }
    }
}

// MARK: - Satz prüfen

/// One sentence, one correction: the conversation's correction pass on its own.
struct SatzPruefenView: View {
    @State var store = TutorStore.shared
    @State var sentence = ""
    @State var result: ConversationPrompts.CorrectionResult?
    @State var checking = false
    @State var errorText: String?

    var body: some View {
        List {
            Section {
                TextField("Ein Satz auf Deutsch", text: $sentence, axis: .vertical)
                Button(checking ? "Prüfe…" : "Prüfen") { Task { await check() } }
                    .disabled(checking || sentence.trimmingCharacters(in: .whitespaces).isEmpty)
            } footer: {
                Text("Model: \(store.available?.displayName ?? "none — pick one in Settings ▸ Tutor Model")")
            }
            if let result {
                Section {
                    if let corrected = result.correctedText {
                        Text(corrected).font(.headline)
                        if let note = result.note {
                            Text(note).foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Richtig! Nothing to correct.").font(.headline)
                    }
                } footer: {
                    if let stats = store.lastStats { Text(stats.caption) }
                }
            }
            if let errorText {
                Section { Text(errorText).foregroundStyle(Color.red) }
            }
        }
        .navigationTitle("Satz prüfen")
        .onAppear { store.refreshFiles() }
    }

    func check() async {
        checking = true
        errorText = nil
        defer { checking = false }
        let line = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        let config = ConversationConfig(model: store.available ?? .gemma4_E2B_german)
        do {
            let raw = try await store.complete(
                system: ConversationPrompts.correctionSystemPrompt(for: config),
                user: ConversationPrompts.correctionUserPrompt(partnerLine: nil, studentLine: line),
                maxTokens: 120)
            result = ConversationPrompts.parseCorrection(raw, original: line)
        } catch {
            errorText = error.localizedDescription
        }
    }
}

// MARK: - Gespräch

/// The voice host for Android chats: the system TTS voice. `GermanVoice` reports each word as
/// it's spoken (when the engine does; Google's does) and the real end, on the main thread, so the
/// read-along highlight, the speaking state and auto-play's pacing follow the voice as on iOS.
final class AndroidSpeechOutput: SpeechOutput {
    func speak(_ text: String, slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
        GermanVoice.shared.speak(text, slow: slow, onWord: { location, length in
            onWord(NSRange(location: location, length: length))
        }, onFinish: onFinish)
    }
    func stop() { GermanVoice.shared.stop() }
    func startBackgroundNoise() {}
    func stopBackgroundNoise() {}
}

typealias AndroidConversation = ConversationSession<MemoryConversationHost>

/// A conversation with the tutor: the iOS app's own session (`ConversationSession`, shared
/// through DieKarteiCore), so the flow is the same: the tutor opens, every learner line gets the
/// correction pass (or a nudge), then the reply; hints, translations and the summary on request.
/// Spoken or typed, as Settings ▸ Conversation says. Saved as it runs (`ChatHistory`); Library ▸
/// Saved conversations reopens it.
struct GespraechView: View {
    /// A saved chat to reopen (Library ▸ Chats); nil starts at the setup.
    var resume: ChatConversationRecord? = nil
    @State var store = TutorStore.shared
    @State var scenario: ConversationScenario? = nil
    @State var session: AndroidConversation?
    /// A scenario chat's phrases to confirm first (iOS's phrase preview).
    @State var preview: PendingPhrases?
    @Environment(\.scenePhase) var scenePhase

    var body: some View {
        Group {
            if let session {
                GespraechChat(session: session) { restart() }
            } else if let preview {
                PhrasePreviewView(phrases: preview.phrases) { confirmed in begin(preview.config, with: confirmed) }
            } else {
                setup
            }
        }
        .navigationTitle(resume?.title ?? "Gespräch")
        .onAppear {
            store.refreshFiles()
            if session == nil, let resume { reopen(resume) }
        }
        .onDisappear { session?.tearDown() }
        // As iOS: time stops (and is saved) while the app is in the background.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session?.resume() } else { session?.pause() }
        }
    }

    var setup: some View {
        List {
            Section {
                Picker("Szenario", selection: $scenario) {
                    Text("Freies Gespräch").tag(ConversationScenario?.none)
                    ForEach(ConversationScenario.allCases.filter { $0 != .custom }) { s in
                        Text(s.germanTitle).tag(ConversationScenario?.some(s))
                    }
                }
                Button("Gespräch beginnen") { start() }
                    .disabled(store.available == nil)
            } footer: {
                Text(store.available.map { "Tutor: \($0.displayName)" }
                     ?? "No tutor model on this phone yet. Settings ▸ Tutor Model.")
            }
        }
    }

    func start() {
        guard let model = store.available else { return }
        var config = ConversationConfig(model: model)
        // Settings ▸ Conversation, as iOS's setup screen starts from (`ChatPrefs`).
        ChatPrefs.applyDefaults(to: &config)
        if let scenario {
            config.mode = .scenario
            config.scenario = scenario
            // As iOS: a scenario chat with phrases in rotation shows them first.
            let sample = PhraseBook.shared.sample(for: scenario)
            if !sample.isEmpty {
                preview = PendingPhrases(config: config, phrases: sample)
                return
            }
        }
        let (chat, base) = ChatHistory.shared.start(config)
        run(config, chat: chat, base: base)
    }

    /// The learner kept these phrases (iOS `begin(baseConfig:confirmed:)`): they advance in the
    /// rotation and ride in the chat (`PhraseRotation.begin`).
    func begin(_ base: ConversationConfig, with confirmed: [LearnedPhraseRecord]) {
        PhraseBook.shared.markSurfaced(confirmed)
        var config = base
        PhraseRotation.begin(&config, with: confirmed)
        preview = nil
        let (chat, base) = ChatHistory.shared.start(config)
        run(config, chat: chat, base: base)
    }

    /// A saved chat, on this phone's tutor (iOS `makeConfig`: the stored setup, this device's
    /// chat settings, this device's model).
    func reopen(_ record: ChatConversationRecord) {
        guard let model = store.available ?? record.setup.model else { return }
        var config = ConversationConfig(model: model)
        record.setup.apply(to: &config)
        ChatPrefs.applyDeviceSettings(to: &config)
        run(config, chat: ChatHistory.shared.open(record), base: record)
    }

    func run(_ config: ConversationConfig, chat: MemoryChatRecord, base: ChatConversationRecord) {
        var config = config
        // As iOS's ConversationEngine: the coach's memory primes the chat, the chat is saved after
        // every change, its time drips into today as it runs, and the summary folds into the
        // memory (and counts the conversation) when personalized coaching is on.
        CoachMemory.shared.prime(&config)
        // Due words go into the prompt, and using one in a turn counts as its review (as iOS).
        let reviewer = ChatReviews.make(for: config)
        if let reviewer { config.dueReviewWords = reviewer.dueDisplayWords }
        let host = MemoryConversationHost(
            conversation: chat,
            autoPlayReplies: ChatPrefs.bool(ChatPrefs.autoPlayRepliesKey, ChatPrefs.autoPlayRepliesDefault))
        host.onSave = { [weak host] in
            MainActor.assumeIsolated {
                if let chat = host?.conversation { ChatHistory.shared.save(chat, base: base) }
            }
        }
        host.onStudyTime = { seconds in
            MainActor.assumeIsolated { StudyLog.shared.recordTime(.conversation, seconds: seconds) }
        }
        host.onSummary = { [weak host] raw, messages, words in
            MainActor.assumeIsolated {
                CoachMemory.shared.sessionSummarized(raw: raw, messages: messages,
                                                     savedVocab: host?.conversation.savedVocab ?? [], wordsPracticed: words)
            }
        }
        let new = AndroidConversation(
            host: host,
            config: config,
            tutor: store,
            speechInput: AndroidSpeechInput(),
            speechOutput: AndroidSpeechOutput(),
            reviewer: reviewer
        )
        session = new
        new.onAppear()
    }

    func restart() {
        session?.tearDown()
        session = nil
        preview = nil
    }
}

/// A scenario chat waiting on its phrase preview.
struct PendingPhrases {
    let config: ConversationConfig
    let phrases: [LearnedPhraseRecord]
}

struct GespraechChat: View {
    let session: AndroidConversation
    let onRestart: () -> Void
    @State var draft = ""
    @State var summary: ConversationSummary?
    @State var summarizing = false

    var body: some View {
        VStack(spacing: 0) {
            List {
                ForEach(session.conversation.sortedMessages) { message in
                    bubble(message)
                }
                if session.phase == .thinking {
                    Text(session.streamingReply.isEmpty ? "…" : session.streamingReply)
                        .foregroundStyle(.secondary)
                }
                if session.phase == .loadingModel {
                    // iOS's banner (shared, over `TutorStatus`).
                    ModelLoadingBanner(service: TutorStore.shared, model: session.config.model)
                }
                if session.showModelLoadPrompt {
                    Section {
                        Button("Load \(session.config.model.displayName)") { session.confirmModelLoad() }
                        Button("Not now") { session.cancelModelLoad() }
                    }
                }
                if let repair = session.repairPrompt {
                    repairCard(repair)
                }
                if !session.hints.isEmpty || session.hintLoading {
                    hintCard
                }
                if let error = session.errorMessage {
                    Section {
                        Text(error).foregroundStyle(Color.red)
                        if session.canRetryReply {
                            Button("Try again") { session.retryReply() }
                        }
                    }
                }
                if let summary = summary ?? session.conversation.summary {
                    summaryCard(summary)
                }
            }
            composer
        }
        .toolbar {
            Button("Ende") { Task { await end() } }
                .disabled(session.isBusy || summarizing || session.conversation.messages.count < 2)
            Button("Neu") { onRestart() }
                .disabled(session.isBusy)
        }
    }

    var composer: some View {
        VStack(spacing: 8) {
            if session.inputMode == .speak {
                speakComposer
            } else {
                typeComposer
            }
        }
        .padding()
    }

    /// iOS's mic: tap to talk, tap to send; a mark or a do-over while talking.
    var speakComposer: some View {
        let ear = session.speechRecognizer
        return VStack(spacing: 8) {
            if ear.isRecording {
                Text(ear.transcript.isEmpty ? "Ich höre zu…" : ear.transcript)
                    .foregroundStyle(ear.transcript.isEmpty ? Color.secondary : Color.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 20) {
                    Button(".") { session.addPunctuation(".") }
                    Button("?") { session.addPunctuation("?") }
                    Button("Neu sagen") { session.restartRecording() }
                    Spacer()
                    ProgressView(value: ear.level).frame(width: 80)
                }
                .buttonStyle(.borderless)
            }
            if !ear.isRecording, let problem = ear.unavailableMessage {
                Text(problem).font(.caption).foregroundStyle(Color.orange)
            }
            HStack {
                Button("Tipp") { session.requestHints() }
                    .disabled(session.isBusy || session.hintLoading || ear.isRecording)
                Spacer()
                Button { session.toggleRecording() } label: {
                    Image(systemName: ear.isRecording ? "stop.fill" : "mic.fill").spokenAs(ear.isRecording ? "Stop recording" : "Speak")
                        .font(.title)
                        .padding(14)
                        .background(Circle().fill(ear.isRecording ? Color.red.opacity(0.2) : Color.blue.opacity(0.15)))
                }
                .buttonStyle(.borderless)
                .disabled(!ear.isRecording && session.phase != .idle)
                Spacer()
                Button { session.setInputMode(.type) } label: {
                    Image(systemName: "keyboard").spokenAs("Type instead")
                }
                .buttonStyle(.borderless)
                .disabled(ear.isRecording)
            }
        }
    }

    var typeComposer: some View {
        HStack {
            Button("Tipp") { session.requestHints() }
                .disabled(session.isBusy || session.hintLoading)
            TextField(session.repairPrompt != nil ? "Versuch es noch einmal" : "Deine Antwort", text: $draft)
                .textFieldStyle(.roundedBorder)
            Button("Senden") {
                if session.submitTyped(draft) { draft = "" }
            }
            .disabled(!session.canSubmitTyped || draft.trimmingCharacters(in: .whitespaces).isEmpty)
            Button { session.setInputMode(.speak) } label: {
                Image(systemName: "mic.fill").spokenAs("Speak instead")
            }
            .buttonStyle(.borderless)
        }
    }

    @ViewBuilder
    func bubble(_ message: MemoryChatMessage) -> some View {
        VStack(alignment: message.isUser ? .trailing : .leading, spacing: 4) {
            Text(message.text)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12)
                    .fill(message.isUser ? Color.blue.opacity(0.15) : Color.gray.opacity(0.15)))
            if message.isUser {
                correction(message)
            } else {
                if session.shouldShowTranslation(message), let english = message.translationText {
                    Text(english).font(.caption).foregroundStyle(.secondary)
                } else if session.isTranslating(message) {
                    Text("Übersetze…").font(.caption).foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 16) {
                        Button("Übersetzen") { session.revealTranslation(message) }
                        // Stopp while this reply is being read: the voice now reports its real
                        // end, so the label comes back when it stops talking.
                        if session.speakingMessageID == message.id {
                            Button("Stopp") { session.stopPlayback() }
                        } else {
                            Button("Vorlesen") { session.play(message, slow: false) }
                        }
                    }
                    .font(.caption)
                    .buttonStyle(.borderless)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: message.isUser ? .trailing : .leading)
    }

    @ViewBuilder
    func correction(_ message: MemoryChatMessage) -> some View {
        if session.activeRepairMessageID == message.id {
            EmptyView()   // the nudge card below asks first; the fix stays hidden
        } else if let fixed = message.correctedText {
            Text("✎ \(fixed)").font(.subheadline).foregroundStyle(Color.orange)
            // Settings ▸ Conversation ▸ the English under a correction, as iOS: filled in after the
            // turn (or, for a reopened chat, once the model is ready).
            if session.shouldShowCorrectionTranslation(message) {
                if let meaning = message.correctionTranslationText, !meaning.isEmpty {
                    Text(meaning).font(.caption).foregroundStyle(.secondary)
                } else if session.isTranslatingCorrection(message) {
                    Text("Translating…").font(.caption2).foregroundStyle(.secondary)
                }
            }
            if let note = message.correctionNote {
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
            if message.selfCorrected {
                Text("Selbst korrigiert ✓").font(.caption).foregroundStyle(Color.green)
            }
        } else if message.confirmedClean {
            Text("✓").font(.caption).foregroundStyle(Color.green)
        }
        if !message.reviewedWords.isEmpty {
            Text("↻ reviewed: \(message.reviewedWords.joined(separator: ", "))")
                .font(.caption2)
                .foregroundStyle(Color.blue)
        }
    }

    func repairCard(_ repair: RepairPrompt) -> some View {
        Section("Fast!") {
            Text(repair.hint)
            if repair.revealed {
                Text(repair.target).font(.headline)
                if let note = repair.note { Text(note).font(.caption).foregroundStyle(.secondary) }
            }
            if let heard = repair.heardText, repair.matched == false {
                Text("Du hast geschrieben: \(heard)").font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 16) {
                if !repair.revealed { Button("Lösung zeigen") { session.revealRepair() } }
                Button("Weiter") { session.skipRepair() }
            }
            .buttonStyle(.borderless)
        }
    }

    var hintCard: some View {
        Section("Was könntest du sagen?") {
            if session.hintLoading {
                Text("…").foregroundStyle(.secondary)
            }
            ForEach(session.hints) { hint in
                Button {
                    draft = hint.german
                    session.clearHints()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(hint.german).foregroundStyle(Color.primary)
                        if let english = hint.english {
                            Text(english).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    func summaryCard(_ summary: ConversationSummary) -> some View {
        SummaryCard(summary: summary)
    }

    func end() async {
        summarizing = true
        summary = await session.endAndSummarize()
        summarizing = false
    }
}

/// A chat's coaching report (iOS `ConversationSummaryView`, in short).
struct SummaryCard: View {
    let summary: ConversationSummary

    var body: some View {
        Section("Zusammenfassung") {
            ForEach(summary.strengths, id: \.self) { Text("👍 \($0)") }
            ForEach(summary.improvements, id: \.self) { Text("→ \($0)") }
            if !summary.patternNote.isEmpty {
                Text(summary.patternNote).font(.caption).foregroundStyle(.secondary)
            }
            Text("\(summary.turnCount) turns · \(summary.correctionCount) corrections")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
