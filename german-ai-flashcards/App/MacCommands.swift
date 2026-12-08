#if os(macOS)
import SwiftUI

/// The Mac menu bar: Go (⌘1–⌘0 to the sidebar's places), the navigation choices under View,
/// Import Deck… in File (it takes New Window's place: the app is one window), Schreibhilfe… in
/// Edit, and the docs, What's New, the Schreibhilfe guide and Send Feedback under Help.
struct MacCommands: Commands {
    var navigator: MacNavigator

    @AppStorage(MacNavigationStyle.defaultsKey) private var navigationStyle: MacNavigationStyle = .sidebar
    @AppStorage("mac.sidebarCompact") private var compactSidebar = false
    @AppStorage(NavLayout.defaultsKey) private var navLayout: NavLayout = NavLayout.fallback
    @AppStorage(LabelLanguage.defaultsKey) private var labelLanguage: LabelLanguage = LabelLanguage.fallback
    @AppStorage(MacReadingTextSize.defaultsKey) private var readingSize = MacReadingTextSize.defaultStep
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openURL) private var openURL

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Import Deck…") { navigator.showsDeckImporter = true }
                .keyboardShortcut("o")
        }

        // The Schreibhilfe, the Mac's stand-in for the iPhone's German keyboard. ⌥⌘D: Deutsch.
        CommandGroup(after: .textEditing) {
            Divider()
            Button("Schreibhilfe…") { MacWritingHelper.shared.show() }
                .keyboardShortcut("d", modifiers: [.command, .option])
        }

        CommandGroup(before: .toolbar) {
            // A submenu with a checkmark rather than "Show Tab Bar": that name belongs to the
            // system's window-tab command.
            Picker("Navigation", selection: $navigationStyle) {
                Text("Sidebar").tag(MacNavigationStyle.sidebar)
                Text("Tab Bar").tag(MacNavigationStyle.tabBar)
            }
            Button(compactSidebar ? "Expand Sidebar" : "Compact Sidebar") {
                withAnimation(.snappy) { compactSidebar.toggle() }
            }
            .keyboardShortcut("s", modifiers: [.command, .control])
            .disabled(navigationStyle != .sidebar)
            Divider()
            // The German you read: chat, stories, class notes, job postings.
            Button("Bigger Text") { readingSize = MacReadingTextSize.clamped(readingSize + 1) }
                .keyboardShortcut("+")
                .disabled(readingSize >= MacReadingTextSize.steps.count - 1)
            Button("Smaller Text") { readingSize = MacReadingTextSize.clamped(readingSize - 1) }
                .keyboardShortcut("-")
                .disabled(readingSize <= 0)
            // No ⌘0: that goes to Library in the Go menu (classic layout).
            Button("Default Text Size") { readingSize = MacReadingTextSize.defaultStep }
                .disabled(readingSize == MacReadingTextSize.defaultStep)
            Divider()
        }

        CommandMenu("Go") {
            if navLayout == .rooms {
                ForEach(MacRoomsSidebar.Section.allCases, id: \.self) { section in
                    ForEach(MacRoomsSidebar.places(section, kinds: []), id: \.self) { tab in
                        Button(tab.label(labelLanguage)) {
                            navigationStyle = .sidebar
                            navigator.go(to: tab)
                        }
                        .keyboardShortcut(MacRoomsSidebar.shortcut(for: tab).map { KeyboardShortcut($0) })
                    }
                    if section != MacRoomsSidebar.Section.allCases.last { Divider() }
                }
            } else {
                ForEach(MacDestination.Section.allCases, id: \.self) { section in
                    ForEach(section.destinations) { destination in
                        Button(destination.title) {
                            navigationStyle = .sidebar
                            navigator.go(to: destination)
                        }
                        .keyboardShortcut(destination.shortcut.map { KeyboardShortcut($0) })
                    }
                    if section != MacDestination.Section.allCases.last { Divider() }
                }
            }
        }

        CommandGroup(replacing: .help) {
            // The Mac's usual first Help item: the user guide, in the browser.
            Button("Die Kartei Help") { openURL(AppLinks.docs) }
            Button("Privacy Policy") { openURL(AppLinks.privacy) }
            Divider()
            Button("What's New in Die Kartei") { open(.whatsNew) }
            Button("Using the Schreibhilfe") { open(.writingHelper) }
            Button("Send Feedback…") { open(.feedback) }
        }
    }

    private func open(_ pane: SettingsPane) {
        MacSettingsSelection.shared.pane = pane
        openSettings()
    }
}

#endif
