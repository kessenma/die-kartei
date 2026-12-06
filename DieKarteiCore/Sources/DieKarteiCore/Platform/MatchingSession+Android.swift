import Foundation

// A real file in the core, not a link to the app: the Android half of iOS's
// Models/MatchingSession+Platform.swift (a different name, since one module can't hold two files
// of the same name). iOS names a matching round's deck by its SwiftData id; the Android app keeps
// decks as `DeckRecord`s, named by their UUID.

typealias MatchingDeckID = UUID
