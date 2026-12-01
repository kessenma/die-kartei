import Foundation
import Testing
@testable import DieKarteiCore

/// The Android halves of the job-ad word tools (sentences, the card rule) and the shared count.
@MainActor
@Suite struct JobVocabCoreTests {
    @Test func sentencesSplitAtFullStopsNotAbbreviations() {
        #expect(JobVocabSentences.split("Wir suchen dich. Du bringst Erfahrung mit! Bewirb dich jetzt?")
                == ["Wir suchen dich.", "Du bringst Erfahrung mit!", "Bewirb dich jetzt?"])
        #expect(JobVocabSentences.split("Gehalt ca. 4.000 € im Monat, z. B. mit Bonus.")
                == ["Gehalt ca. 4.000 € im Monat, z. B. mit Bonus."])
        let text = "Ihre Aufgaben\n• Sie entwickeln Apps. Sie testen sie.\n• Fundierte Kenntnisse in Swift"
        #expect(JobVocabAnalyzer.sentences(of: text)
                == ["Ihre Aufgaben", "Sie entwickeln Apps.", "Sie testen sie.", "Fundierte Kenntnisse in Swift"])
        #expect(JobVocabAnalyzer.sentence(containing: "kenntnisse", in: text) == "Fundierte Kenntnisse in Swift")
    }

    @Test func cardRuleWantsEnglishOfItsOwn() {
        #expect(JobVocabCardRule.makesCard(german: "die Kenntnis", english: "knowledge"))
        #expect(JobVocabCardRule.makesCard(german: "der Server", english: "server"))
        #expect(!JobVocabCardRule.makesCard(german: "Python", english: "Python"))
        #expect(!JobVocabCardRule.makesCard(german: "fundiert", english: "gründlich"))
        #expect(!JobVocabCardRule.makesCard(german: "fundiert", english: " – "))
        #expect(JobVocabCardRule.makesCard(german: "zweifeln", english: "to doubt (ich zweifle)"))
    }

    @Test func basketTogglesByMatchKey() {
        let basket = JobVocabBasket()
        basket.toggle("Kenntnisse,", example: "Fundierte Kenntnisse in Swift")
        #expect(basket.count == 1 && basket.picks.first?.german == "Kenntnisse")
        basket.toggle("kenntnisse", example: nil)
        #expect(basket.isEmpty)
        basket.add("ab sofort", example: nil)
        #expect(basket.markedPhrases == ["ab sofort"])
    }

    @Test func knownIndexPrefersLookupsOverDecks() {
        let known = JobVocabKnown.index(cards: [.init(word: "Kenntnis", article: "die", english: "knowledge (deck)")],
                                        lookups: [GlossaryEntry(german: "Kenntnis", english: "knowledge")])
        #expect(known[CardKind.matchKey("Kenntnis")]?.origin == .lookup)
        let rows = JobVocabKnown.fill([JobVocabRow(german: "unbefristet")], from: known)
        #expect(rows.first?.origin == .glossary && rows.first?.english.isEmpty == false)
    }
}
