import SwiftUI

// iOS's parts of the shared `MemoryCheckSheet`: the app's memory budget (`MemoryBudget`) against
// what the model needs, and Memory Saver. Android has its own file of this name.

extension MemoryCheckSheet {
    var headline: String {
        "\(model.rawValue) needs more memory than this \(ThisDevice.name) gives an app."
    }

    var neededFigure: MemoryCheckFigure {
        let mb = MemoryBudget.requiredMB(for: model)
        return MemoryCheckFigure(mb: mb, label: MemoryBudget.formattedGB(mb))
    }

    var availableFigure: MemoryCheckFigure {
        let mb = MemoryBudget.totalMB
        return MemoryCheckFigure(mb: mb, label: MemoryBudget.formattedGB(mb))
    }

    var consequences: [MemoryCheckPoint] {
        [
            MemoryCheckPoint(text: "Replies come slowly.", symbol: "tortoise"),
            MemoryCheckPoint(text: "Long answers stop early to stay within memory.", symbol: "scissors"),
            MemoryCheckPoint(text: "The app may close if memory runs out.", symbol: "xmark.circle"),
            MemoryCheckPoint(text: "Your decks and progress are saved either way.", symbol: "checkmark.shield"),
        ]
    }

    var footerText: String {
        "Memory Saver turns on by itself for this model, so answers end cleanly "
            + "instead of the app closing. You can change that under This device."
    }

    /// Remembered, so features built on this model stay reachable from here on rather than asking
    /// again on every screen.
    func rememberUseAnyway() {
        MemorySaver.allowsOversizedModels = true
    }
}
