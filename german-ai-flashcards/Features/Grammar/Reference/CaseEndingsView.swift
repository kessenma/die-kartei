//
//  CaseEndingsView.swift
//  german-ai-flashcards
//
//  Kasus · the case-endings table (Nom/Akk/Dat/Gen × m/f/n/pl) and the classroom code that goes
//  with it: the last letters of the definite articles spell rese / nese / mrmn / srsr, and
//  ein-words take the same letters. Ending letters wear their gender color, row labels wear
//  their case color and symbol (both from GrammarPalette). The Schnellrunde is generated from
//  the same `GrammarCase` table (Models/EndingsQuestion.swift), so the two can never disagree;
//  it plays on the drill shell (Features/Grammar/Drill, `Activity.grammarDrill`). This screen is
//  the reference only.
//

import SwiftUI

// MARK: - Reference view

struct CaseEndingsView: View {
    @State var showKasusCheck = false
    /// The cell built in 3D above the table, nil until one is tapped.
    @State var selectedCell: KasusTableCell?
    @State var stem: KasusStemChoice = .definite
    /// How the table reads, remembered; the Mandarin overlay is a separate opt-in.
    @AppStorage("kasus.tableLens") var lensRaw = CaseEndingsTable.Lens.plain.rawValue
    @AppStorage("kasus.tableChinese") var chineseOverlay = false

    private var lens: CaseEndingsTable.Lens { CaseEndingsTable.Lens(rawValue: lensRaw) ?? .plain }

    /// The stems the 3D panel offers: the table's two rows, plus kein and dieser.
    private static let panelStems = ["der", "ein", "kein", "mein", "dieser"].compactMap(KasusStemChoice.named)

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
                CaseEndingsTable(lens: lens, chineseOverlay: chineseOverlay, selectedCell: selectedCell) { cell in
                    withAnimation(Motion.snappy) { selectedCell = cell }
                }
                .padding(.vertical, 6)
                if lens == .particle {
                    Toggle(isOn: $chineseOverlay) {
                        Text("把 · 给 · 的 · Mandarin particles")
                            .font(.subheadline)
                    }
                }
            } footer: {
                Text(kasusRich: lens == .particle
                     ? "Each form is the article plus a job: {akk:acts on}, {dat:to / for}, {gen:of}. In Mandarin those jobs are their own words, 把, 给 and 的; German glues them onto the article."
                     : lens == .rhythm
                     ? "Four beats per case, the code word on the left. Say them until they say themselves."
                     : "The last letter of each article spells the code on the left. The noun itself changes in two places: **+ n** in the {dat:Dativ} plural, **+ s** on masculine and neuter in the {gen:Genitiv}. Tap a cell to build it in 3D.")
            }
            .themedListRow()

            kasusCheckSection
                .themedListRow()
            einWordSection
                .themedListRow()
            pluralSection
                .themedListRow()
            genitivSection
                .themedListRow()
        }
        .themedListScreen()
        .safeAreaInset(edge: .top, spacing: 0) {
            if let selectedCell {
                blocksPanel(selectedCell)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .navigationTitle(BilingualLabel.text("Kasus · Case Endings"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showKasusCheck) {
            KasusCheckSheet()
        }
        .onAppear(perform: applyDebugCell)
    }

    /// The tapped cell as blocks, pinned above the list so scrolling never recycles the canvas.
    /// ein has no plural, so its plural cell shows kein's.
    private func blocksPanel(_ cell: KasusTableCell) -> some View {
        let choice = cell.genus == .plural && !stem.hasPlural ? KasusStemChoice.named("kein")! : stem
        return VStack(spacing: 6) {
            HStack {
                Text(kasusRich: "{\(cell.kasus.short.lowercased()):\(cell.kasus.name)} · \(cell.genus.genderName)")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Button {
                    withAnimation(Motion.snappy) { selectedCell = nil }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .spokenAs("Close the 3D word")
                }
                .buttonStyle(.plain)
            }
            if let parts = choice.parts(cell.kasus, cell.genus) {
                EndingBlocksScene(state: .built(parts, kasus: cell.kasus, genus: cell.genus),
                                  framing: choice.allParts)
                    .frame(height: 130)
            }
            Picker("Word", selection: $stem) {
                ForEach(Self.panelStems) { option in
                    Text(option.label).tag(option)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
    }

    /// `-kasus.debugCell dat:m` opens the table with that cell built.
    private func applyDebugCell() {
        #if DEBUG
        guard selectedCell == nil, let raw = UserDefaults.standard.string(forKey: "kasus.debugCell") else { return }
        let fields = raw.lowercased().split(separator: ":").map(String.init)
        guard fields.count == 2,
              let kasus = GrammarCase.allCases.first(where: { $0.short.lowercased() == fields[0] }),
              let genus = Gender(columnLabel: fields[1]) else { return }
        selectedCell = KasusTableCell(kasus: kasus, genus: genus)
        #endif
    }

    /// Which row of the table: the Kasus-Check's six questions in short, then one sentence run
    /// through them. The full card, with examples and traps, is a tap away.
    private var kasusCheckSection: some View {
        Section {
            ForEach(KasusCheckSheet.steps) { step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(step.id)")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 16, alignment: .trailing)
                    Text(kasusRich: step.short)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    HStack(spacing: 8) {
                        // Not `CaseLabel`: inside a List a Label takes the row's wide icon slot.
                        ForEach(step.answers, id: \.kasus) { answer in
                            HStack(spacing: 2) {
                                Image(systemName: answer.kasus.symbol)
                                    .accessibilityHidden(true)
                                Text(answer.kasus.short)
                            }
                            .foregroundStyle(answer.kasus.color)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(answer.kasus.name)
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .fixedSize()
                }
                .padding(.vertical, 1)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(ending("De", "r", .der) + plain(" Mann gibt ") + ending("de", "m", .das)
                     + plain(" Kind ") + ending("ein", "en", .der) + plain(" Ball."))
                    .font(.body)
                HStack(spacing: 14) {
                    caseChip(.nominativ, "der Mann")
                    caseChip(.dativ, "dem Kind")
                    caseChip(.akkusativ, "einen Ball")
                }
                Text(kasusRich: "No preposition, nothing hangs on another noun. *Der Mann* is the **subject** → {nom:Nominativ}. *dem Kind* is the **receiver** → {dat:Dativ}. *einen Ball* is none of these → {akk:Akkusativ}.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
            Button {
                showKasusCheck = true
            } label: {
                Label("Der Kasus-Check · with examples", decorativeSystemImage: "questionmark.circle")
                    .font(.subheadline.weight(.medium))
            }
        } header: {
            Text(verbatim: BilingualLabel.text("Welcher Fall? · Which case?"))
                .themedSectionHeader()
        } footer: {
            Text("Ask in order; the first question that fits decides the case.")
        }
    }

    private func caseChip(_ kasus: GrammarCase, _ phrase: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            // Not `CaseLabel`: inside a List a Label takes the row's wide icon slot.
            HStack(spacing: 3) {
                Image(systemName: kasus.symbol)
                    .accessibilityHidden(true)
                Text(kasus.short)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(kasus.color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(kasus.name)
            Text(phrase)
                .font(.caption)
        }
    }

    private var einWordSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(kasusRich: "*ein, mein, dein, kein* and friends take the **same code letters** as the article: {m:den} → {m:einen}, {m:dem} → {m:einem}, {f:der} → {f:einer}.")
                    .font(.subheadline)
                Text(kasusRich: "Three spots have **no ending** at all: masculine {nom:Nominativ} and neuter {nom:Nominativ} and {akk:Akkusativ}.")
                    .font(.subheadline)
                Text(ending("De", "r", .der) + plain(" Hund → ein Hund   ·   ") + ending("da", "s", .das) + plain(" Kind → ein Kind"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        } header: {
            Text("ein-Wörter · ein-words")
                .themedSectionHeader()
        }
    }

    private var pluralSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(plain("die Kinder → mit ") + ending("de", "n", .plural) + plain(" ") + ending("Kinder", "n", .plural))
                    .font(.subheadline)
                Text(kasusRich: "Plurals that already end in **-n** or **-s** stay as they are: *mit* {pl:den} *Frauen*, *mit* {pl:den} *Autos*.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        } header: {
            HStack(spacing: 6) {
                Image(systemName: GrammarCase.dativ.symbol)
                    .foregroundStyle(GrammarCase.dativ.color)
                    .accessibilityHidden(true)
                Text("Dativ Plural · + n")
                    .themedSectionHeader()
            }
        }
    }

    private var genitivSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(plain("das Auto ") + ending("de", "s", .der) + plain(" ") + ending("Mann", "es", .der)
                     + plain("  ·  die Tasche ") + ending("de", "r", .die) + plain(" Frau"))
                    .font(.subheadline)
                Text(kasusRich: "**Masculine** and **neuter** nouns add **-s** (short words often **-es**). **Feminine** and **plural** nouns don't change. In everyday speech „*von* {m:dem} *Mann*“ often replaces it; writing and exams expect the {gen:Genitiv}.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        } header: {
            HStack(spacing: 6) {
                Image(systemName: GrammarCase.genitiv.symbol)
                    .foregroundStyle(GrammarCase.genitiv.color)
                    .accessibilityHidden(true)
                Text("Genitiv · B1")
                    .themedSectionHeader()
            }
        }
    }
}

// MARK: - Drill

// MARK: - Previews

#if !os(Android)
#Preview("Case endings") {
    NavigationStack { CaseEndingsView() }
}

#Preview("Case endings · 4 themes") {
    TabView {
        ForEach(AppTheme.allCases) { theme in
            NavigationStack { CaseEndingsView() }
                .environment(\.appTheme, theme)
                .tabItem { Text(theme.label) }
        }
    }
}
#endif
