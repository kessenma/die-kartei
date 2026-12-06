import Foundation
import Testing
@testable import DieKarteiCore

/// Verstanden? (docs/ON_DEVICE_AI.md ▸ 3): what the recognizer heard against the Diktat sentence,
/// word by word, and the probe that measures the recognizer (Settings ▸ Developer). Cases are
/// shaped like real recognizer output: digits for numbers, a split compound, fillers, a lost
/// umlaut, a word left out.
@MainActor
@Suite struct ReadAloudCheckTests {

    private func missed(_ r: ReadAloudResult) -> [String] { r.words.filter { !$0.understood }.map(\.text) }

    // MARK: Words understood or not

    @Test func wireframeSentenceMissesTheTwoMisheardWords() {
        let r = ReadAloudCheck.compare(reference: "Wir fahren am Wochenende zu meiner Großmutter nach Würzburg.",
                                       heard: "Wir fahren am Wochenende zu meiner Grußmutter nach Wirzburg")
        #expect(r.total == 9)
        #expect(r.understoodCount == 7)
        #expect(r.missedCount == 2)
        #expect(missed(r) == ["Großmutter", "Würzburg"])
        #expect(r.words[6].heardAs == "Grußmutter")
        #expect(r.words[8].heardAs == "Wirzburg")
        #expect(r.words[8].trailing == ".")
        let snippet = r.heardSnippet
        #expect(snippet?.map(\.text) == ["…", "zu", "meiner", "Grußmutter", "nach", "Wirzburg"])
        #expect(snippet?.map(\.unmatched) == [false, false, false, true, false, true])
        #expect(r.missedUnheard.isEmpty)
    }

    @Test func caseAndPunctuationDontMatter() {
        let r = ReadAloudCheck.compare(reference: "Darf ich Sie kurz stören?", heard: "darf ich sie kurz stören.")
        #expect(r.allUnderstood)
        #expect(r.heardSnippet == nil)
        #expect(r.share == 1)
    }

    @Test func digitsMatchNumberWords() {
        #expect(ReadAloudCheck.compare(reference: "Zu dieser Hochzeit kommen mehr als fünfzig Gäste.",
                                       heard: "Zu dieser Hochzeit kommen mehr als 50 Gäste.").allUnderstood)
        #expect(ReadAloudCheck.compare(reference: "Er ist neunzehnhundertachtzig geboren.",
                                       heard: "Er ist 1980 geboren").allUnderstood)
        #expect(ReadAloudCheck.compare(reference: "Wir kommen am dritten Mai.",
                                       heard: "Wir kommen am 3. Mai.").allUnderstood)
        #expect(ReadAloudCheck.compare(reference: "Das Zimmer kostet zweiundzwanzig Euro.",
                                       heard: "Das Zimmer kostet 22 €.").allUnderstood)
        #expect(ReadAloudCheck.compare(reference: "Das kostet tausend Euro.", heard: "Das kostet 1.000€").allUnderstood)
        // The other way round: a course sentence with digits, read as words.
        #expect(ReadAloudCheck.compare(reference: "Der Kurs beginnt um 9 Uhr.", heard: "Der Kurs beginnt um neun Uhr").allUnderstood)
        // A different number is a different word.
        let wrong = ReadAloudCheck.compare(reference: "Ich habe drei Kinder.", heard: "Ich habe 4 Kinder.")
        #expect(missed(wrong) == ["drei"])
        #expect(wrong.words[2].heardAs == "4")
    }

    @Test func umlautsAreNotFolded() {
        let r = ReadAloudCheck.compare(reference: "Das Kleid ist schön.", heard: "Das Kleid ist schon.")
        #expect(missed(r) == ["schön"])
        #expect(r.words[3].heardAs == "schon")
    }

    @Test func eszettAndHyphensDontMatter() {
        #expect(ReadAloudCheck.compare(reference: "In meiner Freizeit spiele ich oft Fußball.",
                                       heard: "In meiner Freizeit spiele ich oft Fussball").allUnderstood)
        #expect(ReadAloudCheck.compare(reference: "Schreib mir bitte eine E-Mail.",
                                       heard: "Schreib mir bitte eine Email.").allUnderstood)
    }

    @Test func compoundsSplitOrJoinedStillCount() {
        let split = ReadAloudCheck.compare(reference: "Das Wetter am Wochenende wird gut.",
                                           heard: "Das Wetter am Wochen Ende wird gut")
        #expect(split.allUnderstood)
        #expect(split.heard.allSatisfy { $0.matched })
        #expect(ReadAloudCheck.compare(reference: "Heute bleibe ich zu Hause.", heard: "Heute bleibe ich zuhause").allUnderstood)
        #expect(ReadAloudCheck.compare(reference: "Ich mache nächste Woche eine Geschäftsreise.",
                                       heard: "Ich mache nächste Woche eine Geschäfts Reise").allUnderstood)
    }

    @Test func fillersDropAndExtraWordsDontCount() {
        let r = ReadAloudCheck.compare(reference: "Ich trinke morgens immer Tee.",
                                       heard: "Ich äh trinke ähm morgens immer immer Tee")
        #expect(r.allUnderstood)
        #expect(r.heard.map(\.text) == ["Ich", "trinke", "morgens", "immer", "immer", "Tee"])
        #expect(r.heard.filter { !$0.matched }.count == 1)
        // „um“ is a word, never a filler.
        #expect(ReadAloudCheck.compare(reference: "Der Zug fährt um acht Uhr ab.",
                                       heard: "Der Zug fährt um 8 Uhr ab").allUnderstood)
    }

    @Test func aWordLeftOutHasNothingHeard() {
        let r = ReadAloudCheck.compare(reference: "Ich trinke morgens immer Tee.", heard: "Ich trinke immer Tee")
        #expect(missed(r) == ["morgens"])
        #expect(r.words[2].heardAs == nil)
        #expect(r.missedUnheard == ["morgens"])
        #expect(r.heardSnippet == nil)
    }

    @Test func nothingHeardMissesEveryWord() {
        let r = ReadAloudCheck.compare(reference: "Wie viele Kinder haben Sie?", heard: "  ")
        #expect(r.nothingHeard)
        #expect(r.understoodCount == 0)
        #expect(r.missedUnheard.count == 5)
        #expect(!r.allUnderstood)
    }

    @Test func oneHeardWordGoesToTheMostAlikeMiss() {
        let r = ReadAloudCheck.compare(reference: "Wir gehen in den Park.", heard: "Wir gehen ins Park.")
        #expect(missed(r) == ["in", "den"])
        #expect(r.words[2].heardAs == "ins")
        #expect(r.words[3].heardAs == nil)
    }

    @Test func aRunOfMissesPairsInOrder() {
        let r = ReadAloudCheck.compare(reference: "Ich warte am Bahnhof auf meinen Bruder.",
                                       heard: "Ich warte am Bad Hof auf meinem Bruder")
        #expect(missed(r) == ["Bahnhof", "meinen"])
        #expect(r.words[3].heardAs == "Bad Hof")
        #expect(r.words[5].heardAs == "meinem")
    }

    @Test func aRepairedSlipLooksLikeTheRightWord() {
        // Read with the slip „meine“; the recognizer's language model writes „meiner“.
        let r = ReadAloudCheck.compare(reference: "Wir fahren zu meine Großmutter.", heard: "Wir fahren zu meiner Großmutter.")
        #expect(missed(r) == ["meine"])
        #expect(r.words[3].heardAs == "meiner")
    }

    @Test func numberWordsCoverYearsOrdinalsAndEin() {
        #expect(ReadAloudCheck.numberValues("fünfzig") == [50])
        #expect(ReadAloudCheck.numberValues("einundzwanzig") == [21])
        #expect(ReadAloudCheck.numberValues("neunzehnhundertsiebenundachtzig") == [1987])
        #expect(ReadAloudCheck.numberValues("zweitausendvierundzwanzig") == [2024])
        #expect(ReadAloudCheck.numberValues("ersten") == [1])
        #expect(ReadAloudCheck.numberValues("einen") == [1])
        #expect(ReadAloudCheck.numberValues("1.000") == [1000])
        #expect(ReadAloudCheck.numberValues("Haus").isEmpty)
        #expect(ReadAloudCheck.numberValues("3,5").isEmpty)
    }

    // MARK: Stored

    @Test func theRecordKeepsCountsOnly() {
        let r = ReadAloudCheck.compare(reference: "Das Auto steht vor der Tür.", heard: "Das Auto steht vor der Tour")
        let record = r.record(tries: 2)
        #expect(record == ReadAloudRecord(words: 6, understood: 5, tries: 2))
        #expect(r.record(tries: 0).tries == 1)
    }

    @Test func anItemWithoutReadAloudEncodesAsBefore() throws {
        var item = HoerenItem(id: 0, expected: "Das Auto steht vor der Tür.", spoken: "Das Auto steht vor der Tür.")
        let plain = String(decoding: try JSONEncoder().encode(item), as: UTF8.self)
        #expect(!plain.contains("readAloud"))
        item.readAloud = ReadAloudRecord(words: 6, understood: 5, tries: 1)
        let data = try JSONEncoder().encode(item)
        #expect(String(decoding: data, as: UTF8.self).contains("readAloud"))
        #expect(try JSONDecoder().decode(HoerenItem.self, from: data).readAloud?.understood == 5)
        // An older item shape decodes with no read-aloud.
        let old = try JSONDecoder().decode(HoerenItem.self, from: Data(plain.utf8))
        #expect(old.readAloud == nil)
    }

    @Test func roundStatsCountTheReadAloudSentences() {
        var a = HoerenItem(id: 0, expected: "A b c.", spoken: "A b c.")
        a.readAloud = ReadAloudRecord(words: 6, understood: 5)
        var b = HoerenItem(id: 1, expected: "A b c.", spoken: "A b c.")
        b.readAloud = ReadAloudRecord(words: 4, understood: 4, tries: 2)
        let c = HoerenItem(id: 2, expected: "A b c.", spoken: "A b c.")
        let stats = DiktatRoundStats(items: [a, b, c], seconds: 60)
        #expect(stats.readAloud == 2)
        #expect(stats.readAloudWords == 10)
        #expect(stats.readAloudUnderstood == 9)
    }

    @Test func hoerenStatsFoldTheReadAloudSentences() {
        var item = HoerenItem(id: 0, expected: "Das Auto steht vor der Tür.", spoken: "Das Auto steht vor der Tür.")
        item.readAloud = ReadAloudRecord(words: 6, understood: 4)
        var round = HoerenRoundRecord(kind: .diktat, date: Date(timeIntervalSinceReferenceDate: 817_000_000))
        round.levelRaw = "A1"
        round.askedCount = 1
        round.setItems([item])
        let stats = HoerenStats(rounds: [round])
        #expect(stats.readAloudSentences == 1)
        #expect(stats.readAloudWords == 6)
        #expect(stats.readAloudUnderstood == 4)
    }

    // MARK: The probe

    @Test func probeHasThirtyNormalAndTenSlippedSentences() {
        let items = ReadAloudProbe.items
        #expect(items.count == 40)
        #expect(items.filter { $0.slip == nil }.count == 30)
        #expect(items.map(\.id) == Array(0..<40))
        #expect(Set(items.map(\.sentence)).count == 40)
        let kinds = items.compactMap(\.slip).map(\.kind)
        #expect(kinds.filter { $0 == .ending }.count == 4)
        #expect(kinds.filter { $0 == .article }.count == 3)
        #expect(kinds.filter { $0 == .verb }.count == 3)
        // Never two slips in a row.
        for k in items.indices.dropFirst() {
            #expect(!(items[k].slip != nil && items[k - 1].slip != nil))
        }
    }

    @Test func eachSlipChangesExactlyItsOneWord() {
        for item in ReadAloudProbe.items {
            guard let slip = item.slip else {
                #expect(item.toRead == item.sentence)
                continue
            }
            let right = DiktatScorer.words(item.sentence), read = DiktatScorer.words(item.toRead)
            #expect(right.count == read.count, "\(item.sentence)")
            #expect(right[slip.wordIndex].core == slip.correct, "\(item.sentence)")
            #expect(read[slip.wordIndex].core == slip.read, "\(item.toRead)")
            let differing = zip(right, read).filter { $0.0 != $0.1 }.count
            #expect(differing == 1, "\(item.toRead)")
            #expect(slip.read != slip.correct)
        }
    }

    @Test func slipOutcomes() {
        let item = ReadAloudProbe.items.first { $0.slip?.correct == "kleinen" }!
        #expect(item.toRead == "Die Wohnung hat auch einen kleine Balkon.")
        #expect(ReadAloudProbe.outcome(item, heard: "Die Wohnung hat auch einen kleine Balkon") == .caught)
        #expect(ReadAloudProbe.outcome(item, heard: "Die Wohnung hat auch einen kleinen Balkon.") == .repaired)
        #expect(ReadAloudProbe.outcome(item, heard: "Die Wohnung hat auch einen Balkon") == .other)
        #expect(ReadAloudProbe.outcome(ReadAloudProbe.items[0], heard: "x") == nil)
    }

    @Test func summaryAndReport() {
        let items = ReadAloudProbe.items
        let normal = items.filter { $0.slip == nil }.prefix(2)
        let slips = items.filter { $0.slip != nil }.prefix(2)
        var results: [ReadAloudProbeResult] = []
        // One normal sentence heard right, one with a word lost.
        results.append(ReadAloudProbeResult(id: normal[normal.startIndex].id, heard: normal[normal.startIndex].sentence))
        let second = normal[normal.startIndex + 1]
        let lost = second.sentence.split(separator: " ").dropLast().joined(separator: " ")
        results.append(ReadAloudProbeResult(id: second.id, heard: lost))
        // One slip repaired, one caught.
        results.append(ReadAloudProbeResult(id: slips[slips.startIndex].id, heard: slips[slips.startIndex].sentence))
        results.append(ReadAloudProbeResult(id: slips[slips.startIndex + 1].id, heard: slips[slips.startIndex + 1].toRead))
        let s = ReadAloudProbe.summary(results)
        #expect(s.normalSentences == 2)
        #expect(s.normalMissed == 1)
        #expect(s.normalWords == DiktatScorer.words(normal[normal.startIndex].sentence).count + DiktatScorer.words(second.sentence).count)
        #expect(s.slips == 2 && s.repaired == 1 && s.caught == 1 && s.other == 0)
        #expect(s.repairRate == 0.5)

        let run = ReadAloudProbeRun(started: Date(timeIntervalSinceReferenceDate: 817_000_000), environment: ["Device: test"], results: results)
        let report = ReadAloudProbe.report(run)
        #expect(report.contains("Correctly read words missed: 1 of \(s.normalWords)"))
        #expect(report.contains("Planted slips repaired (heard as the correct form): 1 of 2 (50%)"))
        #expect(report.contains("Device: test"))
        #expect(report.contains("→ repaired]"))
        #expect(report.contains("→ caught]"))
    }
}
