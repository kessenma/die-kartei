import SwiftUI
@testable import DieKarteiCore

// Android's half of the sheet details (SchreibblattSheetDetails.swift, shared with iOS): a phone
// writes the sheet on paper.

extension SchreibblattSheetDetails {
    static func shareFooter(canExport: Bool, isSingle: Bool) -> String {
        "Share it as a PDF to print, and write the tables out on paper."
    }
}
