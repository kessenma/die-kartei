import SwiftUI

struct KasusExplainerLibraryView: View {
    var unit: KasusUnit? = nil

    /// The reference rows' sheets. The Kasus-Check here is the same `KasusCheckSheet` the hub's
    /// toolbar shows — a twin, never a fork.
    @State var showKasusCheck = false
    @State var showArticleRules = false
    @State var showPrepositionRules = false

    private var explainers: [KasusExplainer] { KasusExplainer.forUnit(unit) }

    var body: some View {
        List {
            Section {
                Text("Compare two sentences, follow the reason, then explain it to yourself. Take any topic at your own pace.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .themedListRow()
            ForEach(KasusExplainer.Group.allCases, id: \.self) { group in
                let items = explainers.filter { $0.group == group }
                if !items.isEmpty {
                    Section {
                        ForEach(items) { item in
                            NavigationLink {
                                KasusExplainerView(explainer: item)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title).font(.headline)
                                    Text(item.subtitle).font(.subheadline).foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    } header: {
                        Text(verbatim: BilingualLabel.text(group.rawValue)).themedSectionHeader()
                    }
                    .themedListRow()
                }
            }
            Section {
                NavigationLink { CaseEndingsView() } label: {
                    Label(BilingualLabel.text("Artikel & Endungen · The tables"), decorativeSystemImage: "tablecells")
                }
                NavigationLink { KasusMnemonicsView() } label: {
                    Label(BilingualLabel.text("Merkhilfen · Memory aids"), decorativeSystemImage: "lightbulb")
                }
                Button { showKasusCheck = true } label: {
                    Label(BilingualLabel.text("Der Kasus-Check · The six steps"), decorativeSystemImage: "questionmark.circle")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                NavigationLink { EndungsWerkstattView() } label: {
                    Label(BilingualLabel.text("Endungs-Werkstatt · Ending workshop"), decorativeSystemImage: "cube.fill")
                }
            } header: {
                Text(verbatim: BilingualLabel.text("Nachschlagen · Reference")).themedSectionHeader()
            }
            .themedListRow()
            // An index may list what lives elsewhere: order, not duplication.
            Section {
                Button { showArticleRules = true } label: {
                    Label(BilingualLabel.text("Die 18 Regeln · The gender patterns"), decorativeSystemImage: "textformat.abc")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button { showPrepositionRules = true } label: {
                    Label(BilingualLabel.text("Präpositionen-Spickzettel · The cheat sheet"), decorativeSystemImage: "arrow.triangle.branch")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } header: {
                Text(verbatim: BilingualLabel.text("Regeln · Rule sheets")).themedSectionHeader()
            }
            .themedListRow()
        }
        .themedListScreen()
        .navigationTitle(BilingualLabel.text("Warum dieser Fall? · Why this case?"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showKasusCheck) { KasusCheckSheet() }
        .sheet(isPresented: $showArticleRules) { ArticleRulesSheet() }
        .sheet(isPresented: $showPrepositionRules) { PrepositionRulesSheet() }
    }
}

struct KasusExplainerView: View {
    let explainer: KasusExplainer
    @State var revealed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(explainer.title).font(.title2.bold())
                    Text(explainer.subtitle).font(.headline).foregroundStyle(.secondary)
                    Text(kasusRich: explainer.idea).padding(.top, 4)
                }
                ForEach(Array(explainer.examples.enumerated()), id: \.offset) { index, example in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(verbatim: BilingualLabel.text("Beispiel \(index + 1) · Example \(index + 1)"))
                            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Text(kasusRich: example.de).font(.title3.weight(.semibold))
                        Text(kasusRich: example.en).foregroundStyle(.secondary)
                        Divider()
                        Text(kasusRich: example.why)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .themedCard()
                }
                VStack(alignment: .leading, spacing: 8) {
                    Label(BilingualLabel.text("Darauf kommt es an · What to notice"), decorativeSystemImage: "lightbulb")
                        .font(.headline)
                    Text(kasusRich: explainer.takeaway)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: BilingualLabel.text("In eigenen Worten · In your own words")).font(.headline)
                    Text(kasusRich: explainer.prompt)
                    // Label closure: SkipFuseUI's DisclosureGroup has no String title (Android shares this view).
                    DisclosureGroup(isExpanded: $revealed) {
                        Text(kasusRich: explainer.reveal)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 8)
                    } label: {
                        Text(verbatim: BilingualLabel.text("Erklärung zeigen · Reveal the explanation"))
                    }
                    Text("Pause and give your reason before opening the explanation.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(16)
                .themedCard()
                VStack(alignment: .leading, spacing: 10) {
                    Text(verbatim: BilingualLabel.text("Weiterüben · Put it into practice")).font(.headline)
                    ForEach(explainer.units) { unit in
                        NavigationLink {
                            KasusUnitView(unit: unit)
                        } label: {
                            Label("\(unit.germanTitle) · Verstehen & Übungen", decorativeSystemImage: "arrow.right.circle")
                        }
                    }
                }
                if let url = URL(string: explainer.source) {
                    Link("Quelle · IDS grammis", destination: url)
                        .font(.caption)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding()
            .readableWidth(640)
            .frame(maxWidth: .infinity)
        }
        .background(ThemedBackground().ignoresSafeArea())
        .navigationTitle(BilingualLabel.text("Erklärung · Explainer"))
        .navigationBarTitleDisplayMode(.inline)
        .kasusReference()
    }
}

#if !os(Android)
#Preview {
    NavigationStack { KasusExplainerLibraryView() }
}
#endif
