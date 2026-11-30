//
//  StudyStoryFacts.swift
//  german-ai-flashcards
//
//  A story as the shared code reads it: the fields `StudyStory` stores, decoded, and what they
//  mean (level, genre, word count, the cover picture). `StudyStory` (the SwiftData model) adopts
//  it, and so does Android's `StudyStoryRecord`, so the story rows, the filters and the reader's
//  pieces run on either. Likewise `StoryReadingFacts` and `StoryQuizFacts` for the reading
//  stretches and quiz attempts. Foundation only (DieKarteiCore).
//

import Foundation

protocol StudyStoryFacts {
    var id: UUID { get }
    var createdAt: Date { get }
    var title: String { get }
    var topic: String { get }
    /// A `CEFRLevel` raw value.
    var levelRaw: String { get }
    /// A `StoryGenre` raw value.
    var genreRaw: String? { get }
    var storyText: String { get }
    var englishText: String? { get }
    var questions: [StoryQuestion] { get }
    var glossary: [GlossaryEntry] { get }
    var speakers: [StorySpeaker] { get }
    var images: [StoryImageRecord] { get }
    /// Words looked up while reading, newest first.
    var lookups: [GlossaryEntry] { get }
    /// Hören ▸ Worum geht's?'s key points, in English.
    var keyPoints: [String] { get }
    var modelRaw: String? { get }
    var deckIDRaw: String? { get }
    var generationComplete: Bool { get }
    var bestScore: Int? { get }
    var lastStudiedAsListening: Bool { get }
    var easyReading: Bool { get }
}

extension StudyStoryFacts {
    var level: CEFRLevel { CEFRLevel(rawValue: levelRaw) ?? .a2 }
    var genre: StoryGenre { genreRaw.flatMap { StoryGenre(rawValue: $0) } ?? .alltag }

    var hasKeyPoints: Bool { !keyPoints.isEmpty }

    /// The hero image shown in the story header, if one was generated.
    var headerImage: StoryImageRecord? {
        images.first { $0.paragraphAnchorIndex == nil }
    }

    /// The picture that stands for the story in a list. Normally the header image — the header is
    /// slot 0, so it's the one image every illustrated story has — but it falls back to the first
    /// inline picture, so "has a picture" and "shows a picture" can't disagree when the header slot
    /// is the one that failed to render.
    var coverImage: StoryImageRecord? {
        let all = images
        return all.first { $0.paragraphAnchorIndex == nil } ?? all.first
    }

    /// Approximate word count, for the list display.
    var wordCount: Int {
        storyText.split { $0 == " " || $0 == "\n" }.count
    }
}

/// One stretch of reading or listening (`StoryReadingSession`).
protocol StoryReadingFacts {
    var date: Date { get }
    var storyID: UUID { get }
    var storyTitle: String { get }
    var levelRaw: String { get }
    var seconds: Int { get }
    var wasListening: Bool { get }
    var lookups: Int { get }
    var wordsSaved: Int { get }
    var wordsRead: Int { get }
}

extension StoryReadingFacts {
    var level: CEFRLevel { CEFRLevel(rawValue: levelRaw) ?? .a2 }
}

/// One finished comprehension quiz (`StoryQuizAttempt`).
protocol StoryQuizFacts {
    var date: Date { get }
    var storyID: UUID { get }
    var storyTitle: String { get }
    var levelRaw: String { get }
    var questionCount: Int { get }
    var correctCount: Int { get }
    var durationSeconds: Int { get }
    var wasListening: Bool { get }
    var writtenCount: Int { get }
}

extension StoryQuizFacts {
    var level: CEFRLevel { CEFRLevel(rawValue: levelRaw) ?? .a2 }

    var scorePercentage: Int {
        questionCount > 0 ? Int((Double(correctCount) / Double(questionCount) * 100).rounded()) : 0
    }

    var isPerfect: Bool { questionCount > 0 && correctCount == questionCount }
}

enum StoryReadingTotals {
    /// Time read per story, `storyID → seconds`: the story list's per-row time.
    static func secondsByStory(_ sessions: [any StoryReadingFacts]) -> [UUID: Int] {
        sessions.reduce(into: [:]) { map, session in
            map[session.storyID, default: 0] += session.seconds
        }
    }
}
