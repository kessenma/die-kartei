import Foundation
import Testing
@testable import DieKarteiCore

/// The Hören room's value types (`HoerenItem`, `ZahlenConfig`), shared since Zahlen-Diktat's
/// drill view is shared: an item keeps its fields through JSON (how `HoerenRound` stores them),
/// first pass means right with no replay, and a round's config carries its items.
@MainActor
@Suite struct HoerenItemTests {
    @Test func itemRoundTripsAndReadsItsFields() throws {
        var item = HoerenItem(id: 3, expected: "24", spoken: "vierundzwanzig")
        item.typed = "42"
        item.numberKindRaw = HoerenNumberKind.small.rawValue
        item.numberValue = .integer(24)
        item.typedValue = .integer(42)
        item.confusionRaw = HoerenConfusion.tensUnitsSwap.rawValue
        let back = try JSONDecoder().decode(HoerenItem.self, from: JSONEncoder().encode(item))
        #expect(back == item)
        #expect(back.numberKind == .small)
        #expect(back.confusion == .tensUnitsSwap)
        #expect(!back.firstPass)
    }

    @Test func firstPassIsRightWithNoReplay() {
        var item = HoerenItem(id: 1, expected: "7", spoken: "sieben")
        item.correct = true
        #expect(item.firstPass)
        item.replays = 1
        #expect(!item.firstPass)
    }

    @Test func anItemWithoutTheOptionalFieldsDecodes() throws {
        let json = #"{"id":1,"expected":"7","spoken":"sieben","typed":"7","correct":true,"replays":0,"slow":false}"#
        let item = try JSONDecoder().decode(HoerenItem.self, from: Data(json.utf8))
        #expect(item.firstPass && item.numberKind == nil && item.diktat == nil)
    }

    @Test func configCarriesItsRound() {
        var rng = SystemRandomNumberGenerator()
        let items = HoerenNumberGenerator.round(kinds: [.small], level: .a1, mode: .bare, count: 5, rng: &rng)
        let config = ZahlenConfig(level: .a1, kinds: [.small], mode: .bare, playback: .singlePass, items: items)
        #expect(config.items.count == 5)
        #expect(config.items.allSatisfy { $0.kind == .small })
        #expect(config.id != ZahlenConfig(level: .a1, kinds: [.small], mode: .bare, playback: .singlePass, items: items).id)
        #expect(HoerenRoundKind.zahlen.germanLabel == "Zahlen-Diktat")
    }
}
