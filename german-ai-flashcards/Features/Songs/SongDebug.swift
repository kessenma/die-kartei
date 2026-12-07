//
//  SongDebug.swift
//  german-ai-flashcards
//
//  `-songs.debugOpen list|song|collect|line|save|import|select|passage|ask`: the song reader on a simulator that
//  can't tap its way in or run the tutor. Seeds one song the first time (title starts „[debug]“;
//  refused while iCloud Sync runs): lyrics written for this, with its spoken forms, the English of
//  every line and one line's note canned in, two of its words in its deck and one lookup.
//  `collect` opens it in Collect mode with words picked, `line` with a line's sheet up, `save`
//  the save sheet for the picks, `import` the add sheet with an Apple Music link in it (that one goes
//  to the network), `select` with four lines picked, `passage` with their sheet up, `ask` the
//  question sheet (one passage and two questions canned in). `-songs.debugTitle <name>` seeds
//  under that name instead (docs screenshots).
//  DEBUG only (docs/SONGS.md).
//

#if DEBUG
import SwiftUI
import SwiftData

enum SongDebugOpen: String, Identifiable, CaseIterable {
    case list, song, collect, line, save, `import`, select, passage, ask

    var id: String { rawValue }

    init?(argument: String) {
        self.init(rawValue: argument.trimmingCharacters(in: .whitespaces).lowercased())
    }
}

@MainActor
enum SongDebugSeeder {
    /// `-songs.debugTitle <name>` seeds it under a clean name for docs screenshots.
    static var title: String { UserDefaults.standard.string(forKey: "songs.debugTitle") ?? "[debug] Haltestelle" }
    static let pickedWords = ["Haltestelle", "Mut", "Regen"]
    /// A real song's Apple Music link, for the add sheet (it looks the song up and searches LRCLIB).
    static let importLink = "https://music.apple.com/de/album/pocahontas/1440842637?i=1440842640"

    /// Written for the debug seed (no one's real song), with the spoken forms a song has.
    static let lyrics = """
    Ich hab' dich gestern noch geseh'n
    an der Haltestelle, wo wir immer steh'n
    Du sagst, es gibt nix mehr zu sagen
    und ich hab' nich' den Mut, dich zu fragen

    Is' schon okay, is' schon gut
    mir fehlt grad nur ein bisschen Mut
    Is' schon okay, is' schon gut
    wir fahr'n nach Haus, wie man das tut

    Der Bus kommt spät, der Regen fällt
    auf'm Dach von meiner kleinen Welt
    Haste noch Zeit für 'nen Kaffee?
    Ich weiß, du gehst, und es tut weh

    Is' schon okay, is' schon gut
    mir fehlt grad nur ein bisschen Mut
    Oh, oh, lalala
    wir fahr'n nach Haus, wie man das tut
    """

    static let english: [String: String] = [
        "Ich hab' dich gestern noch geseh'n": "I saw you just yesterday",
        "an der Haltestelle, wo wir immer steh'n": "at the bus stop where we always stand",
        "Du sagst, es gibt nix mehr zu sagen": "You say there's nothing left to say",
        "und ich hab' nich' den Mut, dich zu fragen": "and I don't have the courage to ask you",
        "Is' schon okay, is' schon gut": "It's okay, it's fine",
        "mir fehlt grad nur ein bisschen Mut": "I'm just missing a little courage right now",
        "wir fahr'n nach Haus, wie man das tut": "we ride home, the way you do",
        "Der Bus kommt spät, der Regen fällt": "The bus comes late, the rain falls",
        "auf'm Dach von meiner kleinen Welt": "on the roof of my little world",
        "Haste noch Zeit für 'nen Kaffee?": "Do you still have time for a coffee?",
        "Ich weiß, du gehst, und es tut weh": "I know you're leaving, and it hurts",
        "Oh, oh, lalala": "Oh, oh, lalala",
    ]

    static let passage = [
        "Is' schon okay, is' schon gut",
        "mir fehlt grad nur ein bisschen Mut",
        "Is' schon okay, is' schon gut",
        "wir fahr'n nach Haus, wie man das tut",
    ]
    static let passageNote = "The singer tells themself it's fine while admitting they lack the courage to say more, so they just go home as usual. „Is'“ is spoken „ist“ and „fahr'n“ is „fahren“. „Wie man das tut“ uses „man“, the general „one“ or „you“: the way people do."
    static let questions: [(String, String)] = [
        ("Who is singing to whom?", "The singer speaks to someone they see at the bus stop: „Ich hab' dich gestern noch geseh'n“. The other person says there is nothing left to say, so it sounds like the end of a relationship."),
        ("What is this song about?", "It's about meeting someone at a bus stop after a break-up and not finding the courage to talk. The chorus „Is' schon okay, is' schon gut“ repeats that it's fine, though the next line says courage is missing."),
    ]

    static let note = "„Mir fehlt Mut“ means „I lack courage“: in German the thing that is missing is the subject and the person is in the dative (mir). „Grad“ is spoken German for „gerade“, here „right now“."

    @discardableResult
    static func seed(in context: ModelContext) -> Song? {
        let all = (try? context.fetch(FetchDescriptor<Song>())) ?? []
        if let existing = all.first(where: { $0.title == title }) {
            cannedNotes(on: existing)
            try? context.save()
            return existing
        }
        guard !SyncManager.shared.isRunning else { return nil }
        let song = Song(title: title, artist: "Die Kartei", lyrics: lyrics, sourceKind: .paste)
        song.album = "Beispiele"
        song.durationSeconds = 187
        song.lyricsProviderRaw = "paste"
        song.setTranslations(english.map { SongLineGloss(german: $0.key, english: $0.value) })
        song.translationModelRaw = MLXModel.appleIntelligence.rawValue
        song.setNote(note, for: "mir fehlt grad nur ein bisschen Mut")
        song.recordLookup(german: "fehlen", english: "to be missing")
        cannedNotes(on: song)
        context.insert(song)
        SongDeckStore.saveWord(german: "die Haltestelle", english: "stop (bus, tram)", song: song, feedsCoach: false, context: context)
        SongDeckStore.saveWord(german: "der Regen", english: "rain", song: song, feedsCoach: false, context: context)
        try? context.save()
        return song
    }
}

extension SongDebugSeeder {
    /// The passage note and the questions, added to a song seeded before they existed.
    static func cannedNotes(on song: Song) {
        if song.passageNote(for: passage) == nil {
            song.setNote(passageNote, for: SongNoteKey.passage(passage))
        }
        if song.questions.isEmpty {
            for (question, answer) in questions { song.setNote(answer, for: SongNoteKey.question(question)) }
        }
    }
}

/// The screen a `-songs.debugOpen` argument names.
struct SongDebugScreen: View {
    let open: SongDebugOpen
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService

    @Environment(\.modelContext) private var modelContext
    @State private var song: Song?
    @State private var tried = false

    var body: some View {
        Group {
            if open == .list || open == .import {
                SongListView(modelManager: modelManager, mlxService: mlxService,
                             debugImportLink: open == .import ? SongDebugSeeder.importLink : nil)
            } else if let song {
                switch open {
                case .song, .list, .import:
                    SongDetailView(song: song, modelManager: modelManager, mlxService: mlxService)
                case .collect:
                    SongDetailView(song: song, modelManager: modelManager, mlxService: mlxService,
                                   debugPicks: SongDebugSeeder.pickedWords)
                case .line:
                    SongDetailView(song: song, modelManager: modelManager, mlxService: mlxService,
                                   debugLine: "mir fehlt grad nur ein bisschen Mut")
                case .select, .passage:
                    SongDetailView(song: song, modelManager: modelManager, mlxService: mlxService,
                                   debugLines: open == .passage ? SongDebugSeeder.passage
                                       : Array(SongDebugSeeder.passage.prefix(2)) + ["wir fahr'n nach Haus, wie man das tut"],
                                   debugOpenPassage: open == .passage)
                case .ask:
                    SongDetailView(song: song, modelManager: modelManager, mlxService: mlxService, debugAsk: true)
                case .save:
                    JobVocabSaveSheet(
                        picks: SongDebugSeeder.pickedWords.map {
                            JobVocabPick(german: $0, example: JobVocabAnalyzer.sentence(containing: $0, in: song.lyrics))
                        },
                        ownDeck: VocabOwnDeck(
                            parentID: song.id,
                            title: SongDeckStore.deckTitle(for: song),
                            footer: "This song's own deck, also under Hören ▸ Lieder.",
                            sourceText: song.lyrics,
                            sourceNoun: "song",
                            sentenceNoun: "line from the song",
                            tutorWrote: song.model,
                            deckID: song.deckID,
                            preferredKind: .song,
                            newDeckGenerator: SongDeckStore.generatorRaw,
                            newDeckName: "Lieder-Wortschatz",
                            coachSource: "song",
                            lookups: song.lookups,
                            make: { SongDeckStore.orCreateDeck(for: song, context: $0) },
                            touch: { song.updatedAt = .now }
                        ),
                        modelManager: modelManager,
                        mlxService: mlxService
                    ) { added, deck, _ in
                        print("[songs] added \(added) to \(deck)")
                    }
                }
            } else if tried {
                ContentUnavailableView("No debug song", systemImage: "music.note",
                                       description: Text("Turn iCloud Sync off to seed one."))
            } else {
                ProgressView()
            }
        }
        .onAppear {
            guard !tried else { return }
            tried = true
            song = SongDebugSeeder.seed(in: modelContext)
            print("[songs] open \(open.rawValue): \(song == nil ? "no song" : "ok")")
        }
    }
}
#endif
