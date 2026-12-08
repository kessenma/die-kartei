@testable import DieKarteiCore
import SwiftUI

/// The Spiele room, as iOS's (`ActivityCategoryView`, `.spiele`): Galgenmännchen, Popper and Runner
/// through iOS's setup and play screens (linked), Card Matching and Der · Die · Das. Android keeps its
/// Wortsuche too (iOS has the generator but no screen yet), with its own Goethe level.
struct SpieleView: View {
    @AppStorage("level") var levelRaw = GoetheLevel.a1.rawValue

    var body: some View {
        List {
            Section {
                NavigationLink {
                    HangmanSetupView(modelManager: LearnerSettings.shared)
                } label: {
                    ActivityRow("Galgenmännchen", "Guess the word letter by letter", "figure.stand")
                }
                NavigationLink {
                    VocabGameSetupView(kind: .popper)
                } label: {
                    ActivityRow("Popper", SpielKind.popper.blurb, SpielKind.popper.symbol)
                }
                NavigationLink {
                    VocabGameSetupView(kind: .runner)
                } label: {
                    ActivityRow("Runner", SpielKind.runner.blurb, SpielKind.runner.symbol)
                }
            }
            // As iOS's Spiele room: Matching and Der · Die · Das keep their homes under Vocabulary
            // and Grammar, and are linked here too so the room is the whole set.
            Section {
                NavigationLink { MatchingDeckPickerView() } label: {
                    ActivityRow("Card Matching", "Fast form ↔ meaning warm-up", "square.grid.2x2.fill")
                }
                NavigationLink { ArticleGameSetupView() } label: {
                    ActivityRow("Der · Die · Das", "Every noun's gender, against the clock", "textformat.abc")
                }
            }
            Section {
                NavigationLink { WortsucheView() } label: {
                    gameRow(.wordSearch)
                }
                Picker("Wörter aus", selection: $levelRaw) {
                    ForEach(GoetheLevel.allCases) { level in
                        Text("Goethe \(level.rawValue)").tag(level.rawValue)
                    }
                }
            }
        }
        .navigationTitle("Spiele")
    }

    func gameRow(_ kind: SpielKind) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(kind.germanTitle)
            Text("\(kind.blurb) · ~\(kind.minutes) min")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// The Goethe words of the chosen level as game words, fitted to a game's limits.
@MainActor
enum GameWords {
    static func round<Shape: GameRoundShape>(_ shape: Shape.Type, levelRaw: String, seed: UInt64) -> [GameWord] {
        let level = GoetheLevel(rawValue: levelRaw) ?? .a1
        let words = GoetheVocabService.entries(for: level).compactMap { entry in
            GameWord(german: entry.word, english: entry.translation ?? "", article: entry.article,
                     wordType: entry.wordType)
        }
        let fit = GameWordFitter.fit(words, to: Shape.requirements)
        return GameWordFitter.round(shape, from: fit, seed: seed) ?? []
    }

    static func newSeed() -> UInt64 { UInt64.random(in: 1...UInt64.max) }
}

// MARK: - Wortsuche

/// Tap a word's first letter, then its last. The grid and the check are the iOS engine's.
struct WortsucheView: View {
    @AppStorage("level") var levelRaw = GoetheLevel.a1.rawValue
    @State var puzzle: WordSearchPuzzle?
    @State var found: Set<String> = []
    @State var start: GridPoint?
    @State var message = ""
    @State var studyRound = StudyRound { .games($0) }
    @Environment(\.colorScheme) var scheme

    var body: some View {
        VStack(spacing: 12) {
            if let puzzle {
                Text("\(found.count) von \(puzzle.placements.count) gefunden")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                grid(puzzle)
                Text(message).font(.footnote).frame(minHeight: 18)
                wordList(puzzle)
                if found.count == puzzle.placements.count {
                    Button("Neues Rätsel") { newPuzzle() }.buttonStyle(.borderedProminent)
                }
            } else {
                Text(message)
                ProgressView()
            }
            Spacer(minLength: 0)
        }
        .padding()
        .navigationTitle("Wortsuche")
        .onAppear { if puzzle == nil { newPuzzle() } }
        .onDisappear { studyRound.finish() }
    }

    func grid(_ puzzle: WordSearchPuzzle) -> some View {
        let foundCells = Set(puzzle.placements.filter { found.contains($0.id) }.flatMap(\.cells))
        return VStack(spacing: 2) {
            ForEach(0..<puzzle.size, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(0..<puzzle.size, id: \.self) { col in
                        let point = GridPoint(row: row, col: col)
                        Text(puzzle.letter(at: point).map { String($0) } ?? "")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 24)
                            .background(cellColor(point, found: foundCells))
                            .onTapGesture { tap(point, in: puzzle) }
                    }
                }
            }
        }
    }

    func cellColor(_ point: GridPoint, found: Set<GridPoint>) -> Color {
        if point == start { return Color.orange.opacity(0.5) }
        if found.contains(point) { return Color.green.opacity(0.35) }
        return Color.gray.opacity(0.12)
    }

    func wordList(_ puzzle: WordSearchPuzzle) -> some View {
        let columns = [GridItem(.flexible()), GridItem(.flexible())]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 4) {
            ForEach(puzzle.placements) { placement in
                Text(found.contains(placement.id) ? placement.word.german : placement.word.english)
                    .font(.caption)
                    .strikethrough(found.contains(placement.id))
                    .foregroundStyle(found.contains(placement.id) ? Color.secondary : Color.primary)
            }
        }
    }

    func tap(_ point: GridPoint, in puzzle: WordSearchPuzzle) {
        guard let first = start else {
            start = point
            message = "Jetzt den letzten Buchstaben"
            return
        }
        start = nil
        guard let cells = line(from: first, to: point) else {
            message = "Gerade Linie: waagerecht, senkrecht oder diagonal"
            return
        }
        if let placement = puzzle.placement(matching: cells), !found.contains(placement.id) {
            found.insert(placement.id)
            studyRound.add()
            if found.count == puzzle.placements.count { studyRound.finish() }
            message = "\(placement.word.display) = \(placement.word.english)"
        } else {
            message = "Kein Wort"
        }
    }

    /// The straight run of cells between two taps, or nil when they aren't on one line.
    func line(from a: GridPoint, to b: GridPoint) -> [GridPoint]? {
        let dr = b.row - a.row, dc = b.col - a.col
        guard dr == 0 || dc == 0 || abs(dr) == abs(dc), (dr, dc) != (0, 0) else { return nil }
        let steps = max(abs(dr), abs(dc))
        let sr = dr.signum(), sc = dc.signum()
        return (0...steps).map { GridPoint(row: a.row + $0 * sr, col: a.col + $0 * sc) }
    }

    func newPuzzle() {
        studyRound.finish()   // a grid left half done still banks its time, as on iOS
        studyRound.start()
        found = []
        start = nil
        message = ""
        let seed = GameWords.newSeed()
        // Ten columns is what fits a phone, so the words stay under that.
        let words = Array(GameWords.round(WordSearchRound.self, levelRaw: levelRaw, seed: seed)
            .filter { $0.length <= 9 }.prefix(8))
        let options = WordSearchGenerator.Options(size: 10)
        puzzle = try? WordSearchGenerator.build(words: words, options: options, seed: seed)
        if puzzle == nil { message = "Kein Rätsel gebaut, nochmal versuchen" }
    }
}
