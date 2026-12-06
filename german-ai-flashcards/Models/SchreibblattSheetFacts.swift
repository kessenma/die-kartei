//
//  SchreibblattSheetFacts.swift
//  german-ai-flashcards
//
//  What a writing sheet's stored fields mean: its frozen words, its format and layout, whether it
//  is finished, which part of a set it is. iOS's `SchreibblattSheet` (SwiftData, local-only) and
//  Android's sheet both adopt `SchreibblattSheetFacts`, so the two read a sheet the same way.
//  Foundation only (DieKarteiCore). See docs/SCHREIBBLATT.md.
//

#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// A sheet's stored fields (`SchreibblattSheet`).
protocol SchreibblattSheetFacts {
    var id: UUID { get }
    var title: String { get }
    var repetitions: Int { get }
    var prefillEnglish: Bool { get }
    /// Abruf: the Vorlage's German is blank too (`SchreibblattLayout.hideGerman`). Frozen.
    var hideGerman: Bool { get }
    /// `SchreibblattRecallMarks` as JSON: the learner's own ✓/✗ per row of an Abruf sheet.
    var recallMarksData: Data? { get }
    /// Abruf's Lösung table: the seed of its passes' orders (`SchreibblattRecall.passOrders`).
    /// 0 for every other sheet, and for Abruf sheets made before it (a blank Vorlage). Frozen.
    var recallSeed: Int { get }
    var notebookLines: Bool { get }
    /// The English column's width, frozen at creation; 0 for sheets made before it was measured.
    var englishColumnWidth: Double { get }
    /// `[SchreibblattWord]` as JSON.
    var wordsData: Data? { get }
    /// `[UUID]` of the decks the words came from, as JSON.
    var sourceDeckIDsData: Data? { get }
    var strokeCount: Int { get }
    var finishedAt: Date? { get }
    var seriesID: UUID? { get }
    var partIndex: Int { get }
    var partCount: Int { get }
    /// Which way up and how the tables sit (`paperRaw`, `arrangementRaw`).
    var format: SchreibblattFormat { get }
    /// Bilder: the Vorlage's picture column, frozen. Android's sheets have none yet (false).
    var pictureColumn: Bool { get }
    /// Bilder: Abruf's prompt (`SchreibblattRecallCue`), frozen. Android's sheets: "english".
    var recallCueRaw: String { get }
}

extension SchreibblattSheetFacts {
    /// Android's sheet has no pictures yet: its record keeps no such field, so it reads none.
    var pictureColumn: Bool { false }
    var recallCueRaw: String { SchreibblattRecallCue.english.rawValue }

    var recallCue: SchreibblattRecallCue { SchreibblattRecallCue(raw: recallCueRaw) }

    /// The frozen words. Empty when the blob is missing or from a version that cannot be read,
    /// which `layout` then turns into an empty sheet rather than a broken one.
    var words: [SchreibblattWord] {
        guard let wordsData,
              let decoded = try? JSONDecoder().decode([SchreibblattWord].self, from: wordsData)
        else { return [] }
        return decoded
    }

    var sourceDeckIDs: [UUID] {
        guard let sourceDeckIDsData,
              let decoded = try? JSONDecoder().decode([UUID].self, from: sourceDeckIDsData)
        else { return [] }
        return decoded
    }

    var paper: SchreibblattLayout.Paper {
        format.paper(wordCount: words.count, repetitions: repetitions, recall: isRecallTable)
    }

    /// An Abruf sheet with the Lösung table (no Vorlage, the answer column, a new order each
    /// pass). Older Abruf sheets keep the blank Vorlage they were written on.
    var isRecallTable: Bool { hideGerman && recallSeed != 0 }

    /// Endless and Einzeln sheets are written on the iPad only: there is no paper to print them on.
    var canExport: Bool { !format.arrangement.isScreenOnly }

    /// The geometry for this sheet. Rebuilt rather than stored, and deterministic from the frozen
    /// knobs — that is what lets the ink keep sitting where it was written.
    var layout: SchreibblattLayout {
        SchreibblattLayout(words: words, repetitions: repetitions, prefillEnglish: prefillEnglish,
                           englishColumnWidth: englishColumnWidth > 0 ? CGFloat(englishColumnWidth) : nil,
                           paper: paper, hideGerman: hideGerman, recallSeed: recallSeed,
                           pictureColumn: pictureColumn, recallCue: recallCue)
    }

    var isFinished: Bool { finishedAt != nil }

    /// The learner's ✓/✗ on an Abruf sheet; empty for any other.
    var recallMarks: SchreibblattRecallMarks { SchreibblattRecallMarks.decode(recallMarksData) }

    /// A finished Abruf sheet's grid for the checkpoint: every written word's mark per pass.
    var recallSummary: SchreibblattRecall.Summary? {
        guard hideGerman else { return nil }
        return SchreibblattRecall.summary(words: writtenWords, marks: recallMarks, passes: repetitions)
    }

    /// The words actually on the sheet: a selection bigger than a page keeps only what fits
    /// (`SchreibblattLayout` clamps the same way), so this is what was written, and what
    /// "practise these words" means.
    var writtenWords: [SchreibblattWord] {
        Array(words.prefix(SchreibblattLayout.maxWordCount(paper: paper)))
    }

    var isPart: Bool { seriesID != nil }

    /// "Teil 3 von 5".
    var partLabel: String { "Teil \(partIndex + 1) von \(max(partCount, partIndex + 1))" }

    /// How many times each word gets written, said the way the setup screen says it.
    var summary: String {
        let words = self.words.count
        let wordLabel = words == 1 ? "1 Wort" : "\(words) Wörter"
        let passLabel = repetitions == 1 ? "1×" : "\(repetitions)×"
        return "\(wordLabel) · \(passLabel)"
    }
}

/// The stored names of a sheet's format (`SchreibblattSheet.paperRaw`, `.arrangementRaw`).
enum SchreibblattSheetCodes {
    /// "a4" upright, "a4-landscape" on its side, so Letter can arrive later without a migration.
    static func paperRaw(for orientation: SchreibblattOrientation) -> String {
        switch orientation {
        case .portrait: "a4"
        case .landscape: "a4-landscape"
        }
    }

    static func orientation(paperRaw: String) -> SchreibblattOrientation {
        paperRaw == Self.paperRaw(for: .landscape) ? .landscape : .portrait
    }

    static func arrangement(raw: String) -> SchreibblattArrangement {
        SchreibblattArrangement(rawValue: raw) ?? .pages
    }

    /// The title a sheet gets from its words: the first word, so a list of sheets reads as
    /// something rather than a row of dates.
    static func defaultTitle(for words: [SchreibblattWord]) -> String {
        guard let first = words.first else { return "Schreibblatt" }
        let noun = ArticleGameService.bareNoun(first.german)
        return words.count == 1 ? noun : "\(noun) +\(words.count - 1)"
    }

    /// The finished sheets each word was written on, counting only what was on the page
    /// (`writtenWords`) and a word once per sheet.
    static func writtenCounts(_ sheets: [some SchreibblattSheetFacts]) -> [UUID: Int] {
        var counts: [UUID: Int] = [:]
        for sheet in sheets where sheet.isFinished {
            for id in Set(sheet.writtenWords.map(\.id)) { counts[id, default: 0] += 1 }
        }
        return counts
    }
}
