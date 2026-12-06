//
//  SchreibblattSheetDetails+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of the sheet details (SchreibblattSheetDetails.swift, shared with Android): what
//  the footer says about writing on the sheet.
//

import Foundation

extension SchreibblattSheetDetails {
    static func shareFooter(canExport: Bool, isSingle: Bool) -> String {
        if !canExport {
            return isSingle
                ? "A one-table-at-a-time sheet is written on the iPad with the Apple Pencil; it is not printed or shared."
                : "An endless sheet is written on the iPad with the Apple Pencil; it is not printed or shared."
        }
        return ThisDevice.kind == .mac
            ? "Writing on the sheet needs an iPad and an Apple Pencil. Share it as a PDF and write on paper."
            : "Share it as a PDF to print, or open this sheet on your iPad to write on it with the Apple Pencil."
    }
}
