import Foundation
import Testing
@testable import DieKarteiCore

/// Parakeet's download list (docs/SPRECHSPIELE.md ▸ C): pinned revisions, sizes, checksums.
struct ParakeetCatalogTests {
    @Test func filesArePinnedAndChecked() {
        #expect(ParakeetCatalog.files.count == 5)
        #expect(ParakeetCatalog.totalBytes == 672_384_306)
        for file in ParakeetCatalog.files {
            #expect(file.release.sha256.count == 64)
            #expect(file.url.absoluteString.contains("/resolve/\(file.revision)/"))
            #expect(!file.url.absoluteString.contains("/resolve/main/"))
        }
        #expect(ParakeetCatalog.attribution.contains("CC BY 4.0"))
    }
}
