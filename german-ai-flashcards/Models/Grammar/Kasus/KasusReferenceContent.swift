//
//  KasusReferenceContent.swift
//  german-ai-flashcards
//
//  Which table a drill's question-mark menu may pin (`GrammarTopic.reference`); the pinned view is
//  in Features/Grammar/Shared/KasusReference.swift. Foundation only (DieKarteiCore).
//

import Foundation

/// What the question-mark menu may pin: the article table for the case path, the reflexive
/// pronoun table for the reflexive topic.
enum KasusReferenceContent: Hashable {
    case articles([GrammarCase])
    case reflexivePronouns

    var title: String {
        switch self {
        case .articles:          BilingualLabel.text("Artikeltabelle · Article table")
        case .reflexivePronouns: BilingualLabel.text("Reflexivpronomen · Reflexive pronouns")
        }
    }

    var pinLabel: String {
        switch self {
        case .articles:          BilingualLabel.text("Artikeltabelle · Reference")
        case .reflexivePronouns: BilingualLabel.text("Pronomen · Reference")
        }
    }
}
