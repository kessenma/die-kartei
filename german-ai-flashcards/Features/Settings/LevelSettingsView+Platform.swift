//
//  LevelSettingsView+Platform.swift
//  german-ai-flashcards
//
//  Your Level's footers, which name iOS's rooms (stories, queued jobs, the Lernpyramide). The
//  Android app has its own file of this name; the screen (`LevelSettingsView.swift`) is shared.
//

import Foundation

extension LevelSettingsView {
    static var levelFooter: String {
        "Conversations, stories and queued jobs all start here. You can still pick a different level inside any of them — that applies to that one exercise and leaves this alone."
    }

    var checkFooter: String {
        let level = modelManager.germanLevel.rawValue
        guard let placement else {
            return "Not sure which one you are? The check asks about words, der/die/das, cases and a few structures, and estimates a level for you. It also drafts a blueprint on your Lernpyramide — picking a level here never does that."
        }
        if placement.declaredBeginner {
            return "You said you're starting from zero, so there's no blueprint. Take the check whenever that changes."
        }
        if modelManager.germanLevelIsDeclared && placement.estimatedLevel != modelManager.germanLevel {
            return "You set \(level) yourself, and your check estimated \(placement.estimatedLevel.rawValue). Yours is what the app uses. The check's blueprint on the Lernpyramide is unaffected either way — a level you pick here is never counted as built."
        }
        return modelManager.germanLevelIsDeclared
            ? "You set \(level) yourself. A level you pick here only sets how hard the German is — it's never counted as built on your Lernpyramide."
            : "\(level) came from your check on \(placement.takenAt.formatted(date: .abbreviated, time: .omitted)). Change it above any time; the check's blueprint stays as it is."
    }
}
