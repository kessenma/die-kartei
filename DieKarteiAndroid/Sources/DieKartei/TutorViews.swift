@testable import DieKarteiCore
import GermanVoice
import SwiftUI

// The tutor screens on Android, on the iOS app's own prompts and parsers (ConversationPrompts):
// the same system prompts, the same FIX/WHY format, the same echo guard. Only the runtime differs.

// MARK: - Settings ▸ Model & Downloads

/// Settings ▸ Model & Downloads (iOS's `ModelSettingsScreen`, headed "Model"): the GGUF tutors to
/// download, pick and load, with iOS's advice for the phone's RAM (`TutorAdvice`, shared): the
/// strongest tutor that fits is Recommended and listed first, one over the phone's tier says „May
/// struggle“, and the shared memory check comes up before it downloads or loads.
struct TutorModelView: View {
    @State var store = TutorStore.shared
    @State var memoryCheck: MemoryCheckRequest?

    var advice: TutorAdvice { DeviceCapability.tutorAdvice }

    var body: some View {
        List {
            SettingsHeader(icon: "cpu", title: "Model")
            Section {
                HStack {
                    Label("This phone", decorativeSystemImage: "memorychip")
                    Spacer()
                    Text("\(advice.ramGB) GB RAM")
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text(phoneFooter)
            }
            Section {
                ForEach(advice.ordered) { model in
                    row(model)
                }
            } footer: {
                Text(tutorsFooter)
            }
            Section("Engine") {
                Button("Load the model") { requestLoad() }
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
                #if DEBUG
                // Engine numbers are for development; iOS doesn't show learners any either.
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
                Text(memoryDebugLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                #endif
            }
            // Parakeet: Android's optional speech recognizer (docs/SPRECHSPIELE.md ▸ C).
            ParakeetModelSection()
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.refreshFiles() }
        .sheet(item: $memoryCheck) { request in
            MemoryCheckSheet(
                model: request.model,
                alternative: advice.lead ?? request.model,
                onUseAnyway: { go(request) },
                onUseAlternative: { useInstead($0, after: request) }
            )
        }
    }

    var phoneFooter: String {
        advice.oversizedCount > 0
            ? "A tutor marked “May struggle” needs more memory than this phone has. You can still try one; "
              + "the memory check spells out the trade before anything downloads."
            : "Every tutor fits this phone's memory."
    }

    var tutorsFooter: String {
        let source = "Models download from Hugging Face once, then run on the phone, offline."
        guard let lead = advice.lead else { return source }
        return source + " \(lead.rawValue) is the strongest one that fits this phone's memory."
    }

    #if DEBUG
    var memoryDebugLine: String {
        let facts = DeviceFacts.shared
        let pretend = DeviceCapability.debugRAMGB.map { " · pretending \($0) GB" } ?? ""
        return String(format: "Memory: %.1f GB free of %.1f GB", Double(facts.availableMemoryBytes) / 1_073_741_824,
                      Double(facts.totalMemoryBytes) / 1_073_741_824) + (facts.isLowOnMemory ? " · low" : "") + pretend
    }
    #endif

    // MARK: Memory check (iOS's `requestLoad`)

    /// Downloads, after the memory check when the tutor is over this phone's tier. Asked before
    /// every such download, as iOS asks before every such load: it's gigabytes.
    func requestDownload(_ model: MLXModel) {
        if advice.needsMemoryCheck(model) {
            memoryCheck = MemoryCheckRequest(model: model, action: .download)
        } else {
            store.download(model)
        }
    }

    /// Picks a tutor on the phone; one over the tier asks first unless “Use It Anyway” was chosen.
    func requestUse(_ model: MLXModel) {
        if advice.refusesLoad(model, optedIn: store.allowsOversizedModels) {
            memoryCheck = MemoryCheckRequest(model: model, action: .use)
        } else {
            store.selectedID = model.rawValue
        }
    }

    func requestLoad() {
        if let model = store.available, advice.refusesLoad(model, optedIn: store.allowsOversizedModels) {
            memoryCheck = MemoryCheckRequest(model: model, action: .load)
        } else {
            Task { _ = await store.ensureLoaded() }
        }
    }

    func go(_ request: MemoryCheckRequest) {
        switch request.action {
        case .download: store.download(request.model)
        case .use: store.selectedID = request.model.rawValue
        case .load: Task { _ = await store.ensureLoaded() }
        }
    }

    /// „Use … Instead“: picks the recommended tutor, downloading it if it isn't on the phone.
    func useInstead(_ model: MLXModel, after request: MemoryCheckRequest) {
        store.selectedID = model.rawValue
        if !store.isOnDevice(model) {
            store.download(model)
        } else if request.action == .load {
            Task { _ = await store.ensureLoaded() }
        }
    }

    func tag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2)
            .fontWeight(.semibold)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color.opacity(0.14))
            .foregroundStyle(color)
            .clipShape(Capsule())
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
                    if model == advice.lead {
                        HStack { tag("Recommended", color: Color.accentColor) }
                    } else if advice.needsMemoryCheck(model) {
                        // Still tappable: the tag says the row is a knowing trade (iOS).
                        HStack { tag("May struggle", color: Color.orange) }
                    }
                    Text(detail(model))
                        .font(.caption)
                        .foregroundStyle(advice.fits(model) ? Color.secondary : Color.orange)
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
                        Button("Use") { requestUse(model) }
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
                Button(saved > 0 ? "Resume download" : "Download") { requestDownload(model) }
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

/// What the memory check was opened for, so „Use It Anyway“ carries it out.
struct MemoryCheckRequest: Identifiable {
    enum Action { case download, use, load }
    let id = UUID()
    let model: MLXModel
    let action: Action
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
                Text("Model: \(store.available?.displayName ?? "none — pick one in Settings ▸ Model & Downloads")")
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
                    #if DEBUG
                    // Engine numbers are for development, as on the model screen.
                    if let stats = store.lastStats { Text(stats.caption) }
                    #endif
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

typealias AndroidConversation = ConversationSession<MemoryConversationHost>
/// iOS's name for a running chat, so linked iOS views typed on it (`StammtischBar`) compile here.
typealias ConversationEngine = AndroidConversation

/// A conversation with the tutor: the iOS app's own session (`ConversationSession`, shared
/// through DieKarteiCore), so the flow is the same: the tutor opens, every learner line gets the
/// correction pass (or a nudge), then the reply; hints, translations and the summary on request.
/// Spoken or typed, as Settings ▸ Conversation says. Saved as it runs (`ChatHistory`); Library ▸
/// Saved conversations reopens it.
struct GespraechView: View {
    /// A saved chat to reopen (Library ▸ Chats); nil starts at the setup.
    var resume: ChatConversationRecord? = nil
    /// Job prep: the setup is locked to Interview, with no type picker (iOS `fixedMode: .interview`).
    var fixedInterview = false
    /// Job prep ▸ a posting ▸ „Practice an interview“: its text and details filled in, and the chat
    /// linked to it (iOS `initialCapture` + `jobPostingID`).
    var posting: JobPostingRecord? = nil
    /// Home ▸ This Week ▸ Weekly recap: a freestyle chat on these weak structures starts at once,
    /// as iOS's recap does (`WeekInReviewSection.startRecap`).
    var recapFocuses: [GrammarFocus]? = nil
    /// A chat's own name where iOS gives it one (the recap's „Wochenrückblick“).
    @State var chatTitle: String?
    @State var store = TutorStore.shared
    @State var session: AndroidConversation?
    @State var host: MemoryConversationHost?
    /// A scenario chat's phrases to confirm first (iOS's phrase preview).
    @State var preview: PendingPhrases?
    @Environment(\.scenePhase) var scenePhase

    // The setup (iOS `ConversationSetupView`): this chat's choices and the shared rules over them
    // (`ConversationSetupChoices`), iOS's own sections (`ConversationSetupSections`, linked), and
    // the interview's posting. The decks are the Library's (`DeckLibrary`).
    @State var choices = ConversationSetupChoices.defaults()
    @State var deckChoices: [ChatDeckChoice] = []
    @AppStorage(ChatPrefs.learnerNameKey) var learnerName = ""
    @FocusState var nameFocused: Bool
    @State var jobPostingText = ""
    @State var jobTitleText = ""
    @State var jobCompanyText = ""
    @State var jobLocationText = ""
    @State var showBudgetInfo = false
    @State var listenerPhrasesSaved = false
    @AppStorage("interviewRoundDefault") var interviewRoundRaw = InterviewRound.screening.rawValue
    @AppStorage("interviewFormatDefault") var interviewFormatRaw = InterviewFormat.video.rawValue
    /// iOS's „Use my résumé“ (Job prep ▸ Lebenslauf; on this phone only).
    @State var useResume = true
    @State var prefilled = false
    @State var jobPrep = JobPrepLibrary.shared

    var body: some View {
        Group {
            if let session, let host {
                GespraechChat(session: session, host: host) { restart() }
            } else if let preview {
                PhrasePreviewView(phrases: preview.phrases) { confirmed in begin(preview.config, with: confirmed) }
            } else {
                setup
            }
        }
        // As iOS: the chat's own name (the scenario, the job, "Freies Gespräch") heads it.
        .navigationTitle(chatTitle ?? session?.config.displayTitle ?? resume?.title ?? "New Conversation")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.refreshFiles()
            if session == nil, let resume { reopen(resume) }
            if session == nil, !prefilled, let recapFocuses { startRecap(recapFocuses) }
            if session == nil, !prefilled {
                prefilled = true
                if fixedInterview || posting != nil { choices.mode = .interview }
                if let posting {
                    jobPostingText = posting.text
                    jobTitleText = posting.title
                    jobCompanyText = posting.company ?? ""
                    jobLocationText = posting.location ?? ""
                }
            }
        }
        .onDisappear {
            session?.tearDown()
            // Parakeet stays loaded only while a chat is open (docs/SPRECHSPIELE.md ▸ C ▸ Memory).
            GermanListener.release()
        }
        // As iOS: time stops (and is saved) while the app is in the background.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session?.resume() } else { session?.pause() }
        }
    }

    var interviewRound: InterviewRound { InterviewRound(rawValue: interviewRoundRaw) ?? .screening }
    var interviewFormat: InterviewFormat { InterviewFormat(rawValue: interviewFormatRaw) ?? .video }

    /// The posting as the recruiter will get it, before the cap.
    var jobDescriptionText: String { jobPostingText.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// The tutor's posting budget, less the Kurzprofil's slice when the résumé rides along (as iOS).
    var jobContextCap: Int { JobContextBudget.characters(for: store.available ?? .gemma4_E2B_german) - resumeSlice }

    /// The résumé when it has a Kurzprofil (iOS's `resume`).
    var interviewResume: ResumeRecord? { jobPrep.resume.flatMap { $0.kurzprofil.isEmpty ? nil : $0 } }
    var resumeSlice: Int {
        choices.mode == .interview && useResume && interviewResume != nil ? ResumePrompts.kurzprofilSlice(saver: false) : 0
    }

    var canStart: Bool {
        guard store.available != nil else { return false }
        // With the résumé, a posting is optional: a general "tell me about yourself" interview.
        return choices.canStart(hasPosting: !jobDescriptionText.isEmpty, hasResume: useResume && interviewResume != nil)
    }

    /// Active phrases the chosen scenario works in (iOS's count beside „Phrases for this scenario“).
    var phraseCount: Int {
        PhraseBook.shared.phrases.filter { $0.isActive && $0.applies(to: choices.scenario) }.count
    }

    /// iOS's "Conversation Options" form, section for section. The model picker is left out:
    /// Android chats on the one tutor chosen in Settings ▸ Model & Downloads, named at the end.
    var setup: some View {
        List {
            if !fixedInterview {
                ConversationTypeSection(mode: $choices.mode).themedListRow()
            }

            if choices.mode == .decks {
                DeckMultiSelectSection(decks: deckChoices, selectedIDs: $choices.deckIDs)
                    .themedListRow()
            }

            if choices.mode == .scenario {
                ConversationScenarioSection(
                    scenario: $choices.scenario,
                    customScenario: $choices.customScenario,
                    phraseCount: phraseCount,
                    phraseLibrary: { PhraseLibraryDestination(anchorScenario: $0) }
                )
                .themedListRow()
            }

            if choices.mode == .interview {
                interviewSection
                resumeSection
                interviewStyleSection
            }

            if choices.mode == .freestyle {
                // iOS's Stammtisch section (shared); the listener phrases go to the Phrasen deck.
                StammtischSection(stammtisch: $choices.stammtisch, timer: $choices.stammtischTimer,
                                  seconds: $choices.stammtischSeconds, noise: $choices.stammtischNoise,
                                  listenerPhrasesSaved: $listenerPhrasesSaved) {
                    DeckLibrary.shared.addToPhraseDeck(StammtischTopics.listenerPhrases)
                }
                .themedListRow()
            }

            GrammarFocusPickerSection(selected: $choices.focus).themedListRow()

            ConversationLevelSection(level: $choices.level, formality: $choices.formality,
                                     learnerName: $learnerName, nameFocus: $nameFocused)
                .themedListRow()

            ConversationInputSection(inputMode: $choices.inputMode).themedListRow()
            ConversationVoiceSection().themedListRow()

            ConversationLearningAidsSection(autoHints: $choices.autoHints, voiceSettings: VoiceSettingsDestination())
                .themedListRow()

            Section {
                Text(store.available.map { "\($0.displayName)" }
                     ?? "No tutor model on this phone yet. Settings ▸ Model & Downloads.")
            } header: {
                Text("Conversation model").themedSectionHeader()
            } footer: {
                Text("Chats use the tutor chosen in Settings ▸ Model & Downloads.")
                    .font(.caption2)
            }
            .themedListRow()
        }
        .themedListScreen()
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Start") { start() }
                    .fontWeight(.semibold)
                    .disabled(!canStart)
            }
        }
        .onAppear(perform: loadDecks)
        .onChange(of: choices.mode) { _, newMode in
            // Interviews are formal by convention; the learner can still switch back (as iOS).
            choices.formality = ConversationSetupChoices.formality(afterSwitchingTo: newMode, was: choices.formality)
        }
    }

    /// The Library's decks as the deck section lists them.
    func loadDecks() {
        let library = DeckLibrary.shared
        library.reload()
        deckChoices = library.decks.map { deck in
            ChatDeckChoice(id: deck.id, topic: deck.topic, wordCount: library.cards(of: deck).count,
                           logoName: DeckRowFacts.logoName(generatorRaw: deck.generatorRaw))
        }
    }

    /// The chosen decks' words (iOS: each `SavedDeck`'s cards), for a new chat or a reopened one.
    func deckWords(for ids: Set<UUID>) -> [ChatDeckWords] {
        let library = DeckLibrary.shared
        return library.decks.filter { ids.contains($0.id) }.map { deck in
            ChatDeckWords(id: deck.id, topic: deck.topic, words: library.cards(of: deck).map { $0.germanWord })
        }
    }

    /// iOS's \"Job posting\" section with the pasted text (iOS's in-app clipper is WebKit's).
    var interviewSection: some View {
        Section {
            TextField("Paste the job description here…", text: $jobPostingText, axis: .vertical)
                .lineLimit(10)
            budgetLine(used: jobDescriptionText.count)
            if showBudgetInfo {
                Text(JobContextBudget.reason(for: store.available ?? .gemma4_E2B_german))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            TextField("Job title (used as the chat name)", text: $jobTitleText)
            TextField("Company", text: $jobCompanyText)
            TextField("Location", text: $jobLocationText)
        } header: {
            Text("Job posting").themedSectionHeader()
        } footer: {
            Text("Paste the posting's text. German or English both work; the interview itself is in German, with the AI as the recruiter.")
                .font(.caption2)
        }
        .themedListRow()
    }

    /// iOS's „Lebenslauf“ section of the interview setup.
    var resumeSection: some View {
        Section {
            if let r = interviewResume {
                Toggle("Use my résumé", isOn: $useResume)
                if useResume {
                    Text("Kurzprofil \(JobContextBudget.label(used: min(r.kurzprofil.count, resumeSlice), cap: resumeSlice)) · posting gets \(jobContextCap.formatted())")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(r.kurzprofil.count > resumeSlice ? Color.orange : Color.secondary)
                }
            } else {
                Text("No résumé yet. Add one in Job prep ▸ Lebenslauf and the recruiter asks about your own career.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        } header: {
            Text("Lebenslauf").themedSectionHeader()
        } footer: {
            if interviewResume != nil, useResume {
                Text(jobDescriptionText.isEmpty
                     ? "No posting: a general interview about your career, your strengths, a gap in your CV and your goals."
                     : "The recruiter reads your Kurzprofil and gets one matching fact per question. Your résumé stays on this device.")
                    .font(.caption2)
            }
        }
        .themedListRow()
    }

    /// Which round and over which channel: sets who interviews and how it opens (as iOS).
    var interviewStyleSection: some View {
        Section {
            Picker("Round", selection: $interviewRoundRaw) {
                ForEach(InterviewRound.allCases) { round in
                    Text(round.label).tag(round.rawValue)
                }
            }
            // A menu, not iOS's segments: Material's segmented buttons wrap "Technical round"
            // onto two lines on a phone and break the row.
            Label(interviewRound.blurb, decorativeSystemImage: interviewRound.systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)

            Picker("Format", selection: $interviewFormatRaw) {
                ForEach(InterviewFormat.allCases) { format in
                    Text(format.label).tag(format.rawValue)
                }
            }
            .pickerStyle(.segmented)
            Label(interviewFormat.blurb, decorativeSystemImage: interviewFormat.systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("Interview").themedSectionHeader()
        } footer: {
            Text("Sets who interviews you and how the call opens. The technical round pulls its questions from the skills and tools named in the posting.")
                .font(.caption2)
        }
        .themedListRow()
    }

    /// "1,240 / 3,000 characters" with the reason a tap away.
    func budgetLine(used: Int) -> some View {
        HStack(spacing: 6) {
            Text("\(JobContextBudget.label(used: used, cap: jobContextCap)) characters")
                .font(.caption.monospacedDigit())
                .foregroundStyle(used > jobContextCap ? Color.orange : Color.secondary)
            Button {
                showBudgetInfo.toggle()
            } label: {
                Image(systemName: "info.circle").font(.caption).spokenAs("About the posting budget")
            }
            .buttonStyle(.borderless)
            Spacer()
        }
    }

    func start() {
        guard let model = store.available else { return }
        nameFocused = false
        // As iOS: this chat's hints, Speak/Type and du/Sie become the next one's defaults.
        ChatPrefs.rememberSetup(choices)
        var config = ConversationConfig(model: model)
        // Settings ▸ Conversation, then this chat's own choices (both shared with iOS).
        ChatPrefs.applyDefaults(to: &config)
        choices.apply(to: &config, decks: deckWords(for: choices.deckIDs))
        switch choices.mode {
        case .scenario where choices.scenario != .custom:
            // As iOS: a scenario chat with phrases in rotation shows them first.
            let sample = PhraseBook.shared.sample(for: choices.scenario)
            if !sample.isEmpty {
                preview = PendingPhrases(config: config, phrases: sample)
                return
            }
        case .interview:
            // The same fields and cap as iOS's setup (`setInterview`, DieKarteiCore).
            config.setInterview(title: jobTitleText, posting: jobDescriptionText, postingCap: jobContextCap,
                                company: jobCompanyText, location: jobLocationText,
                                round: interviewRound, format: interviewFormat)
            config.jobPostingID = posting?.id
            if useResume, let r = interviewResume {
                config.resumeProfile = String(r.kurzprofil.prefix(resumeSlice))
                config.resumeFacts = r.facts.map(\.text)
            }
        default:
            break
        }
        let (chat, base) = ChatHistory.shared.start(config)
        run(config, chat: chat, base: base)
    }

    /// iOS's `recapConfig`: a freestyle chat with this device's chat settings, steered toward the
    /// week's shaky structures; the coach memory and due words come in through `run`. Without a
    /// tutor on the phone the setup shows (its Start says why).
    func startRecap(_ focuses: [GrammarFocus]) {
        prefilled = true
        guard let model = store.available else { return }
        var config = ConversationConfig(model: model)
        ChatPrefs.applyDefaults(to: &config)
        config.mode = .freestyle
        config.focusAreas = focuses
        let (chat, base) = ChatHistory.shared.start(config, title: WeekInReviewService.recapTitle)
        chatTitle = WeekInReviewService.recapTitle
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
        // As iOS's `makeConfig`: a deck chat reads its decks' words as they are now.
        config.deckWords = deckWords(for: Set(config.deckIDs)).flatMap { $0.words }
        ChatPrefs.applyDeviceSettings(to: &config)
        // As iOS's `makeConfig`: the résumé stays on the phone and is re-read here.
        if record.usesResume, let r = jobPrep.resume, !r.kurzprofil.isEmpty {
            config.resumeProfile = String(r.kurzprofil.prefix(ResumePrompts.kurzprofilSlice(saver: false)))
            config.resumeFacts = r.facts.map(\.text)
        }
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
            // Parakeet when it's downloaded and on, else Android's recognizer (GermanListener).
            speechInput: GermanListener.makeInput(),
            speechOutput: GermanVoicePlayer.shared,
            reviewer: reviewer
        )
        self.host = host
        session = new
        new.onAppear()
        GermanListener.prepare()
    }

    func restart() {
        session?.tearDown()
        GermanListener.release()
        session = nil
        host = nil
        preview = nil
    }
}

/// A scenario chat waiting on its phrase preview.
struct PendingPhrases {
    let config: ConversationConfig
    let phrases: [LearnedPhraseRecord]
}

/// The chat itself, laid out as iOS's `ConversationView`: the running time and the options menu
/// up top, replies with play / slow / translate / copy, the correction card above the learner's
/// line, and the flag that ends the chat with a confirm.
struct GespraechChat: View {
    let session: AndroidConversation
    let host: MemoryConversationHost
    let onRestart: () -> Void
    @State var draft = ""
    @State var summary: ConversationSummary?
    @State var summarizing = false
    /// The report sheet (iOS's `ConversationSummaryView`, shared) once the chat has ended.
    @State var report: ChatReport?
    @Environment(\.dismiss) var dismiss
    @State var elapsed = 0
    @State var scrollTick = 0
    @State var showEndConfirm = false
    @State var showPosting = false
    @State var autoPlay = ChatPrefs.bool(ChatPrefs.autoPlayRepliesKey, ChatPrefs.autoPlayRepliesDefault)
    @FocusState var composerFocused: Bool

    var theme: ModelTheme { session.config.model.theme }
    /// What appears at the end of the list: a turn, the load prompt, hints, a nudge, an error,
    /// the report. iOS keeps those above its composer; here they're the list's last rows, so
    /// any change scrolls them into view.
    var bottomKey: String {
        "\(session.conversation.messages.count)-\(session.phase)-\(session.showModelLoadPrompt)-\(session.hints.count)-"
            + "\(session.hintLoading)-\(session.repairPrompt != nil)-\(session.errorMessage ?? "")-\(summarizing)-\(summary != nil)"
    }
    var hasLearnerTurn: Bool { session.conversation.messages.contains { $0.isUser } }
    /// iOS's `showsRecruiterWarmup`: an interview with nothing said yet, while the tutor loads or
    /// writes the opening.
    var showsRecruiterWarmup: Bool {
        session.config.mode == .interview && session.conversation.messages.isEmpty
            && (session.phase == .loadingModel || session.phase == .thinking)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                List {
                    ForEach(session.conversation.sortedMessages) { message in
                        if message.isUser {
                            userMessage(message)
                        } else {
                            assistantMessage(message)
                        }
                    }
                    if session.phase == .thinking {
                        Text(session.streamingReply.isEmpty ? "…" : session.streamingReply)
                            .foregroundStyle(.secondary)
                        if session.streamingReply.isEmpty, let filler = session.fillerText {
                            // The tutor's short spoken filler while it thinks.
                            Label(filler, decorativeSystemImage: "speaker.wave.2.fill")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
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
                    } else if let notice = session.strandedTurnNotice {
                        // As iOS: a turn the tutor still owes from a chat that ended badly (the app
                        // closed mid-reply). Sending again would stack two learner turns.
                        Section {
                            Label(notice, decorativeSystemImage: "arrow.trianglehead.clockwise")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 16) {
                                Button("Get a reply") { session.continueStrandedTurn() }
                                    .font(.caption.weight(.semibold))
                                Button("Not now") { session.dismissStrandedTurnNotice() }
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    if summarizing {
                        Text("Preparing your report…").font(.footnote).foregroundStyle(.secondary)
                    } else if session.conversation.summary != nil {
                        // A chat that has its report (reopened, or the sheet closed): the report
                        // stays a tap away.
                        Section {
                            Button { showReport() } label: {
                                Label("Your report", decorativeSystemImage: "doc.text.magnifyingglass")
                            }
                        }
                    }
                    // iOS keeps the newest turn in view. In a ForEach: SkipUI's List finds only
                    // ForEach rows by id.
                    ForEach(["bottom"], id: \.self) { _ in
                        Color.clear.frame(height: 1)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
                .task {
                    // After the first layout: a reopened chat opens on its newest turn. Through
                    // a tick, because SkipUI's proxy only works once the List has reported in,
                    // and this task would keep the first (inert) one.
                    try? await Task.sleep(nanoseconds: 400_000_000)
                    scrollTick += 1
                }
                .onChange(of: scrollTick) { _, _ in scrollToBottom(proxy) }
                .onChange(of: bottomKey) { _, _ in scrollToBottom(proxy) }
                .onChange(of: session.streamingReply) { _, _ in scrollToBottom(proxy) }
            }
            composer
        }
        .overlay {
            // As iOS: an interview opens on a "call connecting" screen while the tutor loads and
            // writes its first line (iOS's own `RecruiterWarmupView`, linked).
            if showsRecruiterWarmup {
                RecruiterWarmupView(
                    config: session.config,
                    isLoadingModel: session.phase == .loadingModel,
                    loadProgress: TutorStore.shared.downloadProgress,
                    loadInfo: TutorStore.shared.downloadInfo,
                    onCancel: { TutorStore.shared.cancelLoad() }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: showsRecruiterWarmup)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                // iOS shows the running time under the title.
                Text(timeLabel(elapsed))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                if session.config.mode == .interview {
                    Button { showPosting = true } label: {
                        Image(systemName: "briefcase.fill").spokenAs("Show the job posting")
                    }
                }
                optionsMenu
            }
        }
        .onAppear { elapsed = session.elapsedSeconds() }
        .onEverySecond { elapsed = session.elapsedSeconds() }
        .sheet(isPresented: $showPosting) {
            JobPostingSheet(config: session.config)
        }
        .sheet(isPresented: Binding(get: { report != nil }, set: { if !$0 { report = nil } })) {
            if let report {
                ConversationSummaryView(
                    conversation: report.facts,
                    summary: report.summary,
                    deckBuilder: ReviewDeckDestination(conversation: report.facts),
                    onDone: { closeReport(leaving: report.leavesChat) }
                )
            }
        }
        .confirmationDialog("End this conversation?", isPresented: $showEndConfirm, titleVisibility: .visible) {
            Button("End & get my report") { Task { await end() } }
            Button("Keep talking", role: .cancel) {}
        } message: {
            Text("You'll get a short coaching report on how you did.")
        }
    }

    /// iOS's ••• menu: how you take your turn, auto-play, end the chat; and a fresh start.
    var optionsMenu: some View {
        Menu {
            Button { session.setInputMode(.speak) } label: {
                Label(session.inputMode == .speak ? "Speak ✓" : "Speak", decorativeSystemImage: "mic.fill")
            }
            Button { session.setInputMode(.type) } label: {
                Label(session.inputMode == .type ? "Type ✓" : "Type", decorativeSystemImage: "keyboard.fill")
            }
            if session.isSilent {
                // The auto-play toggle would read as broken here: typing is silent by design.
                Button {} label: {
                    Label("Replies stay silent while you type", decorativeSystemImage: "speaker.slash.fill")
                }
                .disabled(true)
            } else {
                // A button with a tick rather than iOS's Toggle: a switch in a Material menu
                // draws as a full-size control that overlaps its label.
                Button {
                    autoPlay.toggle()
                    host.autoPlayReplies = autoPlay
                    SharedDefaults.store.set(autoPlay, forKey: ChatPrefs.autoPlayRepliesKey)
                } label: {
                    Label(autoPlay ? "Auto-play replies ✓" : "Auto-play replies", decorativeSystemImage: "speaker.wave.2.fill")
                }
                Button { session.setHandsFree(!session.handsFree.isOn) } label: {
                    Label(session.handsFree.isOn ? "Hands-free turns ✓" : "Hands-free turns", decorativeSystemImage: "ear")
                }
            }
            Button { showEndConfirm = true } label: {
                Label("End & summarize", decorativeSystemImage: "flag.checkered")
            }
            .disabled(session.isBusy || summarizing || !hasLearnerTurn)
            Button { onRestart() } label: {
                Label("New conversation", decorativeSystemImage: "plus.bubble")
            }
            .disabled(session.isBusy)
        } label: {
            Image(systemName: "ellipsis.circle").spokenAs("Conversation options")
        }
    }

    /// iOS's flag beside the input: end the chat, after a confirm.
    var flagButton: some View {
        Button { showEndConfirm = true } label: {
            Image(systemName: "flag.checkered")
                .font(.title3)
                .foregroundStyle(session.isBusy || summarizing ? Color.secondary.opacity(0.5) : Color.secondary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.secondary.opacity(0.12)))
                .spokenAs("End and get my report")
        }
        .buttonStyle(.borderless)
        .disabled(session.isBusy || summarizing)
    }

    var composer: some View {
        VStack(spacing: 8) {
            if let options = session.config.stammtisch {
                // iOS's bar (shared): the reply timer once the tutor stops speaking, and the
                // one-tap listener replies.
                StammtischBar(engine: session, options: options, isTyping: !draft.isEmpty)
            }
            if let caption = session.handsFreeCaption {
                // iOS's bar (shared): what hands-free is doing, and Pause / Go on.
                HandsFreeBar(
                    caption: caption,
                    paused: session.handsFree.isPaused,
                    listening: session.handsFree.isListening,
                    tint: theme.accent,
                    onPause: { session.pauseHandsFree() },
                    onResume: { session.resumeHandsFree() }
                )
            }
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
                Button { session.setInputMode(.type) } label: {
                    Image(systemName: "keyboard").spokenAs("Type instead")
                }
                .buttonStyle(.borderless)
                .disabled(ear.isRecording)
                Spacer()
                Button { session.toggleRecording() } label: {
                    Image(systemName: ear.isRecording ? "stop.fill" : "mic.fill").spokenAs(ear.isRecording ? "Stop recording" : "Speak")
                        .font(.title)
                        .padding(14)
                        .background(Circle().fill(ear.isRecording ? Color.red.opacity(0.2) : theme.accent.opacity(0.15)))
                }
                .buttonStyle(.borderless)
                .disabled(!ear.isRecording && session.phase != .idle)
                Spacer()
                if hasLearnerTurn && !ear.isRecording {
                    flagButton
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }
            }
        }
    }

    /// Characters an English keyboard hides behind a long-press (iOS's `ChatComposer` row).
    static let germanCharacters = ["ä", "ö", "ü", "ß", "Ä", "Ö", "Ü"]

    var typeComposer: some View {
        VStack(spacing: 6) {
            if hasLearnerTurn {
                HStack {
                    Spacer()
                    flagButton
                }
            }
            if composerFocused {
                umlautRow
            }
            HStack {
                Button("Tipp") { session.requestHints() }
                    .disabled(session.isBusy || session.hintLoading)
                TextField(session.repairPrompt != nil ? "Write the correction…" : "Write in German…", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .focused($composerFocused)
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
    }

    /// ä ö ü ß Ä Ö Ü, added at the end of the line.
    var umlautRow: some View {
        HStack(spacing: 6) {
            ForEach(Self.germanCharacters, id: \.self) { character in
                Button {
                    draft += character
                } label: {
                    Text(character)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.12)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Insert \(character)")
            }
        }
    }

    // MARK: Messages

    /// A tutor reply with iOS's row of actions under it.
    @ViewBuilder
    func assistantMessage(_ message: MemoryChatMessage) -> some View {
        let speaking = session.speakingMessageID == message.id
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Text(message.text)
                if session.shouldShowTranslation(message) {
                    if let english = message.translationText {
                        HStack(spacing: 8) {
                            Rectangle().fill(theme.accent.opacity(0.6)).frame(width: 3)
                            Text(english).font(.callout).foregroundStyle(.secondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Translating…").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12).fill(theme.accent.opacity(0.10)))

            HStack(spacing: 18) {
                ChatActionIcon(system: speaking ? "stop.fill" : "play.fill", label: speaking ? "Stop" : "Play",
                               tint: theme.accent) {
                    if speaking { session.stopPlayback() } else { session.play(message, slow: false) }
                }
                ChatActionIcon(system: "tortoise.fill", label: "Play slowly", tint: theme.accent) {
                    session.play(message, slow: true)
                }
                if !session.shouldShowTranslation(message) {
                    ChatActionIcon(system: "character.book.closed", label: "Translate", tint: theme.accent) {
                        session.revealTranslation(message)
                    }
                }
                ChatActionIcon(system: "doc.on.doc", label: "Copy", tint: theme.accent) {
                    UIPasteboard.general.string = message.text
                }
            }
            .padding(.leading, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The learner's line: the correction card above it (iOS), the marks under it.
    @ViewBuilder
    func userMessage(_ message: MemoryChatMessage) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            // The fix stays hidden while a nudge asks the learner to repair it themselves.
            if message.correctedText != nil, session.activeRepairMessageID != message.id {
                ChatCorrectionCard(message: message, session: session)
            }
            Text(message.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color.secondary.opacity(0.12)))
            HStack(spacing: 8) {
                if message.confirmedClean {
                    Image(systemName: "checkmark")
                        .font(.caption2)
                        .foregroundStyle(Color.green)
                        .spokenAs("Sentence confirmed correct")
                }
                if message.usedHint {
                    Label("used a hint", decorativeSystemImage: "lightbulb.fill")
                        .font(.caption2)
                        .foregroundStyle(Color.yellow)
                }
                if !message.targetWordsUsed.isEmpty {
                    Text("✓ used: \(message.targetWordsUsed.joined(separator: ", "))")
                        .font(.caption2)
                        .foregroundStyle(Color.green)
                }
                if !message.reviewedWords.isEmpty {
                    Label("reviewed: \(message.reviewedWords.joined(separator: ", "))",
                          decorativeSystemImage: "arrow.triangle.2.circlepath")
                        .font(.caption2)
                        .foregroundStyle(Color.blue)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    func repairCard(_ repair: RepairPrompt) -> some View {
        Section("Fast!") {
            Text(repair.hint)
            if repair.revealed {
                Text(repair.target).font(.headline)
                HearItButtons(text: repair.target)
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

    func end() async {
        summarizing = true
        summary = await session.endAndSummarize()
        summarizing = false
        // As iOS: the report opens over the chat, and its Done leaves the chat.
        if summary != nil { showReport(leavesChat: true) }
    }

    /// The report sheet, read from the saved chat (its words, time and decks).
    func showReport(leavesChat: Bool = false) {
        guard let summary = summary ?? session.conversation.summary,
              let facts = ChatHistory.shared.reportFacts(session.conversation.id) else { return }
        report = ChatReport(facts: facts, summary: summary, leavesChat: leavesChat)
    }

    func closeReport(leaving: Bool) {
        report = nil
        guard leaving else { return }
        Task {
            // After the sheet has gone, so the pop isn't lost under its dismissal.
            try? await Task.sleep(nanoseconds: 350_000_000)
            dismiss()
        }
    }

    func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("bottom", anchor: .bottom) }
    }

    func timeLabel(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

/// iOS's `ActionIcon`: a small tinted square button under a reply.
struct ChatActionIcon: View {
    let system: String
    let label: String
    var tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.callout)
                .foregroundStyle(tint)
                .frame(width: 34, height: 30)
                .background(RoundedRectangle(cornerRadius: 8).fill(tint.opacity(0.12)))
                .spokenAs(label)
        }
        .buttonStyle(.plain)
    }
}

/// iOS's Hear it / Slow pair under a corrected sentence.
struct HearItButtons: View {
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Button {
                AppVoice.player.speak(text, slow: false, onWord: { _ in }, onFinish: {})
            } label: {
                Label("Hear it", decorativeSystemImage: "speaker.wave.2.fill").font(.caption2)
            }
            Button {
                AppVoice.player.speak(text, slow: true, onWord: { _ in }, onFinish: {})
            } label: {
                Label("Slow", decorativeSystemImage: "tortoise.fill").font(.caption2)
            }
        }
        .buttonStyle(.borderless)
    }
}

/// iOS's `CorrectionCard`: the fix above the learner's line, led by the win when it was close.
struct ChatCorrectionCard: View {
    let message: MemoryChatMessage
    let session: AndroidConversation

    var corrected: String { message.correctedText ?? "" }
    /// Understandable with minor slips: lead with the win before the fix.
    var closeEnough: Bool { PhraseMatch.closeEnough(original: message.text, corrected: corrected) }
    /// Green when the learner repaired it themselves, teal for a near-miss, orange for a fix.
    var tint: Color { message.selfCorrected ? .green : (closeEnough ? .teal : .orange) }

    var headerIcon: String {
        if message.selfCorrected { return "checkmark.seal.fill" }
        return closeEnough ? "checkmark.bubble.fill" : "pencil.and.outline"
    }

    var headerText: String {
        if message.selfCorrected { return "You fixed this yourself" }
        return closeEnough ? "Fast richtig! One small fix" : "Suggested correction"
    }

    /// Changes when the model becomes ready, the turn settles, or the meaning arrives, so the
    /// English is filled in for reopened chats once it's safe to run (as iOS).
    var meaningTaskID: String {
        "\(session.isModelReady)-\(session.phase)-\(message.correctionTranslationText == nil)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: headerIcon).accessibilityHidden(true)
                Text(headerText).font(.caption.weight(.semibold))
            }
            .foregroundStyle(tint)

            Text(corrected)
                .font(.callout.weight(.medium))
                .textSelection(.enabled)

            if session.shouldShowCorrectionTranslation(message) {
                if let meaning = message.correctionTranslationText, !meaning.isEmpty {
                    HStack(spacing: 8) {
                        Rectangle().fill(tint.opacity(0.5)).frame(width: 2)
                        Text(meaning).font(.caption).foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                } else if session.isTranslatingCorrection(message) {
                    Text("Translating…").font(.caption2).foregroundStyle(.secondary)
                }
            }

            if let note = message.correctionNote, !note.isEmpty {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HearItButtons(text: corrected)
                .padding(.top, 1)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(tint.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(tint.opacity(0.35), lineWidth: 1))
        .padding(.leading, 24)
        .task(id: meaningTaskID) { session.ensureCorrectionTranslation(message) }
    }
}

/// A finished chat's report, as the sheet shows it.
struct ChatReport {
    let facts: ChatReportFacts
    let summary: ConversationSummary
    /// Done leaves the chat too (right after ending it, as iOS); not when reopened from the chat.
    var leavesChat = false
}
