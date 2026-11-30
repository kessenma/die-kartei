import SwiftUI

/// Icons spike (branch `icons-spike`, design/icons/): the Kartei's own drawn icons for the tab bar
/// and the Home tiles, as custom symbols named `dk.<sf-name>` in Assets.xcassets/KarteiIcons.
/// Off by default; launch with `-icons.custom 1` to see them. With it off, or for a name the set
/// doesn't cover, this is plain `Image(systemName:)`.
enum AppSymbol {
    static let defaultsKey = "icons.custom"

    /// SF names that have a drawn `dk.` twin (design/icons/tools/symbolsets.py writes them).
    static let drawn: Set<String> = [
        "house", "house.fill", "checklist", "checklist.checked",
        "brain.head.profile", "brain.head.profile.fill", "gearshape.2", "gearshape.2.fill",
        "rectangle.stack", "rectangle.stack.fill", "book.pages",
    ]

    static func image(_ sfName: String, custom: Bool) -> Image {
        custom && drawn.contains(sfName) ? Image("dk.\(sfName)") : Image(systemName: sfName)
    }
}
