//
//  WeekInReviewSection.swift
//  german-ai-flashcards
//
//  The "This Week" growth block that sits right under the streak calendar in the Home hub. It turns
//  the same `StudyDay` log the streak is built on into a short *growth* story — a 2×2 grid of the
//  week's activity, each figure shown against the previous seven days, topped by an upbeat headline
//  ("Cards reviewed up 3× this week" / "12 words retained"). Below it, a one-tap **Weekly recap**
//  starts a conversation pre-seeded with this week's shakiest grammar tags, so the coach recycles
//  weak spots and saved words in one sitting (see docs/FUTURE_FEATURES.md #6 + #7).
//
//  A from–until picker can swap the rolling week for any window; the comparison then becomes the
//  equally long window before it, and the header, footer, headline, and "of N" all follow, so the
//  section never describes a range it isn't showing.
//
//  The block itself is WeekInReviewContent.swift (shared with Android); this view reads the log
//  and chats, keeps the range, and starts the recap chat.
//

import SwiftUI
import SwiftData

struct WeekInReviewSection: View {
    @Bindable var coordinator: GenerationCoordinator

    @Environment(\.modelContext) private var modelContext

    @Query private var studyDays: [StudyDay]
    @Query(sort: \ChatConversation.createdAt, order: .reverse) private var conversations: [ChatConversation]
    @Query private var profiles: [LearnerProfile]

    /// Set to launch the recap chat once its config + conversation are built.
    @State private var recapChat: ActiveChat?

    // MARK: Range
    //
    // Default is the rolling last-7-days window the section was built around. Picking either date
    // flips `usesCustomRange`, and the section then reports on that window against the equally long
    // one before it. Deliberately *not* persisted: a custom range is a "let me look at something"
    // action, and the honest default to come back to is always this week.

    @State private var rangeStart = WeekInReviewContent.defaultStart
    @State private var rangeEnd = WeekInReviewContent.defaultEnd
    @State private var usesCustomRange = false
    @State private var isRangeExpanded = false

    private var review: WeekInReview {
        guard usesCustomRange else {
            return WeekInReviewService.summary(days: studyDays, conversations: conversations)
        }
        let cal = Calendar.current
        let start = cal.startOfDay(for: rangeStart)
        // The picker names an inclusive last day; the service window is half-open.
        let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: rangeEnd)) ?? start
        return WeekInReviewService.summary(
            days: studyDays, conversations: conversations,
            from: start, to: max(end, start), periodLabel: "in this range"
        )
    }

    private var profile: LearnerProfile? { profiles.first }

    var body: some View {
        WeekInReviewContent(
            review: review,
            rangeStart: $rangeStart,
            rangeEnd: $rangeEnd,
            usesCustomRange: $usesCustomRange,
            isRangeExpanded: $isRangeExpanded,
            recapSubtitle: WeekInReviewService.recapSubtitle(weakFocuses),
            startRecap: startRecap
        )
        .fullScreenCover(item: $recapChat) { chat in
            ConversationView(
                conversation: chat.conversation,
                config: chat.config,
                modelManager: coordinator.modelManager,
                mlxService: coordinator.mlxService
            )
        }
    }

    /// This week's shakiest grammar structures, worst-first (the core's rule).
    private var weakFocuses: [GrammarFocus] {
        WeekInReviewService.weakFocuses(profile?.grammar ?? [:])
    }

    private func startRecap() {
        let config = recapConfig()
        let convo = ChatConversation(config: config)
        // Freestyle chats title as "Freies Gespräch"; a recap deserves its own name in the list.
        convo.title = WeekInReviewService.recapTitle
        modelContext.insert(convo)
        try? modelContext.save()
        recapChat = ActiveChat(conversation: convo, config: config)
    }

    /// A freestyle chat pre-seeded with the week's weak grammar tags. The coach memory (recent words
    /// + slips) and any SRS-due words are injected automatically by `ConversationEngine` at session
    /// start, so this only needs to steer toward the shaky structures the recap is meant to revisit.
    private func recapConfig() -> ConversationConfig {
        let manager = coordinator.modelManager
        var config = ConversationConfig(model: manager.selectedChatModel)
        config.learnerName = ConversationConfig.learnerName(from: manager.learnerName)
        config.mode = .freestyle
        config.focusAreas = weakFocuses
        config.level = manager.germanLevel
        config.formality = Formality(rawValue: manager.chatFormalityRaw) ?? .du
        config.correctionsEnabled = manager.chatCorrectionsEnabled
        config.correctionTranslationEnabled = manager.chatShowCorrectionTranslation
        config.strictness = CorrectionStrictness(rawValue: manager.chatStrictnessRaw) ?? .balanced
        config.autoPlay = manager.autoPlayReplies
        config.inputMode = manager.chatInputMode
        config.eagerAssist = manager.chatEagerAssist
        config.autoShowTranslation = manager.chatAutoShowTranslation
        config.hintCount = manager.chatHintCount
        config.autoHints = manager.chatAutoHints
        config.genderColors = manager.chatGenderColors
        return config
    }
}
