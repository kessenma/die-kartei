//
//  FeatureCatalog.swift
//  german-ai-flashcards
//
//  Every exercise in Üben, once: its room, its German and English name, a line of what it does,
//  the words people search for it by ("dictation" finds Diktat, "homework" finds Deutschkurs),
//  and whether it carries a one-time NEU tag. Üben's sections, each room's Starten list and the
//  search all read this list, so a feature added here shows up in all three. The views map an id
//  to its screen (FeatureDestination.swift on iOS). Foundation-only, shared with Android.
//

import Foundation

nonisolated struct PracticeFeature: Identifiable, Hashable, Sendable {
    let id: String
    let room: NavRoom
    let german: String
    let english: String
    /// One plain English line: what it does.
    let subtitle: String
    let systemImage: String
    /// Other words for it, English and German, lowercase.
    let synonyms: [String]
    /// Shown as a tile in Üben's section for the room (the rest are behind "Alle ›").
    let isMain: Bool
    /// Carries a NEU tag until the learner opens it once (`NewTags`).
    let isNew: Bool
    /// Also listed in another room (Lieder: Hören and Lesen). At most one.
    let alsoIn: NavRoom?

    init(_ id: String, _ room: NavRoom, _ german: String, _ english: String, _ subtitle: String,
         _ systemImage: String, synonyms: [String] = [], main: Bool = false, new: Bool = false,
         alsoIn: NavRoom? = nil) {
        self.id = id
        self.room = room
        self.german = german
        self.english = english
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.synonyms = synonyms
        self.isMain = main
        self.isNew = new
        self.alsoIn = alsoIn
    }
}

nonisolated enum FeatureCatalog {
    static let all: [PracticeFeature] = [
        // Wortschatz
        .init("karten", .wortschatz, "Karten", "Flashcards", "Study your decks", "rectangle.stack",
              synonyms: ["cards", "decks", "deck", "flashcards", "karteikarten", "review", "wiederholen", "srs"], main: true),
        .init("goethe", .wortschatz, "Goethe-Wörter", "Goethe words", "A1–B1 word lists in one review box", "archivebox",
              synonyms: ["wortschatz", "vocabulary", "goethe", "word list", "a1", "a2", "b1", "words"], main: true),
        .init("phrasen", .wortschatz, "Phrasen", "Phrases", "Whole phrases to say and learn", "text.quote",
              synonyms: ["phrases", "phrase library", "sayings", "redewendungen", "chunks"], main: true),
        .init("deckErstellen", .wortschatz, "Deck erstellen", "New deck", "Make cards on any topic with the tutor", "sparkles",
              synonyms: ["create", "generate", "generate flashcards", "make cards", "new deck", "topic"], main: true),
        .init("dokument", .wortschatz, "Aus einem Dokument", "From a document", "A vocab sheet or handout as cards", "doc.plaintext",
              synonyms: ["pdf", "vocab sheet", "vokabelliste", "document", "import"]),
        .init("perfekt", .wortschatz, "Perfekt-Verben", "Past tense verbs", "sein or haben, participles, prefixes", "clock.arrow.circlepath",
              synonyms: ["past tense", "perfect", "perfekt", "participle", "partizip", "verbs", "sein haben"]),
        .init("batch", .wortschatz, "Batch", "Batch queue", "Queue decks, stories and pictures", "list.bullet.rectangle",
              synonyms: ["queue", "warteschlange", "batch", "overnight"]),

        // Lesen
        .init("geschichten", .lesen, "Geschichten", "Stories", "The tutor writes at your level, then quizzes you", "book.pages",
              synonyms: ["stories", "short story", "kurzgeschichte", "read", "story"], main: true),
        .init("textLink", .lesen, "Text oder Link", "Text or link", "A PDF or web page to study", "doc.text.magnifyingglass",
              synonyms: ["paper", "papers", "link", "pdf", "article", "artikel", "web page"], main: true),
        .init("fotoScan", .lesen, "Foto scannen", "Scan a photo", "German text from a picture", "camera.viewfinder",
              synonyms: ["photo", "scan", "camera", "ocr", "picture"], main: true),

        // Hören
        .init("diktat", .hoeren, "Diktat", "Dictation", "Hear a sentence, write it", "ear",
              synonyms: ["dictation", "listen and write", "hören"], main: true),
        .init("zahlen", .hoeren, "Zahlen-Diktat", "Numbers", "Numbers heard once", "number",
              synonyms: ["numbers", "zahlen", "prices", "times", "dates"], main: true),
        .init("gist", .hoeren, "Worum geht's?", "Gist", "A story heard without its text", "waveform",
              synonyms: ["gist", "listening comprehension", "hörverstehen", "summary"]),
        .init("hoerCheck", .hoeren, "Hör-Check", "Listening check", "A four-weekly check of what you hear", "checkmark.seal",
              synonyms: ["listening check", "test", "check"], new: true),
        .init("lieder", .hoeren, "Lieder", "Songs", "Lyrics, unknown words and each line's English", "music.note.list",
              synonyms: ["songs", "music", "lyrics", "song", "translate a song", "songtext"], main: true, new: true, alsoIn: .lesen),

        // Sprechen
        .init("gespraech", .sprechen, "Gespräch", "Conversation", "Talk with the tutor", "bubble.left.and.bubble.right",
              synonyms: ["chat", "conversation", "talk", "speaking", "scenario", "szenario"], main: true),
        .init("stammtisch", .sprechen, "Stammtisch", "Group chat", "Several people at one table", "person.3",
              synonyms: ["group", "several people", "table", "pub", "gruppe"], main: true, new: true),
        .init("satzVerbessern", .sprechen, "Satz verbessern", "Fix your sentences", "Your own slips, as gaps to fill", "wand.and.stars",
              synonyms: ["fix your sentences", "cloze", "corrections", "mistakes", "fehler", "coach", "coach's notes"], new: true),
        .init("interview", .sprechen, "Vorstellungsgespräch", "Interview", "Practise a job interview", "person.crop.rectangle",
              synonyms: ["interview", "job interview", "bewerbung"]),

        // Schreiben
        .init("tagebuch", .schreiben, "Tagebuch", "Journal", "A few lines a day, any language", "book.closed",
              synonyms: ["journal", "diary", "write", "writing", "entry"], main: true),
        .init("aufsatz", .schreiben, "Aufsatz prüfen", "Essay check", "Write to a prompt, the tutor checks it", "checkmark.message",
              synonyms: ["essay", "grade", "grade an essay", "check my writing", "aufsatz", "composition"], main: true, new: true),
        .init("schreibblatt", .schreiben, "Schreibblatt", "Writing sheet", "Write your words by hand", "pencil.and.list.clipboard",
              synonyms: ["handwriting", "pencil", "worksheet", "sheet", "handschrift", "schreiben"], main: true),
        .init("zeichnen", .schreiben, "Zeichnen", "Drawing", "A picture for each word", "paintbrush.pointed",
              synonyms: ["draw", "drawing", "sketch", "paint", "malen", "bildermappe"], main: true),

        // Spiele
        .init("galgen", .spiele, "Galgenmännchen", "Hangman", "Guess the word letter by letter", "figure.stand",
              synonyms: ["hangman", "game", "letters"], main: true),
        .init("matching", .spiele, "Karten-Paare", "Card matching", "Fast form ↔ meaning warm-up", "square.grid.2x2.fill",
              synonyms: ["matching", "card matching", "pairs", "memory", "tricky pairs"], main: true),
        .init("derDieDas", .spiele, "Der · Die · Das", "Articles", "Every noun's gender, timed", "textformat.abc",
              synonyms: ["articles", "artikel", "gender", "der die das", "genus"], main: true),

        // Ziele
        .init("deutschkurs", .deutschkurs, "Deutschkurs", "Your class", "Notes, handouts and homework from your class", "graduationcap",
              synonyms: ["homework", "hausaufgaben", "übungen", "uebungen", "worksheet", "class", "course", "kurs", "teacher", "handout"], main: true),
        .init("beruf", .beruf, "Beruf", "Job prep", "Job ads, their words and interview practice", "briefcase",
              synonyms: ["job", "job ad", "stellenanzeige", "career", "résumé", "resume", "lebenslauf", "work"], main: true),
    ]

    static func feature(_ id: String) -> PracticeFeature? { all.first { $0.id == id } }

    /// Everything a room lists under Starten, its own first, then the ones it shares.
    static func features(in room: NavRoom) -> [PracticeFeature] {
        all.filter { $0.room == room } + all.filter { $0.alsoIn == room }
    }

    /// The tiles Üben shows for a room before "Alle ›".
    static func mainFeatures(in room: NavRoom) -> [PracticeFeature] {
        features(in: room).filter(\.isMain)
    }
}

// MARK: - Search

nonisolated enum FeatureSearch {
    /// Lowercased, accents folded, ß as ss: "Hören" and "horen" and "hoeren" meet.
    static func normalize(_ text: String) -> String {
        let folded = text.lowercased()
            .replacingOccurrences(of: "ä", with: "ae")
            .replacingOccurrences(of: "ö", with: "oe")
            .replacingOccurrences(of: "ü", with: "ue")
            .replacingOccurrences(of: "ß", with: "ss")
        return folded.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Both spellings of a German word: "hoeren" and "horen" for "Hören".
    private static func forms(_ text: String) -> [String] {
        let plain = text.lowercased().folding(options: [.diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "ß", with: "ss")
        return [normalize(text), plain]
    }

    /// How well `feature` answers `query`: 3 = a name starts with it, 2 = a name or synonym
    /// contains it, 1 = the subtitle does, 0 = no match.
    static func score(_ feature: PracticeFeature, query: String) -> Int {
        let q = normalize(query)
        guard !q.isEmpty else { return 0 }
        let names = forms(feature.german) + forms(feature.english)
        if names.contains(where: { $0.hasPrefix(q) }) { return 3 }
        if names.contains(where: { $0.contains(q) }) { return 2 }
        let synonyms: [String] = feature.synonyms.flatMap { forms($0) }
        for synonym in synonyms {
            if synonym.contains(q) { return 2 }
            // A phrase typed out ("translate a song") holds a synonym; a single word must
            // match one on its own ("homework" is not "work").
            if q.contains(" "), synonym.count >= 4, q.contains(synonym) { return 2 }
        }
        if forms(feature.subtitle).contains(where: { $0.contains(q) }) { return 1 }
        return 0
    }

    /// The features that match, best first, catalog order within a score.
    static func search(_ query: String, in features: [PracticeFeature] = FeatureCatalog.all) -> [PracticeFeature] {
        var scored: [(offset: Int, feature: PracticeFeature, score: Int)] = []
        for (offset, feature) in features.enumerated() {
            let value = score(feature, query: query)
            if value > 0 { scored.append((offset, feature, value)) }
        }
        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.offset < rhs.offset
        }
        return scored.map { $0.feature }
    }

    /// The learner's own things whose title holds the query.
    static func matches(title: String, query: String) -> Bool {
        let q = normalize(query)
        guard !q.isEmpty else { return false }
        return forms(title).contains { $0.contains(q) }
    }
}

// MARK: - NEU tags

/// The one-time NEU tag: a feature flagged `isNew` shows it until the learner opens it once.
/// The seen ids are kept on this device (`nav.newTags.seen`).
nonisolated enum NewTags {
    static let defaultsKey = "nav.newTags.seen"

    static func decode(_ stored: String) -> Set<String> {
        Set(stored.split(separator: ",").map(String.init))
    }

    static func encode(_ seen: Set<String>) -> String {
        seen.sorted().joined(separator: ",")
    }

    static func isNew(_ feature: PracticeFeature, seen: Set<String>) -> Bool {
        feature.isNew && !seen.contains(feature.id)
    }

    /// `stored` with `id` marked seen.
    static func markingSeen(_ id: String, in stored: String) -> String {
        var seen = decode(stored)
        seen.insert(id)
        return encode(seen)
    }
}
