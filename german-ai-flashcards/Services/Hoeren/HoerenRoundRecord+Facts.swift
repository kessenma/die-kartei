//
//  HoerenRoundRecord+Facts.swift
//  german-ai-flashcards
//
//  The Hören side of `HoerenRoundRecord` (Records/HoerenRecords.swift, which the sync engine
//  builds on its own and so can't name Hören types): the record read through `HoerenRoundFacts`,
//  and its items written as iOS's `HoerenRound.items` writes them. Android stores its rounds this
//  way; the stats, the Hör-Check and the round rows read them as they read iOS's `HoerenRound`.
//  Foundation only.
//

import Foundation

extension HoerenRoundRecord {
    /// A round of `kind`, as iOS's `HoerenRound(kind:)` starts one.
    init(kind: HoerenRoundKind, date: Date = Date(), roundKey: String = UUID().uuidString) {
        self.init(kindRaw: kind.rawValue, date: date, roundKey: roundKey)
    }

    /// Sets the items as iOS's `HoerenRound.items` setter does: a default `JSONEncoder`, carried as
    /// the parsed JSON the codec writes.
    mutating func setItems(_ items: [HoerenItem]) {
        itemsJSON = (try? JSONEncoder().encode(items)).flatMap { try? SyncJSON(data: $0) }
    }
}

extension HoerenRoundRecord: HoerenRoundFacts {
    var items: [HoerenItem] {
        guard let itemsJSON else { return [] }
        if let s = itemsJSON.stringValue, s.hasPrefix("base64:") {
            return Data(base64Encoded: String(s.dropFirst(7)))
                .flatMap { try? JSONDecoder().decode([HoerenItem].self, from: $0) } ?? []
        }
        return (try? JSONDecoder().decode([HoerenItem].self, from: itemsJSON.canonicalData)) ?? []
    }
}
