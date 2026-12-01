//
//  ResumeFact.swift
//  german-ai-flashcards
//
//  One fact of the Lebenslauf (`Resume.facts`), moved out of Resume.swift so Android's résumé
//  record can hold the same values. Shared through DieKarteiCore. Foundation only.
//

import Foundation

nonisolated struct ResumeFact: Codable, Hashable, Identifiable, Sendable {
    var id: String = UUID().uuidString
    /// One short fact: a role, a project, a degree, a skill.
    var text: String
}
