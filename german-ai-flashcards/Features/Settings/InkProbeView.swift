//
//  InkProbeView.swift
//  german-ai-flashcards
//
//  Settings ▸ Developer ▸ Schrift-Probe (iPad only): the 40-word ink probe (`InkProbe`). One card
//  word at a time on the shared Pencil pad; "Lesen" hands the strokes to Vision (the worksheet
//  reader's path, de-DE) and, on iOS 27 when German is listed, to `PKStrokeRecognizer`, then moves
//  on. The run is kept (`inkProbe.results`), so it can be put down and picked up. The results show
//  each reader's exact-hit rate and a per-word table, and copy or share as text.
//
//  It decides whether Phase 4's "Prüfen" for ink ships (docs/WRITING_RECALL.md, decision 2). It
//  grades nothing in the app and is not reachable from a learner's screens: the Developer section
//  exists only in DEBUG and TestFlight builds.
//

import CoreText
import SwiftUI
#if canImport(PencilKit)
import PencilKit
#endif
#if canImport(UIKit)
import UIKit
#endif

struct InkProbeView: View {
    /// `-inkProbe.debugOpen results` fills a canned run, for a screenshot without a Pencil.
    var cannedResults: [InkProbeResult]? = nil

    static let resultsKey = "inkProbe.results"

    @State private var board = PencilBoard()
    @State private var results: [InkProbeResult] = []
    @State private var reading = false
    @State private var showingResults = false
    @State private var confirmReset = false
    @State private var copied = false
    /// The Schreibblatt's paper choice, as the Schreiben face's pad uses it.
    @AppStorage("schreibblatt.paper") private var paper: SchreibblattPaperStyle = .white

    private static let padSize = CGSize(width: 640, height: 32 * 5)

    private var index: Int { results.count }
    private var done: Bool { index >= InkProbe.words.count }

    var body: some View {
        List {
            if !done && !showingResults {
                Section {
                    Text("Write each word with the Apple Pencil as you would on a card, then tap Lesen. Two readers read it: Vision, and the Pencil's own recognizer where it knows German. Nothing here grades you; it measures the readers.")
                        .font(.callout)
                    languagesRow
                } header: {
                    Text("Schrift-Probe · Ink probe").themedSectionHeader()
                }
                .themedListRow()

                writeSection
            }

            if !results.isEmpty {
                summarySection
                if showingResults || done { tableSection }
            }
        }
        .themedListScreen()
        .navigationTitle("Schrift-Probe")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(showingResults ? "Weiter schreiben · Keep writing" : "Ergebnisse · Results") {
                        showingResults.toggle()
                    }
                    .disabled(results.isEmpty || done)
                    Button("Von vorn · Start over", role: .destructive) { confirmReset = true }
                        .disabled(results.isEmpty)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Probe options")
            }
        }
        .confirmationDialog("Start the probe over?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Von vorn · Start over", role: .destructive) {
                results = []
                save()
            }
        }
        .onAppear(perform: load)
        .onChange(of: paper, initial: true) { board.darkPaper = paper.isDark }
    }

    // MARK: - Writing

    private var writeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(InkProbe.words[index])
                        .font(.system(.title, design: .serif).weight(.semibold))
                    Spacer()
                    Text("\(index + 1) / \(InkProbe.words.count)")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                PencilPadCanvas(ink: nil, size: Self.padSize, style: paper,
                                lines: true, fit: .width, board: board) { _ in }
                    .id(index)
                    .aspectRatio(Self.padSize.width / Self.padSize.height, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(.quaternary))
                    .accessibilityLabel("Writing pad. Write the word with the Apple Pencil.")
                HStack(spacing: 16) {
                    Button {
                        board.undo()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .accessibilityLabel("Rückgängig, undo")
                    .disabled(!board.canUndo || reading)
                    Button {
                        board.clear()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("Löschen, clear the pad")
                    .disabled(board.strokeCount == 0 || reading)
                    Spacer()
                    if reading {
                        ProgressView()
                    }
                    Button {
                        read()
                    } label: {
                        Text("Lesen · Read").font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(board.strokeCount == 0 || reading)
                }
                .buttonStyle(.borderless)
                if let last = results.last {
                    Text("Last: „\(last.word)“ · Vision „\(last.vision ?? "–")“"
                         + (last.pencilKitRan ? " · PencilKit „\(last.pencilKit ?? "–")“" : ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Schreiben · Write").themedSectionHeader()
        } footer: {
            Text("Write it once, the way you would in a lesson. The pad is cleared for the next word.")
        }
        .themedListRow()
    }

    // MARK: - Results

    private var summary: InkProbe.Summary { InkProbe.summary(results) }

    private var summarySection: some View {
        let s = summary
        return Section {
            LabeledContent("Vision (de-DE)") {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(InkProbe.rate(s.visionExact, of: s.asked)).monospacedDigit()
                    Text("ignoring case \(InkProbe.rate(s.visionLoose, of: s.asked))")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            LabeledContent("PKStrokeRecognizer") {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(s.pencilKitAsked == 0 ? "not run" : InkProbe.rate(s.pencilKitExact, of: s.pencilKitAsked))
                        .monospacedDigit()
                    if s.pencilKitAsked > 0 {
                        Text("ignoring case \(InkProbe.rate(s.pencilKitLoose, of: s.pencilKitAsked))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            languagesRow
            HStack {
                Button {
                    copy()
                } label: {
                    Label(copied ? "Kopiert · Copied" : "Kopieren · Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                Spacer()
                ShareLink(item: reportText, subject: Text("Die Kartei ink probe")) {
                    Label("Teilen · Share", systemImage: "square.and.arrow.up")
                }
            }
            .buttonStyle(.borderless)
        } header: {
            Text("Treffer · Exact hits").themedSectionHeader()
        } footer: {
            Text("Exact: case, umlauts and ß as written. A reading must be exact before the app could ever mark ink right or wrong.")
        }
        .themedListRow()
    }

    private var tableSection: some View {
        Section {
            ForEach(results) { r in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(r.id + 1)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 22, alignment: .trailing)
                    Text(r.word)
                        .font(.callout.weight(.medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    readingCell(r.vision, hit: InkProbe.isExact(r.vision, r.word))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Group {
                        if r.pencilKitRan {
                            readingCell(r.pencilKit, hit: InkProbe.isExact(r.pencilKit, r.word))
                        } else {
                            Text("n/a").font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } header: {
            HStack {
                Text("Wort").frame(maxWidth: .infinity, alignment: .leading)
                Text("Vision").frame(maxWidth: .infinity, alignment: .leading)
                Text("PencilKit").frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, 30)
            .themedSectionHeader()
        }
        .themedListRow()
    }

    private func readingCell(_ text: String?, hit: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: hit ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(hit ? Color.green : Color.red)
                .accessibilityLabel(hit ? "exact" : "not exact")
            Text(text ?? "–")
                .font(.callout)
                .foregroundStyle(hit ? Color.primary : Color.red)
        }
    }

    private var languagesRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("PKStrokeRecognizer languages")
                .font(.caption.weight(.semibold))
            Text(Self.pencilKitLanguages.map { $0.isEmpty ? "none" : $0.joined(separator: ", ") } ?? "needs iOS 27")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(Self.pencilKitReadsGerman ? "German is listed: both readers run." : "German is not listed: Vision only.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var reportText: String {
        #if canImport(UIKit)
        let device = "\(UIDevice.current.model) \(DeviceInfo.deviceModel)"
        let os = "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        #else
        let device = "Mac"
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        #endif
        return InkProbe.report(results, pencilKitLanguages: Self.pencilKitLanguages, device: device,
                               osVersion: os, date: Date())
    }

    // MARK: - Reading

    /// `PKStrokeRecognizer.supportedLanguages` as identifiers, sorted; nil before iOS 27.
    static var pencilKitLanguages: [String]? {
        #if canImport(PencilKit) && os(iOS)
        if #available(iOS 27, *) {
            return PKStrokeRecognizer.supportedLanguages.map { $0.maximalIdentifier }.sorted()
        }
        #endif
        return nil
    }

    static var pencilKitReadsGerman: Bool {
        #if canImport(PencilKit) && os(iOS)
        if #available(iOS 27, *) {
            return PKStrokeRecognizer.supportedLanguages.contains { $0.languageCode?.identifier == "de" }
        }
        #endif
        return false
    }

    private func read() {
        #if canImport(PencilKit) && os(iOS)
        guard let drawing = board.currentDrawing else { return }
        read(drawing)
        #endif
    }

    #if canImport(PencilKit) && os(iOS)
    private func read(_ drawing: PKDrawing) {
        guard !reading, !done, !drawing.strokes.isEmpty else { return }
        reading = true
        let word = InkProbe.words[index]
        let id = index
        let pen = PKDrawing(strokes: drawing.strokes.filter { $0.ink.inkType != .marker })
        Task {
            let vision = await Task.detached(priority: .userInitiated) { () -> ([String], Float) in
                let area = pen.bounds.insetBy(dx: -12, dy: -12)
                guard !pen.bounds.isNull, let image = WorksheetInkReader.inkOnWhite(pen, area: area) else { return ([], 0) }
                return WorksheetInkReader.recognize(image)
            }.value
            var result = InkProbeResult(id: id, word: word, vision: vision.0.first,
                                        visionConfidence: vision.0.isEmpty ? nil : vision.1,
                                        strokes: pen.strokes.count)
            if Self.pencilKitReadsGerman, #available(iOS 27, *) {
                let recognizer = PKStrokeRecognizer(preferredLanguages: [Locale.Language(identifier: "de-DE")])
                await recognizer.updateDrawing(pen)
                let text = await recognizer.recognizedText()
                result.pencilKit = text?.trimmingCharacters(in: .whitespacesAndNewlines)
                result.pencilKitRan = true
            }
            results.append(result)
            save()
            reading = false
            if done { showingResults = true }
            #if DEBUG
            print("[inkProbe] \(word): vision=\(result.vision ?? "nil") pencilKit=\(result.pencilKitRan ? (result.pencilKit ?? "nil") : "not run")")
            #endif
        }
    }
    #endif

    private func copy() {
        #if canImport(UIKit)
        UIPasteboard.general.string = reportText
        #endif
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
    }

    private func load() {
        if let cannedResults {
            results = cannedResults
            showingResults = true
            return
        }
        if let data = UserDefaults.standard.data(forKey: Self.resultsKey),
           let stored = try? JSONDecoder().decode([InkProbeResult].self, from: data) {
            results = Array(stored.prefix(InkProbe.words.count))
        }
        #if DEBUG && canImport(PencilKit) && os(iOS)
        // `-inkProbe.debugInk 1`: the next word's letters drawn as strokes (glyph outlines in a
        // handwriting font) and read by both readers, since the simulator can't be written on.
        // Proves the reading path runs; says nothing about real handwriting.
        if UserDefaults.standard.bool(forKey: "inkProbe.debugInk"), !done {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                read(InkProbeDebugInk.drawing(InkProbe.words[index]))
            }
        }
        #endif
    }

    private func save() {
        guard cannedResults == nil else { return }
        UserDefaults.standard.set(try? JSONEncoder().encode(results), forKey: Self.resultsKey)
    }
}

#if DEBUG && canImport(PencilKit) && os(iOS)
/// A word as pen strokes: each glyph contour of a handwriting font, flattened. For the simulator.
enum InkProbeDebugInk {
    static func drawing(_ text: String, size: CGFloat = 48, origin: CGPoint = CGPoint(x: 24, y: 100)) -> PKDrawing {
        let font = CTFontCreateWithName("Noteworthy-Light" as CFString, size, nil)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        var strokes: [PKStroke] = []
        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let runFont = attributes[kCTFontAttributeName as String].map { $0 as! CTFont } ?? font
            for (glyph, position) in zip(glyphs, positions) {
                guard let path = CTFontCreatePathForGlyph(runFont, glyph, nil) else { continue }
                var points: [CGPoint] = []
                var last = CGPoint.zero
                func map(_ p: CGPoint) -> CGPoint { CGPoint(x: origin.x + position.x + p.x, y: origin.y - p.y) }
                func flush() {
                    if points.count > 1 { strokes.append(stroke(points)) }
                    points = []
                }
                path.applyWithBlock { element in
                    let e = element.pointee
                    switch e.type {
                    case .moveToPoint:
                        flush(); last = e.points[0]; points.append(map(last))
                    case .addLineToPoint:
                        last = e.points[0]; points.append(map(last))
                    case .addQuadCurveToPoint:
                        let c = e.points[0], end = e.points[1]
                        for i in 1...6 {
                            let t = CGFloat(i) / 6, u = 1 - t
                            points.append(map(CGPoint(x: u * u * last.x + 2 * u * t * c.x + t * t * end.x,
                                                      y: u * u * last.y + 2 * u * t * c.y + t * t * end.y)))
                        }
                        last = end
                    case .addCurveToPoint:
                        let c1 = e.points[0], c2 = e.points[1], end = e.points[2]
                        for i in 1...8 {
                            let t = CGFloat(i) / 8, u = 1 - t
                            let x = u * u * u * last.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * end.x
                            let y = u * u * u * last.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * end.y
                            points.append(map(CGPoint(x: x, y: y)))
                        }
                        last = end
                    case .closeSubpath:
                        if let first = points.first { points.append(first) }
                        flush()
                    @unknown default:
                        break
                    }
                }
                flush()
            }
        }
        return PKDrawing(strokes: strokes)
    }

    private static func stroke(_ points: [CGPoint]) -> PKStroke {
        let controls = points.enumerated().map { i, p in
            PKStrokePoint(location: p, timeOffset: Double(i) / 120, size: CGSize(width: 2.5, height: 2.5),
                          opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        return PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: controls, creationDate: Date()))
    }
}
#endif

#if DEBUG
/// `-inkProbe.debugOpen probe|results`.
enum InkProbeDebugOpen: String, Identifiable, CaseIterable {
    case probe, results
    var id: String { rawValue }

    /// A made-up run: most words right, the usual slips (ß as B, a lost umlaut, a capital).
    static var cannedResults: [InkProbeResult] {
        let slips: [String: (String?, String?)] = [
            "die Straße": ("die StraBe", "die Straße"), "müde": ("mude", "müde"), "Österreich": ("Osterreich", "Österreich"),
            "weiß": ("weiB", "weiß"), "der Käse": ("der Kase", "der Käse"), "eine Störung beheben": ("eine Storung beheben", "eine Störung beheben"),
            "Übung": ("übung", "Übung"), "ungefähr": (nil, "ungefahr"),
        ]
        return InkProbe.words.prefix(12).enumerated().map { i, word in
            let vision: String? = slips[word] == nil ? word : slips[word]!.0
            let pencilKit: String? = slips[word] == nil ? word : slips[word]!.1
            return InkProbeResult(id: i, word: word, vision: vision, visionConfidence: 0.8,
                                  pencilKit: pencilKit, pencilKitRan: true, strokes: 9)
        }
    }
}
#endif
