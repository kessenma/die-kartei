//
//  ConversationQualityService+Platform.swift
//  german-ai-flashcards
//
//  iOS's calls into the shared conversation-quality rules (ConversationQualityService.swift,
//  DieKarteiCore) with its `ChatConversation`s: each reads the conversation's saved summary.
//

import Foundation

extension ConversationQualityService {
    static func density(_ conversation: ChatConversation) -> Double? {
        density(conversation.summary)
    }

    static func isWellHeld(_ conversation: ChatConversation) -> Bool {
        isWellHeld(conversation.summary)
    }

    static func wellHeldCount(_ conversations: [ChatConversation]) -> Int {
        // Closure literals rather than bare function references: `ChatConversation` is a
        // MainActor-isolated `@Model`, so passing `isWellHeld` directly hands an isolated function
        // to a nonisolated higher-order call. A literal inherits the caller's isolation instead.
        wellHeldCount(conversations.map { $0.summary })
    }

    static func distribution(_ conversations: [ChatConversation]) -> Distribution {
        distribution(conversations.map { $0.summary })
    }
}
