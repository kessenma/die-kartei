// SwiftUI API the iOS view files linked into this folder use and that SkipFuseUI lacks or declares
// differently. One fix here covers every linked file. Android-only: the iOS target never compiles
// this file. (The theme's platform parts are in `AppTheme+Platform.swift`.)

import SwiftUI
@testable import DieKarteiCore

extension View {
    /// SwiftUI's `accessibilityLabel(_: some StringProtocol)`, for a String (a generic overload made
    /// `"…" + parts.joined(…)` ambiguous). SkipFuseUI declares it without
    /// `isEnabled`'s default, so iOS's `.accessibilityLabel(String(letter))` finds no match.
    @_disfavoredOverload
    func accessibilityLabel(_ label: String) -> some View {
        accessibilityLabel(Text(label))
    }
}

extension ShapeStyle where Self == HierarchicalShapeStyle {
    /// SwiftUI's third level (faded text). SkipFuseUI marks it unavailable and its levels can't be
    /// built from outside, so it falls back to `.secondary`: one step darker than iOS's, still
    /// lighter than the text around it. Shadows SkipFuseUI's unavailable one in this module.
    /// `.secondary`'s light-mode grey is set once, in Main.kt's `readableSecondaryText`.
    static var tertiary: HierarchicalShapeStyle { .secondary }

    /// The fourth level (hairline fills), unavailable like `.tertiary`: the same fallback.
    static var quaternary: HierarchicalShapeStyle { .secondary }
}

extension InsettableShape {
    /// A border in one colour. SkipFuseUI's two generic `strokeBorder`s and its two `opacity`s
    /// (Color's and ShapeStyle's) make `strokeBorder(accent.opacity(0.4), …)` ambiguous; with a
    /// `Color` overload the expression has one reading, as on iOS.
    func strokeBorder(_ color: Color, lineWidth: CGFloat = 1) -> some View {
        strokeBorder(AnyShapeStyle(color), lineWidth: lineWidth)
    }
}

// Only in the Android build: the Skip project's iOS build has SwiftUI's own, and these would make
// the calls ambiguous there.
#if os(Android)
extension View {
    /// SkipFuseUI marks View's `monospacedDigit()` unavailable. Android's Roboto already sets
    /// digits at one width, so ticking numbers don't jitter: a no-op is the same look.
    func monospacedDigit() -> some View { self }

    /// SkipFuseUI marks `controlSize` unavailable; Material has one control size, so the shared
    /// files' `.controlSize(.small)` draws at Android's size.
    func controlSize(_ controlSize: ControlSize) -> some View { self }
}

/// SwiftUI's `Image.Scale`, for `imageScale`, which SkipFuseUI doesn't have.
enum ImageScaleShim { case small, medium, large }

/// SwiftUI's `ButtonBorderShape`, for `buttonBorderShape`, which SkipFuseUI doesn't have: Material's
/// bordered buttons are already rounded, so Verstanden?'s capsule buttons draw in Android's shape.
enum ButtonBorderShapeShim { case automatic, capsule, roundedRectangle, circle }

extension View {
    func buttonBorderShape(_ shape: ButtonBorderShapeShim) -> some View { self }
}

extension View {
    /// SkipFuseUI has no `imageScale`: a symbol's size follows the font, so the scale picks one
    /// (the setup's tick circles are `.large`).
    func imageScale(_ scale: ImageScaleShim) -> some View {
        font(scale == .large ? .title3 : scale == .small ? .footnote : .body)
    }

    /// SkipFuseUI marks `lineLimit(_: ClosedRange)` unavailable (a field that grows from 2 to 4
    /// lines): it takes the upper bound, so the field grows up to it.
    func lineLimit(_ limit: ClosedRange<Int>) -> some View { lineLimit(limit.upperBound) }
}

extension Text {
    /// Text's own `monospacedDigit()`, unavailable in SkipFuseUI like View's (see above).
    func monospacedDigit() -> Text { self }
}

extension View {
    /// SkipFuseUI marks `textSelection` unavailable: the text can't be selected and copied there.
    func textSelection(_ selectability: TextSelectability) -> some View { self }
}

extension View {
    /// Not in SkipFuseUI. Compose already takes taps on a control's whole frame, transparent
    /// parts included, which is what the shared files ask for with `contentShape(Rectangle())`.
    func contentShape<S: Shape>(_ shape: S, eoFill: Bool = false) -> some View { self }
}

extension View {
    /// Unavailable in SkipFuseUI: SkipUI fills every symbol path with one tint, so the
    /// hierarchical / palette shading is dropped.
    func symbolRenderingMode(_ mode: SymbolRenderingMode?) -> some View { self }

    /// Unavailable in SkipFuseUI, which has no hints: TalkBack reads the label without iOS's
    /// "what happens when you tap" line.
    func accessibilityHint(_ hint: Text) -> some View { self }

    @_disfavoredOverload
    func accessibilityHint(_ hint: String) -> some View { self }
}

extension Font {
    /// Font's `monospacedDigit()`, unavailable in SkipFuseUI too (see above).
    func monospacedDigit() -> Font { self }
}

extension View {
    /// Unavailable in SkipFuseUI: a Compose scroll view only overscrolls when its content is
    /// taller than the view, which is what `.basedOnSize` asks for (the games' summary card).
    func scrollBounceBehavior(_ behavior: ScrollBounceBehavior, axes: Axis.Set = [.vertical]) -> some View { self }

    /// Unavailable in SkipFuseUI: the row keeps the list's inset.
    func listRowInsets(_ insets: EdgeInsets?) -> some View { self }
}

extension Binding {
    /// SkipFuseUI marks `Binding.animation(_:)` unavailable: the change lands without the
    /// animation (a row appearing under a toggle pops in instead of sliding).
    func animation(_ animation: Animation? = .default) -> Binding<Value> { self }
}

// MARK: - TimelineView

/// SwiftUI's `TimelineView(.periodic(from:by:))`, which SkipFuseUI doesn't have: the content is
/// redrawn with the current date every `interval` seconds while the view is on screen. Only the
/// periodic schedule, the one the shared files use (an elapsed-time line).
struct TimelineView: View {
    struct Context { let date: Date }

    /// Seconds between redraws; nil while paused.
    let interval: TimeInterval?
    let content: (Context) -> AnyView
    @State var now = Date()

    init<Content: View>(_ schedule: PeriodicTimelineSchedule, @ViewBuilder content: @escaping (Context) -> Content) {
        self.interval = schedule.interval
        self.content = { AnyView(content($0)) }
    }

    /// `TimelineView(.animation(paused:))`: a frame every 1/30 s (the recruiter warm-up's rings).
    init<Content: View>(_ schedule: AnimationTimelineSchedule, @ViewBuilder content: @escaping (Context) -> Content) {
        self.interval = schedule.paused ? nil : max(schedule.minimumInterval ?? 0, 1.0 / 30)
        self.content = { AnyView(content($0)) }
    }

    var body: some View {
        content(Context(date: now))
            .task(id: interval) {
                guard let interval else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: UInt64(max(0.03, interval) * 1_000_000_000))
                    now = Date()
                }
            }
    }
}

struct AnimationTimelineSchedule {
    let minimumInterval: Double?
    let paused: Bool

    static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule {
        AnimationTimelineSchedule(minimumInterval: minimumInterval, paused: paused)
    }
}

struct PeriodicTimelineSchedule {
    let start: Date
    let interval: TimeInterval

    static func periodic(from start: Date, by interval: TimeInterval) -> PeriodicTimelineSchedule {
        PeriodicTimelineSchedule(start: start, interval: interval)
    }
}

// MARK: - Symbol effects and content transitions

/// SwiftUI's symbol effects (`.pulse`, `.bounce`, `.replace` …), which SkipFuseUI doesn't have:
/// `symbolEffect` and `contentTransition` are no-ops here, so the icon stays still on Android and
/// swaps without the morph. The effects only animate a symbol iOS already shows.
struct SymbolEffectShim: Equatable {
    static let pulse = SymbolEffectShim()
    static let bounce = SymbolEffectShim()
    static let replace = SymbolEffectShim()
    static let scale = SymbolEffectShim()
    static let appear = SymbolEffectShim()
    static let disappear = SymbolEffectShim()
    static let variableColor = SymbolEffectShim()
    static let wiggle = SymbolEffectShim()
    static let breathe = SymbolEffectShim()
    static let rotate = SymbolEffectShim()
    var byLayer: SymbolEffectShim { self }
    var wholeSymbol: SymbolEffectShim { self }
    var up: SymbolEffectShim { self }
    var down: SymbolEffectShim { self }
    var downUp: SymbolEffectShim { self }
    var upUp: SymbolEffectShim { self }
    var offUp: SymbolEffectShim { self }
}

struct SymbolEffectOptions: Equatable {
    static let `default` = SymbolEffectOptions()
    static let repeating = SymbolEffectOptions()
    static let nonRepeating = SymbolEffectOptions()
    static func `repeat`(_ count: Int) -> SymbolEffectOptions { SymbolEffectOptions() }
    static func speed(_ speed: Double) -> SymbolEffectOptions { SymbolEffectOptions() }
    func speed(_ speed: Double) -> SymbolEffectOptions { self }
    func `repeat`(_ count: Int) -> SymbolEffectOptions { self }
}

extension View {
    func symbolEffect(_ effect: SymbolEffectShim, options: SymbolEffectOptions = .default, isActive: Bool = true) -> some View { self }

    func symbolEffect<T: Equatable>(_ effect: SymbolEffectShim, options: SymbolEffectOptions = .default, value: T) -> some View { self }

    /// SkipFuseUI marks it unavailable: content swaps without the cross-fade or the count roll.
    func contentTransition(_ transition: ContentTransition) -> some View { self }

    /// SkipFuseUI marks it unavailable. A no-op: TalkBack reads the children one by one (and a
    /// label that follows, as a node of its own). Hiding the children instead would also hide
    /// any button among them.
    func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { self }
}

extension ContentTransition {
    static func symbolEffect(_ effect: SymbolEffectShim, options: SymbolEffectOptions = .default) -> ContentTransition { .identity }
}

// MARK: - Grid

/// SwiftUI's `Grid` / `GridRow`, which SkipUI doesn't have. Rows are stacks of cells with one
/// width per column, so columns line up as on iOS:
/// - a column is as wide as its widest cell (measured once at its natural size, off screen);
/// - a column whose cells stretch (`.frame(maxWidth: .infinity)`) shares the room that's left;
/// - when the natural widths don't fit, every column shrinks in proportion and text wraps.
/// A child that isn't a `GridRow` (a `Divider`) spans the grid. Not covered: `gridCellColumns`
/// and `gridColumnAlignment` (no shared file uses them yet). The grid fills the width it's
/// offered and places the table inside it by its alignment.
struct Grid: View {
    let alignment: Alignment
    let horizontalSpacing: CGFloat
    let verticalSpacing: CGFloat
    let items: [GridItemContent]

    /// Natural width of each sized cell ("row.column"), and its width when offered the grid's.
    @State var natural: [String: CGFloat] = [:]
    @State var offered: [String: CGFloat] = [:]
    @State var available: CGFloat = 0
    /// Where the measuring copies sit on screen (`onGlobalFrameChange`).
    @State var measuringOrigin: CGPoint?

    init<Content: View>(alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing ?? 8
        self.verticalSpacing = verticalSpacing ?? 8
        self.items = gridFlatten(content()).map { view in
            if let row = view as? GridRow { return .row(row) }
            return .spanning(AnyView(view))
        }
    }

    var columnCount: Int {
        items.map { if case .row(let row) = $0 { return row.cells.count } else { return 0 } }.max() ?? 0
    }

    /// One width per column, or nil until every sized cell has been measured.
    var columnWidths: [CGFloat]? {
        let count = columnCount
        guard count > 0, available > 0 else { return nil }
        var nat = [CGFloat](repeating: 0, count: count)
        var flex = [Bool](repeating: false, count: count)
        for (r, item) in items.enumerated() {
            guard case .row(let row) = item else { continue }
            for (c, cell) in row.cells.enumerated() where !(cell is GridCellUnsized) {
                guard let n = natural["\(r).\(c)"], let o = offered["\(r).\(c)"] else { return nil }
                nat[c] = max(nat[c], min(n, available))
                if o >= available - 1 { flex[c] = true }
            }
        }
        let room = available - horizontalSpacing * CGFloat(count - 1)
        let total = nat.reduce(0, +)
        if total > room, total > 0 {
            return nat.map { $0 * room / total }
        }
        let flexCount = flex.filter { $0 }.count
        guard flexCount > 0 else { return nat }
        let fixed = zip(nat, flex).filter { !$0.1 }.map(\.0).reduce(0, +)
        let share = (room - fixed) / CGFloat(flexCount)
        return zip(nat, flex).map { $0.1 ? max($0.0, share) : $0.0 }
    }

    var body: some View {
        let widths = columnWidths
        VStack(alignment: alignment.horizontal, spacing: verticalSpacing) {
            ForEach(Array(items.enumerated()), id: \.offset) { r, item in
                switch item {
                case .spanning(let view):
                    view.frame(width: widths.map { $0.reduce(0, +) + horizontalSpacing * CGFloat(max(0, $0.count - 1)) })
                case .row(let row):
                    rowView(row, r, widths)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: gridAlignment(alignment.horizontal, .center))
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width in
            if abs(width - available) > 0.5 { available = width }
        }
        .background(alignment: .topLeading) { measuring }
        .environment(\.gridMeasuringOrigin, measuringOrigin)
    }

    func rowView(_ row: GridRow, _ r: Int, _ widths: [CGFloat]?) -> some View {
        let vertical = row.alignment ?? alignment.vertical
        return HStack(alignment: vertical, spacing: horizontalSpacing) {
            ForEach(Array(row.cells.enumerated()), id: \.offset) { c, cell in
                let width = widths.map { c < $0.count ? $0[c] : 0 }
                if let unsized = cell as? GridCellUnsized {
                    AnyView(unsized.content).frame(width: width ?? 0, height: unsized.axes.contains(.vertical) ? 0 : nil)
                } else {
                    AnyView(cell).frame(width: width, alignment: gridAlignment(alignment.horizontal, vertical))
                }
            }
        }
        .opacity(row.opacity)
    }

    /// Every sized cell twice, invisible: at its natural width, and offered the grid's width (a
    /// cell that takes all of it stretches).
    var measuring: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(items.enumerated()), id: \.offset) { r, item in
                if case .row(let row) = item {
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { c, cell in
                        if !(cell is GridCellUnsized) {
                            AnyView(cell)
                                .fixedSize()
                                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width in
                                    if natural["\(r).\(c)"] != width { natural["\(r).\(c)"] = width }
                                }
                            AnyView(cell)
                                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width in
                                    if offered["\(r).\(c)"] != width { offered["\(r).\(c)"] = width }
                                }
                        }
                    }
                }
            }
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onGeometryChange(for: CGPoint.self, of: { $0.frame(in: .global).origin }) { origin in
            if measuringOrigin != origin { measuringOrigin = origin }
        }
    }
}

/// Where the Grid's invisible measuring copies (above) sit on screen: the grid's top-left. A cell
/// that reports its frame there is a copy. (A flag in the environment can't tell them apart: the
/// copies are the same view values as the drawn cells, and SkipFuseUI keeps one state per value.)
struct GridMeasuringOriginKey: EnvironmentKey {
    static let defaultValue: CGPoint? = nil
}

extension EnvironmentValues {
    var gridMeasuringOrigin: CGPoint? {
        get { self[GridMeasuringOriginKey.self] }
        set { self[GridMeasuringOriginKey.self] = newValue }
    }
}

extension View {
    /// `onGeometryChange(for: CGRect.self) { $0.frame(in: .global) }` for a Grid cell: the frame of
    /// the drawn cell only, never of the Grid's measuring copies (Die Tabelle's drop targets). A
    /// cell in the grid's first column would be skipped too; Die Tabelle's are the row labels.
    func onGlobalFrameChange(_ action: @escaping (CGRect) -> Void) -> some View {
        modifier(GlobalFrameReporter(action: action))
    }
}

struct GlobalFrameReporter: ViewModifier {
    let action: (CGRect) -> Void
    @Environment(\.gridMeasuringOrigin) var copiesAt

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { frame in
            // By x alone: while a cover slides in, the copies' reports run ahead of the origin's.
            if let copiesAt, abs(frame.minX - copiesAt.x) < 0.5 { return }
            action(frame)
        }
    }
}

/// SkipFuseUI's `Alignment(horizontal:vertical:)` isn't public: pick the named one.
func gridAlignment(_ h: HorizontalAlignment, _ v: VerticalAlignment) -> Alignment {
    switch (h, v) {
    case (.leading, .top): .topLeading
    case (.leading, .bottom): .bottomLeading
    case (.leading, .firstTextBaseline): .leadingFirstTextBaseline
    case (.leading, .lastTextBaseline): .leadingLastTextBaseline
    case (.leading, _): .leading
    case (.trailing, .top): .topTrailing
    case (.trailing, .bottom): .bottomTrailing
    case (.trailing, .firstTextBaseline): .trailingFirstTextBaseline
    case (.trailing, .lastTextBaseline): .trailingLastTextBaseline
    case (.trailing, _): .trailing
    case (_, .top): .top
    case (_, .bottom): .bottom
    case (_, .firstTextBaseline): .centerFirstTextBaseline
    case (_, .lastTextBaseline): .centerLastTextBaseline
    default: .center
    }
}

enum GridItemContent {
    case row(GridRow)
    case spanning(AnyView)
}

struct GridRow: View {
    let alignment: VerticalAlignment?
    let cells: [any View]
    var opacity: Double = 1

    init<Content: View>(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.cells = gridFlatten(content())
    }

    /// On iOS a modifier on a row applies to each of its cells; opacity is the one shared files use.
    func opacity(_ value: Double) -> GridRow {
        var row = self
        row.opacity *= value
        return row
    }

    /// Outside a Grid: the cells side by side.
    var body: some View {
        HStack(alignment: alignment ?? .center) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in AnyView(cell) }
        }
        .opacity(opacity)
    }
}

/// `gridCellUnsizedAxes`: the cell takes its column's width (and, vertically, no height) without
/// widening the column. Shared files use it for an empty corner cell.
struct GridCellUnsized: View {
    let content: any View
    let axes: Axis.Set
    var body: some View { AnyView(content) }
}

extension View {
    func gridCellUnsizedAxes(_ axes: Axis.Set) -> GridCellUnsized {
        GridCellUnsized(content: self, axes: axes)
    }
}

/// The views a ViewBuilder block produced, with the containers SkipFuseUI builds for
/// `ForEach`, `if`, `if/else` and several children taken apart, so a grid can see its rows and
/// a row its cells.
@MainActor protocol GridFlattening {
    var gridChildren: [any View] { get }
}

@MainActor func gridFlatten(_ view: any View) -> [any View] {
    if let container = view as? GridFlattening {
        return container.gridChildren.flatMap(gridFlatten)
    }
    return [view]
}

extension TupleView: GridFlattening {
    var gridChildren: [any View] { Mirror(reflecting: self).descendant("views") as? [any View] ?? [] }
}

extension AnyView: GridFlattening {
    var gridChildren: [any View] { (Mirror(reflecting: self).descendant("view") as? any View).map { [$0] } ?? [] }
}

extension ForEach: GridFlattening where Content: View {
    var gridChildren: [any View] { data.map { content($0) } }
}

extension Optional: GridFlattening where Wrapped: View {
    var gridChildren: [any View] { map { [$0] } ?? [] }
}

extension EmptyView: GridFlattening {
    var gridChildren: [any View] { [] }
}
#endif

#if os(Android)
/// SkipFuseUI has no `ContentUnavailableView`: the symbol and title, centred and grey, and iOS's
/// description line under them (the shared `WhatsNewView`'s and the Library's empty states). The
/// builder forms (a custom label, a description, actions: Dein Weg, the placement history) draw
/// the same way.
struct ContentUnavailableView<Label: View, Description: View, Actions: View>: View {
    let label: Label
    let description: Description
    let actions: Actions

    init(@ViewBuilder label: () -> Label, @ViewBuilder description: () -> Description,
         @ViewBuilder actions: () -> Actions) {
        self.label = label()
        self.description = description()
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: 10) {
            label
                .font(.headline)
                .foregroundStyle(.secondary)
            description
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            actions
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}

extension ContentUnavailableView where Actions == EmptyView {
    init(@ViewBuilder label: () -> Label, @ViewBuilder description: () -> Description) {
        self.init(label: label, description: description, actions: { EmptyView() })
    }
}

extension ContentUnavailableView where Label == ContentUnavailableLabel, Description == ContentUnavailableDescription,
                                       Actions == EmptyView {
    init(_ title: String, systemImage: String, description: Text? = nil) {
        self.init(label: { ContentUnavailableLabel(title: title, systemImage: systemImage) },
                  description: { ContentUnavailableDescription(text: description) },
                  actions: { EmptyView() })
    }
}

/// The plain form's label: the symbol (hidden from TalkBack) over the title.
struct ContentUnavailableLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
        }
    }
}

struct ContentUnavailableDescription: View {
    let text: Text?

    var body: some View {
        if let text { text }
    }
}
#endif

#if os(Android)
/// SwiftUI's `.toggleStyle(.button)` (a toggle drawn as a pressed/unpressed button), unavailable in
/// SkipFuseUI, whose `toggleStyle` ignores every style anyway: the toggle stays a Material switch
/// with its label (Zahlen-Diktat's "Langsam · Slow").
struct ButtonToggleStyleShim {
    static let button = ButtonToggleStyleShim()
}

extension View {
    func toggleStyle(_ style: ButtonToggleStyleShim) -> some View { self }
}
#endif

#if os(Android)
extension View {
    /// SkipFuseUI marks `safeAreaInset` unavailable. The placement check and the onboarding wizard
    /// pin their buttons under a ScrollView with it: here the bar sits in a VStack below (or above)
    /// the content instead, which takes the rest of the height. Same signature, so it shadows the
    /// unavailable one.
    func safeAreaInset(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> any View) -> some View {
        let inset = AnyView(content())
        return VStack(spacing: spacing ?? 0) {
            if edge == .top { inset }
            self.frame(maxHeight: .infinity)
            if edge == .bottom { inset }
        }
    }
}
#endif

/// The story overlay's picture previews (`GeneratingStoryView`): iOS passes Core Graphics bitmaps
/// while a picture is drawn. Android draws no story pictures, so these only let the file compile.
#if os(Android)
typealias CGImage = UIImage

extension Image {
    init(decorative image: CGImage, scale: CGFloat) {
        self.init(uiImage: image)
    }
}
#endif

extension View {
    /// iOS names a screen in its memory readings (MemoryDiagnostics); Android keeps none.
    func memoryContext(_ value: String) -> some View { self }
}

/// iOS's voice by its iOS name, for linked screens that say a word aloud (the preposition and
/// verb cards' speaker buttons): Android's voice, `GermanVoicePlayer`.
@MainActor
final class SpeechService {
    static let shared = SpeechService()

    func speak(_ text: String, slow: Bool = false) {
        GermanVoicePlayer.shared.speak(text, slow: slow, onWord: { _ in }, onFinish: {})
    }

    /// The story quiz's replay: `onFinish` when the voice really ends (or is stopped).
    func speak(_ text: String, onFinish: @escaping () -> Void) {
        GermanVoicePlayer.shared.speak(text, slow: false, onWord: { _ in }, onFinish: onFinish)
    }

    func stop() { GermanVoicePlayer.shared.stop() }
}

#if os(Android)
/// SkipFuseUI marks DatePicker's date-range inits unavailable (the Deutschkurs editors' "not after
/// today" and "not before the start"): the same picker without the range.
extension DatePicker where Label == Text {
    init(_ title: String, selection: Binding<Date>, in range: PartialRangeThrough<Date>,
         displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) {
        self.init(title, selection: selection, displayedComponents: displayedComponents)
    }

    init(_ title: String, selection: Binding<Date>, in range: PartialRangeFrom<Date>,
         displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) {
        self.init(title, selection: selection, displayedComponents: displayedComponents)
    }
}
#endif
