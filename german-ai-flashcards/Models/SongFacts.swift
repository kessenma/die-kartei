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
}
