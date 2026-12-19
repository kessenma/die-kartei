//
//  MeinsStore.swift
//  german-ai-flashcards
//
//  Reads what Meins and Heute's Zuletzt show from the store: how many of each kind there are,
//  and the newest few of each as feed items. The pure parts (which kinds show, the order, pins)
//  are in NavigationModel.swift; this is the SwiftData side.
//

import Foundation
import SwiftData

// MARK: - Pins

/// Writes Meins' pins and the dates sync merges by (`MeinsPins.Meta`). Every pin change goes
/// through here so the two keys never disagree.
@MainActor
enum MeinsPinsStore {
    private static var defaults: UserDefaults { .standard }

    static var keys: [String] { MeinsPins.decode(defaults.string(forKey: MeinsPins.defaultsKey) ?? "") }

    static var meta: MeinsPins.Meta? { MeinsPins.Meta.decode(defaults.data(forKey: MeinsPins.metaKey)) }

    /// Pins or unpins `key`, now.
    static func toggle(_ key: String, now: Date = .now) {
        set(MeinsPins.toggled(keys, key), now: now)
    }

    /// A new pin list chosen on this device (the debug pin too).
    static func set(_ newKeys: [String], now: Date = .now) {
        let meta = MeinsPins.meta(after: newKeys, previous: meta, now: now)
        defaults.set(MeinsPins.encode(newKeys), forKey: MeinsPins.defaultsKey)
        defaults.set(meta.encoded, forKey: MeinsPins.metaKey)
    }

    /// A merged copy from iCloud: the list as `MeinsPins.resolve` orders it, dates kept.
    static func applySynced(order: [String], pinnedAt: [String: Double], setAt: Double) {
        let resolved = MeinsPins.resolve(order: order, pinnedAt: pinnedAt)
        let kept = pinnedAt.filter { resolved.contains($0.key) }
        defaults.set(MeinsPins.encode(resolved), forKey: MeinsPins.defaultsKey)
        defaults.set(MeinsPins.Meta(setAt: setAt, pinnedAt: kept).encoded, forKey: MeinsPins.metaKey)
    }
}

@MainActor
enum MeinsStore {
    /// How many of each kind the learner has.
    static func counts(in context: ModelContext) -> [MeinsKind: Int] {
        func count<T: PersistentModel>(_ type: T.Type) -> Int {
            (try? context.fetchCount(FetchDescriptor<T>())) ?? 0
        }
        let papers = (try? context.fetch(FetchDescriptor<StudyPaper>())) ?? []
        let decks = (try? context.fetch(FetchDescriptor<SavedDeck>())) ?? []
        return [
            .decks: decks.filter(\.isBrowsableContent).count,
            .gespraeche: count(ChatConversation.self),
            .phrasen: count(LearnedPhrase.self),
            .geschichten: count(StudyStory.self),
            .lieder: count(Song.self),
            .texte: papers.count,
            .tagebuch: count(JournalEntry.self),
            .schreibblaetter: count(SchreibblattSheet.self),
            .bildermappe: count(WordArtwork.self),
            .handouts: count(ClassMaterial.self),
            .stellenanzeigen: count(JobPosting.self),
        ]
    }

    /// The newest `perKind` items of every kind a learner opens again (phrases and drawings are
    /// too small to be a feed item), newest first overall.
    static func feed(in context: ModelContext, perKind: Int = 6) -> [MeinsFeedItem] {
        func newest<T: PersistentModel>(_ type: T.Type, by sort: SortDescriptor<T>) -> [T] {
            var descriptor = FetchDescriptor<T>(sortBy: [sort])
            descriptor.fetchLimit = perKind
            return (try? context.fetch(descriptor)) ?? []
        }
        var items: [MeinsFeedItem] = []
        let decks = ((try? context.fetch(FetchDescriptor<SavedDeck>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? [])
            .filter(\.isBrowsableContent)
        items += decks.prefix(perKind).map { deck in
            let studied = deck.quizResults.map(\.date).max()
            return item(.decks, deck.id, deck.topic, max(studied ?? deck.createdAt, deck.pausedAt ?? .distantPast))
        }
        items += newest(ChatConversation.self, by: SortDescriptor(\.updatedAt, order: .reverse))
            .map { item(.gespraeche, $0.id, $0.title, $0.updatedAt) }
        items += newest(StudyStory.self, by: SortDescriptor(\.createdAt, order: .reverse))
            .map { item(.geschichten, $0.id, $0.title, $0.createdAt) }
        items += newest(Song.self, by: SortDescriptor(\.updatedAt, order: .reverse))
            .map { item(.lieder, $0.id, $0.title, $0.updatedAt) }
        items += newest(StudyPaper.self, by: SortDescriptor(\.createdAt, order: .reverse))
            .map { item(.texte, $0.id, $0.title, $0.createdAt) }
        items += newest(JournalEntry.self, by: SortDescriptor(\.updatedAt, order: .reverse))
            .map { item(.tagebuch, $0.id, journalTitle($0), $0.updatedAt) }
        items += newest(SchreibblattSheet.self, by: SortDescriptor(\.updatedAt, order: .reverse))
            .map { item(.schreibblaetter, $0.id, $0.title.isEmpty ? "Schreibblatt" : $0.title, $0.updatedAt) }
        items += newest(ClassMaterial.self, by: SortDescriptor(\.createdAt, order: .reverse))
            .map { item(.handouts, $0.id, $0.title.isEmpty ? "Handout" : $0.title, $0.createdAt) }
        items += newest(JobPosting.self, by: SortDescriptor(\.updatedAt, order: .reverse))
            .map { item(.stellenanzeigen, $0.id, $0.title, $0.updatedAt) }
        return items.sorted { $0.date > $1.date }
    }

    static func object<T: PersistentModel>(_ type: T.Type, id: UUID, in context: ModelContext) -> T? {
        // Each model keeps its own `id: UUID`; a predicate can't name it generically, so match
        // the few kinds the feed opens.
        switch type {
        case is StudyStory.Type:
            return first(FetchDescriptor<StudyStory>(predicate: #Predicate { $0.id == id }), in: context) as? T
        case is Song.Type:
            return first(FetchDescriptor<Song>(predicate: #Predicate { $0.id == id }), in: context) as? T
        case is StudyPaper.Type:
            return first(FetchDescriptor<StudyPaper>(predicate: #Predicate { $0.id == id }), in: context) as? T
        case is JournalEntry.Type:
            return first(FetchDescriptor<JournalEntry>(predicate: #Predicate { $0.id == id }), in: context) as? T
        case is ClassMaterial.Type:
            return first(FetchDescriptor<ClassMaterial>(predicate: #Predicate { $0.id == id }), in: context) as? T
        case is JobPosting.Type:
            return first(FetchDescriptor<JobPosting>(predicate: #Predicate { $0.id == id }), in: context) as? T
        case is SavedDeck.Type:
            return first(FetchDescriptor<SavedDeck>(predicate: #Predicate { $0.id == id }), in: context) as? T
        case is SchreibblattSheet.Type:
            return first(FetchDescriptor<SchreibblattSheet>(predicate: #Predicate { $0.id == id }), in: context) as? T
        case is ChatConversation.Type:
            return first(FetchDescriptor<ChatConversation>(predicate: #Predicate { $0.id == id }), in: context) as? T
        default:
            return nil
        }
    }

    /// One saved thing as a feed row (title and date), or nil when it's gone: what a room's
    /// Weiter row shows for a resume point (docs/NAVIGATION.md ▸ Follow-ups).
    static func feedItem(for ref: MeinsItemRef, in context: ModelContext) -> MeinsFeedItem? {
        guard let id = UUID(uuidString: ref.id) else { return nil }
        switch ref.kind {
        case .geschichten:
            return object(StudyStory.self, id: id, in: context).map { item(.geschichten, $0.id, $0.title, $0.createdAt) }
        case .lieder:
            return object(Song.self, id: id, in: context).map { item(.lieder, $0.id, $0.title, $0.updatedAt) }
        case .texte:
            return object(StudyPaper.self, id: id, in: context).map { item(.texte, $0.id, $0.title, $0.createdAt) }
        case .tagebuch:
            return object(JournalEntry.self, id: id, in: context).map { item(.tagebuch, $0.id, journalTitle($0), $0.updatedAt) }
        case .schreibblaetter:
            return object(SchreibblattSheet.self, id: id, in: context)
                .map { item(.schreibblaetter, $0.id, $0.title.isEmpty ? "Schreibblatt" : $0.title, $0.updatedAt) }
        case .gespraeche:
            return object(ChatConversation.self, id: id, in: context).map { item(.gespraeche, $0.id, $0.title, $0.updatedAt) }
        case .handouts:
            return object(ClassMaterial.self, id: id, in: context).map { item(.handouts, $0.id, $0.title.isEmpty ? "Handout" : $0.title, $0.createdAt) }
        case .stellenanzeigen:
            return object(JobPosting.self, id: id, in: context).map { item(.stellenanzeigen, $0.id, $0.title, $0.updatedAt) }
        case .decks:
            return object(SavedDeck.self, id: id, in: context).map { item(.decks, $0.id, $0.topic, $0.createdAt) }
        case .phrasen, .bildermappe:
            return nil
        }
    }

    private static func first<T: PersistentModel>(_ descriptor: FetchDescriptor<T>, in context: ModelContext) -> T? {
        var descriptor = descriptor
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private static func item(_ kind: MeinsKind, _ id: UUID, _ title: String, _ date: Date) -> MeinsFeedItem {
        MeinsFeedItem(ref: MeinsItemRef(kind: kind, id: id.uuidString),
                      title: title.isEmpty ? kind.german : title, date: date)
    }

    private static func journalTitle(_ entry: JournalEntry) -> String {
        if !entry.title.isEmpty { return entry.title }
        let firstLine = entry.text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        if !firstLine.isEmpty { return String(firstLine.prefix(40)) }
        return entry.day.formatted(date: .abbreviated, time: .omitted)
    }
}
