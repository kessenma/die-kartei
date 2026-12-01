//
//  WeekInReviewService+Platform.swift
//  german-ai-flashcards
//
//  iOS's conversations in the shared week in review (WeekInReviewService.swift, DieKarteiCore):
//  the due words a chat re-used come from its saved summary.
//

import Foundation

extension ChatConversation: WeekReviewChat {
    var spacedReviewWords: [String] { summary?.spacedReviews ?? [] }
}
