//
//  PencilBoard.swift
//  german-ai-flashcards
//
//  The state a Pencil surface shares between its canvas and the rail beside it: the tool, the pen
//  (ink, colour, thickness), the wrist guard, and whether there is anything to undo or redo. The
//  screen owns one; the canvas attaches to it in `makeUIView` and detaches when it is torn down.
//
//  The tool always starts on the pen and is never kept, so a sheet is never reopened with the
//  eraser in hand. The pen and the wrist guard are kept, for every Pencil surface at once.
//
//  Compiles on the Mac, where there is no canvas to attach and the rail is never shown.
//  See docs/SCHREIBBLATT.md ▸ Pencil controls.
//

import Observation
import SwiftUI
#if canImport(UIKit)
import PencilKit
import UIKit
#endif

enum PencilTool {
    case pen, highlighter, eraser
}

/// The eraser's size, in points of the page. Kept for every surface. PencilKit's sizeable eraser
/// (`fixedWidthBitmap`) runs from 16.4 to 80.4 points; the plain `bitmap` one ignores a width
/// (its valid range reads 0...0), which is why the sizes once all came out the same.
enum PencilEraserSize: String, CaseIterable, Identifiable {
    case small, medium, large, huge

    var id: String { rawValue }

    var width: Double {
        switch self {
        case .small: 16.4
        case .medium: 26
        case .large: 44
        case .huge: 72
        }
    }

    var title: String {
        switch self {
        case .small: "Klein"
        case .medium: "Mittel"
        case .large: "Groß"
        case .huge: "Riesig"
        }
    }

    var english: String {
        switch self {
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large"
        case .huge: "Huge"
        }
    }

    static let key = "pencil.eraserSize"

    static var stored: PencilEraserSize {
        UserDefaults.standard.string(forKey: key).flatMap(PencilEraserSize.init(rawValue:)) ?? .medium
    }
}

/// The highlighter: PencilKit's marker, see-through, in its own colours. A tool of its own beside
/// the pen, so switching between writing and marking is one tap and each keeps its colour.
struct PencilHighlighter: Equatable {
    enum Shade: String, CaseIterable, Identifiable {
        case yellow, green, pink, blue

        var id: String { rawValue }

        var title: String {
            switch self {
            case .yellow: "Gelb"
            case .green: "Grün"
            case .pink: "Pink"
            case .blue: "Blau"
            }
        }

        var english: String {
            switch self {
            case .yellow: "Yellow"
            case .green: "Green"
            case .pink: "Pink"
            case .blue: "Blue"
            }
        }

        /// sRGB as it looks on the paper. Already light, so the same on light and dark paper.
        var rgb: (red: Double, green: Double, blue: Double) {
            switch self {
            case .yellow: (1.00, 0.86, 0.10)
            case .green: (0.45, 0.86, 0.35)
            case .pink: (1.00, 0.45, 0.72)
            case .blue: (0.40, 0.72, 1.00)
            }
        }

        var color: Color { Color(red: rgb.red, green: rgb.green, blue: rgb.blue) }
    }

    var shade: Shade = .yellow
    var weight: PencilPen.Weight = .medium

    private static let shadeKey = "pencil.highlighter.shade"
    private static let weightKey = "pencil.highlighter.weight"

    static var stored: PencilHighlighter {
        let defaults = UserDefaults.standard
        return PencilHighlighter(
            shade: defaults.string(forKey: shadeKey).flatMap(Shade.init(rawValue:)) ?? .yellow,
            weight: defaults.string(forKey: weightKey).flatMap(PencilPen.Weight.init(rawValue:)) ?? .medium
        )
    }

    func store() {
        UserDefaults.standard.set(shade.rawValue, forKey: Self.shadeKey)
        UserDefaults.standard.set(weight.rawValue, forKey: Self.weightKey)
    }
}

/// What the pen writes with. PencilKit's own inks only: it has no way to load a brush of ours, so
/// there is nothing to download and nothing to license.
struct PencilPen: Equatable {
    enum Ink: String, CaseIterable, Identifiable {
        case pen, fountainPen, pencil, fineliner

        var id: String { rawValue }

        var title: String {
            switch self {
            case .pen: "Kugelschreiber"
            case .fountainPen: "Füller"
            case .pencil: "Bleistift"
            case .fineliner: "Fineliner"
            }
        }

        var english: String {
            switch self {
            case .pen: "Ballpoint"
            case .fountainPen: "Fountain pen"
            case .pencil: "Pencil"
            case .fineliner: "Fineliner"
            }
        }

        var systemImage: String {
            switch self {
            case .pen: "pencil.tip"
            case .fountainPen: "signature"
            case .pencil: "pencil"
            case .fineliner: "pencil.line"
            }
        }
    }

    /// A colour as it is chosen. On dark paper the canvas draws in the dark appearance, where
    /// PencilKit shows every ink lighter: the black pen writes white there, and yellow, which would
    /// vanish on white paper, is offered. Strokes keep their light-appearance colour, so a sheet
    /// written on dark paper still prints as dark ink on white.
    enum Shade: String, CaseIterable, Identifiable {
        case black, blue, red, yellow

        var id: String { rawValue }

        /// The colours offered on this paper.
        static func offered(onDark: Bool) -> [Shade] {
            onDark ? [.black, .yellow, .blue, .red] : [.black, .blue, .red]
        }

        func title(onDark: Bool) -> String {
            switch self {
            case .black: onDark ? "Weiß" : "Schwarz"
            case .blue: "Blau"
            case .red: "Rot"
            case .yellow: "Gelb"
            }
        }

        func english(onDark: Bool) -> String {
            switch self {
            case .black: onDark ? "White" : "Black"
            case .blue: "Blue"
            case .red: "Red"
            case .yellow: "Yellow"
            }
        }

        /// sRGB, as it looks on the paper: light paper (what the ink is stored as) or dark.
        func rgb(onDark: Bool) -> (red: Double, green: Double, blue: Double) {
            switch (self, onDark) {
            case (.black, false): (0.08, 0.08, 0.10)
            case (.black, true): (0.95, 0.95, 0.95)
            case (.blue, false): (0.05, 0.27, 0.78)
            case (.blue, true): (0.45, 0.66, 1.00)
            case (.red, false): (0.80, 0.10, 0.12)
            case (.red, true): (1.00, 0.45, 0.45)
            case (.yellow, false): (0.78, 0.58, 0.00)
            case (.yellow, true): (1.00, 0.85, 0.20)
            }
        }

        func color(onDark: Bool) -> Color {
            let rgb = rgb(onDark: onDark)
            return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
        }
    }

    enum Weight: String, CaseIterable, Identifiable {
        case fine, medium, bold

        var id: String { rawValue }

        var title: String {
            switch self {
            case .fine: "Fein"
            case .medium: "Mittel"
            case .bold: "Dick"
            }
        }

        var english: String {
            switch self {
            case .fine: "Fine"
            case .medium: "Medium"
            case .bold: "Thick"
            }
        }

        /// Times the ink's own default width.
        var factor: Double {
            switch self {
            case .fine: 0.6
            case .medium: 1
            case .bold: 1.7
            }
        }
    }

    var ink: Ink = .pen
    var shade: Shade = .black
    var weight: Weight = .medium

    static let inkKey = "pencil.ink"
    static let shadeKey = "pencil.shade"
    static let weightKey = "pencil.weight"

    static var stored: PencilPen {
        let defaults = UserDefaults.standard
        return PencilPen(
            ink: defaults.string(forKey: inkKey).flatMap(Ink.init(rawValue:)) ?? .pen,
            shade: defaults.string(forKey: shadeKey).flatMap(Shade.init(rawValue:)) ?? .black,
            weight: defaults.string(forKey: weightKey).flatMap(Weight.init(rawValue:)) ?? .medium
        )
    }

    func store() {
        let defaults = UserDefaults.standard
        defaults.set(ink.rawValue, forKey: Self.inkKey)
        defaults.set(shade.rawValue, forKey: Self.shadeKey)
        defaults.set(weight.rawValue, forKey: Self.weightKey)
    }
}

/// The wrist guard's rule (`PalmGuardRecognizer` applies it), kept apart so the tests can hold it.
enum PalmGuard {
    /// After the Pencil lifts, the hand is still coming off the glass for about this long: the
    /// default for the gear's slider. Short, because with two-finger scrolling a lone hand cannot
    /// scroll anyway: this catches a hand and a stray finger together, and should not hold up a
    /// deliberate scroll after a word. One-finger scrolling may want it longer.
    static let afterPencil: TimeInterval = 0.25
    /// What iPads report for a fingertip pressed flat runs to about 42 points (it comes in steps of
    /// about 10.4); a palm or the side of a hand is well past 50. At 30, two fingers scrolling were
    /// taken for a hand and the page would not move.
    static let handRadius: CGFloat = 50

    static func blocks(guarding: Bool, pencilDown: Bool, sincePencil: TimeInterval, radius: CGFloat,
                       pause: TimeInterval = afterPencil) -> Bool {
        guard guarding else { return false }
        return pencilDown || sincePencil < pause || radius > handRadius
    }
}

/// The settings behind the gear on the rail: how the wrist guard behaves, what a squeeze of the
/// Pencil does, and the finger taps. Kept for every Pencil surface at once.
///
/// There is no double-tap setting: the double-tap was dropped after testing on a device, and the
/// canvas leaves it alone.
struct PencilPrefs: Equatable {
    /// What a squeeze does (`PencilBoard.perform`).
    enum Action: String, CaseIterable, Identifiable {
        case undo, redo, eraser, nextColour, nextWidth, penPicker, nextTable, off

        var id: String { rawValue }

        var title: String {
            switch self {
            case .undo: "Rückgängig"
            case .redo: "Wiederholen"
            case .eraser: "Radierer an/aus"
            case .nextColour: "Farbe wechseln"
            case .nextWidth: "Stärke wechseln"
            case .penPicker: "Stiftauswahl"
            // Also the next word in Diktat's table (`DiktatTableView`), which offers its rows as pages.
            case .nextTable: "Weiter"
            case .off: "Aus"
            }
        }

        var english: String {
            switch self {
            case .undo: "Undo"
            case .redo: "Redo"
            case .eraser: "Eraser on/off"
            case .nextColour: "Next colour"
            case .nextWidth: "Next thickness"
            case .penPicker: "Pen picker"
            case .nextTable: "Next table or word"
            case .off: "Off"
            }
        }
    }

    /// How long after the Pencil lifts a finger touch is still taken for the hand coming off.
    var guardPause: Double = PalmGuard.afterPencil
    /// With the wrist guard on: scrolling takes two fingers (a resting hand can never move the
    /// page) or one (quicker, and the guard still ignores a hand-sized touch).
    var twoFingerScroll = true
    /// Apple Pencil Pro.
    var squeeze: Action = .eraser
    /// Two fingers tap to undo, three to redo.
    var fingerTaps = true
    /// Zurück and Weiter on the dock, on a screen with more than one place to write (the
    /// Schreibblatt's tables). Off saves the dock's room on a small screen.
    var pageButtons = true

    static let guardPauseRange: ClosedRange<Double> = 0...1

    private static let pauseKey = "pencil.guardPause"
    private static let twoFingerKey = "pencil.twoFingerScroll"
    private static let squeezeKey = "pencil.squeeze"
    private static let fingerTapsKey = "pencil.fingerTaps"
    private static let pageButtonsKey = "pencil.pageButtons"

    static var stored: PencilPrefs {
        let defaults = UserDefaults.standard
        var prefs = PencilPrefs()
        if let pause = defaults.object(forKey: pauseKey) as? Double {
            prefs.guardPause = min(max(pause, guardPauseRange.lowerBound), guardPauseRange.upperBound)
        }
        if let two = defaults.object(forKey: twoFingerKey) as? Bool { prefs.twoFingerScroll = two }
        if let squeeze = defaults.string(forKey: squeezeKey).flatMap(Action.init(rawValue:)) { prefs.squeeze = squeeze }
        if let taps = defaults.object(forKey: fingerTapsKey) as? Bool { prefs.fingerTaps = taps }
        if let pages = defaults.object(forKey: pageButtonsKey) as? Bool { prefs.pageButtons = pages }
        return prefs
    }

    func store() {
        let defaults = UserDefaults.standard
        defaults.set(guardPause, forKey: Self.pauseKey)
        defaults.set(twoFingerScroll, forKey: Self.twoFingerKey)
        defaults.set(squeeze.rawValue, forKey: Self.squeezeKey)
        defaults.set(fingerTaps, forKey: Self.fingerTapsKey)
        defaults.set(pageButtons, forKey: Self.pageButtonsKey)
    }
}

@MainActor
@Observable
final class PencilBoard {
    static let wristGuardKey = "pencil.wristGuard"
    /// Before the wrist guard there was a finger-drawing switch, its opposite.
    static let legacyFingerDrawsKey = "pencil.fingerDraws"

    var tool: PencilTool = .pen {
        didSet {
            if tool != .eraser { lastInk = tool }
            push()
        }
    }

    /// The pen or the highlighter, whichever was in hand before the eraser: where a squeeze set to
    /// the eraser goes back to.
    private(set) var lastInk: PencilTool = .pen

    var eraserSize: PencilEraserSize {
        didSet {
            UserDefaults.standard.set(eraserSize.rawValue, forKey: PencilEraserSize.key)
            // Choosing a size means erasing with it.
            if tool != .eraser { tool = .eraser }
            push()
        }
    }

    var highlighter: PencilHighlighter {
        didSet {
            highlighter.store()
            // Choosing a colour means marking with it.
            if tool != .highlighter { tool = .highlighter }
            push()
        }
    }

    var pen: PencilPen {
        didSet {
            pen.store()
            // Choosing a pen means writing with it.
            if tool != .pen { tool = .pen }
            push()
        }
    }

    /// The Atelier's brush (`PencilStudioBrush`): set by that screen only, never stored here, so
    /// the Schreibblatt and worksheets keep their plain pens. While set, the pen draws with it.
    var studioBrush: PencilStudioBrush? {
        didSet {
            if studioBrush != nil, tool != .pen { tool = .pen }
            push()
        }
    }

    /// The gear's settings.
    var prefs: PencilPrefs {
        didSet {
            prefs.store()
            push()
        }
    }

    /// On: only the Pencil writes, and a hand resting on the glass neither writes, scrolls nor
    /// taps. Off: a finger writes too, and scrolling takes two.
    var wristGuard: Bool {
        didSet {
            UserDefaults.standard.set(wristGuard, forKey: Self.wristGuardKey)
            push()
            guard wristGuard != oldValue else { return }
            announce(wristGuard
                     ? "Wrist guard on: only the Pencil writes. Scroll with "
                        + (prefs.twoFingerScroll ? "two fingers." : "one finger.")
                     : "Wrist guard off: a finger writes too.",
                     symbol: wristGuard ? "hand.raised.fill" : "hand.draw")
        }
    }

    /// A word beside the rail for a moment: what a squeeze just switched to, or the wrist guard.
    struct Notice: Equatable {
        let id = UUID()
        let text: String
        let symbol: String
    }

    private(set) var notice: Notice?
    /// Bumped to open the pen picker on the rail (a squeeze set to it).
    private(set) var penPickerRequest = 0

    func announce(_ text: String, symbol: String) {
        notice = Notice(text: text, symbol: symbol)
    }

    /// What a squeeze was set to do. Nothing on a finished page.
    func perform(_ action: PencilPrefs.Action) {
        guard !isLocked else { return }
        switch action {
        case .undo:
            undo()
        case .redo:
            redo()
        case .eraser:
            toggleEraser()
            switch tool {
            case .eraser: announce(String.bi("Radierer · Eraser"), symbol: "eraser")
            case .highlighter: announce(String.bi("Textmarker · Highlighter"), symbol: "highlighter")
            case .pen: announce(BilingualLabel.text(de: pen.ink.title, en: pen.ink.english), symbol: pen.ink.systemImage)
            }
        case .nextColour:
            // The colour of whatever is in hand: the highlighter's own, or the pen's.
            if tool == .highlighter {
                let shades = PencilHighlighter.Shade.allCases
                let next = shades[((shades.firstIndex(of: highlighter.shade) ?? -1) + 1) % shades.count]
                highlighter.shade = next
                announce(BilingualLabel.text(de: next.title, en: next.english), symbol: "highlighter")
            } else {
                let shades = PencilPen.Shade.offered(onDark: darkPaper)
                let next = shades[((shades.firstIndex(of: pen.shade) ?? -1) + 1) % shades.count]
                pen.shade = next
                announce(BilingualLabel.text(de: next.title(onDark: darkPaper), en: next.english(onDark: darkPaper)),
                         symbol: "paintpalette.fill")
            }
        case .nextWidth:
            let weights = PencilPen.Weight.allCases
            if tool == .highlighter {
                let next = weights[((weights.firstIndex(of: highlighter.weight) ?? -1) + 1) % weights.count]
                highlighter.weight = next
                announce(BilingualLabel.text(de: next.title, en: next.english), symbol: "lineweight")
            } else {
                let next = weights[((weights.firstIndex(of: pen.weight) ?? -1) + 1) % weights.count]
                pen.weight = next
                announce(BilingualLabel.text(de: next.title, en: next.english), symbol: "lineweight")
            }
        case .penPicker:
            if tool != .pen { tool = .pen }
            penPickerRequest += 1
        case .nextTable:
            guard let pages else { break }
            if pages.canGoOn {
                turnPage(1)
            } else {
                announce(String.bi("Letzte Tabelle · Last table"), symbol: "flag.checkered")
            }
        case .off:
            break
        }
    }

    /// A finished page: the canvas only scrolls and zooms, and the rail steps aside.
    var isLocked = false {
        didSet { push() }
    }

    /// The screen's paper is dark: colours are chosen as they look on it (`PencilPen.Shade`).
    var darkPaper = false {
        didSet { push() }
    }

    private(set) var canUndo = false
    private(set) var canRedo = false
    /// Strokes on the attached canvas right now, ahead of the debounced save; 0 when detached.
    /// What a screen asks before doing something that only makes sense on a blank page.
    private(set) var strokeCount = 0
    /// Where the pen's newest stroke landed, in the canvas's sheet space (the paper's own points,
    /// unzoomed); nil until one does. A screen that knows its paper reads where the learner is
    /// writing from it: the Schreibblatt's crib sheet marks that row. Highlighter strokes and
    /// erasing leave it alone.
    private(set) var lastStroke: CGRect?

    /// A screen with more than one place to write offers Zurück and Weiter on the dock (and a
    /// squeeze set to Nächste Tabelle): the Schreibblatt's writing tables. Nil: no such buttons.
    struct Pages: Equatable {
        /// The place being written, 1-based; nil when none is on screen.
        var current: Int?
        var count: Int
        var canGoBack: Bool
        var canGoOn: Bool
    }

    private(set) var pages: Pages?
    /// What Zurück (-1) and Weiter (+1) do; the screen that offered the pages sets it.
    @ObservationIgnored private var pageTurn: ((Int) -> Void)?

    /// One button a screen adds to the dock, after Zurück/Weiter (the Schreibblatt's Aufdecken on an
    /// Abruf sheet). Nil: none.
    struct ScreenAction: Equatable {
        var symbol: String
        /// What VoiceOver says: German with its English.
        var label: String
        /// Drawn lit, like the wrist guard when on.
        var isOn: Bool
    }

    private(set) var screenAction: ScreenAction?
    @ObservationIgnored private var screenActionPerform: (() -> Void)?

    func offerAction(_ action: ScreenAction?, perform: (() -> Void)?) {
        if screenAction != action { screenAction = action }
        screenActionPerform = perform
    }

    /// The screen's dock button. Nothing on a finished page.
    func performScreenAction() {
        guard !isLocked else { return }
        screenActionPerform?()
    }

    /// The pen's strokes, for a screen that reads them (the ink probe). Nil with no canvas.
    #if canImport(UIKit)
    var currentDrawing: PKDrawing? { canvas?.drawing }
    #endif

    /// Bumped whenever a scroll or zoom comes to rest (or the sheet is fitted again), so a screen
    /// that reads `visibleSheetRect` knows when to look again. Scrolling itself is not observed.
    private(set) var viewSettles = 0

    func offerPages(_ pages: Pages?, turn: ((Int) -> Void)?) {
        if self.pages != pages { self.pages = pages }
        pageTurn = turn
    }

    /// Zurück (-1) or Weiter (+1). Nothing on a finished page.
    func turnPage(_ step: Int) {
        guard !isLocked else { return }
        pageTurn?(step)
    }

    func viewSettled() { viewSettles &+= 1 }

    /// Where the paper is on screen, every frame of a scroll or zoom: what a screen drawing its own
    /// controls over the paper places them by (the Schreibblatt's Abruf table). A screen point is
    /// `sheet point × zoom − offset`, in the canvas's own coordinates.
    struct Viewport: Equatable {
        var offset: CGPoint
        var zoom: CGFloat
        /// The canvas's size on screen.
        var size: CGSize

        /// `rect` (sheet space) on screen.
        func onScreen(_ rect: CGRect) -> CGRect {
            CGRect(x: rect.minX * zoom - offset.x, y: rect.minY * zoom - offset.y,
                   width: rect.width * zoom, height: rect.height * zoom)
        }

        /// The part of the paper on screen, in sheet space.
        var visibleSheetRect: CGRect {
            guard zoom > 0 else { return .zero }
            return CGRect(x: offset.x / zoom, y: offset.y / zoom, width: size.width / zoom, height: size.height / zoom)
        }
    }

    /// Nil until a screen asks for it (`tracksViewport`): it changes every frame of a scroll, and
    /// only a view that reads it redraws.
    private(set) var viewport: Viewport?

    /// Publish `viewport`. Off by default.
    @ObservationIgnored var tracksViewport = false {
        didSet { if tracksViewport { canvasMoved() } }
    }

    init() {
        pen = PencilPen.stored
        highlighter = PencilHighlighter.stored
        eraserSize = PencilEraserSize.stored
        prefs = PencilPrefs.stored
        wristGuard = Self.storedWristGuard
    }

    /// The learner's choice; else the old finger switch turned around; else the system's "Only Draw
    /// with Apple Pencil", so the simulator and an iPad without a Pencil can still write. The
    /// first Pencil touch turns it on if nobody has chosen (`pencilSeen`).
    private static var storedWristGuard: Bool {
        let defaults = UserDefaults.standard
        if let stored = defaults.object(forKey: wristGuardKey) as? Bool { return stored }
        if let fingerDraws = defaults.object(forKey: legacyFingerDrawsKey) as? Bool { return !fingerDraws }
        #if canImport(UIKit)
        return UIPencilInteraction.prefersPencilOnlyDrawing
        #else
        return false
        #endif
    }

    func toggleEraser() {
        tool = tool == .eraser ? lastInk : .eraser
    }

    /// The canvas's delegate reports every change of the drawing here.
    func inkChanged(strokeCount: Int) {
        if self.strokeCount != strokeCount { self.strokeCount = strokeCount }
    }

    /// A new stroke joined the drawing (the surface reports its bounds in sheet space). Only the
    /// pen's count: a highlighter mark is not writing.
    func strokeLanded(_ bounds: CGRect) {
        guard tool == .pen, !bounds.isNull, !bounds.isEmpty else { return }
        lastStroke = bounds
    }

    /// A Pencil touched the canvas. Whoever writes with one wants their wrist ignored, so the guard
    /// comes on by itself, once, unless it was set by hand.
    func pencilSeen() {
        guard !wristGuard, UserDefaults.standard.object(forKey: Self.wristGuardKey) == nil else { return }
        wristGuard = true
    }

    #if canImport(UIKit)
    @ObservationIgnored private weak var canvas: PencilCanvasView?

    func attach(_ canvas: PencilCanvasView) {
        self.canvas = canvas
        // The other surface (the full-screen slide, say) may have changed them since this board was made.
        if wristGuard != Self.storedWristGuard { wristGuard = Self.storedWristGuard }
        // Reading them back must not change the tool in the learner's hand (a new page's canvas
        // attaches to the same board).
        let inHand = tool
        if pen != PencilPen.stored { pen = PencilPen.stored }
        if highlighter != PencilHighlighter.stored { highlighter = PencilHighlighter.stored }
        if eraserSize != PencilEraserSize.stored { eraserSize = PencilEraserSize.stored }
        if tool != inHand { tool = inHand }
        if prefs != PencilPrefs.stored { prefs = PencilPrefs.stored }
        canvas.onPencilAction = { [weak self] action in self?.perform(action) }
        canvas.onPencilSeen = { [weak self] in self?.pencilSeen() }
        canvas.onUndoStateChange = { [weak self] canUndo, canRedo in
            self?.canUndo = canUndo
            self?.canRedo = canRedo
        }
        push()
        canvas.refreshUndoState()
        strokeCount = canvas.drawing.strokes.count
        canvasMoved()
    }

    /// Only the canvas that is attached: a new page's canvas can be made before the old one goes.
    func detach(_ canvas: PencilCanvasView) {
        guard self.canvas === canvas else { return }
        canvas.onPencilAction = nil
        canvas.onPencilSeen = nil
        canvas.onUndoStateChange = nil
        self.canvas = nil
        canUndo = false
        canRedo = false
        strokeCount = 0
    }

    /// The canvas scrolled or zoomed (the surface calls this): the viewport, when a screen tracks it.
    func canvasMoved() {
        guard tracksViewport, let canvas, canvas.zoomScale > 0 else { return }
        let now = Viewport(offset: canvas.contentOffset, zoom: canvas.zoomScale, size: canvas.bounds.size)
        if viewport != now { viewport = now }
    }

    func undo() { canvas?.undo() }
    func redo() { canvas?.redo() }
    /// Everything off the page, as one step the learner can undo.
    func clear() { canvas?.clear() }

    /// The part of the paper on screen, in sheet space (the paper's own points, unzoomed); nil
    /// with no canvas attached. Read when asked, never observed: scrolling does not redraw a view
    /// (`viewSettles` says when to read it again).
    var visibleSheetRect: CGRect? {
        canvas.flatMap(PencilScroll.visibleSheetRect(of:))
    }

    /// The whole paper's height in sheet space (the content at zoom 1); nil with no canvas.
    /// With `visibleSheetRect`, what a resume point stores (docs/NAVIGATION.md ▸ Follow-ups).
    var sheetHeight: CGFloat? {
        guard let canvas, canvas.zoomScale > 0 else { return nil }
        return canvas.contentSize.height / canvas.zoomScale
    }

    /// Where the paper is on screen now, read when asked like `visibleSheetRect` (not observed,
    /// and without `tracksViewport`): what places the Spickzettel by default.
    var currentViewport: Viewport? {
        guard let canvas, canvas.zoomScale > 0, canvas.bounds.width > 0 else { return nil }
        return Viewport(offset: canvas.contentOffset, zoom: canvas.zoomScale, size: canvas.bounds.size)
    }

    /// Scrolls a sheet-space rect into view at the current zoom (`PencilScroll.offset`): its top
    /// `padding` below the top of the screen, or `centred` in the middle of it. The zoom is the
    /// learner's and stays. What the Schreibblatt's Weiter does, so a hand on the glass with the
    /// wrist guard on never has to scroll.
    func reveal(sheetRect rect: CGRect, padding: CGFloat = 20, centred: Bool = false, animated: Bool = true) {
        guard let canvas,
              let target = PencilScroll.offset(revealing: rect, in: canvas, padding: padding, centred: centred)
        else { return }
        canvas.setContentOffset(target, animated: animated)
    }

    /// The bounds of the pen's strokes that touch `rect` (sheet space), highlighter marks left
    /// out: what the Schreibblatt reads to tell a written table.
    func inkBounds(in rect: CGRect) -> [CGRect] {
        guard let canvas else { return [] }
        return canvas.drawing.strokes.compactMap { stroke in
            guard stroke.ink.inkType != .marker else { return nil }
            let bounds = stroke.renderBounds
            return bounds.intersects(rect) ? bounds : nil
        }
    }

    #if DEBUG
    /// DEBUG: strokes added to the drawing as if the pen had written them, one by one (the
    /// Schreibblatt's `-schreibblatt.debugStrokes` replay; the simulator has no Pencil).
    func debugWrite(_ stroke: PKStroke) {
        guard let canvas else { return }
        var drawing = canvas.drawing
        drawing.strokes.append(stroke)
        canvas.drawing = drawing
        // The canvas's delegate reports it; if this canvas did not, land it here.
        if lastStroke != stroke.renderBounds { strokeLanded(stroke.renderBounds) }
    }
    #endif

    private func push() {
        canvas?.darkPaper = darkPaper
        canvas?.prefs = prefs
        canvas?.pen = pen
        canvas?.highlighter = highlighter
        canvas?.studioBrush = studioBrush
        canvas?.eraserWidth = eraserSize.width
        canvas?.pencilTool = tool
        canvas?.wristGuard = wristGuard
        canvas?.isLocked = isLocked
    }
    #else
    func canvasMoved() {}
    func undo() {}
    func redo() {}
    func clear() {}
    var visibleSheetRect: CGRect? { nil }
    var sheetHeight: CGFloat? { nil }
    var currentViewport: Viewport? { nil }
    func reveal(sheetRect rect: CGRect, padding: CGFloat = 20, centred: Bool = false, animated: Bool = true) {}
    func inkBounds(in rect: CGRect) -> [CGRect] { [] }
    private func push() {}
    #endif
}

#if canImport(UIKit)
/// Scroll arithmetic in sheet space (the paper's own points, unzoomed), shared by the board's
/// reveal and the surface's snapping and refit.
@MainActor
enum PencilScroll {
    static func visibleSheetRect(of scroll: UIScrollView) -> CGRect? {
        guard scroll.zoomScale > 0, scroll.bounds.width > 0 else { return nil }
        let zoom = scroll.zoomScale
        return CGRect(x: scroll.contentOffset.x / zoom, y: scroll.contentOffset.y / zoom,
                      width: scroll.bounds.width / zoom, height: scroll.bounds.height / zoom)
    }

    /// The content offset that shows `rect`: its top `padding` below the top of the screen and,
    /// sideways, its left edge `padding` in only when it is not already all in view; or `centred`
    /// in the middle of the screen (sideways too when it fits across). Within the content.
    static func offset(revealing rect: CGRect, in scroll: UIScrollView, padding: CGFloat = 20,
                       centred: Bool = false) -> CGPoint? {
        guard scroll.zoomScale > 0, !rect.isNull else { return nil }
        let zoom = scroll.zoomScale
        let size = scroll.bounds.size
        var x = scroll.contentOffset.x
        let y: CGFloat
        let shownMinX = x / zoom
        let shownMaxX = shownMinX + size.width / zoom
        if centred {
            y = rect.midY * zoom - size.height / 2
            if rect.width * zoom <= size.width {
                x = rect.midX * zoom - size.width / 2
            } else if rect.minX < shownMinX || rect.maxX > shownMaxX {
                x = (rect.minX - padding) * zoom
            }
        } else {
            y = (rect.minY - padding) * zoom
            if rect.minX < shownMinX || rect.maxX > shownMaxX {
                x = (rect.minX - padding) * zoom
            }
        }
        return clamped(CGPoint(x: x, y: y), in: scroll)
    }

    /// A content offset kept within what the scroll view can show.
    static func clamped(_ offset: CGPoint, in scroll: UIScrollView) -> CGPoint? {
        guard scroll.bounds.width > 0 else { return nil }
        let inset = scroll.contentInset
        let size = scroll.bounds.size
        let lowestY = max(-inset.top, scroll.contentSize.height + inset.bottom - size.height)
        let farthestX = max(-inset.left, scroll.contentSize.width + inset.right - size.width)
        return CGPoint(x: min(max(-inset.left, offset.x), farthestX),
                       y: min(max(-inset.top, offset.y), lowestY))
    }
}
#endif
