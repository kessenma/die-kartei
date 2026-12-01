//
//  ProgressSnapshotStore+Platform.swift
//  german-ai-flashcards
//
//  iOS's weekly snapshot hook: fetch the models only when a snapshot is due, then record it with
//  the shared recorder (`ProgressSnapshotLog`, ProgressSnapshotStore.swift in DieKarteiCore).
//

import Foundation
import SwiftData

@MainActor
enum ProgressSnapshotService {

    /// About weekly (the shared recorder's cadence).
    static var cadenceDays: Int { ProgressSnapshotLog.cadenceDays }

    /// Take a snapshot if one is due, detecting fresh milestones along the way.
    static func recordIfDue(in context: ModelContext, now: Date = Date()) {
        guard ProgressSnapshotLog.isDue(now: now) else { return }

        let prepositionStats = (try? context.fetch(FetchDescriptor<PrepositionStat>())) ?? []
        let cards = (try? context.fetch(FetchDescriptor<SavedCard>())) ?? []
        let storyAttempts = (try? context.fetch(FetchDescriptor<StoryQuizAttempt>())) ?? []
        let profile = (try? context.fetch(FetchDescriptor<LearnerProfile>()))?.first
        let studyDays = (try? context.fetch(FetchDescriptor<StudyDay>())) ?? []
        let articleStats = (try? context.fetch(FetchDescriptor<ArticleWordStat>())) ?? []
        let matchingStats = (try? context.fetch(FetchDescriptor<MatchingPairStat>())) ?? []
        let conversations = (try? context.fetch(FetchDescriptor<ChatConversation>())) ?? []

        let snapshot = PyramidService.snapshot(
            prepositionStats: prepositionStats,
            cards: cards,
            storyAttempts: storyAttempts,
            profile: profile,
            studyDays: studyDays,
            articleStats: articleStats,
            matchingStats: matchingStats,
            placement: PlacementService.current,
            conversations: conversations
        )
        ProgressSnapshotLog.record(
            snapshot: snapshot,
            wellHeldConversations: ConversationQualityService.wellHeldCount(
                conversations.filter { ConversationQualityService.density($0) != nil }
            ),
            streak: StudyLogService.currentStreak(studyDays),
            level: ExperienceService.level(for: studyDays),
            grammar: profile?.grammar,
            cards: cards,
            now: now
        )
    }
}
