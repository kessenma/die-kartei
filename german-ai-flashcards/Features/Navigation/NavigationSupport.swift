//
//  NavigationSupport.swift
//  german-ai-flashcards
//
//  The rooms layout's shared pieces (docs/NAVIGATION.md): what every room, tab and tile needs
//  from the shell (`NavServices`), the one-time NEU tag, the tile and row a feature is shown as,
//  and `startsOnce`, the door that opens a screen's own "+" sheet when another place asked for it.
//

import SwiftUI
import SwiftData

/// What the rooms screens need from the shell: the generation coordinator (most screens take
/// its model manager and tutor service), the hand-off for freshly generated cards, and a way to
/// bring another tab forward. Set by `RoomsShell` on every tab.
@MainActor
final class NavServices {
    let coordinator: GenerationCoordinator
    let onGenerationComplete: () -> Void
    let select: (NavTab) -> Void

    init(coordinator: GenerationCoordinator, onGenerationComplete: @escaping () -> Void,
         select: @escaping (NavTab) -> Void) {
        self.coordinator = coordinator
        self.onGenerationComplete = onGenerationComplete
        self.select = select
    }

    var modelManager: MLXModelManager { coordinator.modelManager }
    var mlxService: MLXGenerationService { coordinator.mlxService }
}

extension EnvironmentValues {
    /// Nil outside the rooms shell (classic layout, previews).
    @Entry var navServices: NavServices?
}

extension View {
    /// Runs `action` once, shortly after the view first appears with `when` true: a door from
    /// elsewhere (Meins ▸ +, an Üben tile) that opens this screen's own add sheet. The delay lets
    /// the push finish; a sheet raised mid-push is dropped.
    func startsOnce(_ when: Bool, perform action: @escaping () -> Void) -> some View {
        modifier(StartsOnce(when: when, action: action))
    }
}

private struct StartsOnce: ViewModifier {
    let when: Bool
    let action: () -> Void
    @State private var done = false

    func body(content: Content) -> some View {
        content.task {
            guard when, !done else { return }
            done = true
            try? await Task.sleep(for: .seconds(0.45))
            action()
        }
    }
}

// MARK: - NEU

/// The small "NEU" capsule.
struct NewTagBadge: View {
    var body: some View {
        Text(verbatim: "NEU")
            .font(.caption2.weight(.heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.accentColor))
            .accessibilityLabel("New")
    }
}

enum NewTagStore {
    /// Marks a feature seen, so its NEU tag goes for good.
    static func markSeen(_ id: String) {
        let defaults = UserDefaults.standard
        let stored = defaults.string(forKey: NewTags.defaultsKey) ?? ""
        let updated = NewTags.markingSeen(id, in: stored)
        if updated != stored { defaults.set(updated, forKey: NewTags.defaultsKey) }
    }
}

// MARK: - Feature tiles and rows

/// A feature as Üben's tile: icon, name, one line. Shows NEU until opened once.
struct FeatureTile: View {
    let feature: PracticeFeature
    var tint: Color = .accentColor
    @AppStorage(NewTags.defaultsKey) private var seenRaw = ""
    @AppStorage(LabelLanguage.defaultsKey) private var mode: LabelLanguage = LabelLanguage.fallback
    @Environment(\.appTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Image(systemName: feature.systemImage)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(height: 24)
                Spacer(minLength: 4)
                if NewTags.isNew(feature, seen: NewTags.decode(seenRaw)) {
                    NewTagBadge()
                }
            }
            Text(verbatim: title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.leading)
            Text(verbatim: feature.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: theme.innerRadius(14), style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .contentShape(Rectangle())
    }

    /// Tiles have room for one name: German, or English in English mode.
    private var title: String {
        BilingualLabel.single(de: feature.german, en: feature.english, mode: mode)
    }
}

/// A feature as a list row (a room's Starten, search results).
struct FeatureRow: View {
    let feature: PracticeFeature
    var tint: Color = .accentColor
    @AppStorage(NewTags.defaultsKey) private var seenRaw = ""

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    BiText(feature.german, feature.english)
                    if NewTags.isNew(feature, seen: NewTags.decode(seenRaw)) {
                        NewTagBadge()
                    }
                }
                Text(verbatim: feature.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: feature.systemImage).foregroundStyle(tint)
        }
    }
}

/// Opens a feature: a push for almost all of them, a sheet for the document import.
struct FeatureLink<Label: View>: View {
    let feature: PracticeFeature
    @ViewBuilder var label: () -> Label

    @Environment(\.navServices) private var services
    @Environment(ActivityRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @State private var showSheet = false

    var body: some View {
        if FeatureDestination.presentsAsSheet(feature.id) {
            Button {
                NewTagStore.markSeen(feature.id)
                showSheet = true
            } label: {
                label()
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showSheet) {
                if let services {
                    DocumentDeckImportView(modelManager: services.modelManager, mlxService: services.mlxService) { deck in
                        DispatchQueue.main.async {
                            let store = DeckStore(modelContext: modelContext)
                            router.launch(.cardDeck(store.session(for: deck, style: services.modelManager.flashcardStyle)))
                        }
                    }
                }
            }
        } else {
            NavigationLink {
                FeatureDestination(featureID: feature.id)
                    .onAppear { NewTagStore.markSeen(feature.id) }
            } label: {
                label()
            }
        }
    }
}

/// The colour a room's icons take.
extension NavRoom {
    var tint: Color {
        switch self {
        case .wortschatz: .blue
        case .lesen: .brown
        case .hoeren: HoerenTile.tint
        case .sprechen: .green
        case .schreiben: .indigo
        case .spiele: .orange
        case .deutschkurs: .purple
        case .beruf: .teal
        }
    }
}
