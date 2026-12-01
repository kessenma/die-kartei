// Your Level's footers on Android (iOS has its own file of this name, naming stories, queued jobs
// and the Lernpyramide, which Android doesn't have yet). The screen (LevelSettingsView.swift) is
// iOS's file.

import Foundation
@testable import DieKarteiCore

extension LevelSettingsView {
    static var levelFooter: String {
        "Conversations start at this level, and Flashcards, Wortschatz, Grammar, Spiele and Hören open at it (the Goethe lists stop at B1). A level picked inside one of them leaves this alone."
    }

    var checkFooter: String {
        let level = modelManager.germanLevel.rawValue
        guard let placement else {
            return "Not sure which one you are? The check asks about words, der/die/das, cases and a few structures, and estimates a level for you."
        }
        if placement.declaredBeginner {
            return "You said you're starting from zero. Take the check whenever that changes."
        }
        if modelManager.germanLevelIsDeclared && placement.estimatedLevel != modelManager.germanLevel {
            return "You set \(level) yourself, and your check estimated \(placement.estimatedLevel.rawValue). Yours is what the app uses."
        }
        return modelManager.germanLevelIsDeclared
            ? "You set \(level) yourself."
            : "\(level) came from your check on \(placement.takenAt.formatted(date: .abbreviated, time: .omitted)). Change it above any time."
    }
}
