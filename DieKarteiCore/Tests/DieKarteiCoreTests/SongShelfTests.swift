//
//  SongShelfTests.swift
//  The song list's filter, order and „Added …“ line, and the checks that open a saved song
//  instead of looking its lyrics up again (SongFacts.swift: SongShelf, SongMatch).
//

import Foundation
import Testing
@testable import DieKarteiCore

@Suite struct SongShelfTests {
    static func t(_ seconds: TimeInterval) -> Date { Date(timeIntervalSinceReferenceDate: seconds) }

    static func song(_ title: String, _ artist: String, link: String? = nil, added: TimeInterval = 0,
                     opened: TimeInterval? = nil, album: String? = nil) -> SongRecord {
        var song = SongRecord(title: title, artist: artist, lyrics: "Eine Zeile", createdAt: t(added))
        song.sourceURL = link
        song.album = album
        song.lastOpenedAt = opened.map(t)
        return song
    }

    static let pocahontas = song("Pocahontas", "AnnenMayKantereit",
                                 link: "https://open.spotify.com/track/6aIHRl2E7HJ148v0zSE5xq?si=A9eyysDYRtOFNpL597WvYQ",
                                 added: 100, opened: 900)
    static let wolken = song("Über den Wolken", "Reinhard Mey",
                             link: "https://www.youtube.com/watch?v=abc123XYZ&t=10s", added: 300, opened: 400,
                             album: "Mein achtel Lorbeerblatt")
    static let haltestelle = song("Haltestelle", "Die Kartei", added: 200)
    static let all = [pocahontas, wolken, haltestelle]

    // MARK: Same link, no lookup

    @Test func linkKeysIgnoreWhatTheShareAdds() throws {
        let a = try #require(URL(string: "https://open.spotify.com/intl-de/track/6aIHRl2E7HJ148v0zSE5xq?utm_source=copy-link"))
        #expect(SongMatch.linkKey(a) == "spotify:6aIHRl2E7HJ148v0zSE5xq")
        #expect(SongMatch.linkKey(try #require(URL(string: "https://youtu.be/abc123XYZ"))) == "youtube:abc123XYZ")
        #expect(SongMatch.linkKey(try #require(URL(string: "https://music.apple.com/de/album/x/1?i=42"))) == "apple:42")
        #expect(SongMatch.linkKey(try #require(URL(string: "https://soundcloud.com/Artist/Track?in=x"))) == "soundcloud:/artist/track")
        #expect(SongMatch.linkKey(try #require(URL(string: "https://open.spotify.com/album/123"))) == nil)
    }

    @Test func aLinkPastedAgainOpensTheSavedSong() throws {
        let again = try #require(URL(string: "https://open.spotify.com/track/6aIHRl2E7HJ148v0zSE5xq?si=other"))
        #expect(SongMatch.existing(link: again, in: Self.all)?.id == Self.pocahontas.id)
        let shortYouTube = try #require(URL(string: "https://youtu.be/abc123XYZ?si=q"))
        #expect(SongMatch.existing(link: shortYouTube, in: Self.all)?.id == Self.wolken.id)
        let other = try #require(URL(string: "https://open.spotify.com/track/somethingElse"))
        #expect(SongMatch.existing(link: other, in: Self.all) == nil)
    }

    @Test func whatALinkSaysFindsTheSavedSong() {
        let fromApple = SongReference(title: "Pocahontas", artist: "AnnenMayKantereit")
        #expect(SongMatch.existing(reference: fromApple, in: Self.all)?.id == Self.pocahontas.id)
        let otherArtist = SongReference(title: "Pocahontas", artist: "Someone Else")
        #expect(SongMatch.existing(reference: otherArtist, in: Self.all) == nil)
        #expect(SongMatch.existing(reference: SongReference(title: "uber den wolken", artist: nil), in: Self.all)?.id
                == Self.wolken.id)
    }

    @Test func aSearchNamingTitleAndArtistOpensTheSavedSong() {
        #expect(SongMatch.existing(query: "Pocahontas AnnenMayKantereit", in: Self.all)?.id == Self.pocahontas.id)
        #expect(SongMatch.existing(query: "reinhard mey über den wolken", in: Self.all)?.id == Self.wolken.id)
        #expect(SongMatch.existing(query: "Über den Wolken von Reinhard Mey", in: Self.all)?.id == Self.wolken.id)
        // A title alone may be another artist's song: still searched.
        #expect(SongMatch.existing(query: "Pocahontas", in: Self.all) == nil)
        #expect(SongMatch.existing(query: "Pocahontas live AnnenMayKantereit", in: Self.all) == nil)
    }

    // MARK: The list

    @Test func filterMatchesTitleArtistAndAlbumByWordStart() {
        #expect(SongShelf.filter(Self.all, "").count == 3)
        #expect(SongShelf.filter(Self.all, "uber").map(\.title) == ["Über den Wolken"])
        #expect(SongShelf.filter(Self.all, "annen poca").map(\.title) == ["Pocahontas"])
        #expect(SongShelf.filter(Self.all, "lorbeer").map(\.title) == ["Über den Wolken"])
        #expect(SongShelf.filter(Self.all, "olken").isEmpty)
    }

    @Test func orders() {
        #expect(SongShelf.sorted(Self.all, by: .recent).map(\.title) == ["Pocahontas", "Über den Wolken", "Haltestelle"])
        #expect(SongShelf.sorted(Self.all, by: .added).map(\.title) == ["Über den Wolken", "Haltestelle", "Pocahontas"])
        #expect(SongShelf.sorted(Self.all, by: .title).map(\.title) == ["Haltestelle", "Pocahontas", "Über den Wolken"])
    }

    @Test func addedLabel() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 10)))
        func day(_ y: Int, _ m: Int, _ d: Int) throws -> Date {
            try #require(calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 9)))
        }
        #expect(SongShelf.addedLabel(try day(2026, 12, 7), now: now, calendar: calendar) == "Added today")
        #expect(SongShelf.addedLabel(try day(2026, 12, 6), now: now, calendar: calendar) == "Added yesterday")
        #expect(SongShelf.addedLabel(try day(2026, 11, 28), now: now, calendar: calendar) == "Added 28 Nov")
        #expect(SongShelf.addedLabel(try day(2025, 3, 2), now: now, calendar: calendar) == "Added 2 Mar 2025")
    }
}
