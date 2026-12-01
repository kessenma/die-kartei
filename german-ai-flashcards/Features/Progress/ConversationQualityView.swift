//
//  ConversationQualityView.swift
//  german-ai-flashcards
//
//  Fortschritt ▸ Gespräche — what the learner's conversation history actually looks like, and the
//  measurement behind the Spitze's quality bar.
//
//  The Spitze is the only layer gated on a number that couldn't be settled by simulation:
//  correction density depends on how the coach model actually corrects real speech. So rather than
//  hard-code a bar and hope, this screen shows the real distribution and exactly how many
//  conversations would count at each candidate bar — the same "build the missing measurement"
//  discipline the placement cutoffs went through.
//
//  The screen's list is ConversationQualityList (ConversationQualityList.swift, shared with
//  Android); this view reads the conversations.
//

import SwiftUI
import SwiftData

struct ConversationQualityView: View {
    @Query(sort: \ChatConversation.createdAt, order: .reverse)
    private var conversations: [ChatConversation]

    var body: some View {
        ConversationQualityList(stats: ConversationQualityService.distribution(conversations))
    }
}
