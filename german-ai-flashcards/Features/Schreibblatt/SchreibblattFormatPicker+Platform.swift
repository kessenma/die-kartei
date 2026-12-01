//
//  SchreibblattFormatPicker+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of the format picker (SchreibblattFormatPicker.swift, shared with Android).
//

import Foundation

extension SchreibblattFormatPicker {
    /// Endlos and Einzeln, the sheets written on the iPad's screen, are offered on every Apple
    /// device (an iPhone's sheet opens on the iPad too).
    static let offersScreenOnly = true

    /// The setup screen's note under the formats.
    static let setupFooter = "Long German phrases get the widest rows upright, or in an endless list."
}
