//
//  InkProbeView.swift
//  german-ai-flashcards
//
//  Settings ▸ Developer ▸ Schrift-Probe (iPad only): the 40-word ink probe (`InkProbe`). One card
//  word at a time on the shared Pencil pad; "Lesen" reads it four ways (Vision with language
//  correction off and on; on iOS 27 `PKStrokeRecognizer`'s text and its search for the word and
//  its near-miss decoys), then moves on. The current run is kept (`inkProbe.run`), so it can be put
//  down and picked up; "Von vorn" files it under earlier runs and starts a new one, so runs never
//  mix. The results open with a debug header (device, OS, recognizer languages, timing), then the
//  rates and a per-word table; Copy and Share sit in a bar at the bottom.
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

    static let runKey = "inkProbe.run"
    static let earlierRunsKey = "inkProbe.earlierRuns"
    /// The first probe screen's single run (TestFlight 1.7 (10)); moved to the earlier runs once.
    static let legacyResultsKey = "inkProbe.results"
    static let legacyImportedKey = "inkProbe.legacyImported"
    static let legacyNote = "First probe screen (TestFlight 1.7 (10)): Vision with correction off only; no device header."

    @State private var board = PencilBoard()
    @State private var run = InkProbeRun(started: Date())
    @State private var earlier: [InkProbeRun] = []
    @State private var reading = false
    @State private var showingResults = false
    @State private var confirmReset = false
    @State private var copied: UUID?
    #if canImport(UIKit)
    @State private var shareAnchor = InkProbeShareAnchor()
    #endif
    #if DEBUG
    @State private var debugInkLeft = 0
    #endif
    /// The Schreibblatt's paper choice, as the Schreiben face's pad uses it.
    @AppStorage("schreibblatt.paper") private var paper: SchreibblattPaperStyle = .white

    private static let padSize = CGSize(width: 640, height: 32 * 5)

    private var results: [InkProbeResult] { run.results }
    private var index: Int { results.count }
    private var done: Bool { index >= InkProbe.words.count }
    private var showsResults: Bool { (showingResults || done) && !results.isEmpty }

    var body: some View {
        ScrollViewReader { proxy in
            list
                #if DEBUG
                .onAppear {
                    // `-inkProbe.debugScroll table|earlier`: scrolls there after 2 s, for a screenshot.
                    guard let target = UserDefaults.standard.string(forKey: "inkProbe.debugScroll") else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        withAnimation { proxy.scrollTo(target, anchor: .top) }
                    }
                }
                #endif
        }
    }

    private var list: some View {
        List {
            if showsResults {
                debugSection
                summarySection
                tableSection.id("table")
            } else if !done {
                Section {
                    Text("Write each word with the Apple Pencil as you would on a card, then tap Lesen. Vision reads it twice (language correction off and on); on iOS 27 the Pencil's own recognizer reads it and searches it for the word and for near-misses. Nothing here grades you; it measures the readers.")
                        .font(.callout)
                    Text(pencilKitStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    BiText("Schrift-Probe · Ink probe").themedSectionHeader()
                }
                .themedListRow()

                writeSection
            }
            if !earlier.isEmpty {
                earlierSection.id("earlier")
            }
        }
        .themedListScreen()
        .navigationTitle("Schrift-Probe")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .safeAreaInset(edge: .bottom) {
            if showsResults { actionBar }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(showingResults ? String.bi("Weiter schreiben · Keep writing") : String.bi("Ergebnisse · Results")) {
                        showingResults.toggle()
                    }
                    .disabled(results.isEmpty || done)
                    Button(bi: "Von vorn · Start over", role: .destructive) { confirmReset = true }
                        .disabled(results.isEmpty)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Probe options")
            }
        }
        .confirmationDialog("Start a new run?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button(bi: "Neuer Durchgang · New run", role: .destructive) { startOver() }
        } message: {
            Text("This run is kept under Earlier runs.")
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
                        BiText("Lesen · Read").font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(board.strokeCount == 0 || reading)
                }
                .buttonStyle(.borderless)
                if let last = results.last {
                    Text("Last: „\(last.word)“ · V off „\(last.visionOff ?? "–")“ · V on „\(last.visionOn ?? "–")“ · PK \(last.pencilKit.ran ? "„\(last.pencilKit.cell)“" : "not run")"
                         + (last.found.map { $0 ? " · found" : " · not found" } ?? ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        } header: {
            BiText("Schreiben · Write").themedSectionHeader()
        } footer: {
            Text("Write it once, the way you would in a lesson. The pad is cleared for the next word.")
        }
        .themedListRow()
    }

    private var pencilKitStatus: String {
        let env = liveEnvironment()
        guard env.ios27 else { return "PencilKit's recognizer needs iOS 27 (this is \(env.os)): Vision only." }
        let supported = env.pencilKitSupported ?? []
        return "PencilKit runs with \(env.pencilKitPreferred.joined(separator: ", ")); it lists \(supported.isEmpty ? "no languages" : "\(supported.count) languages")."
    }

    // MARK: - Results

    private var debugSection: some View {
        Section {
            Text((InkProbe.environmentLines(run.environment ?? liveEnvironment()) + [InkProbe.timingLine(results)])
                .joined(separator: "\n"))
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        } header: {
            Text("Debug").themedSectionHeader()
        }
        .themedListRow()
    }

    private var summarySection: some View {
        let s = InkProbe.summary(results)
        return Section {
            rateRow("Vision · Korrektur aus", detail: "correction off", s.visionOff, loose: s.visionOffLoose)
            rateRow("Vision · Korrektur an", detail: "correction on", s.visionOn, loose: s.visionOnLoose)
            rateRow("PencilKit · Text", detail: s.pencilKit.asked == 0 ? "needs iOS 27"
                    : "nil \(s.pencilKitNil) · errors \(s.pencilKitFailed)", s.pencilKit, loose: s.pencilKitLoose)
            if s.pencilKit.asked > 0 {
                rateRow("PencilKit · Wort gefunden", detail: "search finds the word", s.found)
                rateRow("PencilKit · Köder gefunden", detail: "false accepts: \(decoyKinds(s))", s.decoys, bad: true)
                rateRow("PencilKit · Index", detail: "indexableContent holds the word · nil \(s.indexableNil)", s.indexable)
            }
        } header: {
            Text("Treffer · Hits (\(results.count)/\(InkProbe.words.count) words)").themedSectionHeader()
        } footer: {
            Text("Exact: case, umlauts and ß as written. A reading must be exact before the app could ever mark ink right or wrong. Köder (decoys) are near-misses the search must not find: umlaut dropped, ß as ss, the wrong article, or a flipped capital.")
        }
        .themedListRow()
    }

    private func decoyKinds(_ s: InkProbe.Summary) -> String {
        InkProbeDecoy.Kind.allCases.compactMap { kind in
            s.decoysByKind[kind].map { "\(kind.rawValue) \($0.hits)/\($0.asked)" }
        }.joined(separator: ", ")
    }

    private func rateRow(_ title: String, detail: String, _ tally: InkProbe.Tally,
                         loose: InkProbe.Tally? = nil, bad: Bool = false) -> some View {
        LabeledContent {
            VStack(alignment: .trailing, spacing: 1) {
                Text(tally.asked == 0 ? "not run" : InkProbe.rate(tally))
                    .monospacedDigit()
                    .foregroundStyle(bad && tally.hits > 0 ? Color.red : Color.primary)
                if let loose, loose.asked > 0 {
                    Text("ignoring case \(InkProbe.rate(loose))")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var tableSection: some View {
        Section {
            ForEach(results) { r in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(r.id + 1)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 22, alignment: .trailing)
                    Text(r.word)
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    readingCell(r.visionOff, hit: InkProbe.isExact(r.visionOff, r.word))
                    readingCell(r.visionOn, hit: InkProbe.isExact(r.visionOn, r.word),
                                ran: r.visionOn != nil || r.timings.visionOn != nil)
                    readingCell(r.pencilKit.ran ? r.pencilKit.cell : nil,
                                hit: InkProbe.isExact(r.pencilKit.reading, r.word), ran: r.pencilKit.ran)
                    foundCell(r.found)
                        .frame(width: Self.foundWidth)
                    decoyCell(r.decoys, ran: r.found != nil)
                        .frame(width: Self.decoyWidth)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            HStack(spacing: 6) {
                Text("#").frame(width: 22, alignment: .trailing)
                Text("Word").frame(maxWidth: .infinity, alignment: .leading)
                Text("V off").frame(maxWidth: .infinity, alignment: .leading)
                Text("V on").frame(maxWidth: .infinity, alignment: .leading)
                Text("PK").frame(maxWidth: .infinity, alignment: .leading)
                Text("Find").frame(width: Self.foundWidth)
                Text("Decoy").frame(width: Self.decoyWidth)
            }
            .themedSectionHeader()
        } footer: {
            Text("V off / V on: Vision (de-DE) with language correction off (the worksheet check's reader) and on. PK: PKStrokeRecognizer's text (nil = it returned nothing; needs iOS 27 = not run). Find: PencilKit's search found the word (whole words, exact case). Decoy: near-misses its search found, out of those tried; any found is a false accept.")
        }
        .themedListRow()
    }

    private static let foundWidth: CGFloat = 36
    private static let decoyWidth: CGFloat = 44

    private func readingCell(_ text: String?, hit: Bool, ran: Bool = true) -> some View {
        Group {
            if ran {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Image(systemName: hit ? "checkmark.circle.fill" : "xmark.circle")
                        .foregroundStyle(hit ? Color.green : Color.red)
                        .accessibilityLabel(hit ? "exact" : "not exact")
                    Text(text ?? "–")
                        .foregroundStyle(hit ? Color.primary : Color.red)
                }
            } else {
                Text("n/a").foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func foundCell(_ found: Bool?) -> some View {
        if let found {
            Image(systemName: found ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(found ? Color.green : Color.red)
                .font(.footnote)
                .accessibilityLabel(found ? "found" : "not found")
        } else {
            Text("–").font(.footnote).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func decoyCell(_ decoys: [InkProbeDecoyHit], ran: Bool) -> some View {
        if ran, !decoys.isEmpty {
            let found = decoys.filter { $0.found }.count
            Text("\(found)/\(decoys.count)")
                .font(.footnote.monospacedDigit().weight(found > 0 ? .bold : .regular))
                .foregroundStyle(found > 0 ? Color.red : Color.secondary)
                .accessibilityLabel("\(found) of \(decoys.count) decoys found")
        } else {
            Text("–").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var earlierSection: some View {
        Section {
            ForEach(earlier) { old in
                Button {
                    copy(old)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(old.note == nil ? old.started.formatted(date: .abbreviated, time: .shortened) : "Erste Probe · first run (1.7 (10))") · \(old.results.count) \(old.results.count == 1 ? "word" : "words")")
                                .foregroundStyle(Color.primary)
                            Text(InkProbe.rateLines(old.results).first ?? "")
                                .font(.caption).foregroundStyle(Color.secondary)
                        }
                        Spacer()
                        Image(systemName: copied == old.id ? "checkmark" : "doc.on.doc")
                    }
                }
            }
        } header: {
            BiText("Frühere Durchgänge · Earlier runs").themedSectionHeader()
        } footer: {
            Text("Tap a run to copy its report. Earlier runs are never counted in this run's numbers.")
        }
        .themedListRow()
    }

    /// Copy and Share, pinned under the list so they are always in reach.
    private var actionBar: some View {
        HStack(spacing: 12) {
            Button {
                copy(run)
            } label: {
                Label(copied == run.id ? String.bi("Kopiert · Copied") : String.bi("Kopieren · Copy"),
                      systemImage: copied == run.id ? "checkmark" : "doc.on.doc")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            #if canImport(UIKit)
            Button {
                share()
            } label: {
                Label(bi: "Teilen · Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .background(InkProbeShareAnchorView(anchor: shareAnchor))
            #else
            ShareLink(item: InkProbe.report(run), subject: Text("Die Kartei ink probe")) {
                Label(bi: "Teilen · Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            #endif
        }
        .controlSize(.large)
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    // MARK: - Environment

    private func liveEnvironment(inUse: [String]? = nil) -> InkProbeEnvironment {
        #if canImport(UIKit)
        var model = DeviceInfo.deviceModel
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            model = "\(simulated) (simulator)"
        }
        let device = "\(UIDevice.current.model) \(model)"
        let os = "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        #else
        let device = "Mac \(DeviceInfo.deviceModel)"
        let os = "macOS \(DeviceInfo.osVersionNumber)"
        #endif
        var env = InkProbeEnvironment(app: DeviceInfo.appVersion, device: device, os: os, ios27: false,
                                      pencilKitSupported: nil, pencilKitVersion: nil, pencilKitPreferred: [],
                                      pencilKitInUse: inUse ?? run.environment?.pencilKitInUse,
                                      deviceLanguages: Locale.preferredLanguages)
        #if canImport(PencilKit) && os(iOS)
        if #available(iOS 27, *) {
            env.ios27 = true
            env.pencilKitSupported = PKStrokeRecognizer.supportedLanguages.map { $0.maximalIdentifier }.sorted()
            env.pencilKitVersion = PKStrokeRecognizer.recognitionVersion
            env.pencilKitPreferred = InkProbeReader.preferredLanguages.map { $0.maximalIdentifier }
        }
        #endif
        return env
    }

    // MARK: - Reading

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
        let runID = run.id
        Task {
            var result = await InkProbeReader.readVision(pen, word: word, id: id)
            var inUse: [String]?
            if #available(iOS 27, *) {
                let pencilKit = await InkProbeReader.readPencilKit(pen, into: result)
                result = pencilKit.0
                inUse = pencilKit.1
            }
            reading = false
            // A run started over while this word was read doesn't get it.
            guard run.id == runID, run.results.count == id else { return }
            run.results.append(result)
            run.environment = liveEnvironment(inUse: inUse)
            save()
            if done { showingResults = true }
            #if DEBUG
            print("[inkProbe] \(InkProbe.line(result))")
            if debugInkLeft > 0, !done {
                debugInkLeft -= 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    read(InkProbeDebugInk.drawing(InkProbe.words[index]))
                }
            }
            #endif
        }
    }
    #endif

    // MARK: - Copy, share, store

    private func copy(_ which: InkProbeRun) {
        #if canImport(UIKit)
        UIPasteboard.general.string = InkProbe.report(which)
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(InkProbe.report(which), forType: .string)
        #endif
        copied = which.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if copied == which.id { copied = nil }
        }
    }

    #if canImport(UIKit)
    private func share() {
        let day = run.started.formatted(.iso8601.year().month().day())
        shareAnchor.present(text: InkProbe.report(run), fileName: "Die Kartei ink probe \(day).txt")
    }
    #endif

    private func startOver() {
        if !run.results.isEmpty {
            earlier.insert(run, at: 0)
            earlier = Array(earlier.prefix(10))
        }
        run = InkProbeRun(started: Date())
        showingResults = false
        save()
    }

    private func load() {
        if let cannedResults {
            run = InkProbeRun(started: Date(), environment: liveEnvironment(), results: cannedResults)
            showingResults = true
            debugShare()
            return
        }
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.earlierRunsKey),
           let stored = try? JSONDecoder().decode([InkProbeRun].self, from: data) {
            earlier = stored
        }
        if let data = defaults.data(forKey: Self.runKey),
           let stored = try? JSONDecoder().decode(InkProbeRun.self, from: data) {
            run = stored
            run.results = Array(stored.results.prefix(InkProbe.words.count))
        }
        // The first screen's run becomes an earlier run, once; this run starts at word 1.
        if !defaults.bool(forKey: Self.legacyImportedKey), let data = defaults.data(forKey: Self.legacyResultsKey) {
            if let legacy = try? JSONDecoder().decode([InkProbeLegacyResult].self, from: data), !legacy.isEmpty {
                earlier.insert(InkProbeRun(started: Date(timeIntervalSince1970: 0), results: legacy.map { $0.result },
                                           note: Self.legacyNote),
                               at: 0)
            }
            defaults.set(true, forKey: Self.legacyImportedKey)
            defaults.removeObject(forKey: Self.legacyResultsKey)
            save()
        }
        #if DEBUG
        // `-inkProbe.debugNewRun 1`: files the current run under earlier runs and starts a new one.
        if defaults.bool(forKey: "inkProbe.debugNewRun") { startOver() }
        #endif
        #if DEBUG && canImport(PencilKit) && os(iOS)
        // `-inkProbe.debugInk N`: the next N words' letters drawn as strokes (glyph outlines in a
        // handwriting font) and read by every reader, since the simulator can't be written on.
        // Proves the reading path runs; says nothing about real handwriting.
        let count = defaults.integer(forKey: "inkProbe.debugInk")
        if count > 0, !done {
            debugInkLeft = count - 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                read(InkProbeDebugInk.drawing(InkProbe.words[index]))
            }
        }
        #endif
        debugShare()
    }

    /// `-inkProbe.debugShare 1`: opens the share sheet from the Share button after 3 s.
    private func debugShare() {
        #if DEBUG && canImport(UIKit)
        guard UserDefaults.standard.bool(forKey: "inkProbe.debugShare") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if showsResults { share() }
        }
        #endif
    }

    private func save() {
        guard cannedResults == nil else { return }
        let defaults = UserDefaults.standard
        defaults.set(try? JSONEncoder().encode(run), forKey: Self.runKey)
        defaults.set(try? JSONEncoder().encode(earlier), forKey: Self.earlierRunsKey)
    }
}

// MARK: - Readers

#if canImport(PencilKit) && os(iOS)
/// The four readings of one word. Vision runs off the main actor; PencilKit's recognizer is its
/// own actor.
nonisolated enum InkProbeReader {
    /// PencilKit gives up on a word after this long (recorded as an error, the run goes on).
    static let timeout: Double = 20

    static func readVision(_ pen: PKDrawing, word: String, id: Int) async -> InkProbeResult {
        await Task.detached(priority: .userInitiated) { () -> InkProbeResult in
            var result = InkProbeResult(id: id, word: word, strokes: pen.strokes.count)
            let area = pen.bounds.insetBy(dx: -12, dy: -12)
            guard !pen.bounds.isNull, let image = WorksheetInkReader.inkOnWhite(pen, area: area) else { return result }
            let clock = ContinuousClock()
            var off: ([String], Float) = ([], 0)
            var on: ([String], Float) = ([], 0)
            result.timings.visionOff = InkProbe.milliseconds(clock.measure { off = WorksheetInkReader.recognize(image) })
            result.timings.visionOn = InkProbe.milliseconds(clock.measure {
                on = WorksheetInkReader.recognize(image, languageCorrection: true)
            })
            result.visionOff = off.0.first
            result.visionOffConfidence = off.0.isEmpty ? nil : off.1
            result.visionOn = on.0.first
            result.visionOnConfidence = on.0.isEmpty ? nil : on.1
            return result
        }.value
    }

    /// German as the recognizer lists it (de-Latn-DE on the iOS 27.2 simulator), else plain "de".
    /// Passed whatever `supportedLanguages` says: the list may be empty or lack German on a device
    /// that reads German anyway.
    @available(iOS 27, *)
    static var preferredLanguages: [Locale.Language] {
        let german = PKStrokeRecognizer.supportedLanguages.filter { $0.languageCode?.identifier == "de" }
        if let pick = german.first(where: { $0.region?.identifier == "DE" }) ?? german.min(by: { $0.maximalIdentifier < $1.maximalIdentifier }) {
            return [pick]
        }
        return [Locale.Language(identifier: "de")]
    }

    /// Text, search for the word and its decoys, and `indexableContent`; also the languages the
    /// recognizer says it uses.
    @available(iOS 27, *)
    static func readPencilKit(_ pen: PKDrawing, into result: InkProbeResult) async -> (InkProbeResult, [String]) {
        var r = result
        let word = r.word
        let clock = ContinuousClock()
        let start = clock.now
        let recognizer = PKStrokeRecognizer(preferredLanguages: preferredLanguages)
        let text = await InkProbeTimeout.run(seconds: timeout) { () -> String? in
            await recognizer.updateDrawing(pen)
            return await recognizer.recognizedText()
        }
        r.timings.pencilKitText = InkProbe.milliseconds(clock.now - start)
        let inUse = await recognizer.languages.map { $0.maximalIdentifier }
        switch text {
        case .timedOut:
            r.pencilKit = .failed("no answer in \(Int(timeout)) s")
            return (r, inUse)
        case .value(let value):
            if let value {
                r.pencilKit = .text(value.trimmingCharacters(in: .whitespacesAndNewlines))
            } else {
                r.pencilKit = .nothing
            }
        }

        let searchStart = clock.now
        if case .value(let hits) = await InkProbeTimeout.run(seconds: timeout, {
            await recognizer.search(word, fullWordsOnly: true, caseMatchingOnly: true).count
        }) {
            r.found = hits > 0
        }
        for decoy in InkProbe.decoys(for: word) {
            let query = decoy.text
            if case .value(let hits) = await InkProbeTimeout.run(seconds: timeout, {
                await recognizer.search(query, fullWordsOnly: true, caseMatchingOnly: true).count
            }) {
                r.decoys.append(InkProbeDecoyHit(decoy: decoy, found: hits > 0))
            }
        }
        r.timings.pencilKitSearch = InkProbe.milliseconds(clock.now - searchStart)
        #if DEBUG
        // Does search find what the recognizer itself read? (A sanity check on synthetic ink.)
        if let own = r.pencilKit.reading?.split(separator: " ").first.map(String.init), !own.isEmpty {
            let exact = await recognizer.search(own, fullWordsOnly: true, caseMatchingOnly: true).count
            let loose = await recognizer.search(own).count
            print("[inkProbe] self-search „\(own)“: whole word, case \(exact) · loose \(loose)")
        }
        #endif

        if case .value(let content) = await InkProbeTimeout.run(seconds: 10, { await recognizer.indexableContent }) {
            r.indexableRan = true
            r.indexable = content?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return (r, inUse)
    }
}
#endif

/// Waits for an async call, or gives up after a while. The call isn't stopped (PencilKit's
/// recognizer may not listen for cancellation), only no longer waited for.
nonisolated enum InkProbeTimeout {
    enum Outcome<T: Sendable>: Sendable {
        case value(T)
        case timedOut
    }

    static func run<T: Sendable>(seconds: Double, _ operation: @escaping @Sendable () async -> T) async -> Outcome<T> {
        await withCheckedContinuation { (continuation: CheckedContinuation<Outcome<T>, Never>) in
            let gate = Gate(continuation)
            Task { gate.finish(.value(await operation())) }
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                gate.finish(.timedOut)
            }
        }
    }

    private final class Gate<T: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Outcome<T>, Never>?

        init(_ continuation: CheckedContinuation<Outcome<T>, Never>) { self.continuation = continuation }

        func finish(_ outcome: Outcome<T>) {
            lock.lock()
            let pending = continuation
            continuation = nil
            lock.unlock()
            pending?.resume(returning: outcome)
        }
    }
}

// MARK: - Share sheet

#if canImport(UIKit)
/// Presents the system share sheet from a real view (the Share button), so on the iPad its popover
/// points at the button. SwiftUI's `ShareLink` in a list row anchored it to the navigation bar.
@MainActor final class InkProbeShareAnchor {
    weak var view: UIView?

    /// Shares the text and the same text as a .txt file.
    func present(text: String, fileName: String) {
        guard let view, let window = view.window, var top = window.rootViewController else { return }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        var items: [Any] = [text]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        if (try? text.write(to: url, atomically: true, encoding: .utf8)) != nil { items.append(url) }
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = view.bounds
            popover.permittedArrowDirections = [.down, .up]
        }
        top.present(controller, animated: true)
    }
}

/// An invisible view behind the Share button that hands itself to the anchor.
struct InkProbeShareAnchorView: UIViewRepresentable {
    let anchor: InkProbeShareAnchor

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        anchor.view = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        anchor.view = view
    }
}
#endif

#if DEBUG && canImport(PencilKit) && os(iOS)
/// A word as pen strokes: each glyph contour of a handwriting font, flattened. For the simulator.
enum InkProbeDebugInk {
    /// `-inkProbe.debugFont <PostScript name>` picks another font (a hairline font's outlines come
    /// closer to one pen line per stroke).
    static func drawing(_ text: String, size: CGFloat = 48, origin: CGPoint = CGPoint(x: 24, y: 100)) -> PKDrawing {
        let name = UserDefaults.standard.string(forKey: "inkProbe.debugFont") ?? "Noteworthy-Light"
        let font = CTFontCreateWithName(name as CFString, size, nil)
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
/// `-inkProbe.debugOpen probe|results` (`-inkProbe.debugShare 1` opens the share sheet on results).
enum InkProbeDebugOpen: String, Identifiable, CaseIterable {
    case probe, results
    var id: String { rawValue }

    /// A made-up run: the usual slips (ß as B, a lost umlaut, a capital), one decoy found.
    static var cannedResults: [InkProbeResult] {
        // word: (Vision off, Vision on, PencilKit)
        let slips: [String: (String?, String?, String?)] = [
            "die Straße": ("die StraBe", "die Straße", "die Straße"), "müde": ("mude", "Mode", "müde"),
            "schön": ("schon", "schon", "schon"), "weiß": ("weiB", "weiß", "weiß"),
            "der Käse": ("der Kase", "der Käse", "der Käse"), "Österreich": ("Osterreich", "Österreich", "Österreich"),
            "die Brücke": ("die Brucke", "die Brücke", nil), "fahren": ("Fahren", "Fahren", "fahren"),
        ]
        return InkProbe.words.prefix(12).enumerated().map { i, word in
            let slip = slips[word]
            let pk = slip.map { $0.2 } ?? word
            var result = InkProbeResult(id: i, word: word, visionOff: slip.map { $0.0 } ?? word, visionOffConfidence: 0.8,
                                        visionOn: slip.map { $0.1 } ?? word, visionOnConfidence: 0.9,
                                        pencilKit: pk.map { .text($0) } ?? .nothing,
                                        found: pk == word, indexableRan: true, indexable: pk ?? word,
                                        timings: InkProbeTimings(visionOff: 180, visionOn: 210, pencilKitText: 90, pencilKitSearch: 40),
                                        strokes: 9)
            result.decoys = InkProbe.decoys(for: word).map { InkProbeDecoyHit(decoy: $0, found: word == "schön") }
            return result
        }
    }
}
#endif
