import Foundation

// The release-notes file's value types, shared with the Android app (DieKarteiCore), which reads
// its own notes in the same format. Each app's `WhatsNew` (WhatsNewService.swift) loads its file
// and says how a highlight's symbol resolves there (`resolvedSymbol`).

/// One bullet on the What's New screen.
struct WhatsNewHighlight: Decodable, Identifiable {
    let title: String
    let detail: String?
    let symbol: String?

    /// Titles are unique within a release; `scripts/whats_new.py check` enforces it.
    var id: String { title }
}

/// One shipped version (or the in-progress bucket) and its bullets.
struct WhatsNewRelease: Decodable, Identifiable {
    static let unreleasedVersion = "unreleased"

    let version: String
    /// `YYYY-MM-DD`, stamped by deploy. Absent on the `unreleased` entry.
    let date: String?
    let highlights: [WhatsNewHighlight]

    var id: String { version }
    var isUnreleased: Bool { version == Self.unreleasedVersion }

    var displayTitle: String {
        isUnreleased ? BilingualLabel.text("In Arbeit · In progress") : "Version \(version)"
    }

    /// "5 Sep 2026" from the stamped date, or nil.
    var displayDate: String? {
        guard let date, let parsed = Self.parser.date(from: date) else { return nil }
        return parsed.formatted(date: .abbreviated, time: .omitted)
    }

    private static let parser: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

/// The JSON file's shape: `{"releases": [...]}`, newest first.
struct WhatsNewFile: Decodable {
    let releases: [WhatsNewRelease]
}
