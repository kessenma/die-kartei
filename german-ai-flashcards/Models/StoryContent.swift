//
//  StoryContent.swift
//  german-ai-flashcards
//
//  What a story is made of besides its text: questions, glossary entries, speakers and picture
//  records. Moved out of StudyStory.swift (a SwiftData file) unchanged, so Android's story record
//  and the shared story steps use the same types. Foundation only (DieKarteiCore).
//

import Foundation

// MARK: - Question

/// One comprehension question generated for a story. `kind` decides the answer surface:
/// option buttons, a typed blank, or a written answer graded by the model.
nonisolated struct StoryQuestion: Codable, Hashable, Identifiable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case multipleChoice
        case fillInBlank
        case fillInBlankChoices
        case freeResponse

        var id: String { rawValue }

        var label: String {
            switch self {
            case .multipleChoice: "Multiple choice"
            case .fillInBlank: "Fill in the blank"
            case .fillInBlankChoices: "Blank with choices"
            case .freeResponse: "Free response"
            }
        }

        var detail: String {
            switch self {
            case .multipleChoice: "Pick the right answer from three options."
            case .fillInBlank: "Type the missing word in a story sentence."
            case .fillInBlankChoices: "Pick the missing word from three options."
            case .freeResponse: "Write an answer in German; the AI grades it."
            }
        }
    }

    var kind: Kind
    /// The question text — for the blank kinds, a story sentence containing ______.
    var question: String
    /// Answer options for the choice kinds; empty otherwise.
    var options: [String]
    /// Index into `options` of the right answer, for the choice kinds.
    var correctIndex: Int?
    /// The blank's solution word, the Musterantwort for free response, or the correct
    /// option's text for the choice kinds (kept for the reveal/missed list).
    var answer: String?
    /// The story sentence that proves the answer — shown after answering ("Im Text: …").
    var evidence: String?

    var id: String { kind.rawValue + "|" + question }
}

// MARK: - Glossary

/// A hard word from the story with its English meaning, shown under the text.
nonisolated struct GlossaryEntry: Codable, Hashable, Identifiable {
    var german: String
    var english: String
    var id: String { german.lowercased() }

    /// A story's looked-up words with one more (`StudyStory.recordLookup`): deduplicated on the
    /// German form ignoring case, the repeat moving back to the top. Nil when there's nothing to
    /// record (an empty word or meaning).
    static func lookups(_ entries: [GlossaryEntry], adding german: String, english: String) -> [GlossaryEntry]? {
        let trimmed = german.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !english.isEmpty else { return nil }
        var entries = entries.filter { $0.german.caseInsensitiveCompare(trimmed) != .orderedSame }
        entries.insert(GlossaryEntry(german: trimmed, english: english), at: 0)
        return entries
    }
}

// MARK: - Speaker

/// One named speaker in a dialogue/e-mail story, with an inferred voice role. Used to assign
/// distinct TTS voices per speaker in listening mode; populated only for `hasNamedSpeakers` genres.
nonisolated struct StorySpeaker: Codable, Hashable, Identifiable {
    /// Voice role the character maps to — the learner sets one downloaded voice per role.
    enum Role: String, Codable, CaseIterable {
        case male, female, boy, girl
    }

    /// The name exactly as it prefixes the character's lines ("Kyle" in "Kyle: …").
    var name: String
    var role: Role
    var id: String { name.lowercased() }
}

// MARK: - Illustration

/// One generated illustration for a story. The PNG lives on disk under
/// `StoryImageStore.directory(for: story.id)`; this record is what's persisted on the story.
nonisolated struct StoryImageRecord: Codable, Hashable, Identifiable {
    /// File name within the story's image directory ("00.png", "01.png", …).
    var fileName: String
    /// The full positive Stable Diffusion prompt that produced the image, for provenance.
    var prompt: String
    /// Which paragraph the image follows in the read view; nil = the header/hero image.
    var paragraphAnchorIndex: Int?
    var id: String { fileName }
}
