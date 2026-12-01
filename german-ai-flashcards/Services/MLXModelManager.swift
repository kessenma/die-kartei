import Foundation
import Observation

@Observable
class MLXModelManager {
    /// The active model provider.
    var activeProvider: ModelProvider {
        didSet {
            UserDefaults.standard.set(activeProvider.rawValue, forKey: "activeModelProvider")
        }
    }

    /// The currently selected MLX model.
    var selectedMLXModel: MLXModel {
        didSet {
            UserDefaults.standard.set(selectedMLXModel.rawValue, forKey: "selectedMLXModel")
        }
    }

    /// The preferred flashcard review style.
    var flashcardStyle: FlashcardStyle {
        didSet {
            UserDefaults.standard.set(flashcardStyle.rawValue, forKey: AnkiSessionRules.flashcardStyleKey)
        }
    }

    /// Whether a newly created deck starts drawing AI pictures for its cards in the background.
    /// Off by default — pictures need a separate model download and real generation time. Lives
    /// here rather than in `@AppStorage` because two views share it (deck setup and Card Settings).
    var flashcardIllustrationsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(flashcardIllustrationsEnabled, forKey: "flashcardIllustrationsEnabled")
        }
    }

    /// The identifier of the preferred German TTS voice (nil = system default de-DE).
    var selectedVoiceIdentifier: String? {
        didSet {
            UserDefaults.standard.set(selectedVoiceIdentifier, forKey: "selectedVoiceIdentifier")
            Self.stampVoiceChoice()
        }
    }

    /// Per-role German voices used to give each speaker of a dialogue/e-mail story its own voice
    /// in listening mode. Each nil = fall back to `selectedVoiceIdentifier`, then the system de-DE.
    var voiceMaleIdentifier: String? {
        didSet { UserDefaults.standard.set(voiceMaleIdentifier, forKey: "voiceMaleIdentifier"); Self.stampVoiceChoice() }
    }
    var voiceFemaleIdentifier: String? {
        didSet { UserDefaults.standard.set(voiceFemaleIdentifier, forKey: "voiceFemaleIdentifier"); Self.stampVoiceChoice() }
    }
    var voiceBoyIdentifier: String? {
        didSet { UserDefaults.standard.set(voiceBoyIdentifier, forKey: "voiceBoyIdentifier"); Self.stampVoiceChoice() }
    }
    var voiceGirlIdentifier: String? {
        didSet { UserDefaults.standard.set(voiceGirlIdentifier, forKey: "voiceGirlIdentifier"); Self.stampVoiceChoice() }
    }

    /// When the learner last picked any of the five voices. iCloud Sync carries the five as one
    /// choice ordered by it (`VoicesSyncDocument`). Never written by init: only a pick travels.
    static let voicesSetAtKey = "voices.setAt"
    private static func stampVoiceChoice() {
        UserDefaults.standard.set(Date.now, forKey: voicesSetAtKey)
    }

    /// The downloaded voice a speaker role maps to, falling back to the single selected voice.
    func voiceIdentifier(for role: StorySpeaker.Role) -> String? {
        let roleVoice: String?
        switch role {
        case .male:   roleVoice = voiceMaleIdentifier
        case .female: roleVoice = voiceFemaleIdentifier
        case .boy:    roleVoice = voiceBoyIdentifier
        case .girl:   roleVoice = voiceGirlIdentifier
        }
        return roleVoice ?? selectedVoiceIdentifier
    }

    /// When true, selecting a rating automatically advances to the next card (no Next button needed).
    var autoAdvance: Bool {
        didSet {
            UserDefaults.standard.set(autoAdvance, forKey: "autoAdvance")
        }
    }

    /// The most recently successfully loaded model — persists across app launches so the app can offer a quick resume.
    var lastLoadedModel: MLXModel? {
        didSet {
            if let model = lastLoadedModel {
                UserDefaults.standard.set(model.rawValue, forKey: "lastLoadedModel")
            } else {
                UserDefaults.standard.removeObject(forKey: "lastLoadedModel")
            }
        }
    }

    // MARK: - Card Matching Settings

    /// Pairs per matching round (the board size). Clamped to the picker's 6/8/10/12 choices.
    var matchingPairCount: Int {
        didSet { UserDefaults.standard.set(matchingPairCount, forKey: "matchingPairCount") }
    }
    /// When on, rounds draw up to half their pairs from words the learner keeps missing,
    /// so recurring mistakes come back around until they're re-proven.
    var matchingTrickyFirst: Bool {
        didSet { UserDefaults.standard.set(matchingTrickyFirst, forKey: "matchingTrickyFirst") }
    }
    /// When on, repeatedly-missed matching words flow into the learner profile, so the
    /// conversation coach works them in and they're drillable from Coach's Notes.
    var matchingFeedsCoach: Bool {
        didSet { UserDefaults.standard.set(matchingFeedsCoach, forKey: "matchingFeedsCoach") }
    }
    /// Same hand-off for the der/die/das game: nouns whose article keeps being missed
    /// flow into the learner profile as words being built.
    var articleFeedsCoach: Bool {
        didSet { UserDefaults.standard.set(articleFeedsCoach, forKey: "articleFeedsCoach") }
    }
    /// Same hand-off for the preposition Kasus drill: prepositions whose case keeps being
    /// missed flow into the learner profile as words being built.
    var prepositionsFeedCoach: Bool {
        didSet { UserDefaults.standard.set(prepositionsFeedCoach, forKey: "prepositionsFeedCoach") }
    }
    /// How much of the preposition 3D scene is shown, and when. See `PrepositionPictureMode` —
    /// `teaching` is the one mode whose answers are discounted for mastery.
    var prepositionPictureMode: PrepositionPictureMode {
        didSet {
            UserDefaults.standard.set(prepositionPictureMode.rawValue,
                                      forKey: PrepositionPictureMode.defaultsKey)
        }
    }
    /// How much the games vibrate (matching + der/die/das): all feedback, mistakes only, or off.
    var hapticFeedbackMode: HapticFeedbackMode {
        didSet { UserDefaults.standard.set(hapticFeedbackMode.rawValue, forKey: "hapticFeedbackMode") }
    }

    // MARK: - Conversation (Voice Chat) Settings

    /// The model used for the AI conversation feature (independent of card generation).
    var selectedChatModel: MLXModel {
        didSet {
            UserDefaults.standard.set(selectedChatModel.rawValue, forKey: "selectedChatModel")
        }
    }

    /// Whether the AI's spoken replies auto-play when they arrive.
    var autoPlayReplies: Bool {
        didSet {
            UserDefaults.standard.set(autoPlayReplies, forKey: ChatPrefs.autoPlayRepliesKey)
        }
    }

    /// The learner's German level — the one anchor every level picker in the app opens at.
    ///
    /// Set by hand (Settings ▸ Learning ▸ Your Level, or the placement check's hard-select door)
    /// or by adopting a placement estimate. Exercises **seed** from it and never write back, so
    /// running one story at B2 doesn't quietly make you a B2 learner everywhere.
    ///
    /// It replaced `chatLevelRaw` + `storyLevelRaw`, which were last-used memories masquerading as
    /// defaults — the reason no declared default could be respected before.
    var germanLevelRaw: String {
        didSet {
            UserDefaults.standard.set(germanLevelRaw, forKey: ChatPrefs.levelKey)
            UserDefaults.standard.set(Date.now, forKey: Self.germanLevelSetAtKey)
        }
    }
    /// When the learner last chose a level (declared it, or adopted a placement). iCloud Sync orders
    /// competing levels by it. Never written by init: a default nobody chose must not travel.
    static let germanLevelSetAtKey = "german.level.setAt"
    /// Typed accessor for the level anchor.
    var germanLevel: CEFRLevel {
        get { CEFRLevel(rawValue: germanLevelRaw) ?? .a2 }
        set { germanLevelRaw = newValue.rawValue }
    }
    /// True when the learner chose the level themselves, false when a placement check set it.
    /// Drives copy only ("You set this" vs "From your check") — never behaviour.
    var germanLevelIsDeclared: Bool {
        didSet {
            UserDefaults.standard.set(germanLevelIsDeclared, forKey: "german.level.declared")
            UserDefaults.standard.set(Date.now, forKey: Self.germanLevelSetAtKey)
        }
    }

    /// Remembered conversation-setup defaults (so a new chat reuses the last choices).
    var chatFormalityRaw: String {
        didSet { UserDefaults.standard.set(chatFormalityRaw, forKey: ChatPrefs.formalityKey) }
    }
    var chatStrictnessRaw: String {
        didSet { UserDefaults.standard.set(chatStrictnessRaw, forKey: ChatPrefs.strictnessKey) }
    }
    /// Raw `FeedbackStyle` — whether corrections are handed over ("Tell me") or elicited via a
    /// question first ("Nudge me"). New conversations start from this default.
    var chatFeedbackStyleRaw: String {
        didSet { UserDefaults.standard.set(chatFeedbackStyleRaw, forKey: ChatPrefs.feedbackStyleKey) }
    }
    var chatCorrectionsEnabled: Bool {
        didSet { UserDefaults.standard.set(chatCorrectionsEnabled, forKey: ChatPrefs.correctionsEnabledKey) }
    }
    /// When a correction is shown, also surface the English meaning of the corrected sentence.
    var chatShowCorrectionTranslation: Bool {
        didSet { UserDefaults.standard.set(chatShowCorrectionTranslation, forKey: ChatPrefs.showCorrectionTranslationKey) }
    }
    /// Pre-compute translations & hints in the background (learning aid; uses more compute/battery).
    var chatEagerAssist: Bool {
        didSet { UserDefaults.standard.set(chatEagerAssist, forKey: ChatPrefs.eagerAssistKey) }
    }
    /// When eager assist is on, auto-show the translation (vs. just pre-load it for instant reveal).
    var chatAutoShowTranslation: Bool {
        didSet { UserDefaults.standard.set(chatAutoShowTranslation, forKey: ChatPrefs.autoShowTranslationKey) }
    }
    /// Number of hint suggestions to generate (1–3).
    var chatHintCount: Int {
        didSet { UserDefaults.standard.set(chatHintCount, forKey: ChatPrefs.hintCountKey) }
    }
    /// Surface a "you could say" hint automatically after every AI reply (beginner aid).
    var chatAutoHints: Bool {
        didSet { UserDefaults.standard.set(chatAutoHints, forKey: ChatPrefs.autoHintsKey) }
    }
    /// Raw `ChatInputMode` — whether new conversations start in speaking or typing mode.
    var chatInputModeRaw: String {
        didSet { UserDefaults.standard.set(chatInputModeRaw, forKey: ChatPrefs.inputModeKey) }
    }
    /// Typed accessor for the default conversation input mode.
    var chatInputMode: ChatInputMode {
        get { ChatInputMode(rawValue: chatInputModeRaw) ?? .speak }
        set { chatInputModeRaw = newValue.rawValue }
    }
    /// How the conversation partner addresses the learner ("Kyle", or "Herr Essenmacher" for
    /// formal chats). Empty means the model is left to pick something, which it does badly.
    var learnerName: String {
        didSet { UserDefaults.standard.set(learnerName, forKey: ChatPrefs.learnerNameKey) }
    }
    /// Tint nouns in AI replies with their der/die/das color.
    var chatGenderColors: Bool {
        didSet { UserDefaults.standard.set(chatGenderColors, forKey: ChatPrefs.genderColorsKey) }
    }
    /// All-time best run of consecutive unaided conversation turns (no hints/translations).
    var chatBestUnaidedStreak: Int {
        didSet { UserDefaults.standard.set(chatBestUnaidedStreak, forKey: ChatPrefs.bestUnaidedStreakKey) }
    }
    /// When on, the coach keeps a persistent on-device learner profile and uses it to
    /// personalize each session (steer toward weak spots, reuse the learner's words, sharpen
    /// corrections). See `LearnerMemoryService`.
    var chatPersonalizedCoaching: Bool {
        didSet { UserDefaults.standard.set(chatPersonalizedCoaching, forKey: LearnerMemory.personalizedCoachingKey) }
    }
    /// When on, conversation tutors read what the learner's class covered in the last fortnight
    /// (`ClassTutorContext`). On-device only, like the rest of the coach's memory.
    var classFeedsCoach: Bool {
        didSet { UserDefaults.standard.set(classFeedsCoach, forKey: ChatPrefs.classFeedsCoachKey) }
    }
    /// When on, conversations resurface SRS-due flashcards ("spaced re-encounter") and advance a
    /// card's real review schedule when the learner uses the word correctly. See `ConversationReviewTracker`.
    var chatSpacedReview: Bool {
        didSet { UserDefaults.standard.set(chatSpacedReview, forKey: ChatPrefs.spacedReviewKey) }
    }
    /// Which conversations spaced review applies to (raw `SpacedReviewScope`).
    var chatSpacedReviewScopeRaw: String {
        didSet { UserDefaults.standard.set(chatSpacedReviewScopeRaw, forKey: ChatPrefs.spacedReviewScopeKey) }
    }
    /// Typed accessor for the spaced-review scope.
    var spacedReviewScope: SpacedReviewScope {
        get { SpacedReviewScope(rawValue: chatSpacedReviewScopeRaw) ?? .everywhere }
        set { chatSpacedReviewScopeRaw = newValue.rawValue }
    }
    /// The model used to generate study materials from papers/links (and to discuss them).
    var selectedPaperModel: MLXModel {
        didSet { UserDefaults.standard.set(selectedPaperModel.rawValue, forKey: "selectedPaperModel") }
    }

    // MARK: - Short Stories Settings

    /// The German tutor that writes and grades stories. Any of them can — see
    /// `StoryStudyService.eligibleModels` — so this is a real choice, made once and remembered,
    /// not a fixed model the feature is pinned to.
    var selectedStoryModel: MLXModel {
        didSet {
            UserDefaults.standard.set(selectedStoryModel.rawValue, forKey: StoryStudyService.selectionDefaultsKey)
        }
    }

    /// Remembered story-setup defaults. Level is no longer among them — it comes from
    /// `germanLevel`, the app-wide anchor, and a per-story choice stays with that story.
    var storyGenreRaw: String {
        didSet { UserDefaults.standard.set(storyGenreRaw, forKey: "storyGenreRaw") }
    }
    /// Comma-joined `StoryQuestion.Kind` raw values the learner wants generated.
    var storyQuestionTypesRaw: String {
        didSet { UserDefaults.standard.set(storyQuestionTypesRaw, forKey: "storyQuestionTypesRaw") }
    }
    var storyQuestionCount: Int {
        didSet { UserDefaults.standard.set(storyQuestionCount, forKey: "storyQuestionCount") }
    }
    /// Default for "Illustrate this story" in the setup form. Off by default — images are a
    /// separate model download and add generation time.
    var storyIllustrationsEnabled: Bool {
        didSet { UserDefaults.standard.set(storyIllustrationsEnabled, forKey: "storyIllustrationsEnabled") }
    }
    /// Images per illustrated story (1–4; the first is always the header image).
    var storyImageCount: Int {
        didSet { UserDefaults.standard.set(storyImageCount, forKey: "storyImageCount") }
    }
    /// Default for "Translate after writing" in the setup form. Off by default — the translation
    /// is always available on demand from the story screen, and pre-writing it costs another run.
    var storyTranslationEnabled: Bool {
        didSet { UserDefaults.standard.set(storyTranslationEnabled, forKey: "storyTranslationEnabled") }
    }
    /// When on, time spent reading or listening to a story keeps the streak alive on its own —
    /// no questions required (a minute minimum, see `StudyDay.storyStreakSeconds`).
    var storyTimeCountsTowardStreak: Bool {
        didSet { UserDefaults.standard.set(storyTimeCountsTowardStreak, forKey: "storyTimeCountsTowardStreak") }
    }
    /// When on, words saved while reading and single-word fixes from graded written answers flow
    /// into the learner profile — the same hand-off the matching game and article game make.
    var storyFeedsCoach: Bool {
        didSet { UserDefaults.standard.set(storyFeedsCoach, forKey: "storyFeedsCoach") }
    }

    var storyGenre: StoryGenre {
        get { StoryGenre(rawValue: storyGenreRaw) ?? .alltag }
        set { storyGenreRaw = newValue.rawValue }
    }
    /// Selected question kinds in canonical order; never empty (falls back to multiple choice).
    var storyQuestionKinds: [StoryQuestion.Kind] {
        get {
            let kinds = storyQuestionTypesRaw.split(separator: ",").compactMap { StoryQuestion.Kind(rawValue: String($0)) }
            return kinds.isEmpty ? [.multipleChoice] : kinds
        }
        set {
            let ordered = StoryQuestion.Kind.allCases.filter { newValue.contains($0) }
            storyQuestionTypesRaw = (ordered.isEmpty ? [.multipleChoice] : ordered).map(\.rawValue).joined(separator: ",")
        }
    }

    // MARK: - Gamification Settings

    /// Master switch for the game layer (level card, goal ring, badges, pyramid). On by default;
    /// turning it off hides every gamified surface but nothing stops accruing — XP, streaks and
    /// stats are all derived from the study log, so switching back on restores the full picture.
    var gamificationEnabled: Bool {
        didSet { UserDefaults.standard.set(gamificationEnabled, forKey: "gamificationEnabled") }
    }
    /// The daily study goal in minutes behind the Tagesziel ring. One of
    /// `ExperienceService.dailyGoalOptions`.
    var dailyGoalMinutes: Int {
        didSet { UserDefaults.standard.set(dailyGoalMinutes, forKey: "dailyGoalMinutes") }
    }
    /// Confetti + level-up sheets. Off keeps the badges and numbers, loses the spectacle.
    var gamificationCelebrationsEnabled: Bool {
        didSet { UserDefaults.standard.set(gamificationCelebrationsEnabled, forKey: "gamificationCelebrationsEnabled") }
    }
    /// The Abzeichen (badge) grid on the Fortschritt screen.
    var gamificationBadgesEnabled: Bool {
        didSet { UserDefaults.standard.set(gamificationBadgesEnabled, forKey: "gamificationBadgesEnabled") }
    }
    /// The Lernpyramide — the 3D learning path — on Home and Fortschritt.
    var gamificationPyramidEnabled: Bool {
        didSet { UserDefaults.standard.set(gamificationPyramidEnabled, forKey: "gamificationPyramidEnabled") }
    }
    /// „Weißt du es noch?" — the one-question probe on Dein Weg that re-checks a long-mastered
    /// item. Off hides the card; the journey timeline itself is unaffected.
    var gamificationRememberProbeEnabled: Bool {
        didSet { UserDefaults.standard.set(gamificationRememberProbeEnabled, forKey: "gamificationRememberProbeEnabled") }
    }

    // MARK: - Practice Reminder Settings

    /// Master switch for the "come back and practice" local notifications. Off by default — the app
    /// never nags unless the learner opts in. See `PracticeReminderService`.
    var practiceRemindersEnabled: Bool {
        didSet { UserDefaults.standard.set(practiceRemindersEnabled, forKey: ReminderPrefs.enabledKey) }
    }
    /// Which inactivity checkpoints are on, stored as comma-joined `ReminderCheckpoint` raw values.
    /// Each enabled checkpoint fires once, measured from the last practice — turning several on
    /// builds an escalating ladder whose gaps grow, so reminders thin out the longer someone's away.
    var practiceReminderCheckpointsRaw: String {
        didSet { UserDefaults.standard.set(practiceReminderCheckpointsRaw, forKey: ReminderPrefs.checkpointsKey) }
    }
    /// Typed accessor for the enabled reminder checkpoints.
    var practiceReminderCheckpoints: Set<ReminderCheckpoint> {
        get { ReminderCheckpoint.set(fromRaw: practiceReminderCheckpointsRaw) }
        set { practiceReminderCheckpointsRaw = ReminderCheckpoint.raw(newValue) }
    }

    // MARK: - Generation Speed Tracking

    /// Record a completed generation for speed stats.
    func recordGenerationTime(_ seconds: TimeInterval, cardCount: Int, for model: MLXModel) {
        UserDefaults.standard.set(seconds, forKey: "lastGenSeconds_\(model.rawValue)")
        UserDefaults.standard.set(cardCount, forKey: "lastGenCards_\(model.rawValue)")
    }

    /// Returns (seconds, cardCount) for the last generation with this model, or nil if never used.
    func lastGenerationStats(for model: MLXModel) -> (seconds: Double, cardCount: Int)? {
        let seconds = UserDefaults.standard.double(forKey: "lastGenSeconds_\(model.rawValue)")
        let cardCount = UserDefaults.standard.integer(forKey: "lastGenCards_\(model.rawValue)")
        guard seconds > 0, cardCount > 0 else { return nil }
        return (seconds, cardCount)
    }

    init() {
        let providerRaw = UserDefaults.standard.string(forKey: "activeModelProvider") ?? ""
        self.activeProvider = ModelProvider(rawValue: providerRaw) ?? .mlx

        // On first run (no stored choice), default to Apple's built-in model when the device
        // supports it — zero download, instant start. The user can switch to any other model and
        // that choice persists as their new default.
        // The fallback is the best tutor this phone can hold, not a fixed model: this line used
        // to name a 0.6B model regardless of RAM, so a fresh 8 GB phone defaulted to the
        // weakest thing in the app. It is only a *selection* — nothing is downloaded until the
        // user asks — so naming a tutor here costs nothing and points the rest of the UI at the
        // right one.
        let firstRunDefault: MLXModel = AppleIntelligenceService.currentlyAvailable()
            ? .appleIntelligence
            : (MLXModel.leadTutor(ramGB: DeviceCapability.ramGB) ?? .granite2B_german)

        let modelRaw = UserDefaults.standard.string(forKey: "selectedMLXModel") ?? ""
        self.selectedMLXModel = MLXModel(rawValue: modelRaw) ?? firstRunDefault

        let styleRaw = UserDefaults.standard.string(forKey: AnkiSessionRules.flashcardStyleKey) ?? ""
        self.flashcardStyle = FlashcardStyle(rawValue: styleRaw) ?? .default
        self.flashcardIllustrationsEnabled = UserDefaults.standard.bool(forKey: "flashcardIllustrationsEnabled")

        self.selectedVoiceIdentifier = UserDefaults.standard.string(forKey: "selectedVoiceIdentifier")
        // The dialogue voices were saved but never read back, so they reset on every launch.
        self.voiceMaleIdentifier = UserDefaults.standard.string(forKey: "voiceMaleIdentifier")
        self.voiceFemaleIdentifier = UserDefaults.standard.string(forKey: "voiceFemaleIdentifier")
        self.voiceBoyIdentifier = UserDefaults.standard.string(forKey: "voiceBoyIdentifier")
        self.voiceGirlIdentifier = UserDefaults.standard.string(forKey: "voiceGirlIdentifier")
        self.autoAdvance = UserDefaults.standard.bool(forKey: "autoAdvance")

        let lastRaw = UserDefaults.standard.string(forKey: "lastLoadedModel") ?? ""
        self.lastLoadedModel = MLXModel(rawValue: lastRaw)

        // Matching settings.
        let storedPairCount = UserDefaults.standard.integer(forKey: "matchingPairCount")
        self.matchingPairCount = [6, 8, 10, 12].contains(storedPairCount) ? storedPairCount : 8
        self.matchingTrickyFirst = (UserDefaults.standard.object(forKey: "matchingTrickyFirst") as? Bool) ?? true
        self.matchingFeedsCoach = (UserDefaults.standard.object(forKey: "matchingFeedsCoach") as? Bool) ?? true
        self.articleFeedsCoach = (UserDefaults.standard.object(forKey: "articleFeedsCoach") as? Bool) ?? true
        self.prepositionsFeedCoach = (UserDefaults.standard.object(forKey: "prepositionsFeedCoach") as? Bool) ?? true
        self.prepositionPictureMode = PrepositionPictureMode(
            rawValue: UserDefaults.standard.string(forKey: PrepositionPictureMode.defaultsKey) ?? ""
        ) ?? .on
        self.hapticFeedbackMode = HapticFeedbackMode(rawValue: UserDefaults.standard.string(forKey: "hapticFeedbackMode") ?? "") ?? .all

        // Conversation settings — default the chat model to the selected card model.
        let chatModelRaw = UserDefaults.standard.string(forKey: "selectedChatModel") ?? ""
        self.selectedChatModel = MLXModel(rawValue: chatModelRaw)
            ?? MLXModel(rawValue: modelRaw)
            ?? firstRunDefault
        self.autoPlayReplies = ChatPrefs.bool(ChatPrefs.autoPlayRepliesKey, ChatPrefs.autoPlayRepliesDefault)
        // The level anchor, migrated forward from the two settings it replaced. `chatLevelRaw` is
        // preferred because it's what placement wrote and what conversations read; `storyLevelRaw`
        // only ever diverged by a learner's per-story pick.
        let migratedLevel = UserDefaults.standard.string(forKey: ChatPrefs.levelKey)
            ?? UserDefaults.standard.string(forKey: "chatLevelRaw")
            ?? UserDefaults.standard.string(forKey: "storyLevelRaw")
            ?? CEFRLevel.a2.rawValue
        self.germanLevelRaw = migratedLevel
        // Written through explicitly: `didSet` doesn't fire during `init`, so without this the
        // migrated value would live only in memory and the app would keep re-deriving it from the
        // legacy keys on every launch — one cleanup away from silently resetting to A2.
        UserDefaults.standard.set(migratedLevel, forKey: ChatPrefs.levelKey)
        self.germanLevelIsDeclared = UserDefaults.standard.bool(forKey: "german.level.declared")
        self.chatFormalityRaw = UserDefaults.standard.string(forKey: ChatPrefs.formalityKey) ?? Formality.du.rawValue
        self.chatStrictnessRaw = UserDefaults.standard.string(forKey: ChatPrefs.strictnessKey) ?? CorrectionStrictness.balanced.rawValue
        self.chatFeedbackStyleRaw = UserDefaults.standard.string(forKey: ChatPrefs.feedbackStyleKey) ?? FeedbackStyle.tellMe.rawValue
        self.chatCorrectionsEnabled = ChatPrefs.bool(ChatPrefs.correctionsEnabledKey, ChatPrefs.correctionsEnabledDefault)
        self.chatShowCorrectionTranslation = ChatPrefs.bool(ChatPrefs.showCorrectionTranslationKey, ChatPrefs.showCorrectionTranslationDefault)
        self.chatEagerAssist = ChatPrefs.bool(ChatPrefs.eagerAssistKey, ChatPrefs.eagerAssistDefault)
        self.chatAutoShowTranslation = ChatPrefs.bool(ChatPrefs.autoShowTranslationKey, ChatPrefs.autoShowTranslationDefault)
        self.chatHintCount = ChatPrefs.hintCount()
        self.chatAutoHints = ChatPrefs.bool(ChatPrefs.autoHintsKey, ChatPrefs.autoHintsDefault)
        self.chatInputModeRaw = UserDefaults.standard.string(forKey: ChatPrefs.inputModeKey) ?? ChatInputMode.speak.rawValue
        self.learnerName = UserDefaults.standard.string(forKey: ChatPrefs.learnerNameKey) ?? ""
        self.chatGenderColors = ChatPrefs.bool(ChatPrefs.genderColorsKey, ChatPrefs.genderColorsDefault)
        self.chatBestUnaidedStreak = UserDefaults.standard.integer(forKey: ChatPrefs.bestUnaidedStreakKey)
        self.chatPersonalizedCoaching = (UserDefaults.standard.object(forKey: LearnerMemory.personalizedCoachingKey) as? Bool) ?? true
        self.chatSpacedReview = ChatPrefs.bool(ChatPrefs.spacedReviewKey, ChatPrefs.spacedReviewDefault)
        self.classFeedsCoach = ChatPrefs.bool(ChatPrefs.classFeedsCoachKey, ChatPrefs.classFeedsCoachDefault)
        self.chatSpacedReviewScopeRaw = UserDefaults.standard.string(forKey: ChatPrefs.spacedReviewScopeKey) ?? SpacedReviewScope.everywhere.rawValue
        let paperModelRaw = UserDefaults.standard.string(forKey: "selectedPaperModel") ?? ""
        self.selectedPaperModel = MLXModel(rawValue: paperModelRaw) ?? PaperStudyService.requiredModel

        // Story settings — the level comes from `germanLevel` above, and the model resolves to the
        // best tutor this device already has when nobody has picked one.
        let storyModelRaw = UserDefaults.standard.string(forKey: StoryStudyService.selectionDefaultsKey) ?? ""
        self.selectedStoryModel = StoryStudyService.resolve(MLXModel(rawValue: storyModelRaw))
        self.storyGenreRaw = UserDefaults.standard.string(forKey: "storyGenreRaw") ?? StoryGenre.alltag.rawValue
        self.storyQuestionTypesRaw = UserDefaults.standard.string(forKey: "storyQuestionTypesRaw")
            ?? StoryQuestion.Kind.multipleChoice.rawValue
        let storedStoryQuestionCount = UserDefaults.standard.integer(forKey: "storyQuestionCount")
        self.storyQuestionCount = [4, 6, 8, 10].contains(storedStoryQuestionCount) ? storedStoryQuestionCount : 6
        self.storyIllustrationsEnabled = (UserDefaults.standard.object(forKey: "storyIllustrationsEnabled") as? Bool) ?? false
        let storedStoryImageCount = UserDefaults.standard.integer(forKey: "storyImageCount")
        self.storyImageCount = (1...4).contains(storedStoryImageCount) ? storedStoryImageCount : 2
        self.storyTranslationEnabled = (UserDefaults.standard.object(forKey: "storyTranslationEnabled") as? Bool) ?? false
        self.storyTimeCountsTowardStreak = (UserDefaults.standard.object(forKey: "storyTimeCountsTowardStreak") as? Bool) ?? true
        self.storyFeedsCoach = (UserDefaults.standard.object(forKey: "storyFeedsCoach") as? Bool) ?? true

        // Gamification — on by default; the study log it's derived from exists either way.
        self.gamificationEnabled = (UserDefaults.standard.object(forKey: "gamificationEnabled") as? Bool) ?? true
        let storedGoal = UserDefaults.standard.integer(forKey: "dailyGoalMinutes")
        self.dailyGoalMinutes = ExperienceService.validDailyGoal(storedGoal)
        self.gamificationCelebrationsEnabled = (UserDefaults.standard.object(forKey: "gamificationCelebrationsEnabled") as? Bool) ?? true
        self.gamificationBadgesEnabled = (UserDefaults.standard.object(forKey: "gamificationBadgesEnabled") as? Bool) ?? true
        self.gamificationPyramidEnabled = (UserDefaults.standard.object(forKey: "gamificationPyramidEnabled") as? Bool) ?? true
        self.gamificationRememberProbeEnabled = (UserDefaults.standard.object(forKey: "gamificationRememberProbeEnabled") as? Bool) ?? true

        // Practice reminders — opt-in, so the master switch defaults off (nothing is scheduled while
        // it's off). The checkpoint set is pre-seeded with a gentle escalating ladder so flipping the
        // switch on is immediately useful.
        self.practiceRemindersEnabled = UserDefaults.standard.bool(forKey: ReminderPrefs.enabledKey)
        self.practiceReminderCheckpointsRaw = UserDefaults.standard.string(forKey: ReminderPrefs.checkpointsKey)
            ?? ReminderCheckpoint.defaultRaw
    }
}

/// The placement check and the first-launch wizard read and set the learner's level, haptics and
/// tutor through this (OnboardingHost.swift, shared with the Android app).
extension MLXModelManager: OnboardingLearner {}

/// Settings ▸ Gamification reads and sets the switches through this (GamificationHost.swift,
/// shared with the Android app).
extension MLXModelManager: GamificationHost {}

/// Settings ▸ Reminders reads and sets the reminder settings through this (PracticeReminderPlan.swift,
/// shared with the Android app).
extension MLXModelManager: ReminderHost {}
