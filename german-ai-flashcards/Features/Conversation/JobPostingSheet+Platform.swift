import PDFKit
import SwiftUI

// iOS's side of the shared `JobPostingSheet`: the saved PDF copy of the posting page, to read
// and share. Android's `JobPostingSheet+Platform.swift` has no page copy (no clipper there).

extension JobPostingSheet {
    /// The PDF copy saved when the posting was brought over, if it is still on disk.
    var snapshotURL: URL? {
        guard let file = config.jobSnapshotFile, JobPostingSnapshotStore.exists(file) else { return nil }
        return JobPostingSnapshotStore.url(for: file)
    }

    @ViewBuilder
    var snapshotSection: some View {
        if let snapshotURL {
            Section {
                NavigationLink {
                    JobPostingPDFScreen(url: snapshotURL, title: config.jobTitle ?? "Job posting")
                } label: {
                    Label("Open the saved copy", systemImage: "doc.richtext")
                }
                ShareLink(item: snapshotURL) {
                    Label("Share the PDF", systemImage: "square.and.arrow.up")
                }
            } header: {
                Text("Saved copy").themedSectionHeader()
            } footer: {
                Text("The whole page as it looked when you brought it over, kept with this chat so it stays readable if the posting goes offline.")
            }
            .themedListRow()
        }
    }
}

/// Full-screen reader for the saved PDF copy, with a share button.
private struct JobPostingPDFScreen: View {
    let url: URL
    let title: String

    var body: some View {
        PDFKitView(url: url)
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: url) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
    }
}

#if canImport(UIKit)
private struct PDFKitView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .systemBackground
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.documentURL != url {
            uiView.document = PDFDocument(url: url)
        }
    }
}
#else
private struct PDFKitView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .windowBackgroundColor
        view.document = PDFDocument(url: url)
        return view
    }

    func updateNSView(_ nsView: PDFView, context: Context) {
        if nsView.document?.documentURL != url {
            nsView.document = PDFDocument(url: url)
        }
    }
}
#endif
