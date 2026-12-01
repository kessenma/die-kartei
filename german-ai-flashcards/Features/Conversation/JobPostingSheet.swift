import SwiftUI

/// The posting an interview chat was started from, for re-reading mid-conversation: employer,
/// location, a link back to the page, and the text the recruiter is working from. Read-only.
/// Shared with Android; the saved page copy (`snapshotSection`) is in each app's
/// `JobPostingSheet+Platform.swift` (PDFKit here, none on Android).
struct JobPostingSheet: View {
    let config: ConversationConfig
    @Environment(\.dismiss) var dismiss

    private var company: String? { nonEmpty(config.jobCompany) }
    private var location: String? { nonEmpty(config.jobLocation) }
    private var postingURL: URL? { nonEmpty(config.jobURL).flatMap { URL(string: $0) } }
    private var hasDetails: Bool {
        company != nil || location != nil || postingURL != nil
            || config.interviewRound != nil || config.interviewFormat != nil
    }

    var body: some View {
        NavigationStack {
            List {
                if hasDetails {
                    Section {
                        if let round = config.interviewRound {
                            LabeledContent("Round") {
                                Label(round.label, decorativeSystemImage: round.systemImage)
                            }
                        }
                        if let format = config.interviewFormat {
                            LabeledContent("Format") {
                                Label(format.label, decorativeSystemImage: format.systemImage)
                            }
                        }
                        if let company {
                            LabeledContent("Company", value: company)
                        }
                        if let location {
                            LabeledContent("Location", value: location)
                        }
                        if let postingURL {
                            Link(destination: postingURL) {
                                Label("Open the posting", decorativeSystemImage: "safari")
                            }
                        }
                    } header: {
                        Text("Details").themedSectionHeader()
                    }
                    .themedListRow()
                }

                snapshotSection

                Section {
                    if let text = nonEmpty(config.jobContext) {
                        Text(text)
                            .font(.callout)
                            .textSelection(.enabled)
                    } else {
                        Text("No posting text was saved with this chat.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("What the recruiter is reading").themedSectionHeader()
                }
                .themedListRow()
            }
            .themedListScreen()
            .navigationTitle(config.jobTitle ?? "Job posting")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
