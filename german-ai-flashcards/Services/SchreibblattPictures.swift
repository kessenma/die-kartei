//
//  SchreibblattPictures.swift
//  german-ai-flashcards
//
//  Bilder on the Schreibblatt, the Apple half (iOS and Mac): which file is each word's picture
//  (`SchreibblattPictureLookup`, SwiftData, main actor), and the words' thumbnails as Core Graphics
//  images (`SchreibblattPictureSet`), decoded once off the main thread at a small size and cached,
//  so the tiled paper (whose `draw` runs off the main thread) and the PDF never decode a 1024 px
//  picture per tile. The pure rules are `SchreibblattPictureRules.swift`; docs/SCHREIBBLATT.md ▸ Bilder.
//
//  Read only: nothing here writes a card's picture (a goethe-srs card's least of all).
//

import CoreGraphics
import Foundation
import ImageIO
import SwiftData

// MARK: - Thumbnails

/// The words' pictures as thumbnails, keyed by `SchreibblattWord.id` (the card's id). A value the
/// tiled paper view can hold as a `let` and read off the main thread: `CGImage` is immutable.
nonisolated struct SchreibblattPictureSet: @unchecked Sendable, Equatable {
    let images: [UUID: CGImage]

    init(_ images: [UUID: CGImage]) {
        self.images = images
    }

    var isEmpty: Bool { images.isEmpty }

    func image(for id: UUID) -> CGImage? { images[id] }

    /// The picture of the word in `row` (`Row.word` indexes `words`).
    func image(for words: [SchreibblattWord], row: SchreibblattLayout.Row) -> CGImage? {
        words.indices.contains(row.word) ? images[words[row.word].id] : nil
    }

    /// Equal when they hold the same images (identity: a reload decodes new ones).
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.images.count == rhs.images.count
            && lhs.images.allSatisfy { key, image in rhs.images[key].map { $0 === image } ?? false }
    }

    /// Long edge of a thumbnail: the largest live picture (120 pt) at 2x, plus a little. A row's
    /// picture cell is 28 pt, so the paper is never short of pixels either.
    static let thumbnailPixels = 320

    /// Decode each file at `maxPixel` (ImageIO's thumbnail path: only that many pixels are ever
    /// decoded), through a cache. Call off the main thread.
    static func load(_ sources: [UUID: URL], maxPixel: Int = thumbnailPixels) -> SchreibblattPictureSet {
        var images: [UUID: CGImage] = [:]
        for (id, url) in sources {
            if let image = SchreibblattThumbnailCache.shared.image(at: url, maxPixel: maxPixel) {
                images[id] = image
            }
        }
        return SchreibblattPictureSet(images)
    }
}

/// Decoded thumbnails by file and size. Card and Bildermappe files get a new name on every
/// redraw, so a path never goes stale.
nonisolated final class SchreibblattThumbnailCache: @unchecked Sendable {
    static let shared = SchreibblattThumbnailCache()

    private let cache: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.countLimit = 120
        return cache
    }()

    func image(at url: URL, maxPixel: Int) -> CGImage? {
        let key = "\(url.path)#\(maxPixel)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}

// MARK: - Which file is a word's picture

@MainActor
enum SchreibblattPictureLookup {

    /// What a set of words has, for the setup screen.
    struct Summary: Equatable {
        var total = 0
        var withPicture = 0
        /// Cards with no picture anywhere that the app may draw one for, by deck: not a
        /// goethe-srs (Wortschatz) card, whose content the bundle owns and sync never carries.
        var makeable: [Group] = []
        /// Words with no picture that can't get a card picture (Wortschatz, or the card is gone).
        var unmakeable = 0

        struct Group: Equatable {
            var deckID: UUID
            var topic: String
            var cardIDs: [UUID]
        }

        var makeableCount: Int { makeable.reduce(0) { $0 + $1.cardIDs.count } }
    }

    /// Each word's picture file: the card's own picture first, else the newest Bildermappe picture
    /// of the word (`SchreibblattPictureSource.choose`). Words with none are left out. Only files
    /// that are really there count (a synced record may arrive before its file).
    static func sources(for words: [SchreibblattWord], in context: ModelContext) -> [UUID: URL] {
        let cards = cards(for: words, in: context)
        var found: [UUID: URL] = [:]
        for word in words {
            if let url = source(for: word, card: cards[word.id], in: context) { found[word.id] = url }
        }
        return found
    }

    static func summary(for words: [SchreibblattWord], in context: ModelContext) -> Summary {
        let cards = cards(for: words, in: context)
        var summary = Summary(total: words.count)
        var groups: [UUID: Summary.Group] = [:]
        var order: [UUID] = []
        for word in words {
            let card = cards[word.id]
            if source(for: word, card: card, in: context) != nil {
                summary.withPicture += 1
                continue
            }
            guard let card, let deck = card.deck, WordArtLibrary.canAdopt(into: card) else {
                summary.unmakeable += 1
                continue
            }
            if groups[deck.id] == nil {
                groups[deck.id] = .init(deckID: deck.id, topic: deck.topic, cardIDs: [])
                order.append(deck.id)
            }
            groups[deck.id]?.cardIDs.append(card.id)
        }
        summary.makeable = order.compactMap { groups[$0] }
        return summary
    }

    private static func cards(for words: [SchreibblattWord], in context: ModelContext) -> [UUID: SavedCard] {
        let ids = words.map(\.id)
        let found = (try? context.fetch(FetchDescriptor<SavedCard>(predicate: #Predicate { ids.contains($0.id) }))) ?? []
        return Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private static func source(for word: SchreibblattWord, card: SavedCard?, in context: ModelContext) -> URL? {
        let fm = FileManager.default
        var cardPicture: URL?
        if let card, let name = card.imageFileName, let deckID = card.deck?.id {
            let url = CardImageStore.url(fileName: name, deckID: deckID)
            if fm.fileExists(atPath: url.path) { cardPicture = url }
        }
        if cardPicture != nil { return cardPicture }
        let key = WordArtKey.make(card.map { $0.germanWord } ?? word.german)
        let artworks = WordArtLibrary.artworks(forKey: key, in: context)
            .filter { !$0.inProgress }
            .compactMap { art -> SchreibblattPictureSource.Artwork? in
                let url = WordArtStore.url(fileName: art.fileName, key: art.wordKey)
                return fm.fileExists(atPath: url.path) ? .init(createdAt: art.createdAt, url: url) : nil
            }
        return SchreibblattPictureSource.choose(cardPicture: nil, artworks: artworks)
    }
}
