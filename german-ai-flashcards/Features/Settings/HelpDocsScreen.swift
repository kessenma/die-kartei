import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

/// Settings ▸ About ▸ Help & Docs: links to the docs, the website and the privacy policy
/// (`AppLinks`). Each opens in the browser.
struct HelpDocsScreen: View {
    var body: some View {
        Form {
            SettingsHeader(icon: SettingsPane.help.systemImage, title: SettingsPane.help.title)
            Section {
                Link(destination: AppLinks.docs) {
                    Label("Read the docs", decorativeSystemImage: "book")
                }
                Link(destination: AppLinks.website) {
                    Label("Website", decorativeSystemImage: "globe")
                }
                Link(destination: AppLinks.privacy) {
                    Label("Privacy policy", decorativeSystemImage: "hand.raised")
                }
            } footer: {
                Text("Opens in your browser. The docs show every feature, with screenshots.")
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}
