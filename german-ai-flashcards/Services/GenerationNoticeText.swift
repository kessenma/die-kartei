//
//  GenerationNoticeText.swift
//  german-ai-flashcards
//
//  What the „story ready“, „story stopped“ and „batch queue finished“ notifications say. Moved out
//  of LocalNotificationService.swift (UserNotifications) unchanged, so Android posts the same
//  words. Foundation only (DieKarteiCore).
//

import Foundation

struct GenerationNoticeText: Equatable {
    var id: String
    var title: String
    var body: String

    /// `pictureProblem` is set when the story's cloud pictures stopped on something only the
    /// learner can fix (credit, key, the Muse confirmation): the story is fine, its pictures aren't.
    static func storyReady(title: String, pictureProblem: String? = nil) -> GenerationNoticeText {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var body = name.isEmpty ? "Your German story finished generating." : "„\(name)“ is ready to read."
        if let pictureProblem { body += " Its pictures stopped: " + pictureProblem + " Open the story to fix it." }
        return GenerationNoticeText(id: "story-ready", title: "Your story is ready", body: body)
    }

    static let storyFailed = GenerationNoticeText(
        id: "story-failed",
        title: "Story generation stopped",
        body: "Something went wrong while writing your story. Open the app to try again."
    )

    /// One summary when a batch-queue run ends; nil when nothing finished.
    static func batchFinished(done: Int, failed: Int) -> GenerationNoticeText? {
        guard done + failed > 0 else { return nil }
        let title: String
        let body: String
        if failed == 0 {
            title = "Your batch queue is finished"
            body = done == 1
                ? "1 job finished. Everything is waiting in your Library."
                : "\(done) jobs finished. Everything is waiting in your Library."
        } else {
            title = "Your batch queue finished with problems"
            body = "\(done) job\(done == 1 ? "" : "s") finished, \(failed) didn't. Open the queue to see details."
        }
        return GenerationNoticeText(id: "batch-queue-finished", title: title, body: body)
    }
}
