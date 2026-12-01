// Android's stand-in for iOS's `AskTeacherButton` (AskTeacherSheet.swift, SwiftData), Android-only
// file. On iOS the button shows only while there is a class course; Android has no class notes
// yet, so it never shows (the drill summary's misses use it).

import SwiftUI

struct AskTeacherButton: View {
    let prefill: String
    let context: String
    var compact = false

    var body: some View { EmptyView() }
}
