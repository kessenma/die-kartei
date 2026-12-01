//
//  NomenVerbCheckTests.swift
//  german-ai-flashcardsTests
//
//  The noun + verb gate (docs/NOMEN_VERB.md): the good fixture passes, every planted error is
//  caught by its own code, the form helpers, and — once Resources/nomen_verb.json is merged —
//  the bundled list passes and matches its golden numbers.
//

import Foundation
import Testing
@testable import Die_Kartei

@MainActor
struct NomenVerbCheckTests {

    @Test func theGoodFixturePasses() {
        let result = NomenVerbCheck.run(NomenVerbFixtures.good, lexicon: AppKasusLexicon())
        #expect(result.passes, "\(result.errors)")
    }

    @Test func everyPlantedErrorIsCaughtByItsCode() {
        let lexicon = AppKasusLexicon()
        for (code, entry) in NomenVerbFixtures.planted {
            let codes = NomenVerbCheck.run(entry, lexicon: lexicon).codes
            #expect(codes.contains(code), "\(code.rawValue) not caught, got \(codes.map(\.rawValue))")
            #expect(code.rejects)
        }
        for (code, entries) in NomenVerbFixtures.plantedComposition {
            #expect(NomenVerbCheck.composition(entries).contains { $0.code == code }, "\(code.rawValue)")
        }
    }

    @Test func nounFormsTakeTheirPluralUmlaut() {
        #expect(NomenVerbCheck.umlauted("Zahn") == "Zähn")
        #expect(NomenVerbCheck.umlauted("Vorwurf") == "Vorwürf")
        #expect(NomenVerbCheck.umlauted("Raum") == "Räum")
        #expect(NomenVerbCheck.isNounForm("Vorwürfe", noun: "Vorwurf", chunk: nil))
        #expect(NomenVerbCheck.isNounForm("Entscheidungen", noun: "Entscheidung", chunk: nil))
        #expect(!NomenVerbCheck.isNounForm("entscheiden", noun: "Entscheidung", chunk: nil))
    }

    @Test func verbFormsCountAsTheVerb() {
        var entry = NomenVerbFixtures.good
        for word in ["treffen", "trifft", "traf", "trafen", "getroffen", "treffe"] {
            #expect(NomenVerbCheck.isVerbForm(word, entry: entry), "\(word)")
        }
        #expect(!NomenVerbCheck.isVerbForm("machte", entry: entry))
        entry.verb = "aufnehmen"
        entry.forms = NomenVerbForms(thirdSingular: "nimmt auf", praeteritum: "nahm auf", partizip: "aufgenommen", auxiliary: "haben")
        for word in ["nimmt", "nahm", "aufgenommen", "aufzunehmen", "aufnehmen"] {
            #expect(NomenVerbCheck.isVerbForm(word, entry: entry), "\(word)")
        }
    }

    @Test func theBundledListPassesAndMatchesItsGoldenNumbers() throws {
        guard let url = Bundle.main.url(forResource: "nomen_verb", withExtension: "json") else { return }
        let file = try JSONDecoder().decode(NomenVerbFile.self, from: Data(contentsOf: url))
        let lexicon = AppKasusLexicon()
        for entry in file.entries {
            let result = NomenVerbCheck.run(entry, lexicon: lexicon)
            #expect(result.passes, "\(entry.id): \(result.errors)")
        }
        #expect(NomenVerbCheck.composition(file.entries).isEmpty)
        let golden = try #require(NomenVerbFixtures.golden, "paste the golden row `kasus-cli audit-nomenverb --golden` prints")
        #expect(NomenVerbFixtures.golden(of: file.entries) == golden)
    }
}
