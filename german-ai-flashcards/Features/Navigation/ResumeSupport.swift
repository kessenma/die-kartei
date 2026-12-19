//
//  ResumeSupport.swift
//  german-ai-flashcards
//
//  Resume points on screen (docs/NAVIGATION.md ▸ Follow-ups, open question 8): readers remember
//  where the learner is (`.resumableScroll`, the Schreibblatt's `.pencilResume`), and a room's
//  Weiter row (or the relaunch restore) opens a thing with `\.resumeTarget` set, which scrolls
//  it back to that spot. The model and the Weiter pick are pure (`ResumePoint.swift`).
//

import SwiftUI

extension EnvironmentValues {
    /// The spot the screen being opened should scroll back to; nil = open at the top as always.
    @Entry var resumeTarget: ResumePoint? = nil
}

/// The stored resume points (UserDefaults `nav.resumePoints`, this device only).
@MainActor
enum ResumePointStore {
    private static var defaults: UserDefaults { .standard }

    static var all: [ResumePoint] { ResumePoints.decode(defaults.data(forKey: ResumePoints.defaultsKey)) }

    static func point(for key: String) -> ResumePoint? { ResumePoints.point(for: key, in: all) }

    static func record(_ point: ResumePoint) {
        defaults.set(ResumePoints.encode(ResumePoints.recording(point, in: all)), forKey: ResumePoints.defaultsKey)
    }
}

extension View {
    /// Remembers where the learner is in this scrolling screen (a List or ScrollView) under
    /// `key` (a `MeinsItemRef.key`), on the way out and when the app goes to the background, and
    /// scrolls back to `\.resumeTarget` when the screen was opened to resume. Nil key: nothing.
    func resumableScroll(key: String?) -> some View {
        modifier(ResumableScroll(key: key))
    }
}

private struct ScrollSample: Equatable {
    /// Below the top inset: 0 = the top of the content.
    var offset: Double
    var content: Double
    var viewport: Double
}

private struct ResumableScroll: ViewModifier {
    let key: String?

    @Environment(\.resumeTarget) private var target
    @Environment(\.scenePhase) private var scenePhase
    #if canImport(UIKit)
    /// The List's own scroll view (UIKit): SwiftUI's `ScrollPosition` doesn't move a List.
    @State private var scrollView = WeakScrollView()
    #else
    @State private var position = ScrollPosition(edge: .top)
    #endif
    @State private var sample: ScrollSample?
    @State private var scheduled = false
    @State private var restored = false

    /// The target, when it is this screen's.
    private var pending: ResumePoint? {
        guard let key, let target, target.key == key, !restored else { return nil }
        return target
    }

    func body(content: Content) -> some View {
        content
            #if canImport(UIKit)
            .background(ScrollViewLocator { scrollView.view = $0 }.allowsHitTesting(false))
            #else
            .scrollPosition($position)
            #endif
            .onScrollGeometryChange(for: ScrollSample.self) { geometry in
                ScrollSample(
                    offset: geometry.contentOffset.y + geometry.contentInsets.top,
                    content: geometry.contentSize.height,
                    viewport: geometry.containerSize.height - geometry.contentInsets.top - geometry.contentInsets.bottom
                )
            } action: { _, new in
                sample = new
                // As soon as the page is long enough (pictures and text still landing).
                if let pending, new.content > 0, pending.fits(contentHeight: new.content, viewportHeight: new.viewport) {
                    scroll(to: pending.offset)
                }
            }
            .task(id: key) {
                // The page never got that long (shorter text, another device): the same share.
                guard pending != nil else { return }
                try? await Task.sleep(for: .seconds(1.6))
                if let pending, let sample, sample.content > 0 {
                    scroll(to: pending.restoreOffset(contentHeight: sample.content, viewportHeight: sample.viewport))
                }
            }
            .onDisappear(perform: save)
            .onChange(of: scenePhase) { _, phase in
                // Out of the foreground is the last sure moment before the app may be killed.
                if phase != .active { save() }
            }
    }

    /// Scrolls once the push has settled (a scroll during the transition is undone); `restored`
    /// only once it really moved, so leaving early keeps the spot it was opened for.
    private func scroll(to offset: Double) {
        guard !scheduled else { return }
        scheduled = true
        #if DEBUG
        print("[resume] \(key ?? "-") scroll to \(Int(offset)) (content \(Int(sample?.content ?? 0)), viewport \(Int(sample?.viewport ?? 0)))")
        #endif
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.5))
            #if canImport(UIKit)
            guard let scroll = scrollView.view else {
                scheduled = false
                return
            }
            let inset = scroll.adjustedContentInset
            let lowest = max(-inset.top, scroll.contentSize.height + inset.bottom - scroll.bounds.height)
            let y = min(max(-inset.top, offset - inset.top), lowest)
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: y), animated: false)
            #else
            position.scrollTo(y: offset)
            #endif
            restored = true
        }
    }

    private func save() {
        guard let key, let sample, sample.content > 0 else { return }
        // Left before the page scrolled back: the spot it was opened for still stands.
        if let pending {
            ResumePointStore.record(ResumePoint(key: key, offset: pending.offset, fraction: pending.fraction,
                                           index: pending.index, updatedAt: .now))
            return
        }
        ResumePointStore.record(.at(key: key, offset: sample.offset, contentHeight: sample.content,
                               viewportHeight: sample.viewport, now: .now))
    }
}

extension View {
    /// The Schreibblatt's resume point: where on the sheet the screen showed (sheet space, so
    /// zoom doesn't matter), and back there when opened to resume. iPad only (the canvas).
    func pencilResume(key: String, pencil: PencilBoard) -> some View {
        modifier(PencilResume(key: key, pencil: pencil))
    }
}

private struct PencilResume: ViewModifier {
    let key: String
    let pencil: PencilBoard

    @Environment(\.resumeTarget) private var target
    @Environment(\.scenePhase) private var scenePhase
    @State private var restored = false

    func body(content: Content) -> some View {
        content
            .task {
                guard let target, target.key == key, !restored else { return }
                // The canvas attaches and fits itself to the width first.
                for _ in 0..<20 where pencil.visibleSheetRect == nil {
                    try? await Task.sleep(for: .seconds(0.2))
                }
                try? await Task.sleep(for: .seconds(0.6))
                guard let visible = pencil.visibleSheetRect else { return }
                restored = true
                let height = pencil.sheetHeight ?? 0
                let y = height > 0 ? min(target.offset, max(0, height - visible.height)) : target.offset
                pencil.reveal(sheetRect: CGRect(x: visible.minX, y: y, width: 1, height: 1),
                              padding: 0, animated: false)
            }
            .onDisappear(perform: save)
            // The canvas may be gone by `onDisappear`: keep the spot fresh while writing too.
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(4))
                    if restored || target?.key != key { save() }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { save() }
            }
    }

    private func save() {
        guard restored || target?.key != key else { return }
        guard let visible = pencil.visibleSheetRect, let height = pencil.sheetHeight, height > 0 else { return }
        ResumePointStore.record(.at(key: key, offset: Double(visible.minY), contentHeight: Double(height),
                               viewportHeight: Double(visible.height), now: .now))
    }
}

#if canImport(UIKit)
/// A weak hold on the List's scroll view, kept in `@State` (a class, so finding it doesn't
/// redraw anything).
final class WeakScrollView {
    weak var view: UIScrollView?
}

/// Finds the scroll view a SwiftUI List or ScrollView is drawn with: a zero-touch view in the
/// list's background has the list's frame, so the scroll view with that frame in the window is
/// the list's.
struct ScrollViewLocator: UIViewRepresentable {
    let found: (UIScrollView) -> Void

    func makeUIView(context: Context) -> Probe {
        let probe = Probe()
        probe.isUserInteractionEnabled = false
        probe.found = found
        return probe
    }

    func updateUIView(_ probe: Probe, context: Context) {
        probe.found = found
    }

    final class Probe: UIView {
        var found: ((UIScrollView) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            DispatchQueue.main.async { [weak self] in self?.locate() }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            DispatchQueue.main.async { [weak self] in self?.locate() }
        }

        private func locate() {
            guard let window, bounds.width > 0 else { return }
            let frame = convert(bounds, to: window)

            var node = superview
            // A few levels up is enough: the list sits beside its background.
            for _ in 0..<8 {
                guard let current = node else { return }
                if let scroll = Self.scrollView(in: current, matching: frame, window: window) {
                    found?(scroll)
                    return
                }
                node = current.superview
            }
        }

        private static func scrollView(in root: UIView, matching frame: CGRect, window: UIWindow) -> UIScrollView? {
            var queue: [UIView] = [root]
            var visited = 0
            while !queue.isEmpty, visited < 400 {
                let view = queue.removeFirst()
                visited += 1
                if let scroll = view as? UIScrollView, let parent = scroll.superview {
                    let f = parent.convert(scroll.frame, to: window)
                    // Same width; the background keeps to the safe area, the list runs under
                    // the bars, so the list's frame holds the probe's.
                    if abs(f.minX - frame.minX) < 2, abs(f.width - frame.width) < 2,
                       f.minY <= frame.minY + 2, f.maxY >= frame.maxY - 2 {
                        return scroll
                    }
                    // Never inside another scroll view: rows hold their own (chips, pictures).
                    continue
                }
                queue.append(contentsOf: view.subviews)
            }
            return nil
        }
    }
}
#endif
