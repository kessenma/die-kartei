import SwiftUI
import SwiftData

/// Turn the coach's memory into a flashcard deck (Coach's Notes, Today, the pyramid's slip-up
/// row). The screen is the shared `DrillDeckForm` (DrillDeckForm.swift, also on Android); this
/// owner hands it the learner profile's words and slips and the SwiftData decks.
struct DrillDeckView: View {
    @Query private var profiles: [LearnerProfile]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        DrillDeckForm(
            vocab: profiles.first?.vocab ?? [],
            slips: profiles.first?.slips ?? [],
            store: SwiftDataReviewDeckStore(context: modelContext)
        )
    }
}
