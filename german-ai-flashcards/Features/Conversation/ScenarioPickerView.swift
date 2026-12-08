import SwiftUI

/// The full, categorized scenario list. Tap one to select it and pop back. Shared with the Android
/// app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews); the phrase library, which each
/// app has its own version of, comes in as `PhraseLibraryDestination`.
struct ScenarioPickerView: View {
    @Binding var selected: ConversationScenario
    var phraseLibrary: (ConversationScenario?) -> PhraseLibraryDestination
    @Environment(\.dismiss) var dismiss

    var body: some View {
        List {
            #if os(Android)
            // SkipUI's List draws Sections made by a ForEach as plain rows: one call each.
            categorySection(.dining)
            categorySection(.services)
            categorySection(.social)
            categorySection(.work)
            categorySection(.travel)
            #else
            ForEach(ScenarioCategory.allCases) { category in
                categorySection(category)
            }
            #endif

            Section {
                row(.custom)
            } header: {
                Text("Your own").themedSectionHeader()
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle("Scenarios")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    selected = ConversationScenario.random()
                    dismiss()
                } label: {
                    Label("Surprise me", decorativeSystemImage: "die.face.5.fill")
                        .spokenAs("Surprise me")
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink {
                    phraseLibrary(nil)
                } label: {
                    Label("Phrase library", decorativeSystemImage: "ear.badge.waveform")
                        .spokenAs("Phrase library")
                }
            }
        }
    }

    func categorySection(_ category: ScenarioCategory) -> some View {
        Section {
            ForEach(category.scenarios) { scenario in
                row(scenario)
            }
        } header: {
            Label(BilingualLabel.text(de: category.germanTitle, en: category.englishTitle), decorativeSystemImage: category.systemImage)
                .themedSectionHeader()
        }
        .themedListRow()
    }

    func row(_ scenario: ConversationScenario) -> some View {
        Button {
            selected = scenario
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: scenario.systemImage)
                    .frame(width: 26)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(scenario.germanTitle).foregroundStyle(.primary)
                    Text(scenario.englishDescription)
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if selected == scenario {
                    Image(systemName: "checkmark").foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == scenario ? .isSelected : .noTraits)
    }
}
