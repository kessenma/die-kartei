import Testing
@testable import DieKarteiCore

/// The words iOS's story and batch notifications say, now shared with Android.
struct GenerationNoticeTextTests {
    @Test func storyReadyNamesTheStory() {
        let notice = GenerationNoticeText.storyReady(title: "  Der Hund  ")
        #expect(notice.id == "story-ready")
        #expect(notice.title == "Your story is ready")
        #expect(notice.body == "„Der Hund“ is ready to read.")
        #expect(GenerationNoticeText.storyReady(title: " ").body == "Your German story finished generating.")
    }

    @Test func batchFinishedCountsJobs() {
        #expect(GenerationNoticeText.batchFinished(done: 0, failed: 0) == nil)
        #expect(GenerationNoticeText.batchFinished(done: 1, failed: 0)?.body == "1 job finished. Everything is waiting in your Library.")
        let mixed = GenerationNoticeText.batchFinished(done: 2, failed: 1)
        #expect(mixed?.title == "Your batch queue finished with problems")
        #expect(mixed?.body == "2 jobs finished, 1 didn't. Open the queue to see details.")
    }
}
