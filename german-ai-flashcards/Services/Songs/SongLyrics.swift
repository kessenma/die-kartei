//
//  SongLyrics.swift
//  german-ai-flashcards
//
//  Lyrics for the song reader (docs/SONGS.md): splitting a song into stanzas and lines, reading
//  LRC (timed) lyrics, and LRCLIB — a free, community-run lyrics library with an open API and no
//  key (https://lrclib.net/docs). Pure Foundation, so it runs in tests and on a Mac.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking  // URLSession off Apple platforms (Android)
#endif

// MARK: - Lines and stanzas

nonisolated enum SongText {
    /// Stanzas split on blank lines, each a list of its non-empty lines.
    static func stanzas(of lyrics: String) -> [[String]] {
        var stanzas: [[String]] = []
        var current: [String] = []
        for raw in lyrics.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty {
                if !current.isEmpty { stanzas.append(current); current = [] }
            } else {
                current.append(line)
            }
        }
        if !current.isEmpty { stanzas.append(current) }
        return stanzas
    }

    /// Every line once, in the order first sung: a chorus is translated and explained once.
    static func distinctLines(of lyrics: String) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for line in stanzas(of: lyrics).joined() where seen.insert(lineKey(line)).inserted {
            out.append(line)
        }
        return out
    }

    /// How a line is matched against its translation: trimmed, spaces collapsed, lowercased,
    /// curly apostrophes straightened. A chorus sung with a capital once and not the next time
    /// is the same line.
    static func lineKey(_ line: String) -> String {
        line.replacingOccurrences(of: "’", with: "'")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .lowercased()
    }

    /// Tidy pasted lyrics: unify line ends, drop section labels like „[Refrain]“ or „(Chorus)“
    /// on a line of their own (they are not sung), and collapse runs of blank lines.
    static func cleaned(_ raw: String) -> String {
        let lines = raw.replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !isSectionLabel($0) }
        return lines.joined(separator: "\n")
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isSectionLabel(_ line: String) -> Bool {
        guard let first = line.first, let last = line.last,
              (first == "[" && last == "]") || (first == "(" && last == ")") else { return false }
        let inner = line.dropFirst().dropLast().lowercased()
        let labels = ["refrain", "chorus", "strophe", "verse", "vers", "bridge", "intro", "outro",
                      "hook", "pre-chorus", "prechorus", "interlude", "part", "teil"]
        return inner.count <= 40 && labels.contains { inner.hasPrefix($0) }
    }
}

// MARK: - LRC

nonisolated enum LRCLyrics {
    struct Line: Equatable {
        /// Seconds from the start of the song.
        let time: TimeInterval
        let text: String
    }

    /// Timed lines in order. A line carrying several stamps (`[00:12.00][01:40.00]Refrain`) is
    /// repeated at each; metadata tags (`[ar:…]`) and lines without a stamp are skipped.
    static func parse(_ lrc: String) -> [Line] {
        var lines: [Line] = []
        let stamp = try! NSRegularExpression(pattern: #"\[(\d{1,3}):(\d{1,2}(?:[.:]\d{1,3})?)\]"#)
        for raw in lrc.components(separatedBy: .newlines) {
            let ns = raw as NSString
            let matches = stamp.matches(in: raw, range: NSRange(location: 0, length: ns.length))
            guard let last = matches.last else { continue }
            let text = ns.substring(from: last.range.location + last.range.length).trimmingCharacters(in: .whitespaces)
            for match in matches {
                let minutes = Double(ns.substring(with: match.range(at: 1))) ?? 0
                let seconds = Double(ns.substring(with: match.range(at: 2)).replacingOccurrences(of: ":", with: ".")) ?? 0
                lines.append(Line(time: minutes * 60 + seconds, text: text))
            }
        }
        return lines.sorted { $0.time < $1.time }
    }

    /// The words alone, one line each. A timed song has no blank lines, so a pause of more than
    /// `stanzaGap` seconds (or an empty timed line) starts a new stanza.
    static func plainText(_ lrc: String, stanzaGap: TimeInterval = 6) -> String {
        var out: [String] = []
        var previous: TimeInterval?
        for line in parse(lrc) {
            if line.text.isEmpty {
                if out.last != "" && !out.isEmpty { out.append("") }
            } else {
                if let previous, line.time - previous > stanzaGap, out.last != "", !out.isEmpty { out.append("") }
                out.append(line.text)
            }
            previous = line.time
        }
        return out.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - LRCLIB

/// Where a song's data goes, said once for the add sheet and the reader.
nonisolated enum SongSources {
    /// LRCLIB's own page, opened in the browser.
    static let lrclibAbout = URL(string: "https://lrclib.net")!
    static let privacyNote = "To find lyrics, the song's title and artist go to LRCLIB, a free lyrics library its listeners write. A shared link is first read at Spotify, YouTube, Apple or SoundCloud to learn which song it is. Nothing else of yours is sent. Songs you save stay in the app and sync with your other devices when sync is on."
}

/// One record from LRCLIB.
nonisolated struct LyricsMatch: Identifiable, Hashable, Sendable, Decodable {
    let id: Int
    let trackName: String
    let artistName: String
    let albumName: String?
    /// Seconds.
    let duration: Double?
    let instrumental: Bool
    let plainLyrics: String?
    let syncedLyrics: String?

    init(id: Int, trackName: String, artistName: String, albumName: String? = nil, duration: Double? = nil,
         instrumental: Bool = false, plainLyrics: String? = nil, syncedLyrics: String? = nil) {
        self.id = id
        self.trackName = trackName
        self.artistName = artistName
        self.albumName = albumName
        self.duration = duration
        self.instrumental = instrumental
        self.plainLyrics = plainLyrics
        self.syncedLyrics = syncedLyrics
    }

    enum CodingKeys: String, CodingKey {
        case id, trackName, artistName, albumName, duration, instrumental, plainLyrics, syncedLyrics
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        trackName = (try? c.decode(String.self, forKey: .trackName)) ?? ""
        artistName = (try? c.decode(String.self, forKey: .artistName)) ?? ""
        albumName = try? c.decodeIfPresent(String.self, forKey: .albumName)
        duration = try? c.decodeIfPresent(Double.self, forKey: .duration)
        instrumental = (try? c.decodeIfPresent(Bool.self, forKey: .instrumental)) ?? false
        plainLyrics = try? c.decodeIfPresent(String.self, forKey: .plainLyrics)
        syncedLyrics = try? c.decodeIfPresent(String.self, forKey: .syncedLyrics)
    }

    var hasSyncedLyrics: Bool { !(syncedLyrics ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The lyrics to read: the plain text (it keeps the stanza breaks), else the timed text
    /// without its stamps.
    var text: String {
        if let plain = plainLyrics?.trimmingCharacters(in: .whitespacesAndNewlines), !plain.isEmpty {
            return SongText.cleaned(plain)
        }
        if let synced = syncedLyrics, !synced.isEmpty {
            return SongText.cleaned(LRCLyrics.plainText(synced))
        }
        return ""
    }

    var lineCount: Int { SongText.stanzas(of: text).joined().count }

    /// „3:05“.
    var durationLabel: String? {
        guard let duration, duration > 0 else { return nil }
        let total = Int(duration.rounded())
        return "\(total / 60):" + String(format: "%02d", total % 60)
    }
}

nonisolated enum LyricsError: LocalizedError, Equatable {
    case network(String)
    case badResponse(Int)
    case nothingFound

    var errorDescription: String? {
        switch self {
        case .network(let message): "Couldn't reach the lyrics library: \(message)"
        case .badResponse(let code): "The lyrics library answered with an error (\(code)). Try again in a moment."
        case .nothingFound: "No lyrics found. Check the spelling, or paste the lyrics yourself."
        }
    }
}

nonisolated enum LRCLIBClient {
    static let base = "https://lrclib.net/api"
    /// LRCLIB asks every client to name itself.
    static let userAgent = "DieKartei/1.0 (German learning app; song reader)"

    /// Search by artist and title (the precise query), falling back to a free-text search.
    static func search(artist: String?, title: String, duration: Double? = nil) async throws -> [LyricsMatch] {
        let cleanTitle = SongLinkResolver.searchTitle(title)
        var results: [LyricsMatch] = []
        if let artist, !artist.isEmpty {
            results = try await fetch(["track_name": cleanTitle, "artist_name": artist])
            if usable(results).isEmpty {
                results = try await fetch(["q": "\(cleanTitle) \(artist)"])
            }
        } else {
            results = try await fetch(["q": cleanTitle])
        }
        return rank(results, artist: artist, title: cleanTitle, duration: duration)
    }

    /// Free text: „Pocahontas AnnenMayKantereit“.
    static func search(query: String) async throws -> [LyricsMatch] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return rank(try await fetch(["q": trimmed]), artist: nil, title: trimmed, duration: nil)
    }

    static func url(_ query: [String: String]) -> URL? {
        var components = URLComponents(string: base + "/search")
        components?.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        return components?.url
    }

    private static func fetch(_ query: [String: String]) async throws -> [LyricsMatch] {
        guard let url = url(query) else { throw LyricsError.nothingFound }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw LyricsError.network(error.localizedDescription)
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw LyricsError.badResponse(http.statusCode)
        }
        return try decode(data)
    }

    static func decode(_ data: Data) throws -> [LyricsMatch] {
        try JSONDecoder().decode([LyricsMatch].self, from: data)
    }

    /// Records with words to read (not instrumental, not empty).
    static func usable(_ matches: [LyricsMatch]) -> [LyricsMatch] {
        matches.filter { !$0.instrumental && !$0.text.isEmpty }
    }

    /// Best first: the title and artist asked for, a length near the song's, timed lyrics, then
    /// the library's own order. The same words uploaded twice (an album and its single) are
    /// shown once.
    static func rank(_ matches: [LyricsMatch], artist: String?, title: String, duration: Double?) -> [LyricsMatch] {
        let wantTitle = fold(title)
        let wantArtist = artist.map(fold)
        func score(_ m: LyricsMatch) -> Int {
            var s = 0
            let t = fold(m.trackName)
            if t == wantTitle { s += 40 } else if t.hasPrefix(wantTitle) || wantTitle.hasPrefix(t) { s += 20 }
            if let wantArtist, !wantArtist.isEmpty {
                let a = fold(m.artistName)
                if a == wantArtist { s += 30 } else if a.contains(wantArtist) || wantArtist.contains(a) { s += 15 }
            }
            if let duration, let d = m.duration {
                let off = abs(d - duration)
                if off <= 3 { s += 15 } else if off <= 10 { s += 8 }
            }
            if m.hasSyncedLyrics { s += 3 }
            // Live versions and remixes lose to the studio song when both are there.
            if t.contains("live") || t.contains("remix") || t.contains("version") { s -= 10 }
            return s
        }
        // Ranked first, then the same words shown once, so the copy that survives is the best one.
        var seen = Set<String>()
        return usable(matches).enumerated()
            .sorted { a, b in
                let (sa, sb) = (score(a.element), score(b.element))
                return sa != sb ? sa > sb : a.offset < b.offset
            }
            .map(\.element)
            .filter { seen.insert(SongText.lineKey($0.text)).inserted }
    }

    /// Lowercased, accents and punctuation folded away: „Über den Wolken!“ ≈ „uber den wolken“.
    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
