//
//  JobPostingRecord+Facts.swift
//  german-ai-flashcards
//
//  The job side of the job records (Records/JobRecords.swift, which the sync engine builds on its
//  own and so can't name `GlossaryEntry` or `ResumeFact`): the lookups and the résumé's facts
//  read and written as the models' setters write them. Android keeps its postings and résumé this
//  way. Foundation only.
//

import Foundation

extension JobPostingRecord: JobPostingFacts {
    var lookups: [GlossaryEntry] { StudyStoryRecord.decoded(lookupsJSON, as: [GlossaryEntry].self) ?? [] }

    /// `JobPosting.setLookups`.
    mutating func setLookups(_ entries: [GlossaryEntry], now: Date = Date()) {
        lookupsJSON = StudyStoryRecord.encoded(entries)
        updatedAt = now
    }

    /// `JobPosting.recordLookup`: case-insensitively once, a repeat moving back to the top.
    mutating func recordLookup(german: String, english: String, now: Date = Date()) {
        guard let entries = GlossaryEntry.lookups(lookups, adding: german, english: english) else { return }
        setLookups(entries, now: now)
    }

    var deckID: UUID? {
        get { deckIDRaw.flatMap { UUID(uuidString: $0) } }
        set { deckIDRaw = newValue?.uuidString }
    }

    /// A non-empty page link, or nil.
    var pageURL: URL? {
        guard let sourceURL, !sourceURL.isEmpty else { return nil }
        return URL(string: sourceURL)
    }
}
