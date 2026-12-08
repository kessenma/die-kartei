//
//  RoomsShell.swift
//  german-ai-flashcards
//
//  The rooms layout's window (docs/NAVIGATION.md): a system TabView with five tabs, Heute · Üben ·
//  Grammatik · Meins · Settings. With `.sidebarAdaptable` the same tabs become a sidebar on iPad
//  (and the Mac's tab-bar style), where the rooms sit under Üben and Ziele and the kinds under
//  Meins; the iPhone's bar shows only the five. Settings ▸ Appearance ▸ Navigation ▸ Klassisch
//  brings back the old four-tab shell (ContentView.tabShell), which is untouched.
//
//  What the old custom NavBar did, here: the generating pulse is a badge on Meins (where the deck
//  lands), the tutor download a percentage badge on Settings, the picture pill the bottom
//  accessory, and a Pencil page's drawing mode hides the bar through `.hidesNavBar()`.
//  Every tab keeps its own stack; re-tapping a tab returns it to its first screen (all tabs
//  alike, `NavTab.popsToRootOnReselect`). The selected tab is remembered across launches.
//

import SwiftUI
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

struct RoomsShell: View {
    @Bindable var coordinator: GenerationCoordinator
    var onGenerationComplete: () -> Void
    @Binding var selection: NavTab
    @Binding var settingsRoute: SettingsRoute?
    /// Bumped by ContentView to pop a tab (a re-tap, a deep link that wants the root).
    @Binding var resetTokens: [NavTab: Int]

    #if DEBUG
    var debug = RoomsShellDebug()
    #endif

    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var sizeClass
    @AppStorage(LabelLanguage.defaultsKey) private var mode: LabelLanguage = LabelLanguage.fallback
    @State private var kindCounts: [MeinsKind: Int] = [:]
    @State private var pictures = DeckIllustrationService.shared

    private var services: NavServices {
        NavServices(coordinator: coordinator, onGenerationComplete: onGenerationComplete,
                    select: { tab in select(tab) })
    }

    /// The selection, with a re-tap on the current tab popping it to its root.
    private var tabSelection: Binding<NavTab> {
        Binding(get: { selection }, set: { newValue in
            if newValue == selection, newValue.popsToRootOnReselect {
                resetTokens[newValue, default: 0] += 1
            }
            selection = newValue
        })
    }

    /// The rooms and kinds as their own places: only where there is room for a sidebar (iPad,
    /// Mac). A compact width (iPhone, iPad split view) keeps the five tabs and nothing else,
    /// with no "More" tab.
    private var showsTree: Bool {
        #if os(macOS)
        true
        #else
        sizeClass == .regular
        #endif
    }

    private var isGenerating: Bool { coordinator.isGenerating || BatchQueueService.shared.isRunning }

    var body: some View {
        TabView(selection: tabSelection) {
            Tab(value: NavTab.heute) {
                stack(.heute) { HeuteView() }
            } label: { tabLabel(.heute) }

            Tab(value: NavTab.ueben) {
                stack(.ueben) { uebenRoot }
            } label: { tabLabel(.ueben) }

            if showsTree {
            TabSection {
                ForEach(NavRoom.skills) { room in
                    Tab(value: NavTab.room(room)) {
                        stack(.room(room)) { RoomDestination(room: room) }
                    } label: { tabLabel(.room(room)) }
                    .defaultVisibility(.hidden, for: .tabBar)
                }
            } header: {
                BiText("Räume", "Rooms")
            }
            .defaultVisibility(.hidden, for: .tabBar)

            TabSection {
                ForEach(NavRoom.goals) { room in
                    Tab(value: NavTab.room(room)) {
                        stack(.room(room)) { RoomDestination(room: room) }
                    } label: { tabLabel(.room(room)) }
                    .defaultVisibility(.hidden, for: .tabBar)
                }
            } header: {
                BiText("Ziele", "Goals")
            }
            .defaultVisibility(.hidden, for: .tabBar)
            }

            Tab(value: NavTab.grammatik) {
                // GrammarHubView starts at a bare List; the stack is supplied here.
                stack(.grammatik) {
                    GrammarHubView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService)
                }
            } label: { tabLabel(.grammatik) }

            Tab(value: NavTab.meins) {
                stack(.meins) { meinsRoot }
            } label: { tabLabel(.meins) }
            .badge(isGenerating ? Text(verbatim: "•") : nil)

            if showsTree {
            TabSection {
                ForEach(MeinsKind.visible(counts: kindCounts), id: \.kind) { entry in
                    Tab(value: NavTab.kind(entry.kind)) {
                        stack(.kind(entry.kind)) { KindDestination(kind: entry.kind) }
                    } label: { tabLabel(.kind(entry.kind)) }
                    .badge(entry.count)
                    .defaultVisibility(.hidden, for: .tabBar)
                }
            } header: {
                BiText("Meins", "Library")
            }
            .defaultVisibility(.hidden, for: .tabBar)
            }

            Tab(value: NavTab.settings) {
                SettingsView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService,
                             resetToken: resetTokens[.settings, default: 0], route: $settingsRoute)
                    .environment(\.shellTabKey, NavTab.settings.rawValue)
                    .environment(\.navServices, services)
            } label: { tabLabel(.settings) }
            .badge(downloadBadge)
        }
        .tabViewStyle(.sidebarAdaptable)
        #if os(iOS)
        .tabViewBottomAccessory(isEnabled: picturesPillShows) { DeckPicturesPill() }
        #endif
        .onAppear(perform: refreshKinds)
        .onChange(of: selection) { refreshKinds() }
        // A room or kind chosen in the sidebar has no tab of its own on a compact bar: show the
        // tab it belongs to.
        .onChange(of: showsTree, initial: true) { _, tree in
            if !tree, selection != selection.barTab { selection = selection.barTab }
        }
    }

    // MARK: - Roots

    @ViewBuilder
    private var uebenRoot: some View {
        #if DEBUG
        UebenView(initialQuery: debug.search ?? "", initialSection: debug.uebenSection, initialRoom: debug.room)
        #else
        UebenView()
        #endif
    }

    @ViewBuilder
    private var meinsRoot: some View {
        #if DEBUG
        MeinsView(debugPlusMenu: debug.plusMenu)
        #else
        MeinsView()
        #endif
    }

    /// A tab's own navigation stack, re-identified by its reset token (a re-tap pops it).
    private func stack<Root: View>(_ tab: NavTab, @ViewBuilder root: () -> Root) -> some View {
        NavigationStack {
            root()
        }
        #if os(iOS)
        .background(SidebarOpener(enabled: showsTree).frame(width: 0, height: 0))
        #endif
        .id(resetTokens[tab, default: 0])
        .environment(\.shellTabKey, tab.rawValue)
        .environment(\.navServices, services)
    }

    private func tabLabel(_ tab: NavTab) -> some View {
        Label(tab.label(mode), systemImage: tab.systemImage)
    }

    // MARK: - Badges

    private var downloadBadge: Text? {
        let service = coordinator.mlxService
        guard service.isLoading else { return nil }
        if let progress = service.downloadProgress { return Text(verbatim: "\(Int(progress * 100))%") }
        return Text(verbatim: "…")
    }

    private var picturesPillShows: Bool {
        (pictures.isRunning && pictures.isDeckRun) || pictures.lastFinished != nil
    }

    // MARK: - Actions

    private func select(_ tab: NavTab) {
        selection = tab
    }

    private func refreshKinds() {
        kindCounts = MeinsStore.counts(in: modelContext)
    }
}

#if DEBUG
/// The rooms shell's screenshot arguments (docs/NAVIGATION.md ▸ Settings keys and debug args).
struct RoomsShellDebug {
    /// `-nav.debugRoom <room>`: Üben with that room pushed.
    var room: NavRoom? = UserDefaults.standard.string(forKey: "nav.debugRoom").flatMap(NavRoom.init(rawValue:))
    /// `-nav.debugSearch <text>`: Üben searching for it.
    var search: String? = UserDefaults.standard.string(forKey: "nav.debugSearch")
    /// `-nav.debugUebenSection <room>`: Üben scrolled to that section.
    var uebenSection: NavRoom? = UserDefaults.standard.string(forKey: "nav.debugUebenSection").flatMap(NavRoom.init(rawValue:))
    /// `-nav.debugPlusMenu 1`: Meins with its "+" choices up.
    var plusMenu: Bool = UserDefaults.standard.bool(forKey: "nav.debugPlusMenu")
}
#endif

#if os(iOS)
/// Opens the iPad sidebar once per launch. `.sidebarAdaptable` starts iPadOS on the floating
/// top bar with the sidebar folded away; the rooms tree is the point of the iPad layout, so it
/// shows from the start. The learner can fold it again (the bar's sidebar button); it stays
/// folded until the next launch.
struct SidebarOpener: UIViewControllerRepresentable {
    /// Only where the shell shows the tree (a regular width).
    let enabled: Bool

    @MainActor private static var opened = false

    func makeUIViewController(context: Context) -> UIViewController { Probe() }

    func updateUIViewController(_ controller: UIViewController, context: Context) {
        (controller as? Probe)?.enabled = enabled
    }

    final class Probe: UIViewController {
        var enabled = false

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard enabled, !SidebarOpener.opened else { return }
            var node: UIViewController? = parent
            while let current = node, !(current is UITabBarController) { node = current.parent }
            guard let tabs = node as? UITabBarController else { return }
            SidebarOpener.opened = true
            tabs.sidebar.isHidden = false
        }
    }
}
#endif
