@testable import DieKarteiCore
import SwiftUI

// Android's parts of the shared `MemoryCheckSheet` (iOS has its own file of this name). Android
// gives an app no fixed share of memory, so the sheet compares the phone's RAM with the RAM tier
// the tutor is sized for (`MLXModel.minimumRAMGB`, the rule of `TutorAdvice`). No Memory Saver
// here, so no line about answers stopping early.

@MainActor
extension MemoryCheckSheet {
    var headline: String {
        "\(model.rawValue) is made for phones with \(model.minimumRAMGB) GB of memory. "
            + "This \(ThisDevice.name) has \(DeviceCapability.ramGB) GB."
    }

    var neededFigure: MemoryCheckFigure { Self.figure(gb: model.minimumRAMGB) }

    var availableFigure: MemoryCheckFigure { Self.figure(gb: DeviceCapability.ramGB) }

    var consequences: [MemoryCheckPoint] {
        [
            MemoryCheckPoint(text: "Replies come slowly.", symbol: "tortoise"),
            MemoryCheckPoint(text: "The app may close if memory runs out.", symbol: "xmark.circle"),
            MemoryCheckPoint(text: "Your decks and progress are saved either way.", symbol: "checkmark.shield"),
        ]
    }

    var footerText: String {
        "After this, the app loads a tutor this size without asking again. "
            + "The smaller tutors stay in Model & Downloads."
    }

    /// Remembered under iOS's key: a tutor over the phone's tier then loads from anywhere
    /// (`TutorStore.ensureLoaded`), not only from this screen.
    func rememberUseAnyway() {
        TutorStore.shared.allowsOversizedModels = true
    }

    static func figure(gb: Int) -> MemoryCheckFigure {
        MemoryCheckFigure(mb: gb * 1024, label: "\(gb) GB")
    }
}
