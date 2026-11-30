@testable import DieKarteiCore
import SwiftUI

/// The case-endings table: iOS's own `CaseEndingsTable` (linked from the iOS app, laid out by the
/// Grid stand-in in IOSViewShims.swift), with the lens picker of iOS's Kasus reference screen.
/// Named as iOS's `CaseEndingsView`, which the shared explainers' library opens; iOS's own screen
/// (ein-words, code words, the 3D cells) comes with task 5.5.
struct CaseEndingsView: View {
    @Environment(\.colorScheme) var scheme
    /// The same setting as iOS's reference screen: how the table reads.
    @AppStorage("kasus.tableLens") var lensRaw = CaseEndingsTable.Lens.plain.rawValue

    var lens: CaseEndingsTable.Lens { CaseEndingsTable.Lens(rawValue: lensRaw) ?? .plain }

    var body: some View {
        List {
            Section {
                Picker("Lens", selection: $lensRaw) {
                    ForEach(CaseEndingsTable.Lens.allCases) { lens in
                        Text(lens.label).tag(lens.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                CaseEndingsTable(lens: lens)
                    .padding(.vertical, 6)
            } footer: {
                // iOS's footers, less the 3D builder's "tap a cell" (no 3D on Android).
                Text(kasusRich: lens == .particle
                     ? "Each form is the article plus a job: {akk:acts on}, {dat:to / for}, {gen:of}. In Mandarin those jobs are their own words, 把, 给 and 的; German glues them onto the article."
                     : lens == .rhythm
                     ? "Four beats per case, the code word on the left. Say them until they say themselves."
                     : "The last letter of each article spells the code on the left. The noun itself changes in two places: **+ n** in the {dat:Dativ} plural, **+ s** on masculine and neuter in the {gen:Genitiv}.")
            }
            Section("Wozu?") {
                // Compose keys must be unique across the whole list, and the table above already
                // uses the cases themselves.
                ForEach(GrammarCase.allCases.map { ($0, "wozu-\($0.rawValue)") }, id: \.1) { kasus, _ in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(kasus.name) · \(kasus.role)")
                            .foregroundStyle(AndroidPalette.kasus(kasus, dark: scheme == .dark))
                        Text(kasus.question)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Die vier Fälle")
    }
}
