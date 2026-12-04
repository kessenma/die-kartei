//
//  InkProbeTests.swift
//  german-ai-flashcardsTests
//
//  The ink probe's pure part (`InkProbe`, docs/WRITING_RECALL.md ▸ Phase 2): the word list covers
//  what handwriting reading gets wrong, what counts as an exact hit, and the text report.
//

import Foundation
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct InkProbeTests {

    @Test func theWordsCoverUmlautsEszettCapitalsAndPhrases() {
        let words = InkProbe.words
        #expect(words.count == 40)
        #expect(Set(words).count == 40)
        #expect(words.filter { $0.contains("ß") }.count >= 5)
        #expect(words.contains { $0.first.map { "ÄÖÜ".contains($0) } == true })
        #expect(words.filter { $0.contains(where: { "äöü".contains($0) }) }.count >= 15)
        #expect(words.filter { CardKind.isPhrase($0) }.count >= 5)
        #expect(words.filter { $0.first?.isUppercase == true }.count >= 3)
    }

    @Test func exactMeansCaseUmlautsAndEszettAsWritten() {
        #expect(InkProbe.isExact("die Straße", "die Straße"))
        #expect(InkProbe.isExact(" die  Straße. ", "die Straße"))
        #expect(!InkProbe.isExact("die StraBe", "die Straße"))
        #expect(!InkProbe.isExact("die Strasse", "die Straße"))
        #expect(!InkProbe.isExact("übung", "Übung"))
        #expect(InkProbe.isLoose("übung", "Übung"))
        #expect(!InkProbe.isLoose("Ubung", "Übung"))
        #expect(!InkProbe.isExact(nil, "Übung"))
    }

    @Test func theSummaryCountsEachReaderOnWhatItRead() {
        let results = [
            InkProbeResult(id: 0, word: "müde", vision: "mude", pencilKit: "müde", pencilKitRan: true),
            InkProbeResult(id: 1, word: "Übung", vision: "übung", pencilKit: nil, pencilKitRan: true),
            InkProbeResult(id: 2, word: "fahren", vision: "fahren", pencilKit: nil, pencilKitRan: false),
        ]
        let s = InkProbe.summary(results)
        #expect(s.asked == 3 && s.visionExact == 1 && s.visionLoose == 2)
        #expect(s.pencilKitAsked == 2 && s.pencilKitExact == 1 && s.pencilKitLoose == 1)
        #expect(InkProbe.rate(1, of: 3) == "1/3 (33%)")
        #expect(InkProbe.rate(0, of: 0) == "–")

        let report = InkProbe.report(results, pencilKitLanguages: ["de-Latn-DE", "en-Latn-US"], device: "iPad",
                                     osVersion: "iPadOS 27.2", date: Date(timeIntervalSinceReferenceDate: 0))
        #expect(report.contains("Vision (de-DE): exact 1/3 (33%), ignoring case 2/3 (67%)"))
        #expect(report.contains("PKStrokeRecognizer languages: de-Latn-DE, en-Latn-US"))
        #expect(report.contains("1\tmüde\tmude\t✗\tmüde\t✓"))
        #expect(report.contains("3\tfahren\tfahren\t✓\tn/a\t"))
        #expect(InkProbe.report([], pencilKitLanguages: nil, device: "iPad", osVersion: "26", date: Date())
            .contains("PKStrokeRecognizer: needs iOS 27"))
    }
}
