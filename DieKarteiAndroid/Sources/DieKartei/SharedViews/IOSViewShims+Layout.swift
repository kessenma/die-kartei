// More of IOSViewShims.swift: SwiftUI's custom `Layout`, `Canvas` and `keyframeAnimator`, which
// SkipUI doesn't have, and a few unavailable members, for the iOS view files linked into this
// folder (the Kasus drills: option grid, word flow, dot strip, task drawings). Android-only: the
// iOS target never compiles this file, and the Skip project's Darwin build has SwiftUI's own.

import SwiftUI
@testable import DieKarteiCore

#if os(Android)

// MARK: - Layout

/// SwiftUI's `Layout`, for layouts with no cache (`cache: inout ()`), which is every shared one.
/// `KasusWordFlow { … }` builds a `LayoutHost`: it measures each child the layout asks about at
/// its natural size (and, for a word wider than the line, at the width offered), runs the
/// layout's own `sizeThatFits` and `placeSubviews` on those sizes, and draws each child at its
/// place with `offset` in a top-leading `ZStack`. Until every size is in it draws the children
/// still to measure, invisible.
protocol Layout {
    typealias Subviews = LayoutSubviews
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ())
}

extension Layout {
    @MainActor
    func callAsFunction<V: View>(@ViewBuilder _ content: () -> V) -> LayoutHost {
        // Two builds of the children: one to measure, one to draw. A view value drawn in the
        // measuring pass and then placed drew nothing the second time.
        LayoutHost(layout: self, children: gridFlatten(content()), measured: gridFlatten(content()))
    }
}

/// What the layout asked for and where it put things, collected during one pass.
final class LayoutPass {
    /// Measured sizes: \"i\" natural, \"i@w\" at width w.
    let sizes: [String: CGSize]
    var requests: [LayoutMeasure] = []
    var placements: [Int: LayoutPlacement] = [:]

    init(sizes: [String: CGSize]) {
        self.sizes = sizes
    }

    func request(_ m: LayoutMeasure) {
        if !requests.contains(m) { requests.append(m) }
    }
}

struct LayoutMeasure: Hashable {
    let index: Int
    /// Nil: the natural size.
    let width: CGFloat?

    var key: String { width.map { "\(index)@\(Int($0.rounded()))" } ?? "\(index)" }
}

struct LayoutPlacement {
    let x: CGFloat
    let y: CGFloat
    let width: CGFloat?
    let height: CGFloat?
}

struct LayoutSubviews: RandomAccessCollection {
    let pass: LayoutPass
    let count: Int

    var startIndex: Int { 0 }
    var endIndex: Int { count }
    subscript(position: Int) -> LayoutSubview { LayoutSubview(pass: pass, index: position) }
}

struct LayoutSubview {
    let pass: LayoutPass
    let index: Int

    /// Its natural size (as `fixedSize()` measures it), or for a finite width narrower than that,
    /// its size wrapped at that width. Zero until measured.
    func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        let natural = LayoutMeasure(index: index, width: nil)
        pass.request(natural)
        guard let size = pass.sizes[natural.key] else { return .zero }
        guard let width = proposal.width, width.isFinite, width < size.width - 0.5 else { return size }
        let wrapped = LayoutMeasure(index: index, width: max(1, width))
        pass.request(wrapped)
        return pass.sizes[wrapped.key] ?? CGSize(width: width, height: size.height)
    }

    func place(at position: CGPoint, anchor: UnitPoint = .topLeading, proposal: ProposedViewSize) {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        let size = (width != nil && height != nil) ? CGSize(width: width!, height: height!)
            : (pass.sizes[LayoutMeasure(index: index, width: nil).key] ?? .zero)
        pass.placements[index] = LayoutPlacement(x: position.x - anchor.x * size.width,
                                                 y: position.y - anchor.y * size.height,
                                                 width: width, height: height)
    }
}

/// The view a `Layout` builds (see `Layout`). It fills the width it's offered and draws the
/// layout's content at the top leading corner of it.
struct LayoutHost: View {
    let layout: any Layout
    let children: [any View]
    /// The same children built again, for the measuring pass.
    let measured: [any View]

    @State var available: CGFloat = 0
    @State var sizes: [String: CGSize] = [:]

    struct Plan {
        let size: CGSize
        let placements: [Int: LayoutPlacement]
        let requests: [LayoutMeasure]
    }

    func plan() -> Plan {
        let pass = LayoutPass(sizes: sizes)
        let subviews = LayoutSubviews(pass: pass, count: children.count)
        var cache: () = ()
        let proposal = ProposedViewSize(width: available, height: nil)
        let size = layout.sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
        layout.placeSubviews(in: CGRect(origin: .zero, size: size), proposal: proposal, subviews: subviews, cache: &cache)
        return Plan(size: size, placements: pass.placements, requests: pass.requests)
    }

    var body: some View {
        let plan = available > 0 ? plan() : nil
        let pending = plan.map { p in p.requests.filter { sizes[$0.key] == nil } } ?? []
        Group {
            if let plan, pending.isEmpty {
                ZStack(alignment: .topLeading) {
                    ForEach(Array(children.indices), id: \.self) { i in
                        if let p = plan.placements[i] {
                            AnyView(children[i])
                                .frame(width: p.width, height: p.height)
                                .offset(x: p.x, y: p.y)
                        }
                    }
                }
                .frame(width: plan.size.width, height: plan.size.height, alignment: .topLeading)
                // Its own identity: drawn in the measuring branch's slot, the children kept that
                // branch's opacity 0 and accessibility hiding.
                .id("placed")
            } else {
                // In the flow rather than a background, so the children get room to lay out (a
                // zero-height host's background measured them as nothing); held at the offered
                // width so a wide child can't widen the host.
                measuring(pending)
                    .frame(width: available > 0 ? available : nil, alignment: .topLeading)
                    .clipped()
                    .id("measuring")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width in
            if abs(width - available) > 0.5 { available = width }
        }
    }

    /// The children still to measure, invisible.
    func measuring(_ requests: [LayoutMeasure]) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(requests, id: \.self) { m in
                if measured.indices.contains(m.index) {
                    measuredChild(m)
                }
            }
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A child at its natural size (or wrapped at a narrower width a layout proposed). The size
    /// is read on the child itself, inside `fixedSize()`: read outside it, SkipUI reported a
    /// padded chip as zero wide.
    @ViewBuilder
    func measuredChild(_ m: LayoutMeasure) -> some View {
        let child = AnyView(measured[m.index])
            .onGeometryChange(for: CGSize.self, of: { $0.size }) { size in
                guard size.width > 0 || size.height > 0, sizes[m.key] != size else { return }
                sizes[m.key] = size
            }
        if let width = m.width {
            child.frame(width: width).fixedSize(horizontal: false, vertical: true)
        } else {
            child.fixedSize()
        }
    }
}

// MARK: - Canvas

/// SwiftUI's `GraphicsContext`, as far as the shared drawings use it: fills and strokes of a
/// `Path` in one colour. Each call is recorded; `Canvas` draws them as shapes.
struct GraphicsContext {
    enum Shading {
        case color(Color)
    }

    enum Operation {
        case fill(Path, Color)
        case stroke(Path, Color, StrokeStyle)
    }

    final class Recording {
        var operations: [Operation] = []
    }

    let recording: Recording

    func fill(_ path: Path, with shading: Shading, style: FillStyle = FillStyle()) {
        guard case .color(let color) = shading else { return }
        recording.operations.append(.fill(path, color))
    }

    func stroke(_ path: Path, with shading: Shading, style: StrokeStyle) {
        guard case .color(let color) = shading else { return }
        recording.operations.append(.stroke(path, color, style))
    }

    func stroke(_ path: Path, with shading: Shading, lineWidth: CGFloat = 1) {
        stroke(path, with: shading, style: StrokeStyle(lineWidth: lineWidth))
    }
}

/// SwiftUI's `Canvas`: runs the renderer at the size the view is given and draws what it
/// recorded, in order, as `Path` shapes (SkipUI draws a `Path` as a Compose path).
struct Canvas: View {
    let renderer: (inout GraphicsContext, CGSize) -> Void

    @State var size: CGSize = .zero

    init(opaque: Bool = false, rendersAsynchronously: Bool = false,
         renderer: @escaping (inout GraphicsContext, CGSize) -> Void) {
        self.renderer = renderer
    }

    var operations: [GraphicsContext.Operation] {
        guard size.width > 0, size.height > 0 else { return [] }
        var context = GraphicsContext(recording: GraphicsContext.Recording())
        renderer(&context, size)
        return context.recording.operations
    }

    var body: some View {
        let operations = self.operations
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(Array(operations.indices), id: \.self) { i in
                switch operations[i] {
                case .fill(let path, let color):
                    path.fill(color)
                case .stroke(let path, let color, let style):
                    path.stroke(color, style: style)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGSize.self, of: { $0.size }) { new in
            if new != size { size = new }
        }
    }
}

// MARK: - Unavailable members

extension UIImage {
    /// Unavailable in SkipFuseUI: no image is looked up by name here, as for an asset that isn't
    /// shipped on iOS (the grammar task drawings fall back to their vector).
    convenience init?(named name: String) {
        return nil
    }
}

extension EnvironmentValues {
    /// Unavailable in SkipFuseUI (typed `Any`): the default text size, so rows keep their drawings.
    var dynamicTypeSize: DynamicTypeSize {
        get { .large }
        set {}
    }
}

/// `.pickerStyle(.inline)` (a picker's options listed in place), unavailable in SkipFuseUI: the
/// picker keeps its default look (as `.toggleStyle(.button)` in IOSViewShims.swift).
struct InlinePickerStyleShim {
    static let inline = InlinePickerStyleShim()
}

extension View {
    func pickerStyle(_ style: InlinePickerStyleShim) -> some View { self }
}

extension View {
    /// `.dynamicTypeSize(...DynamicTypeSize.xLarge)` (cap the text size), unavailable in
    /// SkipFuseUI: Android keeps the system's size (the story player's step bar).
    func dynamicTypeSize(_ range: PartialRangeThrough<DynamicTypeSize>) -> some View { self }
}

extension View {
    /// Missing in SkipFuseUI: the stack sizes its children in its own order (the drill shell's
    /// answer panel still sits under the hero, which scrolls).
    func layoutPriority(_ value: Double) -> some View { self }
}

extension Text {
    /// Unavailable in SkipFuseUI; its `tracking` is the nearest (spacing between the letters).
    func kerning(_ kerning: CGFloat) -> Text { tracking(kerning) }
}

extension View {
    @_disfavoredOverload
    func kerning(_ kerning: CGFloat) -> some View { self }
}

extension InsettableShape {
    /// One reading for `.strokeBorder(color, style:)`, as `strokeBorder(_:lineWidth:)` in
    /// IOSViewShims.swift.
    func strokeBorder(_ color: Color, style: StrokeStyle, antialiased: Bool = true) -> some View {
        strokeBorder(AnyShapeStyle(color), style: style, antialiased: antialiased)
    }
}

extension Shape {
    /// One reading for `.fill(color.opacity(x))`: SkipFuseUI's `Color.opacity` and
    /// `ShapeStyle.opacity` make it ambiguous (as `strokeBorder` in IOSViewShims.swift).
    func fill(_ color: Color, style: FillStyle = FillStyle()) -> some View {
        fill(AnyShapeStyle(color), style: style)
    }
}

// MARK: - AttributedString

extension Range where Bound == AttributedString.Index {
    /// Foundation's `Range(NSRange, in: AttributedString)`, missing from Android's Foundation:
    /// the UTF-16 range found in the plain string, then the same characters in the attributed one.
    init?(_ range: NSRange, in attributed: AttributedString) {
        let string = String(attributed.characters)
        guard let r = Range<String.Index>(range, in: string) else { return nil }
        let lower = string.distance(from: string.startIndex, to: r.lowerBound)
        let upper = string.distance(from: string.startIndex, to: r.upperBound)
        let start = attributed.index(attributed.startIndex, offsetByCharacters: lower)
        let end = attributed.index(attributed.startIndex, offsetByCharacters: upper)
        self = start..<end
    }
}

extension AttributeScopes {
    /// The SwiftUI text attributes SkipFuseUI doesn't have, so shared files that set them compile.
    /// Skip's `Text` doesn't draw them: a range with a background colour shows without its wash.
    struct AndroidShimAttributes: AttributeScope {
        let backgroundColor: BackgroundColorAttribute

        enum BackgroundColorAttribute: AttributedStringKey {
            typealias Value = Color
            static let name = "SwiftUI.BackgroundColor"
        }
    }
}

extension AttributeDynamicLookup {
    subscript<T: AttributedStringKey>(dynamicMember keyPath: KeyPath<AttributeScopes.AndroidShimAttributes, T>) -> T {
        self[T.self]
    }
}

// MARK: - Angle

extension Angle {
    /// SwiftUI's `Angle + Angle` (SkipFuseUI's `+` takes a stride).
    static func + (lhs: Angle, rhs: Angle) -> Angle { .radians(lhs.radians + rhs.radians) }
    static func - (lhs: Angle, rhs: Angle) -> Angle { .radians(lhs.radians - rhs.radians) }
}

// MARK: - Scroll indicators

extension View {
    /// Unavailable in SkipFuseUI (Compose draws no indicators to flash). Same signature, so it
    /// shadows the unavailable one.
    func scrollIndicatorsFlash(onAppear: Bool) -> some View { self }
}

// MARK: - keyframeAnimator

/// SwiftUI's `SpringKeyframe`, only so a keyframe block compiles: `keyframeAnimator` below
/// doesn't animate.
struct SpringKeyframe<Value> {
    init(_ to: Value, duration: TimeInterval? = nil) {}
}

@resultBuilder
enum KeyframesShimBuilder {
    static func buildBlock(_ parts: Any...) -> Int { parts.count }
}

extension View {
    /// SkipUI has no keyframe animation: the content is drawn at the initial value (the right
    /// answer's little pop doesn't play; the fill and the checkmark still show it).
    func keyframeAnimator<Value, T: Equatable, V: View>(
        initialValue: Value, trigger: T,
        @ViewBuilder content: @escaping (Self, Value) -> V,
        @KeyframesShimBuilder keyframes: @escaping (Value) -> Int
    ) -> some View {
        content(self, initialValue)
    }
}

#endif
