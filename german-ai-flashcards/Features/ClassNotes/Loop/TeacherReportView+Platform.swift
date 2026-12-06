//
//  TeacherReportView+Platform.swift
//  german-ai-flashcards
//
//  iOS's side of the shared `TeacherReportView`: the report gathered from SwiftData
//  (`TeacherReportBuilder`, the text itself is the core's `TeacherReport`), and its share rows: a
//  PDF drawn with Core Text, or the text.
//

import CoreText
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The course a report is about (Android: its course record).
typealias TeacherReportCourse = ClassCourse

@MainActor
enum TeacherReportBuilder {

    /// The last session before today: by the schedule, else the newest entry before today, else a week.
    static func since(for course: ClassCourse, now: Date = .now) -> Date {
        TeacherReport.since(weekdaysRaw: course.meetingWeekdaysRaw, entryDates: course.entries.map(\.date), now: now)
    }

    static func build(course: ClassCourse, context: ModelContext, now: Date = .now) -> String {
        let since = since(for: course, now: now)

        // Time practised.
        let days = ((try? context.fetch(FetchDescriptor<StudyDay>(predicate: #Predicate { $0.dayStart >= since }))) ?? [])
            .filter(\.hasActivity)
        let seconds = days.reduce(0) { $0 + $1.totalSeconds }

        // The course deck.
        let deckID = course.deckID
        let cards: [SavedCard] = deckID.flatMap { id in
            var d = FetchDescriptor<SavedDeck>(predicate: #Predicate { $0.id == id })
            d.fetchLimit = 1
            return (try? context.fetch(d))?.first?.cards
        } ?? []
        let learned = cards.filter { ($0.firstReviewedAt ?? .distantPast) >= since }.count
        let failing = TeacherReport.failingWords(cards.map {
            (article: $0.article, word: $0.germanWord, lapses: $0.lapses, lastCorrect: $0.lastReviewWasCorrect)
        })

        // Weak grammar with real examples from the coach's memory.
        let profile = (try? context.fetch(FetchDescriptor<LearnerProfile>()))?.first

        return TeacherReport.text(TeacherReportFacts(
            courseName: course.name,
            teacher: course.teacher,
            since: since,
            practisedSeconds: seconds,
            practisedDays: days.count,
            learnedWords: learned,
            failingWords: failing,
            weakGrammar: TeacherReport.weakGrammar(profile?.grammar ?? [:]),
            corrections: TeacherReport.corrections(course.entries, since: since),
            homework: TeacherReport.homework(course.entries, since: since),
            openQuestions: course.openQuestions.map(\.text)
        ))
    }
}

/// A plain A4 PDF of the report text, drawn with Core Text so it renders the same on iOS and Mac.
nonisolated enum TeacherReportPDF {
    static func data(_ text: String) -> Data? {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margin: CGFloat = 56
        let out = NSMutableData()
        var box = page
        guard let consumer = CGDataConsumer(data: out as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) else { return nil }
        let font = CTFontCreateWithName("Helvetica" as CFString, 11.5, nil)
        let attributed = NSAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
        ])
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)
        var start = 0
        let length = attributed.length
        repeat {
            ctx.beginPDFPage(nil)
            let path = CGPath(rect: page.insetBy(dx: margin, dy: margin), transform: nil)
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: start, length: 0), path, nil)
            CTFrameDraw(frame, ctx)
            let visible = CTFrameGetVisibleStringRange(frame)
            ctx.endPDFPage()
            guard visible.length > 0 else { break }
            start += visible.length
        } while start < length
        ctx.closePDF()
        return out as Data
    }
}

/// The report as a shareable PDF file.
struct TeacherReportDocument: Transferable {
    let text: String
    let fileName: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { doc in
            TeacherReportPDF.data(doc.text) ?? Data()
        }
        .suggestedFileName { $0.fileName }
    }
}

extension TeacherReportView {
    func buildReport() -> String {
        TeacherReportBuilder.build(course: course, context: modelContext)
    }

    @ViewBuilder
    var shareRows: some View {
        ShareLink(item: TeacherReportDocument(text: text, fileName: "Bericht \(course.name).pdf"),
                  preview: SharePreview("Bericht · \(course.name)")) {
            Label("Share as PDF", systemImage: "doc.richtext")
        }
        ShareLink(item: text) {
            Label("Share as text", systemImage: "square.and.arrow.up")
        }
    }
}
