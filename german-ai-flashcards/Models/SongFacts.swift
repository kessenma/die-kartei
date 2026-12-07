//
//  SongFacts.swift
//  german-ai-flashcards
//
//  What a song's fields mean (docs/SONGS.md), for the SwiftData model (`Song`) and Android's
//  record (`SongRecord`): where it came from, its stanzas and distinct lines, each line's English
//  (an echoed German „translation“ counts as none), the tutor's notes, and the deck's name.
//  Shared with the Android app through DieKarteiCore. Foundation only.
//

import Foundation

/// Where a song was brought in from (`Song.SourceKind`).
nonisolated enum SongSourceKind: String, CaseIterable {
    case spotify, youtube, appleMusic, soundcloud, search, paste

    var label: String {
        switch self {
        case .spotify:    "Spotify"
        case .youtube:    "YouTube"
        case .appleMusic: "Apple Music"
        case .soundcloud: "SoundCloud"
        case .search:     "Search"
        case .paste:      "Pasted lyrics"
        }
    }

    var systemImage: String {
        switch self {
        case .spotify, .appleMusic, .soundcloud: "music.note"
        case .youtube:              "play.rectangle"
        case .search:               "magnifyingglass"
        case .paste:                "doc.on.clipboard"
        }
    }

    init(link: SongLinkKind) {
        switch link {
        case .spotify:    self = .spotify
        case .youtube:    self = .youtube
        case .appleMusic: self = .appleMusic
        case .soundcloud: self = .soundcloud
        }
    }
}

/// One line's English (or the tutor's note on it), keyed by the German line.
nonisolated struct SongLineGloss: Codable, Hashable, Sendable {
    var german: String
    var english: String

    static func index(_ glosses: [SongLineGloss]) -> [String: String] {
        var out: [String: String] = [:]
        for gloss in glosses where out[SongText.lineKey(gloss.german)] == nil {
            out[SongText.lineKey(gloss.german)] = gloss.english
        }
        return out
    }

    static func upsert(_ glosses: [SongLineGloss], german: String, english: String) -> [SongLineGloss] {
        let key = SongText.lineKey(german)
        var out = glosses.filter { SongText.lineKey($0.german) != key }
        out.append(SongLineGloss(german: german.trimmingCharacters(in: .whitespaces), english: english))
        return out
    }
}

protocol SongFacts {
    var id: UUID { get }
    var title: String { get }
    var artist: String { get }
    var album: String? { get }
    var createdAt: Date { get }
    /// Last change: lyrics edited, lines translated, words looked up.
    var updatedAt: Date { get }
    var lastOpenedAt: Date? { get }
    var sourceURL: String? { get }
    var sourceKindRaw: String { get }
    /// The lyrics as read: stanzas split by blank lines.
    var lyrics: String { get }
    /// Where the lyrics came from („lrclib“ or „paste“) and the record's id there.
    var lyricsProviderRaw: String { get }
    var lyricsProviderID: String? { get }
    /// Words looked up in this song, newest first.
    var lookups: [GlossaryEntry] { get }
    /// The English of each distinct line.
    var lineTranslations: [SongLineGloss] { get }
    /// The tutor's explanation of a line.
    var lineNotes: [SongLineGloss] { get }
}

extension SongFacts {
    var sourceKind: SongSourceKind { SongSourceKind(rawValue: sourceKindRaw) ?? .paste }

    var pageURL: URL? {
        guard let sourceURL, !sourceURL.isEmpty else { return nil }
        return URL(string: sourceURL)
    }

    /// „Title · Artist“, or the title alone.
    var displayName: String {
        artist.isEmpty ? title : "\(title) · \(artist)"
    }

    /// The song's own deck's name (`SongDeckStore`).
    var deckTitle: String { "Lied: \(title)" }

    var stanzas: [[String]] { SongText.stanzas(of: lyrics) }
    var distinctLines: [String] { SongText.distinctLines(of: lyrics) }

    /// The English of every line translated so far, by `SongText.lineKey`.
    var translationIndex: [String: String] { SongLineGloss.index(lineTranslations) }
    var noteIndex: [String: String] { SongLineGloss.index(lineNotes) }

    /// Lines of the current lyrics that have no English yet. A line whose „English“ is its own
    /// German handed back (`SongPrompts.isEcho`) counts as untranslated, so it can be asked again.
    var untranslatedLines: [String] {
        let index = translationIndex
        return distinctLines.filter { line in
            guard let english = index[SongText.lineKey(line)] else { return true }
            return SongPrompts.isEcho(german: line, english: english)
        }
    }

    /// The English to show under a line: nil when there is none or it's the German echoed.
    func english(for line: String) -> String? {
        guard let english = translationIndex[SongText.lineKey(line)],
              !SongPrompts.isEcho(german: line, english: english) else { return nil }
        return english
    }

    var isTranslated: Bool { !distinctLines.isEmpty && untranslatedLines.isEmpty }

    /// Lines explained together, in the order they were asked.
    var passageNotes: [SongPassageNote] {
        lineNotes.compactMap { gloss in
            guard !gloss.german.hasPrefix(SongNoteKey.questionPrefix), gloss.german.contains("\n") else { return nil }
            return SongPassageNote(lines: gloss.german.components(separatedBy: "\n"), note: gloss.english)
        }
    }

    /// The explanation of exactly these lines, if they were explained together before.
    func passageNote(for lines: [String]) -> String? {
        noteIndex[SongText.lineKey(SongNoteKey.passage(lines))]
    }

    /// The learner's questions about the song, newest first.
    var questions: [SongQuestion] {
        lineNotes.compactMap { gloss -> SongQuestion? in
            guard gloss.german.hasPrefix(SongNoteKey.questionPrefix) else { return nil }
            return SongQuestion(question: String(gloss.german.dropFirst(SongNoteKey.questionPrefix.count)), answer: gloss.english)
        }.reversed()
    }

    /// The lines at these places in the song (0 = its first line, counted through every stanza),
    /// in the order they are sung. A chorus sung twice is two places, picked one at a time.
    func lines(at positions: Set<Int>) -> [String] {
        stanzas.joined().enumerated().filter { positions.contains($0.offset) }.map(\.element)
    }

    /// Where each stanza's first line sits among all the lines, for `lines(at:)`.
    var stanzaStarts: [Int] {
        var start = 0
        return stanzas.map { stanza in
            defer { start += stanza.count }
            return start
        }
    }

    /// What a double-tap answers without the tutor: earlier lookups first, then the spoken forms
    /// („hab“ → habe).
    var knownTranslations: [String: KnownTranslation] {
        var known: [String: KnownTranslation] = [:]
        for entry in lookups where known[entry.german.lowercased()] == nil {
            known[entry.german.lowercased()] = KnownTranslation(german: entry.german, english: entry.english, source: .earlierLookup)
        }
        return known.merging(SongSpeech.knownTranslations(in: lyrics)) { lookup, _ in lookup }
    }
}

/// What the song's notes hold besides one line's explanation (docs/SONGS.md ▸ Erklärungen).
/// Every note is a `SongLineGloss` in `lineNotes`, told apart by its key, so the sync payload
/// and older app versions need no change (they look notes up by one line and never see these):
/// a few lines explained together are keyed by the lines joined with a line break, a question
/// by „? “ and the question.
nonisolated enum SongNoteKey {
    static let questionPrefix = "? "

    static func passage(_ lines: [String]) -> String {
        lines.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n")
    }

    static func question(_ question: String) -> String {
        questionPrefix + question.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// A few lines explained together.
nonisolated struct SongPassageNote: Identifiable, Hashable {
    let lines: [String]
    let note: String
    var id: String { SongNoteKey.passage(lines) }
}

/// A question the learner asked about the song, and the tutor's answer.
nonisolated struct SongQuestion: Identifiable, Hashable {
    let question: String
    let answer: String
    var id: String { question }
}

enum SongMatch {
    /// The song already saved for a lyrics-library match: the same LRCLIB record, else the same
    /// title and artist. Opened instead of saving it twice.
    static func existing<S: SongFacts>(_ match: LyricsMatch, in songs: [S]) -> S? {
        songs.first { $0.lyricsProviderRaw == "lrclib" && $0.lyricsProviderID == String(match.id) }
            ?? songs.first {
                LRCLIBClient.fold($0.title) == LRCLIBClient.fold(match.trackName)
                    && LRCLIBClient.fold($0.artist) == LRCLIBClient.fold(match.artistName)
            }
    }

    /// The song saved from the same track link: same Spotify, YouTube or Apple Music track id, or
    /// the same SoundCloud track page, whatever the share added (`?si=`, `utm_source`). Checked
    /// before anything is fetched, so a song pasted twice costs no lookup at all. Nil for a short
    /// link not followed yet (spotify.link, on.soundcloud.com).
    static func existing<S: SongFacts>(link url: URL, in songs: [S]) -> S? {
        guard let key = linkKey(url) else { return nil }
        return songs.first { song in
            guard let saved = song.pageURL else { return false }
            return linkKey(saved) == key
        }
    }

    /// The song saved under what a link said (title and artist), so its lyrics aren't looked up
    /// again. Without an artist, only a title that one saved song has.
    static func existing<S: SongFacts>(reference: SongReference, in songs: [S]) -> S? {
        let title = LRCLIBClient.fold(reference.title)
        guard !title.isEmpty else { return nil }
        let sameTitle = songs.filter { LRCLIBClient.fold($0.title) == title }
        if let artist = reference.artist.map(LRCLIBClient.fold), !artist.isEmpty {
            return sameTitle.first { LRCLIBClient.fold($0.artist) == artist }
        }
        return sameTitle.count == 1 ? sameTitle[0] : nil
    }

    /// The saved song a search names in full: its title and artist words, in any order („by“
    /// and „von“ allowed). A title alone still searches, as another artist may have sung it.
    static func existing<S: SongFacts>(query: String, in songs: [S]) -> S? {
        let words = Set(LRCLIBClient.fold(query).split(separator: " ").map(String.init))
            .subtracting(["by", "von", "-"])
        guard !words.isEmpty else { return nil }
        return songs.first { song in
            let title = LRCLIBClient.fold(song.title).split(separator: " ").map(String.init)
            let artist = LRCLIBClient.fold(song.artist).split(separator: " ").map(String.init)
            guard !title.isEmpty, !artist.isEmpty else { return false }
            return words == Set(title).union(artist)
        }
    }

    /// What makes two links the same track: „spotify:<id>“, „youtube:<id>“, „apple:<id>“,
    /// „soundcloud:<artist>/<track>“.
    static func linkKey(_ url: URL) -> String? {
        switch SongLinkResolver.kind(of: url) {
        case .spotify:    SongLinkResolver.spotifyTrackID(url).map { "spotify:\($0)" }
        case .youtube:    SongLinkResolver.youTubeVideoID(url).map { "youtube:\($0)" }
        case .appleMusic: SongLinkResolver.appleMusicTrackID(url).map { "apple:\($0)" }
        case .soundcloud:
            SongLinkResolver.soundCloudTrackURL(url).map { "soundcloud:" + $0.path.lowercased() }
        case nil:         nil
        }
    }
}

/// How the song list is ordered (docs/SONGS.md ▸ The list). Kept in `SongShelf.orderKey`.
nonisolated enum SongOrder: String, CaseIterable, Identifiable {
    case recent, added, title

    var id: String { rawValue }

    var label: String {
        switch self {
        case .recent: "Recently opened"
        case .added:  "Date added"
        case .title:  "Title"
        }
    }

    var systemImage: String {
        switch self {
        case .recent: "clock"
        case .added:  "calendar"
        case .title:  "textformat"
        }
    }
}

/// The song list's filter, order and „Added …“ line, for both apps.
enum SongShelf {
    static let orderKey = "songs.order"
    static let showAddedKey = "songs.showAdded"

    /// Songs whose title, artist or album has every word of the filter (ä = a, any case).
    static func filter<S: SongFacts>(_ songs: [S], _ text: String) -> [S] {
        let words = LRCLIBClient.fold(text).split(separator: " ").map(String.init)
        guard !words.isEmpty else { return songs }
        return songs.filter { song in
            let haystack = LRCLIBClient.fold([song.title, song.artist, song.album ?? ""].joined(separator: " "))
            let parts = haystack.split(separator: " ").map(String.init)
            return words.allSatisfy { word in parts.contains { $0.hasPrefix(word) } }
        }
    }

    static func sorted<S: SongFacts>(_ songs: [S], by order: SongOrder) -> [S] {
        switch order {
        case .recent: songs.sorted { ($0.lastOpenedAt ?? $0.updatedAt) > ($1.lastOpenedAt ?? $1.updatedAt) }
        case .added:  songs.sorted { $0.createdAt > $1.createdAt }
        case .title:
            songs.sorted {
                let a = LRCLIBClient.fold($0.title), b = LRCLIBClient.fold($1.title)
                return a == b ? LRCLIBClient.fold($0.artist) < LRCLIBClient.fold($1.artist) : a < b
            }
        }
    }

    /// „Added today“, „Added yesterday“, „Added 3 Dec“, or with the year once it isn't this one.
    static func addedLabel(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Added today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) { return "Added yesterday" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        formatter.dateFormat = sameYear ? "d MMM" : "d MMM yyyy"
        return "Added " + formatter.string(from: date)
    }
}
