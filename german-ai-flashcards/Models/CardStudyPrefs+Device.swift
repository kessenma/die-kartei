//
//  CardStudyPrefs+Device.swift
//  german-ai-flashcards
//
//  The device check behind the write-it setting, apart from CardStudyPrefs.swift so that file
//  stays Foundation-only and shared with Android (DieKarteiCore).
//

import Foundation

extension CardStudyPrefs {
    /// Whether this device can offer the write-it sheet at all: an iPad, for the Pencil.
    static var writeAfterMissAvailable: Bool { ThisDevice.kind == .iPad }
    /// Whether the Schreiben face can offer the Pencil pad: an iPad.
    static var writeFacePencilAvailable: Bool { ThisDevice.kind == .iPad }
}
