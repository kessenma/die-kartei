//
//  StoryStudyService+Steps.swift
//  german-ai-flashcards
//
//  The prompts and answer parsers of a story's generation steps (speakers, questions, key points,
//  glossary), its on-demand translation and the grading of a written answer, moved out of
//  StoryStudyService.swift (MLX, SwiftData) unchanged. The service sends these prompts and reads
//  the answers through these parsers; Android's tutor does the same, so both apps write and check
//  stories alike. Foundation only (DieKarteiCore).
//

import Foundation

extension StoryStudyService {

    // MARK: - Speakers (dialogue/e-mail)

    private struct RawSpeaker: Codable { var name: String?; var role: String? }
    private struct RawSpeakerResponse: Codable { var speakers: [RawSpeaker] }

    static let speakersSystem = "Du analysierst eine Geschichte. Antworte NUR mit gültigem JSON, ohne Erklärungen."

    static func speakersUser(storyText: String) -> String {
        """
        Liste alle sprechenden Personen der folgenden Geschichte auf. Für jede Person:
        - "name": genau wie im Text vor dem Doppelpunkt.
        - "role": eines von "male", "female", "boy", "girl" (nach Geschlecht und Alter der Person).
        Antworte als JSON-Objekt: {"speakers":[{"name":"Kyle","role":"male"},{"name":"Marie","role":"female"}]}

        GESCHICHTE:
        \(storyText)
        """
    }

    static let speakersMaxTokens = 200

    /// The named speakers in the model's answer, each once, with a voice role (female when the
    /// model gave none it knows). Empty when the answer doesn't parse.
    static func parseSpeakers(_ raw: String) -> [StorySpeaker] {
        guard let json = ModelJSON.extract(from: raw, arrayKey: "speakers"),
              let data = json.data(using: .utf8),
              let response = try? JSONDecoder().decode(RawSpeakerResponse.self, from: data)
        else { return [] }

        var seen = Set<String>()
        var speakers: [StorySpeaker] = []
        for rawS in response.speakers {
            let name = (rawS.name ?? "").trimmingCharacters(in: CharacterSet(charactersIn: " \t\"“”„:"))
            guard (1...40).contains(name.count) else { continue }
            let role = StorySpeaker.Role(rawValue: (rawS.role ?? "").lowercased()) ?? .female
            guard seen.insert(name.lowercased()).inserted else { continue }
            speakers.append(StorySpeaker(name: name, role: role))
        }
        return speakers
    }

    // MARK: - Questions

    private struct RawQuestion: Codable {
        var question: String?
        var sentence: String?   // models sometimes use "sentence" for the blank kinds
        var options: [String]?
        var correctIndex: Int?
        var answer: String?
        var evidence: String?
    }
    private struct RawQuestionResponse: Codable { var questions: [RawQuestion] }

    static func questionsSystem(level: CEFRLevel) -> String {
        "Du bist Prüfer für Leseverstehen (Niveau \(level.rawValue)). Antworte NUR mit gültigem JSON, ohne Markdown und ohne Erklärungen."
    }

    /// Over-generates by one so normalization can drop a bad item and still hit the target.
    static func questionsUser(kind: StoryQuestion.Kind, count: Int, storyText: String) -> String {
        let seed = kind.promptSeed
        return """
        Erstelle genau \(count + 1) Verständnisfragen zur folgenden Geschichte.
        \(seed.instruction)
        Antworte als JSON-Objekt: {"questions":[\(seed.exampleJSON), ...]}
        Regeln:
        - Alle Fragen und Antworten AUF DEUTSCH, nur über den Inhalt der Geschichte.
        - "evidence" ist der Satz aus der Geschichte, der die Antwort belegt — wörtlich zitiert.
        - Jede Frage muss sich klar von den anderen unterscheiden.

        GESCHICHTE:
        \(storyText)
        """
    }

    static func questionsMaxTokens(count: Int) -> Int { 250 + (count + 1) * 130 }

    /// The model's questions, checked: a quote that isn't from the story, a choice question whose
    /// answer isn't among its options, a blank that can't be made, or a repeat is dropped. At most
    /// `count`.
    static func normalizeQuestions(_ raw: String, kind: StoryQuestion.Kind, count: Int, story: String) -> [StoryQuestion] {
        guard let json = ModelJSON.extract(from: raw, arrayKey: "questions"),
              let data = json.data(using: .utf8),
              let response = try? JSONDecoder().decode(RawQuestionResponse.self, from: data)
        else { return [] }

        let storyLower = story.lowercased()
        var seen = Set<String>()
        var result: [StoryQuestion] = []

        for rawQ in response.questions {
            var text = (rawQ.question ?? rawQ.sentence ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count >= 4 else { continue }
            let options = (rawQ.options ?? [])
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            var answer = rawQ.answer?.trimmingCharacters(in: .whitespacesAndNewlines)
            var evidence = rawQ.evidence?.trimmingCharacters(in: .whitespacesAndNewlines)
            if evidence?.isEmpty == true { evidence = nil }

            // A quote that isn't actually from the story signals a fabricated question —
            // the main wrong-answer-key guard.
            if let quote = evidence, Self.wordOverlap(of: quote, in: storyLower) < 0.5 { continue }

            var finalOptions: [String] = []
            var finalCorrectIndex: Int?

            switch kind {
            case .multipleChoice, .fillInBlankChoices:
                guard let ci = rawQ.correctIndex, options.indices.contains(ci) else { continue }
                let correct = options[ci]
                // Distinct options only, preserving order.
                for option in options where !finalOptions.contains(where: { $0.caseInsensitiveCompare(option) == .orderedSame }) {
                    finalOptions.append(option)
                }
                guard finalOptions.count >= 2,
                      let newIndex = finalOptions.firstIndex(where: { $0.caseInsensitiveCompare(correct) == .orderedSame })
                else { continue }
                finalCorrectIndex = newIndex
                answer = correct
                if kind == .fillInBlankChoices {
                    guard let blanked = Self.ensureSingleBlank(in: text, answer: correct) else { continue }
                    text = blanked
                }
            case .fillInBlank:
                guard let a = answer, !a.isEmpty else { continue }
                guard let blanked = Self.ensureSingleBlank(in: text, answer: a) else { continue }
                text = blanked
            case .freeResponse:
                guard let a = answer, !a.isEmpty else { continue }
            }

            let key = text.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            result.append(StoryQuestion(
                kind: kind, question: text, options: finalOptions,
                correctIndex: finalCorrectIndex, answer: answer, evidence: evidence
            ))
            if result.count >= count { break }
        }
        return result
    }

    /// Canonicalize a blank sentence: exactly one ______ (six underscores). If the model wrote
    /// the sentence filled-in instead, blank out the answer's first occurrence.
    static func ensureSingleBlank(in sentence: String, answer: String) -> String? {
        var s = sentence.replacingOccurrences(of: #"_{3,}"#, with: "______", options: .regularExpression)
        let blanks = s.components(separatedBy: "______").count - 1
        if blanks == 1 { return s }
        if blanks > 1 { return nil } // two blanks, one answer — unanswerable
        if let range = s.range(of: answer, options: [.caseInsensitive, .diacriticInsensitive]) {
            s.replaceSubrange(range, with: "______")
            return s
        }
        return nil
    }

    /// Fraction of the quote's significant words that appear in the story (both lowercased).
    static func wordOverlap(of quote: String, in storyLower: String) -> Double {
        let words = quote.lowercased().split { !$0.isLetter }.filter { $0.count > 3 }
        guard !words.isEmpty else { return 1 }
        let hits = words.filter { storyLower.contains($0) }.count
        return Double(hits) / Double(words.count)
    }

    /// Split `total` across `parts` as evenly as possible; earlier parts take the remainder.
    static func splitCount(_ total: Int, across parts: Int) -> [Int] {
        guard parts > 0 else { return [] }
        let base = total / parts
        let remainder = total % parts
        return (0..<parts).map { base + ($0 < remainder ? 1 : 0) }
    }

    // MARK: - Glossary

    static let glossarySystem = """
        Wähle 5–8 schwierige oder wichtige Wörter aus der Geschichte und übersetze sie ins Englische. \
        Bei Nomen gib den Artikel mit an (z.B. „die Katze = cat“). \
        Antworte mit je einem Eintrag pro Zeile, GENAU im Format:
        deutsch = english
        Keine weiteren Erklärungen.
        """

    static func glossaryUser(storyText: String) -> String { "GESCHICHTE:\n\n\(storyText)" }

    static let glossaryMaxTokens = 220

    /// The glossary entries in the model's answer.
    static func parseGlossary(_ raw: String) -> [GlossaryEntry] {
        parsePairs(raw).map { GlossaryEntry(german: $0.0, english: $0.1) }
    }

    /// Line-based `deutsch = english` extraction (same tolerant format as the paper service).
    static func parsePairs(_ raw: String) -> [(String, String)] {
        let cleaned = ConversationPrompts.stripThinkBlocks(raw)
        var result: [(String, String)] = []
        for line in cleaned.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard let sep = trimmed.range(of: "=") ?? trimmed.range(of: " - ") ?? trimmed.range(of: " — ") else { continue }
            var german = String(trimmed[..<sep.lowerBound]).trimmingCharacters(in: .whitespaces)
            german = german.trimmingCharacters(in: CharacterSet(charactersIn: "-•*0123456789. )"))
            let english = String(trimmed[sep.upperBound...]).trimmingCharacters(in: .whitespaces)
            if german.count >= 2, !english.isEmpty { result.append((german, english)) }
        }
        return result
    }

    // MARK: - Translation

    static let translationSystem = "You are a professional German-to-English translator. You only translate — you never continue, answer, or comment on the text."

    static func translationUser(storyText: String) -> String {
        """
        Translate the following German story into natural English. Keep the paragraph breaks. \
        Output ONLY the English translation.

        \(storyText)
        """
    }

    /// The translation in the model's answer, or nil when it came back too short to be one.
    static func parseTranslation(_ raw: String) -> String? {
        let cleaned = ConversationPrompts.stripThinkBlocks(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.count > 20 ? cleaned : nil
    }

    // MARK: - Free-response grading

    nonisolated struct FreeResponseGrade: Equatable {
        /// 2 = correct, 1 = right idea with language slips (counts as correct), 0 = wrong.
        var score: Int
        var feedback: String
        /// An improved German version of the learner's answer, when the model offered one.
        var correction: String?
    }

    private struct RawGrade: Codable {
        var score: Int?
        var feedback: String?
        var korrektur: String?
    }

    static let gradeSystem = "Du bist Prüfer für Deutschlernende. Bewerte inhaltlich — Bedeutung zählt mehr als Grammatik. Antworte NUR mit gültigem JSON."

    /// Content-first: meaning outweighs grammar, which keeps it fair at A1/A2.
    static func gradeUser(question: StoryQuestion, learnerAnswer: String, storyText: String) -> String {
        """
        GESCHICHTE:
        \(storyText)

        FRAGE: \(question.question)
        MUSTERANTWORT: \(question.answer ?? "")
        ANTWORT DES LERNENDEN: \(learnerAnswer)

        Bewerte die Antwort des Lernenden. Antworte als JSON-Objekt:
        {"score": 0 oder 1 oder 2, "feedback": "<one short, encouraging sentence in English>", "korrektur": "<verbesserte deutsche Version der Antwort, oder leer>"}
        Skala: 2 = inhaltlich richtig, 1 = richtige Idee mit Sprachfehlern oder nur teilweise richtig, 0 = inhaltlich falsch.
        """
    }

    static let gradeMaxTokens = 180

    /// The grade in the model's answer, or nil when it has no score from 0 to 2.
    static func parseGrade(_ raw: String) -> FreeResponseGrade? {
        guard let json = ModelJSON.extract(from: raw, arrayKey: "questions"),
              let data = json.data(using: .utf8),
              let grade = try? JSONDecoder().decode(RawGrade.self, from: data),
              let score = grade.score, (0...2).contains(score)
        else { return nil }
        let correction = grade.korrektur?.trimmingCharacters(in: .whitespacesAndNewlines)
        return FreeResponseGrade(
            score: score,
            feedback: grade.feedback?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            correction: (correction?.isEmpty == false) ? correction : nil
        )
    }
}

// MARK: - Per-kind prompt seeds

extension StoryQuestion.Kind {
    /// The per-kind instruction + one-shot JSON example (the grammar-exercise seed trick:
    /// one concrete shape per prompt beats describing four shapes at once).
    var promptSeed: (instruction: String, exampleJSON: String) {
        switch self {
        case .multipleChoice:
            (
                "Jede Frage hat genau 3 Antwortmöglichkeiten (\"options\"); genau eine ist richtig (\"correctIndex\", 0-basiert). Die falschen Optionen müssen plausibel klingen, aber laut Geschichte eindeutig falsch sein.",
                #"{"question":"Wo arbeitet Anna?","options":["im Krankenhaus","in der Schule","im Büro"],"correctIndex":0,"evidence":"Anna arbeitet als Ärztin im Krankenhaus."}"#
            )
        case .fillInBlank:
            (
                "Jede \"question\" ist ein Satz aus der Geschichte mit GENAU EINER Lücke, geschrieben als ______ (sechs Unterstriche). \"answer\" ist das eine Wort, das in die Lücke gehört.",
                #"{"question":"Anna arbeitet im ______.","answer":"Krankenhaus","evidence":"Anna arbeitet als Ärztin im Krankenhaus."}"#
            )
        case .fillInBlankChoices:
            (
                "Jede \"question\" ist ein Satz aus der Geschichte mit GENAU EINER Lücke, geschrieben als ______ (sechs Unterstriche). \"options\" enthält 3 Wörter: das richtige und 2 plausible falsche. \"correctIndex\" (0-basiert) zeigt auf das richtige.",
                #"{"question":"Anna arbeitet im ______.","options":["Krankenhaus","Büro","Supermarkt"],"correctIndex":0,"evidence":"Anna arbeitet als Ärztin im Krankenhaus."}"#
            )
        case .freeResponse:
            (
                "Jede Frage ist eine offene Verständnisfrage zur Geschichte. \"answer\" ist eine kurze Musterantwort (1–2 Sätze).",
                #"{"question":"Warum ist Anna am Abend müde?","answer":"Sie hat die ganze Nacht im Krankenhaus gearbeitet.","evidence":"Nach der langen Nachtschicht ist Anna sehr müde."}"#
            )
        }
    }
}
