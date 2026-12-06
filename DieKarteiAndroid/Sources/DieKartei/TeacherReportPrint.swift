import Foundation
import GermanVoice
@testable import DieKarteiCore

/// The teacher report as a plain A4 PDF on Android (iOS draws it with Core Text,
/// `TeacherReportPDF`): Helvetica-sized sans text, 56-point margins, the text wrapped at word
/// boundaries and continued on as many pages as it needs.
@MainActor
enum TeacherReportPrint {
    static let pageWidth = 595.0
    static let pageHeight = 842.0
    static let margin = 56.0
    static let size = 11.5
    static let lineHeight = 15.0

    static func pdf(_ text: String) -> Data? {
        let pdf = SheetPDF(width: pageWidth, height: pageHeight)
        let width = pageWidth - 2 * margin
        var lines: [String] = []
        for paragraph in text.components(separatedBy: "\n") {
            lines.append(contentsOf: wrap(paragraph, width: width) { pdf.measure($0, size: size) })
        }
        let perPage = max(1, Int((pageHeight - 2 * margin) / lineHeight))
        var index = 0
        repeat {
            pdf.beginPage()
            var y = margin + size
            for line in lines[index..<min(lines.count, index + perPage)] {
                pdf.text(line, x: margin, y: y, size: size, red: 0, green: 0, blue: 0)
                y += lineHeight
            }
            index += perPage
        } while index < lines.count
        return pdf.finish()
    }

    /// One paragraph as lines no wider than `width`, broken between words (a word wider than a
    /// line gets a line of its own). An empty paragraph stays an empty line.
    static func wrap(_ paragraph: String, width: Double, measure: (String) -> Double) -> [String] {
        let words = paragraph.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        var lines: [String] = []
        var current = ""
        for word in words {
            let candidate = current.isEmpty ? word : current + " " + word
            if current.isEmpty || measure(candidate) <= width {
                current = candidate
            } else {
                lines.append(current)
                current = word
            }
        }
        lines.append(current)
        return lines
    }

    /// The PDF through the share sheet. False when it couldn't be made.
    static func share(_ text: String, title: String) -> Bool {
        guard let data = pdf(text) else { return false }
        let name = "\(DeckTransferFormat.fileStem(title, fallback: "bericht")).pdf"
        return DeckFiles.shared.shareFile(data, fileName: name, title: title, mimeType: "application/pdf")
    }
}
