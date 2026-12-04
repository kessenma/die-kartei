import Foundation

/// The app's own pages on the web: the docs, the website and the privacy policy. Listed once for
/// Settings ▸ About ▸ Help & Docs on every platform and the Mac's Help menu.
nonisolated enum AppLinks {
    /// The user guide: every feature, with screenshots (`docs-site/`).
    static let docs = URL(string: "https://docs.diekartei.app")!
    static let website = URL(string: "https://diekartei.app")!
    static let privacy = URL(string: "https://diekartei.app/privacy/")!
}
