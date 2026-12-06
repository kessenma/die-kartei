import SwiftUI
@testable import DieKarteiCore

// Android's half of the format picker (SchreibblattFormatPicker.swift, shared with iOS).

extension SchreibblattFormatPicker {
    /// Endlos and Einzeln are written on a tablet's screen with a stylus, which Android doesn't do
    /// yet: a phone prints its sheet, so it gets Hochformat and Querformat.
    static let offersScreenOnly = false

    /// The setup screen's note under the formats.
    static let setupFooter = "Long German phrases get the widest rows upright."
}
