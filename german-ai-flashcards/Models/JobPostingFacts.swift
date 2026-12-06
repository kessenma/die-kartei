//
//  JobPostingFacts.swift
//  german-ai-flashcards
//
//  What a job posting's fields mean, for the SwiftData model (`JobPosting`) and Android's record
//  (`JobPostingRecord`): where it came from, the employer line, the word count, the words looked
//  up in it. Shared with the Android app through DieKarteiCore. Foundation only.
//

import Foundation

/// Where a posting came from (`JobPosting.SourceKind`).
enum JobPostingSourceKind: String, CaseIterable {
    case link, pdf, paste, chat

    var label: String {
        switch self {
        case .link:  "From a link"
        case .pdf:   "PDF file"
        case .paste: "Pasted text"
        case .chat:  "From an interview"
        }
    }

    var systemImage: String {
        switch self {
        case .link:  "safari"
        case .pdf:   "doc.richtext"
        case .paste: "doc.on.clipboard"
        case .chat:  "bubble.left.and.bubble.right"
        }
    }
}

protocol JobPostingFacts {
    var id: UUID { get }
    var createdAt: Date { get }
    var title: String { get }
    var company: String? { get }
    var location: String? { get }
    var text: String { get }
    var sourceKindRaw: String { get }
    /// Words looked up while reading this posting, newest first.
    var lookups: [GlossaryEntry] { get }
}

extension JobPostingFacts {
    var sourceKind: JobPostingSourceKind { JobPostingSourceKind(rawValue: sourceKindRaw) ?? .paste }

    /// "Company · Location", whichever parts are filled in.
    var detailLine: String {
        [company, location]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    /// Approximate word count, for the list rows.
    var wordCount: Int {
        text.split { $0 == " " || $0 == "\n" }.count
    }

    /// The posting as the word count reads it.
    var asVocabSource: JobVocabSource { JobVocabSource(id: id, title: title, text: text) }
}
