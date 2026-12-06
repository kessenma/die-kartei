import Foundation
import Testing
@testable import DieKarteiCore

/// Kyle's Diktat feedback (docs/HOEREN.md ▸ Diktat): typos counted as heard unless spelling is
/// strict, stored so older apps still read the round, ink checked by hand, voices per word, the
/// writing panel's frame, the finish screen's numbers and the deck line in the stats.
@MainActor
@Suite struct DiktatTypoTests {

    // MARK: Typos

    @Test func kylesOneSIsATypoCountedAsHeard() {
        let result = DiktatScorer.score(reference: "die Ausschreibung", typed: "die Auschreibung", firstWordCaseFree: false)
        #expect(result.tokens.map(\.cls) == [.right, .typo])
        #expect(result.isPerfect)
        #expect(result.rightCount == 2)
        #expect(result.typos.count == 1)
        // The letter left out is the second s of the reference; nothing extra in what was typed.
        let spans = DiktatScorer.typoSpans(reference: "Ausschreibung", typed: "Auschreibung")
        #expect(spans?.reference == 3..<4)
        #expect(spans?.typed == 3..<3)
    }

    @Test func strictSpellingCountsATypoWrongAsBefore() {
        let result = DiktatScorer.score(reference: "die Ausschreibung", typed: "die Auschreibung",
                                        firstWordCaseFree: false, strictSpelling: true)
        #expect(result.tokens.map(\.cls) == [.right, .word])
        #expect(!result.isPerfect)
    }

    @Test func eachKindOfEditIsATypo() {
        func cls(_ r: String, _ t: String) -> DiktatClass { DiktatScorer.classify(reference: r, typed: t, isFirst: false) }
        #expect(cls("Bahnhof", "Bahnhov") == .typo)          // a letter changed
        #expect(cls("Bahnhof", "Bahnhoof") == .typo)         // a letter added
        #expect(cls("Bahnhof", "Bahnof") == .typo)           // a letter left out
        #expect(cls("Bahnhof", "Bahnhfo") == .typo)          // neighbours swapped
        #expect(cls("Bahnhof", "Banhhof") == .typo)
        #expect(DiktatScorer.typoSpans(reference: "Bahnhof", typed: "Bahnhfo")?.reference == 5..<7)
        #expect(DiktatScorer.typoSpans(reference: "Bahnhof", typed: "Bahnhoof")?.typed == 6..<7)
        #expect(cls("Bahnhof", "Bhanhfo") == .word)          // two edits
        #expect(cls("Bahnhof", "bahnhov") == .typo)          // a capital and a letter: still one letter off
    }

    @Test func otherSlipsWinAndShortWordsNeverAreTypos() {
        func cls(_ r: String, _ t: String) -> DiktatClass { DiktatScorer.classify(reference: r, typed: t, isFirst: false) }
        #expect(cls("schön", "schon") == .umlautEszett)
        #expect(cls("Straße", "Strase") == .umlautEszett)
        #expect(cls("Mädchen", "Maedchen") == .umlautEszett)
        #expect(cls("kleinen", "kleinem") == .ending)       // -en/-em: an ending, never a typo
        #expect(cls("einen", "einem") == .ending)
        #expect(cls("Haus", "Maus") == .word)                // under five letters
        #expect(cls("Tisch", "Fisch") == .word)              // the first letter was heard wrong
        #expect(cls("deinen", "meinen") == .word)            // two determiners: another word
        #expect(cls("Bahnhof", "Bahnhof") == .right)
    }

    @Test func anUmlautSlipNeedsAnUmlautOrEszett() {
        // umlautKey folds ss → s and ue → u, which once called these umlaut slips.
        func cls(_ r: String, _ t: String) -> DiktatClass { DiktatScorer.classify(reference: r, typed: t, isFirst: false) }
        #expect(cls("Ausschreibung", "Auschreibung") == .typo)
        #expect(cls("Mauer", "Maur") == .typo)
    }

    @Test func aTypoIsStoredAsARightWordWithAFlag() throws {
        let result = DiktatScorer.score(reference: "die Ausschreibung", typed: "die Auschreibung", firstWordCaseFree: false)
        let data = try JSONEncoder().encode(result)
        let json = String(decoding: data, as: UTF8.self)
        #expect(!json.contains("\"cls\":\"typo\""))
        #expect(json.contains("\"typo\":true"))
        // This app reads it back as a typo.
        let back = try JSONDecoder().decode(DiktatResult.self, from: data)
        #expect(back == result)
        // An app without the class (its own decoder: cls only) reads a right word.
        struct OldToken: Decodable { var cls: String }
        struct OldResult: Decodable { var tokens: [OldToken] }
        let old = try JSONDecoder().decode(OldResult.self, from: data)
        #expect(old.tokens.map(\.cls) == ["right", "right"])
    }

    @Test func tokensWithoutATypoEncodeAsBefore() throws {
        // The synthesized shape the tokens had before the typo class.
        struct Before: Codable {
            var id: Int; var reference: String?; var typed: String?
            var trailing = ""; var leading = ""; var cls: String; var focusRaw: String? = nil
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let token = DiktatToken(id: 2, reference: "Mann", typed: "mann", trailing: ".", cls: .capital)
        let before = Before(id: 2, reference: "Mann", typed: "mann", trailing: ".", cls: "capital")
        #expect(try encoder.encode(token) == encoder.encode(before))
        let tagged = DiktatToken(id: 1, reference: "den", typed: "dem", cls: .ending, focusRaw: "dativ")
        #expect(try encoder.encode(tagged) == encoder.encode(Before(id: 1, reference: "den", typed: "dem", cls: "ending", focusRaw: "dativ")))
        let missing = DiktatToken(id: 0, reference: "Hund", typed: nil, cls: .word)
        let missingJSON = String(decoding: try JSONEncoder().encode(missing), as: UTF8.self)
        #expect(!missingJSON.contains("typed") && !missingJSON.contains("typo") && !missingJSON.contains("focusRaw"))
        // An unknown class (a newer app's) reads as a missed word instead of dropping the round.
        let newer = #"{"id":0,"reference":"Hund","trailing":"","leading":"","cls":"somethingNew"}"#
        #expect(try JSONDecoder().decode(DiktatToken.self, from: Data(newer.utf8)).cls == .word)
    }

    @Test func typosStayOutOfTheCoachsSlips() {
        let result = DiktatScorer.score(reference: "Wir warten am Bahnhof.", typed: "Wir warten am Bahnhov")
        #expect(result.tokens.map(\.cls) == [.right, .right, .right, .typo])
        var item = HoerenItem(id: 0, expected: "Wir warten am Bahnhof.", spoken: "Wir warten am Bahnhof.")
        item.diktat = result
        item.headword = "der Bahnhof"
        let notes = DiktatCoachNotes.notes([item])
        #expect(notes.slips.isEmpty && notes.vocab.isEmpty)
    }

    // MARK: Ink checked by hand

    @Test func selfCheckedInkMarksOnlyTheTappedWords() {
        let result = DiktatScorer.selfChecked(reference: "Ich warte am Bahnhof.", missed: [3])
        #expect(result.tokens.map(\.cls) == [.right, .right, .right, .word])
        #expect(result.tokens.last?.trailing == ".")
        #expect(result.tokens.last?.typed == nil)
        #expect(result.rightCount == 3 && result.referenceCount == 4)
        #expect(DiktatScorer.selfChecked(reference: "die Straße", missed: []).isPerfect)
    }

    // MARK: Voices

    @Test func voicesFollowTheMode() {
        var rng = DiktatSeededRandom(seed: 7)
        let installed = ["anna", "markus", "petra"]
        // One: the chosen voice; a missing one falls back to the app's.
        #expect(DiktatVoicePlan.voice(at: 3, mode: .one, chosen: ["markus"], installed: installed, previous: nil, rng: &rng) == "markus")
        #expect(DiktatVoicePlan.voice(at: 0, mode: .one, chosen: ["gone"], installed: installed, previous: nil, rng: &rng) == nil)
        #expect(DiktatVoicePlan.voice(at: 0, mode: .one, chosen: [], installed: installed, previous: nil, rng: &rng) == nil)
        // Alternate: the ticked ones in turn, a missing one skipped.
        let turns = (0..<4).map { DiktatVoicePlan.voice(at: $0, mode: .alternate, chosen: ["petra", "gone", "anna"],
                                                         installed: installed, previous: nil, rng: &rng) }
        #expect(turns == ["petra", "anna", "petra", "anna"])
        // Random: from the ticked, never the same twice running when there's a choice.
        var previous: String? = nil
        for i in 0..<20 {
            let v = DiktatVoicePlan.voice(at: i, mode: .random, chosen: ["anna", "markus"], installed: installed,
                                          previous: previous, rng: &rng)
            #expect(v == "anna" || v == "markus")
            #expect(v != previous)
            previous = v
        }
        // None ticked: every installed voice; none installed: the app's.
        #expect(DiktatVoicePlan.candidates(mode: .random, chosen: [], installed: installed) == installed)
        #expect(DiktatVoicePlan.voice(at: 0, mode: .alternate, chosen: ["x"], installed: [], previous: nil, rng: &rng) == nil)
    }

    @Test func voiceListsRoundTrip() {
        #expect(DiktatPrefs.voices(from: "") == [])
        #expect(DiktatPrefs.raw(voices: ["a", "b", "a", ""]) == "a|b")
        #expect(DiktatPrefs.voices(from: "com.apple.voice.premium.de-DE.Anna|b") == ["com.apple.voice.premium.de-DE.Anna", "b"])
    }

    @Test func theItemKeepsItsVoiceOnlyWhenOneWasChosen() throws {
        var item = HoerenItem(id: 0, expected: "die Straße", spoken: "die Straße")
        var json = String(decoding: try JSONEncoder().encode(item), as: UTF8.self)
        #expect(!json.contains("voice") && !json.contains("selfChecked") && !json.contains("secondInk"))
        item.voice = "com.apple.voice.premium.de-DE.Anna"
        item.selfChecked = true
        json = String(decoding: try JSONEncoder().encode(item), as: UTF8.self)
        #expect(json.contains("\"voice\""))
        #expect(try JSONDecoder().decode(HoerenItem.self, from: Data(json.utf8)) == item)
    }

    @Test func thePlayerHandsVoiceAndMusicToAVoiceThatTakesThem() {
        let voice = FakeOptionsVoice()
        let player = HoerenPlayer(speech: voice)
        player.play("Hallo")
        #expect(voice.plain == ["Hallo"] && voice.withOptions.isEmpty)
        player.voice = "anna"
        player.music = .pause
        player.play("Tschüss")
        #expect(voice.withOptions.count == 1)
        #expect(voice.withOptions.first?.voice == "anna" && voice.withOptions.first?.music == .pause)
        // A plain voice still plays the line in its own voice.
        let plain = FakeSpeechPlayer()
        let other = HoerenPlayer(speech: plain)
        other.voice = "anna"
        other.play("Hallo")
        #expect(plain.spoken.map(\.text) == ["Hallo"])
    }

    // MARK: The writing panel

    @Test func thePanelStaysInsideAndAboveItsMinimum() {
        let screen = (width: 1000.0, height: 800.0)
        let standard = DiktatPadFrame(raw: "")
        #expect(standard == .standard)
        let r = standard.rect(in: screen)
        #expect(r.x == 40 && r.y == 400 && r.width == 920)
        // Dragged far off the bottom right: it stops at the edge.
        let moved = standard.moved(dx: 5000, dy: 5000, in: screen).rect(in: screen)
        #expect(abs(moved.x + moved.width - 1000) < 0.001 && abs(moved.y + moved.height - 800) < 0.001)
        // Shrunk to nothing: the minimum.
        let small = standard.resized(dx: -5000, dy: -5000, in: screen).rect(in: screen)
        #expect(small.width == DiktatPadFrame.minimumWidth && small.height == DiktatPadFrame.minimumHeight)
        // Grown past the edge: up to it.
        let big = standard.resized(dx: 5000, dy: 5000, in: screen).rect(in: screen)
        #expect(abs(big.x + big.width - 1000) < 0.001 && abs(big.y + big.height - 800) < 0.001)
        // Stored and read back; garbage falls back to the standard place.
        let raw = standard.moved(dx: -100, dy: -200, in: screen).raw
        #expect(DiktatPadFrame(raw: raw).rect(in: screen).y == 200)
        #expect(DiktatPadFrame(raw: "1,2,nan") == .standard)
        // On a smaller screen (rotated), still inside.
        let turned = DiktatPadFrame(raw: raw).rect(in: (width: 700.0, height: 1000.0))
        #expect(turned.x >= 0 && turned.x + turned.width <= 700)
    }

    // MARK: The finish screen and the stats

    @Test func theFinishScreenCountsTheRound() {
        var a = HoerenItem(id: 0, expected: "die Ausschreibung", spoken: "die Ausschreibung")
        a.typed = "die Auschreibung"
        a.diktat = DiktatScorer.score(reference: a.expected, typed: a.typed, firstWordCaseFree: false)
        a.correct = a.diktat?.isPerfect ?? false
        var b = HoerenItem(id: 1, expected: "der Bahnhof", spoken: "der Bahnhof")
        b.typed = "den Bahnhof"
        b.diktat = DiktatScorer.score(reference: b.expected, typed: b.typed, firstWordCaseFree: false)
        b.replays = 2
        b.corrected = "der Bahnhof"
        var c = HoerenItem(id: 2, expected: "Ich warte hier.", spoken: "Ich warte hier.")
        c.diktat = DiktatScorer.selfChecked(reference: c.expected, missed: [1])
        c.selfChecked = true
        c.secondInk = true
        let stats = DiktatRoundStats(items: [a, b, c], seconds: 125)
        #expect(stats.items == 3)
        #expect(stats.wordsWritten == 2 + 2 + 3)
        #expect(stats.words == 7 && stats.wordsHeard == 2 + 1 + 2)
        #expect(stats.rightFirstTry == 1)
        #expect(stats.typos == 1)
        #expect(stats.replays == 2)
        #expect(stats.secondTries == 2)
        #expect(stats.timeLabel == "2:05")
        #expect(DiktatRoundStats(items: [], seconds: 42).timeLabel == "42 s")
    }

    @Test func deckRoundsGetTheirOwnLine() {
        var item = HoerenItem(id: 0, expected: "die Straße", spoken: "die Straße")
        item.diktat = DiktatScorer.score(reference: "die Straße", typed: "die Strasse", firstWordCaseFree: false)
        var deck = HoerenRoundRecord(kind: .diktat)
        deck.sourceRaw = DiktatWordSource.sourceRaw(deck: UUID())
        deck.levelRaw = "A1"
        deck.askedCount = 1
        deck.setItems([item])
        let stats = HoerenStats(rounds: [deck])
        #expect(stats.deckWords == 2 && stats.deckRight == 1)
        #expect(stats.wordsByLevel.isEmpty)
        #expect(stats.diktatWords == 2)
        #expect(deck.summaryLine.hasPrefix("1 words"))
    }
}

/// A voice that takes Diktat's options.
@MainActor
final class FakeOptionsVoice: HoerenSpeaking {
    var plain: [String] = []
    var withOptions: [(text: String, voice: String?, music: HoerenMusic?)] = []

    func speak(_ text: String, slow: Bool, onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
        plain.append(text)
    }

    func speak(_ text: String, slow: Bool, voice: String?, music: HoerenMusic?,
               onWord: @escaping (NSRange) -> Void, onFinish: @escaping () -> Void) {
        withOptions.append((text, voice, music))
    }

    func stop() {}
}

/// A small seeded generator for the random voice test.
struct DiktatSeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
