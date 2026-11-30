import SwiftUI

// Android's half of the shared chat report (`ConversationSummaryView`, `ReviewDeckView`, linked):
// the deck builder on the phone's tutor and the Library's decks. iOS's file of the same name has
// its own `ReviewDeckDestination` (MLX, SwiftData).

/// "Build a flashcard deck from this chat": the shared `ReviewDeckView` on `TutorStore` and
/// `DeckLibrary`. Always open: „I saved“ and „I said“ need no tutor, and „AI picks“ says so when
/// there's none on the phone.
struct ReviewDeckDestination: View {
    let conversation: ChatReportFacts

    var isAvailable: Bool { true }

    var body: some View {
        let store = TutorStore.shared
        // Android chats run on the tutor chosen in Settings ▸ Model & Downloads.
        let model = store.available
        let tutor: (any TutorGenerating)? = model == nil ? nil : store
        ReviewDeckView(conversation: conversation, tutor: tutor, model: model, store: DeckLibrary.shared)
    }
}

extension View {
    /// The deck builder's source picker: a menu, since Material's four segments wrap „Said + AI“.
    func reviewSourcePickerStyle() -> some View {
        pickerStyle(.menu)
    }
}
