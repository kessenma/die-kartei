import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore
@testable import KarteiStore

/// Saved chats on Android (iOS's chats list): every chat is stored as it runs, as the
/// `ChatConversationRecord` and `ChatMessageRecord`s iOS's chats sync as, and can be reopened.
@MainActor
@Observable
final class ChatHistory {
    static let shared = ChatHistory()

    /// Newest activity first.
    private(set) var chats: [ChatConversationRecord] = []
    /// The Library rows' facts by chat: all of them when the list shows (`reloadRows`), and a
    /// chat's own row again each time it saves, so a visit just closed shows its time at once.
    private(set) var rows: [UUID: ConversationRowFacts] = [:]
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    /// A new chat's record (what iOS's `ChatConversation(config:)` stores), saved right away as
    /// iOS saves it before the first message.
    /// `title` names a chat iOS names itself (the weekly recap's „Wochenrückblick“).
    func start(_ config: ConversationConfig, title: String? = nil) -> (chat: MemoryChatRecord, base: ChatConversationRecord) {
        var base = ChatConversationRecord(setup: ChatSetup(config: config))
        if let title { base.title = title }
        let chat = MemoryChatRecord(id: base.id, inputMode: config.inputMode)
        save(chat, base: base)
        return (chat, base)
    }

    /// A saved chat with its messages, ready to run again.
    func open(_ record: ChatConversationRecord) -> MemoryChatRecord {
        MemoryChatRecord(record: records?.chat(record.id) ?? record, messages: records?.messages(of: record.id) ?? [])
    }

    /// The session saves after every change; only what changed is written.
    func save(_ chat: MemoryChatRecord, base: ChatConversationRecord) {
        guard let records else { return }
        do {
            if try records.saveChat(chat, base: base) {
                reload()
                if let saved = chats.first(where: { $0.id == chat.id }) { rows[chat.id] = rowFacts(saved) }
            }
        } catch {
            logger.error("ChatHistory: could not save: \(error)")
        }
    }

    func delete(_ id: UUID) {
        guard let records else { return }
        do {
            try records.deleteChat(id)
        } catch {
            logger.error("ChatHistory: could not delete: \(error)")
        }
        rows[id] = nil
        reload()
    }

    func reload() {
        chats = records?.chats() ?? []
    }

    /// The chats and every row's facts, for the Library list as it shows.
    func reloadRows() {
        reload()
        rows = Dictionary(chats.map { ($0.id, rowFacts($0)) }, uniquingKeysWith: { a, _ in a })
    }

    /// A saved chat as its report and the deck builder read it (iOS reads the `ChatConversation`).
    func reportFacts(_ id: UUID) -> ChatReportFacts? {
        guard let records, let chat = records.chat(id) else { return nil }
        return ChatReportFacts(record: chat, messages: records.messages(of: id))
    }

    /// A chat's Library row (shared `ConversationRowFacts`). Without a report the hint and
    /// translation counts come from its messages, as on iOS.
    func rowFacts(_ chat: ChatConversationRecord) -> ConversationRowFacts {
        chat.rowFacts(messages: chat.summary == nil ? (records?.messages(of: chat.id) ?? []) : [])
    }
}
