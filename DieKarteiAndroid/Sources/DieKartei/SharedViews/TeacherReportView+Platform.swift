// Android's side of the shared teacher report (iOS's TeacherReportView.swift, linked): the report
// gathered from this phone's records (`ClassNotesLibrary.report`), shared as text or as a PDF
// drawn with Android's PdfDocument (`TeacherReportPrint`).

@testable import DieKarteiCore
import GermanVoice
import SwiftUI

/// The course a report is about (iOS: `ClassCourse`).
typealias TeacherReportCourse = ClassCourseRecord

extension TeacherReportView {
    func buildReport() -> String {
        ClassNotesLibrary.shared.report(courseID: course.id)
    }

    @ViewBuilder
    var shareRows: some View {
        Button {
            _ = TeacherReportPrint.share(text, title: "Bericht \(course.courseName)")
        } label: {
            Label("Share as PDF", decorativeSystemImage: "doc.richtext")
        }
        ShareLink(item: text) {
            Label("Share as text", decorativeSystemImage: "square.and.arrow.up")
        }
    }
}
