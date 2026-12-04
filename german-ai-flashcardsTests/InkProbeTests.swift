//
//  InkProbeTests.swift
//  german-ai-flashcardsTests
//
//  The ink probe's pure part (`InkProbe`, docs/WRITING_RECALL.md ▸ Phase 2): the word list covers
//  what handwriting reading gets wrong, what counts as an exact hit, the near-miss decoys, the
//  summary over the four readers and the pipe-separated report.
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
        // The first run's list, unchanged so runs compare.
        #expect(words.first == "das Mädchen" && words[16] == "Übung" && words.last == "Grüß Gott")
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

    // MARK: - Decoys

    private func decoys(_ word: String) -> [String: String] {
        Dictionary(uniqueKeysWithValues: InkProbe.decoys(for: word).map { ($0.kind.rawValue, $0.text) })
    }

    @Test func aDroppedUmlautIsADecoy() {
        #expect(decoys("schön") == ["umlaut": "schon"])
        #expect(decoys("Übung") == ["umlaut": "Ubung"])
        #expect(decoys("Ärger") == ["umlaut": "Arger"])
        #expect(decoys("ungefähr") == ["umlaut": "ungefahr"])
        #expect(decoys("eine Störung beheben") == ["umlaut": "eine Storung beheben"])
    }

    @Test func eszettAsDoubleSIsADecoyAndEachDecoyChangesOneThing() {
        #expect(decoys("weiß") == ["eszett": "weiss"])
        #expect(decoys("grüßen") == ["umlaut": "grußen", "eszett": "grüssen"])
        #expect(decoys("die Größe") == ["umlaut": "die Große", "eszett": "die Grösse", "article": "der Größe"])
        #expect(decoys("Grüß Gott") == ["umlaut": "Gruß Gott", "eszett": "Grüss Gott"])
    }

    @Test func aNounGetsTheWrongArticle() {
        #expect(decoys("die Tür") == ["umlaut": "die Tur", "article": "der Tür"])
        #expect(decoys("der Bahnhof") == ["article": "die Bahnhof"])
        #expect(decoys("das Mädchen") == ["umlaut": "das Madchen", "article": "der Mädchen"])
        // A phrase that starts with an article is not a noun: no article swap.
        #expect(decoys("der Meinung sein")["article"] == nil)
    }

    @Test func aWordWithNothingElseGetsItsCapitalFlipped() {
        #expect(decoys("fahren") == ["capital": "Fahren"])
        #expect(decoys("Bescheid sagen") == ["capital": "bescheid sagen"])
        #expect(decoys("der Meinung sein") == ["capital": "Der Meinung sein"])
        #expect(decoys("schön")["capital"] == nil)
    }

    @Test func everyProbeWordHasADecoyThatDiffersFromIt() {
        for word in InkProbe.words {
            let all = InkProbe.decoys(for: word)
            #expect(!all.isEmpty, "\(word)")
            #expect(all.allSatisfy { $0.text != word && !InkProbe.isExact($0.text, word) }, "\(word)")
            #expect(Set(all.map { $0.kind }).count == all.count, "\(word)")
        }
    }

    // MARK: - Summary and report

    private var sample: [InkProbeResult] {
        [
            InkProbeResult(id: 0, word: "müde", visionOff: "mude", visionOn: "müde", pencilKit: .text("müde"), found: true,
                           decoys: [InkProbeDecoyHit(decoy: InkProbeDecoy(kind: .umlaut, text: "mude"), found: false)],
                           indexableRan: true, indexable: "müde\nmude",
                           timings: InkProbeTimings(visionOff: 100, visionOn: 120, pencilKitText: 50, pencilKitSearch: 20),
                           strokes: 6),
            InkProbeResult(id: 1, word: "schön", visionOff: "schon", visionOn: "schon", pencilKit: .nothing, found: false,
                           decoys: [InkProbeDecoyHit(decoy: InkProbeDecoy(kind: .umlaut, text: "schon"), found: true)],
                           indexableRan: true, indexable: nil,
                           timings: InkProbeTimings(visionOff: 200, visionOn: 220, pencilKitText: 70, pencilKitSearch: 30),
                           strokes: 7),
            InkProbeResult(id: 2, word: "fahren", visionOff: "fahren", visionOn: nil, pencilKit: .failed("no answer in 20 s"),
                           timings: InkProbeTimings(visionOff: 300, visionOn: 330, pencilKitText: 20_000), strokes: 5),
        ]
    }

    @Test func theSummaryCountsEachReaderOnWhatItRead() {
        let s = InkProbe.summary(sample)
        #expect(s.words == 3)
        #expect(s.visionOff == InkProbe.Tally(asked: 3, hits: 1))
        #expect(s.visionOn == InkProbe.Tally(asked: 3, hits: 1))
        #expect(s.pencilKit == InkProbe.Tally(asked: 3, hits: 1))
        #expect(s.pencilKitNil == 1 && s.pencilKitFailed == 1)
        #expect(s.found == InkProbe.Tally(asked: 2, hits: 1))
        #expect(s.decoys == InkProbe.Tally(asked: 2, hits: 1))
        #expect(s.decoysByKind[.umlaut] == InkProbe.Tally(asked: 2, hits: 1))
        #expect(s.indexable == InkProbe.Tally(asked: 1, hits: 1) && s.indexableNil == 1)
        #expect(InkProbe.rate(1, of: 3) == "1/3 (33%)")
        #expect(InkProbe.rate(0, of: 0) == "–")

        let ms = InkProbe.averageMilliseconds(sample)
        #expect(ms.visionOff == 200 && ms.pencilKitSearch == 25)
    }

    @Test func aRunFromBeforeIOS27SaysPencilKitDidNotRun() {
        let r = InkProbeResult(id: 0, word: "fahren", visionOff: "fahren")
        let s = InkProbe.summary([r])
        #expect(s.pencilKit.asked == 0 && s.found.asked == 0 && s.visionOn.asked == 0)
        #expect(InkProbe.rateLines([r]).contains("PencilKit text: not run"))
        #expect(InkProbe.line(r) == "1|fahren|fahren|✓|-|-|needs iOS 27|-|-|-|-|-|-|0|-|-|-|-")
    }

    private var environment: InkProbeEnvironment {
        InkProbeEnvironment(app: "1.7 (11)", device: "iPad iPad16,3", os: "iPadOS 27.2", ios27: true,
                            pencilKitSupported: [], pencilKitVersion: 2, pencilKitPreferred: ["de"],
                            pencilKitInUse: ["de-Latn-DE"], deviceLanguages: ["en-US", "de-DE"])
    }

    @Test func theReportHasTheDebugHeaderTheRatesAndOnePipeLinePerWord() {
        let run = InkProbeRun(started: Date(timeIntervalSince1970: 0), environment: environment, results: sample)
        let report = InkProbe.report(run)
        let lines = report.components(separatedBy: "\n")
        #expect(lines.first == "Die Kartei · Ink probe · run started 1970-01-01T00:00:00Z")
        #expect(lines.contains("App: 1.7 (11)"))
        #expect(lines.contains("Device: iPad iPad16,3 · iPadOS 27.2 · #available(iOS 27): yes"))
        #expect(lines.contains("PKStrokeRecognizer.supportedLanguages (0): empty"))
        #expect(lines.contains("PKStrokeRecognizer.recognitionVersion: 2"))
        #expect(lines.contains("PencilKit preferredLanguages: de · languages in use: de-Latn-DE"))
        #expect(lines.contains("Locale.preferredLanguages: en-US, de-DE"))
        #expect(lines.contains("Avg per word: Vision off 200 ms · Vision on 223 ms · PK text 6707 ms · PK search 25 ms"))
        #expect(lines.contains("Vision, correction off: exact 1/3 (33%), ignoring case 1/3 (33%)"))
        #expect(lines.contains("PencilKit text: exact 1/3 (33%), ignoring case 1/3 (33%) · nil 1 · errors 1"))
        #expect(lines.contains("PencilKit search, word found: 1/2 (50%)"))
        #expect(lines.contains("PencilKit search, decoy found (false accept): 1/2 (50%) · umlaut 1/2"))
        #expect(lines.contains("PencilKit indexableContent holds the word: 1/1 (100%) · nil 1"))

        let header = InkProbe.columns.joined(separator: "|")
        let table = Array(lines.drop { $0 != header })
        #expect(table.count == 4)
        #expect(table.dropFirst().allSatisfy { $0.components(separatedBy: "|").count == InkProbe.columns.count })
        #expect(table[1] == "1|müde|mude|✗|müde|✓|müde|✓|yes|0/1|umlaut:mude=no|yes|müde / mude|6|100|120|50|20")
        #expect(table[2] == "2|schön|schon|✗|schon|✗|nil|✗|no|1/1|umlaut:schon=FOUND|nil|-|7|200|220|70|30")
        #expect(table[3] == "3|fahren|fahren|✓|(none)|✗|error: no answer in 20 s|✗|-|-|-|-|-|5|300|330|20000|-")
    }

    @Test func theReportSaysWhenThereIsNoIOS27OrNoHeader() {
        var env = environment
        env.ios27 = false
        env.pencilKitSupported = nil
        env.pencilKitVersion = nil
        env.pencilKitPreferred = []
        env.pencilKitInUse = nil
        let lines = InkProbe.environmentLines(env)
        #expect(lines.contains("PKStrokeRecognizer.supportedLanguages: n/a (needs iOS 27)"))
        #expect(lines.contains("PKStrokeRecognizer.recognitionVersion: n/a"))
        #expect(lines.contains("PencilKit preferredLanguages: – · languages in use: –"))
        #expect(InkProbe.environmentLines(nil).first?.hasPrefix("Device: not recorded") == true)
    }

    @Test func theFirstScreensRunBecomesAnEarlierRunWithItsOwnNumbers() throws {
        let json = #"[{"id":0,"word":"schön","vision":"schon","visionConfidence":0.5,"pencilKitRan":false,"strokes":4},"# +
            #"{"id":1,"word":"fahren","vision":"fahren","pencilKitRan":true,"strokes":3}]"#
        let legacy = try JSONDecoder().decode([InkProbeLegacyResult].self, from: Data(json.utf8))
        let results = legacy.map { $0.result }
        #expect(results[0].visionOff == "schon" && results[0].pencilKit == .notRun)
        #expect(results[1].pencilKit == .nothing)
        #expect(InkProbe.summary(results).visionOff == InkProbe.Tally(asked: 2, hits: 1))

        // A run survives a round trip through UserDefaults' JSON.
        let run = InkProbeRun(started: Date(timeIntervalSince1970: 0), environment: environment, results: sample)
        let back = try JSONDecoder().decode(InkProbeRun.self, from: JSONEncoder().encode(run))
        #expect(back == run)
    }
}
