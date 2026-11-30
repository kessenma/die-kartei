import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

/// A label whose icon is decoration: screen readers read the title only.
///
/// On iOS this is exactly `Label(_, systemImage:)`, whose icon VoiceOver already skips. On Android,
/// SkipUI gives a symbol image its asset name as the spoken description, so a plain Label reads
/// "trash Delete" in TalkBack; there the icon is hidden. Use it in every file the Android app
/// compiles (`scripts/android_a11y_lint.py` checks).
#if os(Android)
extension Label where Title == Text, Icon == AnyView {
    init(_ titleKey: LocalizedStringKey, decorativeSystemImage name: String) {
        self.init(title: { Text(titleKey) }, icon: { AnyView(Image(systemName: name).accessibilityHidden(true)) })
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, decorativeSystemImage name: String) {
        self.init(title: { Text(title) }, icon: { AnyView(Image(systemName: name).accessibilityHidden(true)) })
    }
}
#else
extension Label where Title == Text, Icon == Image {
    init(_ titleKey: LocalizedStringKey, decorativeSystemImage name: String) {
        self.init(titleKey, systemImage: name)
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, decorativeSystemImage name: String) {
        self.init(title, systemImage: name)
    }
}
#endif

extension AccessibilityTraits {
    /// No traits, for `on ? .isSelected : .noTraits`. Not `[]` or `AccessibilityTraits()`:
    /// SkipFuseUI's empty init is `self = []`, which recurses until Android crashes.
    static var noTraits: AccessibilityTraits { AccessibilityTraits.isSelected.subtracting(.isSelected) }
}

extension View {
    /// An icon that carries meaning, read as `label` by the screen reader. On Android SkipUI draws a
    /// symbol as a child node described by its asset name, and `.accessibilityLabel` on the image
    /// or its Button only adds a node next to it ("Anhören", then "speaker.wave.2.fill"), so the
    /// symbol is hidden and a container carries the words. On iOS it is the label alone.
    @ViewBuilder
    func spokenAs(_ label: String) -> some View {
        #if os(Android)
        ZStack { self.accessibilityHidden(true) }
            .accessibilityLabel(Text(label))
        #else
        accessibilityLabel(Text(label))
        #endif
    }
}
