import Foundation
import Testing
@testable import DieKarteiCore

/// The shared link resolver as Android builds it (SongLinkResolver.swift): SoundCloud links and
/// their oEmbed titles, and a link found inside shared text.
@Suite struct SongLinkCoreTests {
    @Test func soundCloudLinksAndTitles() {
        let track = URL(string: "https://soundcloud.com/annenmaykantereit/pocahontas?si=abc&utm_source=clipboard")!
        #expect(SongLinkResolver.kind(of: track) == .soundcloud)
        #expect(SongLinkResolver.soundCloudTrackURL(track)?.absoluteString == "https://soundcloud.com/annenmaykantereit/pocahontas")
        #expect(SongLinkResolver.kind(of: URL(string: "https://m.soundcloud.com/annenmaykantereit/pocahontas")!) == .soundcloud)
        #expect(SongLinkResolver.soundCloudTrackURL(URL(string: "https://m.soundcloud.com/annenmaykantereit/pocahontas")!)?.host == "soundcloud.com")
        let short = URL(string: "https://on.soundcloud.com/AbCdEf123")!
        #expect(SongLinkResolver.kind(of: short) == .soundcloud)
        #expect(SongLinkResolver.soundCloudTrackURL(short) == nil)  // followed first
        #expect(SongLinkResolver.soundCloudTrackURL(URL(string: "https://soundcloud.com/annenmaykantereit")!) == nil)
        #expect(SongLinkResolver.soundCloudTrackURL(URL(string: "https://soundcloud.com/annenmaykantereit/sets/alles-nix-konkretes")!) == nil)
        #expect(SongLinkResolver.soundCloudTrackURL(URL(string: "https://soundcloud.com/discover/sets/new-for-you")!) == nil)

        // The oEmbed answer (soundcloud.com/oembed?format=json&url=…).
        let json = Data(#"{"version":1,"type":"rich","title":"Pocahontas by AnnenMayKantereit","author_name":"AnnenMayKantereit"}"#.utf8)
        #expect(SongLinkResolver.soundCloudOEmbed(json) == SongReference(title: "Pocahontas", artist: "AnnenMayKantereit"))
        // An uploader that isn't in the title is the artist; video furniture goes.
        #expect(SongLinkResolver.soundCloudReference(title: "Haltestelle (Official Audio)", author: "Die Kartei - Topic")
                == SongReference(title: "Haltestelle", artist: "Die Kartei"))
        // A label's upload: „Artist - Title by Label“.
        #expect(SongLinkResolver.soundCloudReference(title: "Traumatin - Nur zu weit by Some Label", author: "Some Label")
                == SongReference(title: "Nur zu weit", artist: "Traumatin"))
        #expect(SongSourceKind(link: .soundcloud) == .soundcloud && SongSourceKind.soundcloud.label == "SoundCloud")
    }

    @Test func aLinkInsideSharedText() {
        let text = "Hör dir das an! https://open.spotify.com/track/6aIHRl2E7HJ148v0zSE5xq?si=A9&utm_source=copy-link via Spotify"
        #expect(SongLinkResolver.firstURL(in: text)?.host == "open.spotify.com")
        #expect(SongLinkResolver.kind(of: SongLinkResolver.firstURL(in: text)!) == .spotify)
    }
}
