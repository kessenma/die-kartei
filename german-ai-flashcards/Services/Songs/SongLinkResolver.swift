//
//  SongLinkResolver.swift
//  german-ai-flashcards
//
//  Which song a shared link is (docs/SONGS.md). Spotify, YouTube, Apple Music and SoundCloud share
//  a page link, not lyrics; all four say the title and the artist without a sign-in:
//  - Spotify: the track page's `og:title` (the title) and `og:description`
//    („Artist · Album · Song · Year“).
//  - YouTube: the public oEmbed endpoint (`title`, `author_name`); a video title is usually
//    „Artist - Title (Official Video)“.
//  - Apple Music: the track id in the link, looked up in the public iTunes Search API.
//  - SoundCloud: the public oEmbed endpoint (`title` „Title by Artist“, `author_name`); a short
//    link (on.soundcloud.com) is followed first.
//  The parsers are pure and tested; the fetches are thin.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking  // URLSession off Apple platforms (Android)
#endif

nonisolated enum SongLinkKind: String, Sendable, CaseIterable {
    case spotify, youtube, appleMusic, soundcloud

    var label: String {
        switch self {
        case .spotify: "Spotify"
        case .youtube: "YouTube"
        case .appleMusic: "Apple Music"
        case .soundcloud: "SoundCloud"
        }
    }
}

/// The song a link points at.
nonisolated struct SongReference: Equatable, Sendable {
    var title: String
    var artist: String?
    var album: String? = nil
    var durationSeconds: Double? = nil
}

nonisolated enum SongLinkError: LocalizedError, Equatable {
    case notALink
    case unsupported
    case notATrack(SongLinkKind)
    case unreadable(SongLinkKind)
    case network(String)

    var errorDescription: String? {
        switch self {
        case .notALink: "That isn't a link."
        case .unsupported: "Links from Spotify, YouTube, Apple Music and SoundCloud work here. For anything else, search by title."
        case .notATrack(let kind): "That \(kind.label) link isn't a single song. Share the song itself, not an album or a playlist."
        case .unreadable(let kind): "Couldn't read the song from that \(kind.label) link. Search by title instead."
        case .network(let message): "Couldn't open the link: \(message)"
        }
    }
}

nonisolated enum SongLinkResolver {
    // MARK: Recognising a link

    /// The first http(s) link in what was pasted or shared (a share often adds text around it).
    static func firstURL(in text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), url.scheme?.hasPrefix("http") == true, url.host != nil { return url }
        #if canImport(Darwin)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        return detector.matches(in: trimmed, range: range)
            .compactMap(\.url)
            .first { $0.scheme?.hasPrefix("http") == true }
        #else
        // Android's Foundation has no working NSDataDetector: the first http(s) run of non-spaces.
        guard let range = trimmed.range(of: #"https?://[^\s]+"#, options: [.regularExpression, .caseInsensitive]) else { return nil }
        return URL(string: String(trimmed[range]))
        #endif
    }

    static func kind(of url: URL) -> SongLinkKind? {
        guard let host = url.host?.lowercased() else { return nil }
        if host == "open.spotify.com" || host == "spotify.link" || host.hasSuffix(".spotify.com") || host == "spotify.app.link" {
            return .spotify
        }
        if host == "youtu.be" || host == "youtube.com" || host.hasSuffix(".youtube.com") { return .youtube }
        if host == "music.apple.com" || host == "itunes.apple.com" || host == "geo.music.apple.com" { return .appleMusic }
        if host == "soundcloud.com" || host == "m.soundcloud.com" || host == "www.soundcloud.com" || host == "on.soundcloud.com" {
            return .soundcloud
        }
        return nil
    }

    /// A SoundCloud track page: `soundcloud.com/<artist>/<track>`. Nil for a profile, a playlist
    /// (`/sets/`), a short link not followed yet (on.soundcloud.com), or the site's own pages.
    static func soundCloudTrackURL(_ url: URL) -> URL? {
        guard let host = url.host?.lowercased(), host != "on.soundcloud.com" else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        let reserved: Set<String> = ["discover", "search", "stream", "you", "charts", "upload", "settings", "pages", "tags"]
        guard parts.count >= 2, !reserved.contains(parts[0].lowercased()) else { return nil }
        let second = parts[1].lowercased()
        guard !["sets", "albums", "tracks", "likes", "reposts", "popular-tracks", "followers", "following"].contains(second)
        else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "soundcloud.com"
        components.path = "/" + parts.prefix(2).joined(separator: "/")
        return components.url
    }

    /// `open.spotify.com/track/<id>` (also `/intl-de/track/<id>`); nil for an album, playlist,
    /// artist or a short link that hasn't been followed yet.
    static func spotifyTrackID(_ url: URL) -> String? {
        let parts = url.pathComponents.filter { $0 != "/" }
        guard let index = parts.firstIndex(of: "track"), index + 1 < parts.count else { return nil }
        return parts[index + 1]
    }

    /// The video id of `youtube.com/watch?v=`, `youtu.be/<id>`, `/shorts/<id>`, `music.youtube.com`.
    static func youTubeVideoID(_ url: URL) -> String? {
        let host = url.host?.lowercased() ?? ""
        let parts = url.pathComponents.filter { $0 != "/" }
        if host == "youtu.be" { return parts.first }
        if let v = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "v" })?.value,
           !v.isEmpty { return v }
        if let index = parts.firstIndex(where: { $0 == "shorts" || $0 == "embed" || $0 == "live" }), index + 1 < parts.count {
            return parts[index + 1]
        }
        return nil
    }

    /// The track id in an Apple Music link: `?i=<id>` on an album link, or the last path part of
    /// `/song/<name>/<id>`. Nil for an album or playlist on its own.
    static func appleMusicTrackID(_ url: URL) -> String? {
        if let i = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "i" })?.value,
           !i.isEmpty { return i }
        let parts = url.pathComponents.filter { $0 != "/" }
        if let index = parts.firstIndex(of: "song"), let last = parts.last, index < parts.count - 1,
           last.allSatisfy(\.isNumber) { return last }
        return nil
    }

    /// The store country in an Apple Music link (`/de/album/…`), for the lookup.
    static func appleMusicCountry(_ url: URL) -> String? {
        guard let first = url.pathComponents.filter({ $0 != "/" }).first, first.count == 2 else { return nil }
        return first.lowercased()
    }

    // MARK: Reading the answers

    /// Spotify's track page: `og:title` is the title, `og:description` „Artist · Album · Song · 1987“.
    static func spotifyReference(html: String) -> SongReference? {
        guard let title = metaContent("og:title", in: html), !title.isEmpty else { return nil }
        var reference = SongReference(title: title)
        if let description = metaContent("og:description", in: html) {
            let parts = description.components(separatedBy: " · ").map { $0.trimmingCharacters(in: .whitespaces) }
            if let artist = parts.first, !artist.isEmpty, artist.lowercased() != "song" { reference.artist = artist }
            if parts.count >= 3, parts[1].lowercased() != "song" { reference.album = parts[1] }
        }
        if let seconds = metaContent("music:duration", in: html).flatMap(Double.init), seconds > 0 {
            reference.durationSeconds = seconds
        }
        return reference
    }

    /// A link to the track inside a page that didn't redirect (a short link's landing page).
    static func spotifyTrackURL(inHTML html: String) -> URL? {
        guard let range = html.range(of: #"https://open\.spotify\.com/(?:intl-[a-z]+/)?track/[A-Za-z0-9]+"#, options: .regularExpression)
        else { return nil }
        return URL(string: String(html[range]))
    }

    /// YouTube's oEmbed answer: a video title (often „Artist - Title (Official Video)“) and the
    /// channel name.
    static func youTubeReference(title rawTitle: String, author: String?) -> SongReference {
        let title = cleanVideoTitle(rawTitle)
        for separator in [" - ", " – ", " — ", " | "] {
            if let range = title.range(of: separator) {
                let left = title[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
                let right = title[range.upperBound...].trimmingCharacters(in: .whitespaces)
                if !left.isEmpty, !right.isEmpty {
                    return SongReference(title: right, artist: left)
                }
            }
        }
        return SongReference(title: title, artist: author.map(cleanChannel).flatMap { $0.isEmpty ? nil : $0 })
    }

    static func youTubeOEmbed(_ data: Data) -> SongReference? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = json["title"] as? String, !title.isEmpty else { return nil }
        return youTubeReference(title: title, author: json["author_name"] as? String)
    }

    /// SoundCloud's oEmbed answer: `title` is „Title by Artist“ and `author_name` the uploader. The
    /// „ by <uploader>“ tail goes when it is the uploader; else the uploader is the artist. A
    /// title „Artist - Title“ (a label's upload) is split like a video's.
    static func soundCloudReference(title rawTitle: String, author: String?) -> SongReference {
        var title = decodeEntities(rawTitle).trimmingCharacters(in: .whitespaces)
        let uploader = author.map { decodeEntities($0).trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 }
        if let uploader, let range = title.range(of: " by " + uploader, options: [.caseInsensitive, .backwards]),
           range.upperBound == title.endIndex {
            title = String(title[..<range.lowerBound])
        }
        let cleaned = cleanVideoTitle(title)
        for separator in [" - ", " – ", " — "] {
            if let range = cleaned.range(of: separator) {
                let left = cleaned[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
                let right = cleaned[range.upperBound...].trimmingCharacters(in: .whitespaces)
                if !left.isEmpty, !right.isEmpty { return SongReference(title: right, artist: left) }
            }
        }
        return SongReference(title: cleaned, artist: uploader.map(cleanChannel))
    }

    static func soundCloudOEmbed(_ data: Data) -> SongReference? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = json["title"] as? String, !title.isEmpty else { return nil }
        return soundCloudReference(title: title, author: json["author_name"] as? String)
    }

    /// The iTunes lookup answer's first track.
    static func iTunesReference(_ data: Data) -> SongReference? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]],
              let track = results.first(where: { ($0["wrapperType"] as? String) == "track" }) ?? results.first,
              let title = track["trackName"] as? String else { return nil }
        let millis = (track["trackTimeMillis"] as? NSNumber)?.doubleValue
        return SongReference(
            title: title,
            artist: track["artistName"] as? String,
            album: track["collectionName"] as? String,
            durationSeconds: millis.map { $0 / 1000 }
        )
    }

    /// Drop the video furniture: „(Official Video)“, „[Lyrics]“, „(4K Remaster)“, „| Live at …“
    /// stays only when it isn't one of those.
    static func cleanVideoTitle(_ title: String) -> String {
        var out = decodeEntities(title)
        let furniture = ["official", "video", "audio", "lyric", "visuali", "musikvideo", "remaster", "hd", "4k",
                         "clip", "live", "prod", "explicit", "songtext", "mv"]
        let bracketed = try! NSRegularExpression(pattern: #"\s*[\(\[【][^\)\]】]*[\)\]】]"#)
        for match in bracketed.matches(in: out, range: NSRange(out.startIndex..., in: out)).reversed() {
            guard let range = Range(match.range, in: out) else { continue }
            let inner = out[range].lowercased()
            if furniture.contains(where: { inner.contains($0) }) { out.removeSubrange(range) }
        }
        // „Artist - Title | Official Video“
        if let bar = out.range(of: " | "), furniture.contains(where: { out[bar.upperBound...].lowercased().contains($0) }) {
            out = String(out[..<bar.lowerBound])
        }
        return out.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces)
    }

    /// „AnnenMayKantereit - Topic“, „RammsteinVEVO“ → the artist.
    static func cleanChannel(_ name: String) -> String {
        var out = name
        for suffix in [" - Topic", "VEVO", " Official", " - Official"] where out.hasSuffix(suffix) {
            out = String(out.dropLast(suffix.count))
        }
        return out.trimmingCharacters(in: .whitespaces)
    }

    /// What to search for: the title without „feat. …“ or a bracketed remark.
    static func searchTitle(_ title: String) -> String {
        var out = title
        if let feat = out.range(of: #"\s*[\(\[]?\s*(feat\.|ft\.|featuring)\s.*$"#, options: [.regularExpression, .caseInsensitive]) {
            out = String(out[..<feat.lowerBound])
        }
        out = out.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*[\)\]]"#, with: "", options: .regularExpression)
        let trimmed = out.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? title : trimmed
    }

    /// The `content` of `<meta property="name" content="…">` (either attribute order).
    static func metaContent(_ name: String, in html: String) -> String? {
        let escaped = NSRegularExpression.escapedPattern(for: name)
        let patterns = [
            #"<meta[^>]+(?:property|name)=["']\#(escaped)["'][^>]*content=["']([^"']*)["']"#,
            #"<meta[^>]+content=["']([^"']*)["'][^>]*(?:property|name)=["']\#(escaped)["']"#,
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
                  let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                  let range = Range(match.range(at: 1), in: html) else { continue }
            return decodeEntities(String(html[range])).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    static func decodeEntities(_ s: String) -> String {
        guard s.contains("&") else { return s }
        var out = s
        for (entity, char) in [("&amp;", "&"), ("&quot;", "\""), ("&#39;", "'"), ("&#x27;", "'"), ("&apos;", "'"),
                               ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " ")] {
            out = out.replacingOccurrences(of: entity, with: char)
        }
        // Numeric entities left over (&#228; → ä).
        let numeric = try! NSRegularExpression(pattern: #"&#(x?)([0-9a-fA-F]+);"#)
        for match in numeric.matches(in: out, range: NSRange(out.startIndex..., in: out)).reversed() {
            guard let whole = Range(match.range, in: out), let digits = Range(match.range(at: 2), in: out) else { continue }
            let hex = match.range(at: 1).length > 0
            if let code = UInt32(out[digits], radix: hex ? 16 : 10), let scalar = Unicode.Scalar(code) {
                out.replaceSubrange(whole, with: String(Character(scalar)))
            }
        }
        return out
    }

    // MARK: Fetching

    static let browserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"  // android-copy-ok: a user agent, never shown

    /// The song behind a link. Throws `SongLinkError` with a sentence the screen can show.
    static func resolve(_ url: URL) async throws -> (kind: SongLinkKind, reference: SongReference) {
        guard let kind = kind(of: url) else { throw SongLinkError.unsupported }
        switch kind {
        case .spotify:
            var trackURL = url
            if spotifyTrackID(url) == nil {
                // A short link (spotify.link/…): follow it.
                let (data, final) = try await get(url)
                if let final, spotifyTrackID(final) != nil {
                    trackURL = final
                } else if let found = spotifyTrackURL(inHTML: String(decoding: data, as: UTF8.self)) {
                    trackURL = found
                } else {
                    throw SongLinkError.notATrack(.spotify)
                }
            }
            guard let id = spotifyTrackID(trackURL), let page = URL(string: "https://open.spotify.com/track/\(id)") else {
                throw SongLinkError.notATrack(.spotify)
            }
            let (data, _) = try await get(page)
            guard let reference = spotifyReference(html: String(decoding: data, as: UTF8.self)) else {
                throw SongLinkError.unreadable(.spotify)
            }
            return (kind, reference)
        case .youtube:
            guard let id = youTubeVideoID(url) else { throw SongLinkError.notATrack(.youtube) }
            var components = URLComponents(string: "https://www.youtube.com/oembed")!
            components.queryItems = [
                URLQueryItem(name: "url", value: "https://www.youtube.com/watch?v=\(id)"),
                URLQueryItem(name: "format", value: "json"),
            ]
            let (data, _) = try await get(components.url!)
            guard let reference = youTubeOEmbed(data) else { throw SongLinkError.unreadable(.youtube) }
            return (kind, reference)
        case .appleMusic:
            guard let id = appleMusicTrackID(url) else { throw SongLinkError.notATrack(.appleMusic) }
            var components = URLComponents(string: "https://itunes.apple.com/lookup")!
            components.queryItems = [URLQueryItem(name: "id", value: id)]
                + (appleMusicCountry(url).map { [URLQueryItem(name: "country", value: $0)] } ?? [])
            let (data, _) = try await get(components.url!)
            guard let reference = iTunesReference(data) else { throw SongLinkError.unreadable(.appleMusic) }
            return (kind, reference)
        case .soundcloud:
            var trackURL = soundCloudTrackURL(url)
            if trackURL == nil, url.host?.lowercased() == "on.soundcloud.com" {
                // A short link: follow it to the track page.
                let (_, final) = try await get(url)
                trackURL = final.flatMap(soundCloudTrackURL)
            }
            guard let trackURL else { throw SongLinkError.notATrack(.soundcloud) }
            var components = URLComponents(string: "https://soundcloud.com/oembed")!
            components.queryItems = [
                URLQueryItem(name: "format", value: "json"),
                URLQueryItem(name: "url", value: trackURL.absoluteString),
            ]
            let (data, _) = try await get(components.url!)
            guard let reference = soundCloudOEmbed(data) else { throw SongLinkError.unreadable(.soundcloud) }
            return (kind, reference)
        }
    }

    private static func get(_ url: URL) async throws -> (Data, URL?) {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue(browserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("de-DE,de;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw SongLinkError.network("the page answered \(http.statusCode)")
            }
            return (data, response.url)
        } catch let error as SongLinkError {
            throw error
        } catch {
            throw SongLinkError.network(error.localizedDescription)
        }
    }
}
