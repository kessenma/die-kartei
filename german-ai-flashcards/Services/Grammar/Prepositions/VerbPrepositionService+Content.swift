//
//  VerbPrepositionService+Content.swift
//  german-ai-flashcards
//
//  The bundled `verb_prepositions.json` and its lookups, apart from the rounds, decks and
//  SwiftData writes in `VerbPrepositionService.swift`, so the Kasus validator (`KasusVerbPairs`)
//  reads the pairs without the recording side, and the Android app shares the file
//  (DieKarteiCore). The same split as PrepositionService+Content.swift.
//

import Foundation

extension VerbPrepositionService {

    /// Stat keys for verb pairs, so they never collide with a bare preposition's key.
    static let statKeyPrefix = "verb:"
    /// Round topics for verb pairs start with this, which is how the hub splits its history.
    static let topicPrefix = "Verben"

    // MARK: - Bundled content

    private static var cache: VerbPrepositionsFile?

    private static var file: VerbPrepositionsFile {
        if let cache { return cache }
        guard let url = AppResources.url("verb_prepositions", "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(VerbPrepositionsFile.self, from: data)
        else { return VerbPrepositionsFile(verbs: [], falle: []) }
        cache = decoded
        return decoded
    }

    /// Every pair, in the class sheet's order (Akkusativ first, then Dativ).
    static func all() -> [VerbPreposition] { file.verbs }

    /// How many scenes the pairs act in: fewer than the pairs, since a few share one.
    static var sceneCount: Int { Set(all().map(\.scene)).count }

    static func verbs(governing groups: Set<PrepositionCase>) -> [VerbPreposition] {
        all().filter { groups.contains($0.governs) }
    }

    /// The pairs that use one preposition: auf's six, an's three (two of them Dativ).
    static func verbs(using preposition: String) -> [VerbPreposition] {
        all().filter { $0.preposition == preposition }
    }

    static func falle() -> [VerbFalleItem] { file.falle }

    static func isVerbStat(_ key: String) -> Bool { key.hasPrefix(statKeyPrefix) }
    static func isVerbTopic(_ topic: String) -> Bool { topic.hasPrefix(topicPrefix) }
}
