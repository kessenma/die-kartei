//
//  MatchingSession+Platform.swift
//  german-ai-flashcards
//
//  What a matching round's deck id is, per platform. iOS: the `SavedDeck`'s SwiftData id, which
//  `DeckStore.saveQuizResult` looks the deck up by. The Android app's core has its own
//  (DieKarteiCore/Sources/DieKarteiCore/Platform/MatchingSession+Android.swift: the deck record's
//  UUID).
//

import SwiftData

typealias MatchingDeckID = PersistentIdentifier
