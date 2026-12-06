// Android's side of the shared `JobPostingSheet` (iOS's file, linked): no saved page copy, since
// Android takes the posting as pasted text (iOS's in-app clipper and its PDF are Apple-only).

import SwiftUI

extension JobPostingSheet {
    var snapshotSection: some View { EmptyView() }
}
