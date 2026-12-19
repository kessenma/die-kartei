//
//  RoomsShell.swift
//  german-ai-flashcards
//
//  The rooms layout's window (docs/NAVIGATION.md): a system TabView with five tabs, Heute · Üben ·
//  Grammatik · Meins · Settings. With `.sidebarAdaptable` the same tabs become a sidebar on iPad
//  (and the Mac's tab-bar style), every place in a section (`NavSidebarSection`): the rooms under
//  Üben and Ziele, the kinds under Meins, Settings last; the iPhone's bar shows only the five. The
//  selected tab's last screens are pushed again at launch (`NavRestore`, open question 9). Settings ▸ Appearance ▸ Navigation ▸ Klassisch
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
    /// Screens pushed by value: only the launch restore uses these (open question 9); every
    /// other push in the rooms layout is a view-based NavigationLink on top of them.
    @State private var paths: [NavTab: [NavRestoreStep]] = [:]
    @State private var didRestore = false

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
            if showsTree {
                // iPad / Mac tab-bar style: every place in a section, Settings last (open
                // question 1). Loose tabs would be listed above every section.
                ForEach(NavSidebarSection.sections(kinds: MeinsKind.visible(counts: kindCounts).map(\.kind)),
                        id: \.section) { entry in
                    TabSection {
                        ForEach(entry.places, id: \.self) { place in
                            Tab(value: place) {
                                placeContent(place)
                            } label: { tabLabel(place) }
                            .badge(badge(for: place))
                            // The floating tab bar (sidebar folded) keeps the five tabs only.
                            .defaultVisibility(NavTab.barTabs.contains(place) ? .automatic : .hidden, for: .tabBar)
                        }
                    } header: {
                        BiText(entry.section.german, entry.section.english)
                    }
                }
            }
            if !showsTree {
                // iPhone and split view: the five tabs, nothing else (no "More").
                ForEach(NavTab.barTabs, id: \.self) { place in
                    Tab(value: place) {
                        placeContent(place)
                    } label: { tabLabel(place) }
                    .badge(badge(for: place))
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        #if os(iOS)
        .tabViewBottomAccessory(isEnabled: picturesPillShows) { DeckPicturesPill() }
        #endif
        .onAppear(perform: refreshKinds)
        .onAppear(perform: restoreLastScreen)
        .onChange(of: selection) { refreshKinds() }
        // A re-tap (or a deep link) rebuilt the tab's stack at its root: the restored path goes too.
        .onChange(of: resetTokens) { old, new in
            for (tab, token) in new where old[tab] != token { paths[tab] = nil }
        }
        // A room or kind chosen in the sidebar has no tab of its own on a compact bar: show the
        // tab it belongs to.
        .onChange(of: showsTree, initial: true) { _, tree in
            if !tree, selection != selection.barTab { selection = selection.barTab }
        }
    }

    // MARK: - Places

    /// What a place shows: each tab and sidebar place has its own stack (Settings brings its own).
    @ViewBuilder
    private func placeContent(_ place: NavTab) -> some View {
        switch place {
        case .heute:
            stack(.heute) { HeuteView() }
        case .ueben:
            stack(.ueben) { uebenRoot }
        case .grammatik:
            // GrammarHubView starts at a bare List; the stack is supplied here.
            stack(.grammatik) {
                GrammarHubView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService)
            }
        case .meins:
            stack(.meins) { meinsRoot }
        case .settings:
            SettingsView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService,
                         resetToken: resetTokens[.settings, default: 0], route: $settingsRoute)
                .environment(\.shellTabKey, NavTab.settings.rawValue)
                .environment(\.navServices, services)
        case .room(let room):
            stack(place) { RoomDestination(room: room) }
        case .kind(let kind):
            stack(place) { KindDestination(kind: kind) }
        }
    }

    private func badge(for place: NavTab) -> Text? {
        switch place {
        case .meins: isGenerating ? Text(verbatim: "•") : nil
        case .settings: downloadBadge
        case .kind(let kind): (kindCounts[kind] ?? 0) > 0 ? Text(verbatim: "\(kindCounts[kind] ?? 0)") : nil
        default: nil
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
        NavigationStack(path: Binding(get: { paths[tab] ?? [] }, set: { paths[tab] = $0 })) {
            root()
                .navRestoreRoot()
                .navigationDestination(for: NavRestoreStep.self) { RestoreDestination(step: $0) }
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

    /// Open question 9: the app reopens on the last tab; this pushes that tab's last screens
    /// again (`NavRestore`): rooms, lists, a reader at its spot. Never twice in a row after a
    /// launch that went down before the restore settled, and never right after a session that
    /// was killed on screen or mid tutor load (`NavRestore.launchPlan`, CRASHES-2026-12.md ▸ C).
    private func restoreLastScreen() {
        guard !didRestore else { return }
        didRestore = true
        // The last session's end is read here at the latest, never after the restore.
        LaunchSession.start()
        let defaults = UserDefaults.standard
        let unsettled = defaults.bool(forKey: NavRestore.pendingKey)
        defaults.removeObject(forKey: NavRestore.pendingKey)
        let enabled = defaults.object(forKey: NavRestore.enabledKey) as? Bool ?? true
        #if DEBUG
        // Screenshot arguments set their own screens; a restored trail would cover them.
        let debugArgs = ["nav.debugTab", "nav.debugRoom", "nav.debugSearch", "nav.debugSettings", "nav.debugPlusMenu"]
        if debugArgs.contains(where: { defaults.object(forKey: $0) != nil }) { return }
        #endif
        let plan = NavRestore.launchPlan(enabled: enabled, lastRestoreUnsettled: unsettled,
                                         previous: LaunchSession.previous)
        #if DEBUG
        print("[restore] launch plan: \(plan.screens), drops trail \(plan.dropsTrail), preload \(plan.preloadsTutor)")
        #endif
        guard plan.screens == .lastTrail else {
            if plan.dropsTrail { NavTrailStore.set([], for: selection) }
            return
        }
        let steps = NavRestore.restorable(NavTrailStore.trail(for: selection)) {
            NavTrailStore.exists($0, in: modelContext)
        }
        NavTrailStore.beginRestore(steps, on: selection)
        guard !steps.isEmpty else { return }
        paths[selection] = steps
        // Unproven until the app has stayed up a while on it.
        defaults.set(true, forKey: NavRestore.pendingKey)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(NavRestore.settleSeconds))
            UserDefaults.standard.removeObject(forKey: NavRestore.pendingKey)
        }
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
