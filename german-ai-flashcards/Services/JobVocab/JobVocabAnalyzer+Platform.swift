//
//  JobVocabAnalyzer+Platform.swift
//  german-ai-flashcards (iOS half; Android's is DieKarteiCore/Platform/JobVocabSentences+Android.swift)
//
//  The sentences of one line of a posting, by NaturalLanguage's sentence tokenizer.
//

import Foundation
import NaturalLanguage

nonisolated enum JobVocabSentences {
    /// The sentences of `line` (already trimmed, one line of the posting), each trimmed, none empty.
    static func split(_ line: String) -> [String] {
        var out: [String] = []
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = line
        tokenizer.enumerateTokens(in: line.startIndex..<line.endIndex) { range, _ in
            let sentence = line[range].trimmingCharacters(in: .whitespacesAndNewlines)
            if !sentence.isEmpty { out.append(sentence) }
            return true
        }
        return out
    }
}
