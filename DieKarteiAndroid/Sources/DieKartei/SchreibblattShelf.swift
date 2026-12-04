import Foundation
import Observation
import SkipFuse
import GermanVoice
@testable import DieKarteiCore
@testable import KarteiStore

/// One writing sheet on Android: iOS's `SchreibblattSheet` fields (kept as a local-only
/// `SchreibblattSheetRecord`) on a reference type, so the shared screens (setup, checkpoint)
/// treat it as iOS treats its SwiftData model: set a field, then save. What the fields mean
/// (words, layout, parts) is the shared `SchreibblattSheetFacts`.
@MainActor
@Observable
final class SchreibblattSheet: Identifiable, Hashable, SchreibblattSheetFacts {
    /// Fixed for the sheet's life, so equality and hashing need no actor.
    let id: UUID
    var record: SchreibblattSheetRecord

    init(record: SchreibblattSheetRecord) {
        self.id = record.id
        self.record = record
    }

    /// iOS's `SchreibblattSheet.init`: the words and knobs frozen, the English column measured.
    convenience init(
        title: String,
        words: [SchreibblattWord],
        repetitions: Int,
        prefillEnglish: Bool,
        orientation: SchreibblattOrientation = .portrait,
        arrangement: SchreibblattArrangement = .pages,
        notebookLines: Bool = false,
        sourceDeckIDs: [UUID] = [],
        createdAt: Date = Date(),
        hideGerman: Bool = false
    ) {
        var record = SchreibblattSheetRecord(id: UUID(), createdAt: createdAt)
        record.hideGerman = hideGerman
        record.recallSeed = hideGerman ? SchreibblattRecall.newSeed() : 0
        record.title = title
        record.repetitions = repetitions
        record.prefillEnglish = prefillEnglish
        record.paperRaw = SchreibblattSheetCodes.paperRaw(for: orientation)
        record.arrangementRaw = arrangement.rawValue
        record.notebookLines = notebookLines
        // An Abruf sheet always prints its English.
        record.englishColumnWidth = Double(SchreibblattRenderer.englishColumnWidth(
            for: words, prefillEnglish: prefillEnglish || hideGerman))
        record.wordsData = try? JSONEncoder().encode(words)
        record.sourceDeckIDsData = try? JSONEncoder().encode(sourceDeckIDs)
        self.init(record: record)
    }

    nonisolated static func == (lhs: SchreibblattSheet, rhs: SchreibblattSheet) -> Bool { lhs.id == rhs.id }
    nonisolated func hash(into hasher: inout Hasher) { hasher.combine(id) }

    var createdAt: Date { record.createdAt }
    var updatedAt: Date { get { record.updatedAt } set { record.updatedAt = newValue } }
    var title: String { get { record.title } set { record.title = newValue } }
    var repetitions: Int { record.repetitions }
    var prefillEnglish: Bool { record.prefillEnglish }
    var notebookLines: Bool { get { record.notebookLines } set { record.notebookLines = newValue } }
    var hideGerman: Bool { record.hideGerman }
    var recallSeed: Int { record.recallSeed }
    var recallMarksData: Data? { get { record.recallMarksData } set { record.recallMarksData = newValue } }
    var englishColumnWidth: Double { record.englishColumnWidth }
    var wordsData: Data? { record.wordsData }
    var sourceDeckIDsData: Data? { record.sourceDeckIDsData }
    var strokeCount: Int { record.strokeCount }
    var finishedAt: Date? { get { record.finishedAt } set { record.finishedAt = newValue } }
    var loggedAt: Date? { get { record.loggedAt } set { record.loggedAt = newValue } }
    var seriesID: UUID? { get { record.seriesID } set { record.seriesID = newValue } }
    var partIndex: Int { get { record.partIndex } set { record.partIndex = newValue } }
    var partCount: Int { get { record.partCount } set { record.partCount = newValue } }
    var seriesTitle: String { get { record.seriesTitle } set { record.seriesTitle = newValue } }

    var format: SchreibblattFormat {
        get { record.format }
        set {
            record.paperRaw = SchreibblattSheetCodes.paperRaw(for: newValue.orientation)
            record.arrangementRaw = newValue.arrangement.rawValue
        }
    }

    /// The same words and knobs on a fresh page (iOS's `blankCopy`): byte for byte, so the copy
    /// lays out exactly as this one. Not saved; the caller does that.
    func blankCopy(format: SchreibblattFormat? = nil, now: Date = Date()) -> SchreibblattSheet {
        var copy = SchreibblattSheetRecord(id: UUID(), createdAt: now)
        copy.title = record.title
        copy.repetitions = record.repetitions
        copy.prefillEnglish = record.prefillEnglish
        copy.notebookLines = record.notebookLines
        copy.hideGerman = record.hideGerman
        // iOS's copy: an Abruf copy is the Lösung table in orders of its own.
        copy.recallSeed = record.hideGerman ? SchreibblattRecall.newSeed() : 0
        copy.englishColumnWidth = record.englishColumnWidth
        copy.wordsData = record.wordsData
        copy.sourceDeckIDsData = record.sourceDeckIDsData
        let sheet = SchreibblattSheet(record: copy)
        sheet.format = format ?? self.format
        return sheet
    }

    /// A new Abruf sheet of some of this one's words (iOS's `recallCopy`, the checkpoint's
    /// "nur diese N"). Not saved; the caller does that.
    func recallCopy(of words: [SchreibblattWord], now: Date = Date()) -> SchreibblattSheet {
        let sheet = SchreibblattSheet(title: SchreibblattRecall.retryTitle(title), words: words,
                                      repetitions: repetitions, prefillEnglish: prefillEnglish,
                                      notebookLines: notebookLines, sourceDeckIDs: sourceDeckIDs,
                                      createdAt: now, hideGerman: true)
        sheet.format = format
        return sheet
    }
}

/// The text measurements iOS takes with Core Text, taken with Android's own font (`SheetPDF`).
@MainActor
enum SchreibblattRenderer {
    /// How wide the English column wants to be for `words` (iOS's `englishColumnWidth`): the
    /// longest English as printed, through the shared `SchreibblattTextFit`.
    static func englishColumnWidth(for words: [SchreibblattWord], prefillEnglish: Bool,
                                   paper: SchreibblattLayout.Paper = .a4) -> CGFloat {
        let ruler = SheetPDF(width: Double(paper.size.width), height: Double(paper.size.height))
        let longest = words.map { CGFloat(ruler.measure($0.english, size: Double(paper.textSize))) }.max() ?? 0
        return SchreibblattTextFit.englishColumnWidth(longestEnglish: longest, prefillEnglish: prefillEnglish,
                                                      paper: paper)
    }
}

/// `SchreibblattPrint` drawing into a `SheetPDF` page.
final class SheetPDFCanvas: SchreibblattPageCanvas {
    let pdf: SheetPDF

    init(_ pdf: SheetPDF) { self.pdf = pdf }

    static func rgb(_ c: SchreibblattRGB) -> (Int, Int, Int) {
        func byte(_ v: Double) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return (byte(c.red), byte(c.green), byte(c.blue))
    }

    func fill(_ rect: CGRect, colour: SchreibblattRGB) {
        let c = Self.rgb(colour)
        pdf.fill(x: Double(rect.minX), y: Double(rect.minY), width: Double(rect.width), height: Double(rect.height),
                 red: c.0, green: c.1, blue: c.2)
    }

    func strokeLine(from: CGPoint, to: CGPoint, width: CGFloat, colour: SchreibblattRGB) {
        let c = Self.rgb(colour)
        pdf.line(x1: Double(from.x), y1: Double(from.y), x2: Double(to.x), y2: Double(to.y), lineWidth: Double(width),
                 red: c.0, green: c.1, blue: c.2)
    }

    func strokeRect(_ rect: CGRect, width: CGFloat, colour: SchreibblattRGB) {
        let c = Self.rgb(colour)
        pdf.box(x: Double(rect.minX), y: Double(rect.minY), width: Double(rect.width), height: Double(rect.height),
                lineWidth: Double(width), red: c.0, green: c.1, blue: c.2)
    }

    func text(_ string: String, at baseline: CGPoint, size: CGFloat, colour: SchreibblattRGB) {
        let c = Self.rgb(colour)
        pdf.text(string, x: Double(baseline.x), y: Double(baseline.y), size: Double(size), red: c.0, green: c.1, blue: c.2)
    }

    func measure(_ string: String, size: CGFloat) -> CGFloat {
        CGFloat(pdf.measure(string, size: Double(size)))
    }
}

/// The learner's writing sheets on this phone, kept as iOS keeps them: on this device only
/// (`SchreibblattSheetRecord`, local-only). Also the store reads the shared Schreibblatt screens
/// need (every card for Wörter wählen, a deck's name, the writing numbers) and the PDF.
@MainActor
@Observable
final class SchreibblattShelf {
    static let shared = SchreibblattShelf()

    /// Every sheet, last saved first (iOS's hub order).
    private(set) var sheets: [SchreibblattSheet] = []
    @ObservationIgnored private let records: RecordStore?

    init(records: RecordStore? = AppDatabase.records) {
        self.records = records
        reload()
    }

    /// Reads the store again, keeping each sheet's object so a screen holding one sees it change.
    func reload() {
        let known = Dictionary(sheets.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        sheets = (records?.records(SchreibblattSheetRecord.self) ?? [])
            .sorted { $0.updatedAt > $1.updatedAt }
            .map { record in
                if let sheet = known[record.id] {
                    if sheet.record != record { sheet.record = record }
                    return sheet
                }
                return SchreibblattSheet(record: record)
            }
    }

    func sheet(_ id: UUID) -> SchreibblattSheet? { sheets.first { $0.id == id } }

    /// Sheets just made (the setup screen), saved together.
    func insert(_ made: [SchreibblattSheet]) {
        do {
            try records?.put(made.map(\.record))
        } catch {
            logger.error("Schreibblatt: sheets not saved: \(error)")
        }
        reload()
    }

    /// One sheet as it is now.
    func save(_ sheet: SchreibblattSheet) {
        do {
            try records?.put(sheet.record)
        } catch {
            logger.error("Schreibblatt: sheet not saved: \(error)")
        }
        reload()
    }

    func delete(_ gone: [SchreibblattSheet]) {
        do {
            try records?.transaction {
                for sheet in gone { try records?.delete(sheet.record) }
            }
        } catch {
            logger.error("Schreibblatt: sheets not deleted: \(error)")
        }
        reload()
    }

    /// Every part of this sheet's set, in order; just this sheet when it is on its own.
    func parts(of sheet: SchreibblattSheet) -> [SchreibblattSheet] {
        guard let series = sheet.seriesID else { return [sheet] }
        return sheets.filter { $0.seriesID == series }.sorted { $0.partIndex < $1.partIndex }
    }

    /// Fertig, or open again (iOS's `setFinished`): the day's log hears of a sheet once, at its
    /// first Fertig.
    func setFinished(_ sheet: SchreibblattSheet, _ finished: Bool, now: Date = Date()) {
        sheet.finishedAt = finished ? now : nil
        sheet.updatedAt = now
        if finished, sheet.loggedAt == nil, !sheet.writtenWords.isEmpty {
            sheet.loggedAt = now
            StudyLog.shared.record(.sheetWords(sheet.writtenWords.count))
        }
        save(sheet)
    }

    // MARK: The decks behind the words

    /// Every card on the phone, every deck's (iOS reads every `SavedDeck`).
    var allDecks: [DeckRecord] { records?.records(DeckRecord.self) ?? [] }

    func deckTitle(_ id: UUID) -> String? { records?.record(DeckRecord.self, id: id)?.topic }

    /// Which of these ids still have a card.
    func existingCardIDs(_ ids: [UUID]) -> Set<UUID> {
        Set(ids.filter { records?.record(CardRecord.self, id: $0) != nil })
    }

    /// What Wörter wählen reads once: every card with its review facts, the games' stats, and
    /// how many finished sheets each word was on.
    func wordFacts() -> SchreibblattWortwahlView.Facts {
        var cards: [SchreibblattPractice.CardFacts] = []
        for deck in allDecks {
            for card in records?.records(CardRecord.self, parent: deck.id) ?? [] {
                cards.append(SchreibblattPractice.CardFacts(
                    id: card.id,
                    german: card.germanWord.withArticle(card.article),
                    english: card.englishTranslation,
                    deckID: deck.id,
                    deckTitle: deck.topic,
                    deckCreatedAt: deck.createdAt,
                    sortOrder: card.sortOrder,
                    lapses: card.lapses,
                    repetitions: card.repetitions,
                    interval: card.interval,
                    lastReviewWasCorrect: card.lastReviewWasCorrect,
                    lastReviewedAt: card.lastReviewedAt,
                    nextReviewDate: card.nextReviewDate))
            }
        }
        let articles = (records?.records(ArticleWordStatRecord.self) ?? []).map {
            SchreibblattPractice.StatFacts(key: SchreibblattPractice.joinKey($0.key), timesMissed: $0.timesMissed,
                                           lastMissedAt: $0.lastMissedAt, isTricky: $0.isTricky)
        }
        let pairs = (records?.records(MatchingPairStatRecord.self) ?? []).map {
            SchreibblattPractice.StatFacts(key: SchreibblattPractice.joinKey($0.german), timesMissed: $0.timesMissed,
                                           lastMissedAt: $0.lastMissedAt, isTricky: $0.isTricky)
        }
        let recalls = SchreibblattRecall.missStats(sheets: sheets.filter { $0.recallMarksData != nil }
            .map { (words: $0.words, marks: $0.recallMarks, at: $0.updatedAt) })
        return SchreibblattWortwahlView.Facts(cards: cards, articleStats: articles, pairStats: pairs,
                                              writtenCounts: SchreibblattSheetCodes.writtenCounts(sheets),
                                              recallStats: recalls)
    }

    /// The writing numbers (iOS's `SchreibblattStats.load`): this phone's logged sheets and the
    /// study log's days.
    func stats(now: Date = Date()) -> SchreibblattStats {
        SchreibblattStats(
            sheets: sheets.compactMap { sheet in
                sheet.loggedAt.map { logged in
                    SchreibblattStats.Sheet(loggedAt: logged,
                                            words: sheet.writtenWords.map { .init(id: $0.id, german: $0.german) },
                                            repetitions: sheet.repetitions, strokes: sheet.strokeCount)
                }
            },
            days: StudyLog.shared.days.compactMap { day in
                let words = day["sheetWordsWritten"]
                guard words > 0, let start = SyncDayKey.dayStart(for: day.day) else { return nil }
                return SchreibblattStats.Day(start: start, words: words)
            },
            now: now)
    }

    /// The rest of the decks the words came from, beyond `base` (iOS's `moreCards`); decks that
    /// only hold words for a review box are left out.
    func moreCards(parts: [SchreibblattSheet], base: [UUID]) -> SchreibblattParts.MoreCards? {
        var seen = Set<UUID>()
        let deckIDs = parts.flatMap(\.sourceDeckIDs).filter { seen.insert($0).inserted }
        guard !base.isEmpty, !deckIDs.isEmpty else { return nil }
        let decks = deckIDs.compactMap { records?.record(DeckRecord.self, id: $0) }
            .filter { DeckKind(generatorRaw: $0.generatorRaw).isBrowsableContent }
            .map { deck in
                SchreibblattParts.DeckCards(
                    title: deck.topic,
                    cards: (records?.records(CardRecord.self, parent: deck.id) ?? [])
                        .sorted { $0.sortOrder < $1.sortOrder }
                        .map { .init(id: $0.id, german: $0.germanWord.withArticle($0.article),
                                     english: $0.englishTranslation, deckTitle: deck.topic) })
            }
        return SchreibblattParts.moreCards(base: base, decks: decks)
    }

    // MARK: Practice

    /// These cards, and only these, in the order given, for the card player (iOS's
    /// `DeckStore.practiceSession`): flip-and-mark by default, no pause, and the result split
    /// per deck as iOS's deck mix does (`DeckMixCredit`). Nil when no card is left.
    func practiceDeck(cardIDs: [UUID], topic: String, label: String, sessionID: UUID) -> CardPlayerDeck? {
        var seen = Set<UUID>()
        let cards = cardIDs.filter { seen.insert($0).inserted }.compactMap { records?.record(CardRecord.self, id: $0) }
        guard !cards.isEmpty else { return nil }
        let library = DeckLibrary.shared
        return CardPlayerDeck(
            deckID: sessionID, topic: topic, cards: cards, leitnerSession: 0, subDeckLabel: label,
            applyAnki: { library.rate($0, $1) },
            applyLeitner: { library.leitner($0, correct: $1) },
            noteAnswer: { library.note($0, knewIt: $1) },
            saveSession: { [weak self] session, played, seconds, style in
                self?.credit(session, cards: played, seconds: seconds, style: style)
            })
    }

    /// Each content deck gets a result for its share of the session.
    func credit(_ session: DeckSession, cards: [CardRecord], seconds: Int, style: FlashcardStyle) {
        let content: [UUID: DeckRecord] = Dictionary(
            Set(cards.compactMap(\.deck)).compactMap { records?.record(DeckRecord.self, id: $0) }
                .filter { DeckKind(generatorRaw: $0.generatorRaw).isBrowsableContent }
                .map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first })
        let missed = session.isSRS ? session.lapses : Set(session.results.filter { !$0.value }.map(\.key))
        let shares = DeckMixCredit.shares(
            studied: Set(session.order), missed: missed, knew: session.results, isSRS: session.isSRS,
            cardIDs: cards.map(\.id),
            deckOf: { index in cards[index].deck.flatMap { content[$0] == nil ? nil : $0 } },
            positions: { id in
                let ordered = (self.records?.records(CardRecord.self, parent: id) ?? []).sorted { $0.sortOrder < $1.sortOrder }
                return Dictionary(ordered.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
            })
        let total = shares.reduce(0) { $0 + $1.total }
        for share in shares where share.total > 0 {
            DeckLibrary.shared.saveResult(.cardSession(
                deck: share.deckID, correct: share.correct, total: share.total, missed: share.missedPositions,
                seconds: DeckMixCredit.seconds(seconds, share: share.total, of: total), mode: style,
                ankiRatings: nil, subDeckLabel: DeckMixCredit.label(share: share.total, of: total)))
        }
    }

    // MARK: The PDF

    /// The sheet as PDF bytes, one page per page of its layout (iOS's `SchreibblattPDF.data`),
    /// drawn by the shared `SchreibblattPrint`. No ink: a phone's sheet is written on paper.
    func pdf(_ sheet: SchreibblattSheet, lines: Bool) -> Data? {
        let layout = sheet.layout
        guard layout.pageCount > 0 else { return nil }
        let pdf = SheetPDF(width: Double(layout.paper.size.width), height: Double(layout.paper.size.height))
        let canvas = SheetPDFCanvas(pdf)
        for page in 0..<layout.pageCount {
            pdf.beginPage()
            SchreibblattPrint.draw(layout, page: page, on: canvas, title: sheet.title, lines: lines)
            pdf.endPage()
        }
        return pdf.finish()
    }

    /// The PDF through the share sheet. False when it couldn't be made.
    func share(_ sheet: SchreibblattSheet, lines: Bool) -> Bool {
        guard let data = pdf(sheet, lines: lines) else { return false }
        let name = "\(DeckTransferFormat.fileStem(sheet.title, fallback: "schreibblatt")).pdf"
        return DeckFiles.shared.shareFile(data, fileName: name, title: sheet.title, mimeType: "application/pdf")
    }
}
