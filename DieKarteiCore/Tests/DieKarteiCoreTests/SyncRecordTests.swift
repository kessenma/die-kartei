import Foundation
import Testing
@testable import DieKarteiCore

/// The Android side of the iOS ⇄ Android record contract: every shared record reads and writes
/// the golden payloads the iOS codecs produce (`sync_golden.json`, written and checked by the
/// iOS `SyncGoldenTests`). If this passes and the iOS suite passes, a record written on Android
/// is a row iOS applies, and the other way round.
@Suite struct SyncRecordTests {
    struct Golden {
        let kind: String
        let label: String
        let name: String
        let payload: SyncPayload
    }

    static let document: [String: SyncJSON] = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("sync_golden.json")
        return (try? SyncJSON(data: Data(contentsOf: url)))?.objectValue ?? [:]
    }()

    static let records: [Golden] = (document["records"]?.arrayValue ?? []).compactMap { r in
        guard let kind = r["kind"]?.stringValue, let label = r["label"]?.stringValue,
              let name = r["name"]?.stringValue, let payload = r["payload"]?.objectValue else { return nil }
        return Golden(kind: kind, label: label, name: name, payload: payload)
    }

    static func golden(_ kind: String, _ label: String) -> SyncPayload {
        records.first { $0.kind == kind && $0.label == label }?.payload ?? [:]
    }

    static func id(_ key: String) -> String? { document["ids"]?[key]?.stringValue }

    /// Decode with the record type for the kind, then write back out.
    static func roundTrip(_ g: Golden) -> (name: String, payload: SyncPayload)? {
        switch g.kind {
        case "SavedDeck": let r = DeckRecord(payload: g.payload); return (r.name.description, r.payload)
        case "SavedCard": let r = CardRecord(payload: g.payload); return (r.name.description, r.payload)
        case "QuizResult": let r = QuizResultRecord(payload: g.payload); return (r.name.description, r.payload)
        case "StudyDay": let r = StudyDayRecord(payload: g.payload); return (r.name.description, r.payload)
        case "LearnerProfile": let r = LearnerProfileRecord(payload: g.payload); return (r.name.description, r.payload)
        case "ChatConversation": let r = ChatConversationRecord(payload: g.payload); return (r.name.description, r.payload)
        case "ChatMessage": let r = ChatMessageRecord(payload: g.payload); return (r.name.description, r.payload)
        case "LearnedPhrase": let r = LearnedPhraseRecord(payload: g.payload); return (r.name.description, r.payload)
        case "KasusRound": let r = KasusRoundRecord(payload: g.payload); return (r.name.description, r.payload)
        case "ArchivedMemoryItem": let r = ArchivedMemoryRecord(payload: g.payload); return (r.name.description, r.payload)
        case "PrepositionStat": let r = PrepositionStatRecord(payload: g.payload); return (r.name.description, r.payload)
        case "PrepositionRound": let r = PrepositionRoundRecord(payload: g.payload); return (r.name.description, r.payload)
        case "ArticleWordStat": let r = ArticleWordStatRecord(payload: g.payload); return (r.name.description, r.payload)
        case "ArticleRound": let r = ArticleRoundRecord(payload: g.payload); return (r.name.description, r.payload)
        case "MatchingPairStat": let r = MatchingPairStatRecord(payload: g.payload); return (r.name.description, r.payload)
        case "MatchingRound": let r = MatchingRoundRecord(payload: g.payload); return (r.name.description, r.payload)
        case "HoerenRound": let r = HoerenRoundRecord(payload: g.payload); return (r.name.description, r.payload)
        case "StudyStory": let r = StudyStoryRecord(payload: g.payload); return (r.name.description, r.payload)
        case "StoryReadingSession": let r = StoryReadingSessionRecord(payload: g.payload); return (r.name.description, r.payload)
        case "StoryQuizAttempt": let r = StoryQuizAttemptRecord(payload: g.payload); return (r.name.description, r.payload)
        case "JournalEntry": let r = JournalEntryRecord(payload: g.payload); return (r.name.description, r.payload)
        case "ClassCourse": let r = ClassCourseRecord(payload: g.payload); return (r.name.description, r.payload)
        case "ClassEntry": let r = ClassEntryRecord(payload: g.payload); return (r.name.description, r.payload)
        case "ClassMaterial": let r = ClassMaterialRecord(payload: g.payload); return (r.name.description, r.payload)
        case "JobPosting": let r = JobPostingRecord(payload: g.payload); return (r.name.description, r.payload)
        case "Song": let r = SongRecord(payload: g.payload); return (r.name.description, r.payload)
        default: return nil
        }
    }

    static func t(_ seconds: Double) -> Date { Date(timeIntervalSinceReferenceDate: seconds) }

    /// A flattened server copy read into its record and written back out.
    static func roundTripFlat(_ kind: String, _ flat: SyncPayload) -> SyncPayload? {
        roundTrip(Golden(kind: kind, label: "", name: "", payload: flat))?.payload
    }

    @Test func theGoldenFileIsThere() {
        #expect(Self.records.count >= 24)
        #expect(Set(Self.records.map(\.kind)) == ["SavedDeck", "SavedCard", "QuizResult", "StudyDay", "LearnerProfile",
                                                  "ChatConversation", "ChatMessage", "LearnedPhrase", "KasusRound",
                                                  "ArchivedMemoryItem", "PrepositionStat", "PrepositionRound",
                                                  "ArticleWordStat", "ArticleRound", "MatchingPairStat", "MatchingRound",
                                                  "HoerenRound", "StudyStory", "StoryReadingSession", "StoryQuizAttempt",
                                                  "JournalEntry", "ClassCourse", "ClassEntry", "ClassMaterial",
                                                  "JobPosting", "Song"])
    }

    @Test(arguments: records.indices)
    func recordsReadAndWriteTheIOSPayloads(_ i: Int) {
        let g = Self.records[i]
        let out = Self.roundTrip(g)
        #expect(out?.name == g.name, "\(g.kind) \(g.label)")
        #expect(out?.payload == g.payload, "\(g.kind) \(g.label)")
    }

    @Test func idsMatchIOS() {
        let deck = SyncSingletonDecks.wortschatzDeckID
        #expect(deck.uuidString == Self.id("wortschatzDeck"))
        #expect(SyncSingletonDecks.cardID(deckID: deck, germanWord: "Sie").uuidString == Self.id("card:Sie"))
        #expect(SyncSingletonDecks.cardID(deckID: deck, germanWord: "sie").uuidString == Self.id("card:sie"))
        #expect(Self.id("card:Sie") != Self.id("card:sie"))
        #expect(SyncKinds.learnerProfileName.description == Self.id("learnerProfile"))
        #expect(StudyDayRecord(day: "2026-11-27").name.description == Self.id("studyDay:2026-11-27"))
    }

    /// Records built the way Android code builds them (not decoded) come out as iOS's rows do.
    @Test func recordsBuiltOnAndroidMatchIOSRows() {
        #expect(DeckRecord.wortschatz(wordCount: 2825, createdAt: Self.t(815_000_200)).payload
                == Self.golden("SavedDeck", "wortschatz"))

        var sie = CardRecord.wortschatz(word: "Sie", translation: "you (formal)", wordType: "pronoun", article: nil,
                                        example: "Kommen Sie aus Berlin?", sortOrder: 41)
        sie.easeFactor = 2.6
        sie.interval = 1
        sie.repetitions = 1
        sie.nextReviewDate = Self.t(815_086_800)
        sie.totalReviews = 1
        sie.leitnerBox = 1
        sie.noteReview(correct: true, at: Self.t(815_000_400))
        #expect(sie.payload == Self.golden("SavedCard", "wortschatz"))

        let bare = CardRecord(id: UUID(uuidString: "55555555-5555-4555-8555-555555555555")!,
                              deck: UUID(uuidString: "33333333-3333-4333-8333-333333333333")!,
                              germanWord: "leer", englishTranslation: "empty")
        #expect(bare.payload == Self.golden("SavedCard", "bare"))

        var day = StudyDayRecord(day: "2026-11-28", lastActivityAt: Self.t(816_100_000))
        #expect(day.payload == Self.golden("StudyDay", "bare"))
        for (i, field) in SyncKinds.studyDayCounterFields.enumerated() { day[field] = i + 1 }
        day.day = "2026-11-27"
        day.lastActivityAt = Self.t(816_000_000.75)
        #expect(day.payload == Self.golden("StudyDay", "full"))

        #expect(LearnerProfileRecord().payload == Self.golden("LearnerProfile", "bare"))

        // A new chat's defaults are iOS's `ChatConversation(config: ConversationConfig(model:))`.
        // (`MLXModel.hero` lives outside the core; the golden row has the model iOS picked.)
        let bareChat = Self.golden("ChatConversation", "bare")
        let chat = ChatConversationRecord(id: UUID(uuidString: "BBBBBBBB-BBBB-4BBB-8BBB-BBBBBBBBBBBB")!,
                                          modelRaw: bareChat.string("modelRaw") ?? "", createdAt: Self.t(816_400_000))
        #expect(chat.payload == bareChat)
        let config = ConversationConfig(model: .gemma4_E4B_german)
        #expect(chat.title == config.displayTitle)
        #expect(chat.modeRaw == config.mode.rawValue)
        #expect(chat.levelRaw == config.level.rawValue)
        #expect(chat.formalityRaw == config.formality.rawValue)
        #expect(chat.strictnessRaw == config.strictness.rawValue)
        #expect(chat.feedbackStyleRaw == config.feedbackStyle.rawValue)
        #expect(chat.inputModeRaw == config.inputMode.rawValue)
        #expect(chat.correctionsEnabled == config.correctionsEnabled)
        #expect(chat.autoPlay == config.autoPlay)

        let hello = ChatMessageRecord(id: UUID(uuidString: "DDDDDDDD-DDDD-4DDD-8DDD-DDDDDDDDDDDD")!,
                                      conversation: chat.id, roleRaw: ChatRole.assistant.rawValue, text: "Hallo!",
                                      sortOrder: 0, createdAt: Self.t(816_400_010))
        #expect(hello.payload == Self.golden("ChatMessage", "bare"))

        let bye = LearnedPhraseRecord(id: UUID(uuidString: "FFFFFFFF-FFFF-4FFF-8FFF-FFFFFFFFFFFF")!,
                                      german: "Tschüss", english: "Bye", createdAt: Self.t(816_500_100))
        #expect(bye.payload == Self.golden("LearnedPhrase", "bare"))
    }

    /// A lesson read on Android is the row iOS's `recordLessonRead` inserts.
    @Test func lessonReadMatchesIOS() {
        var lesson = KasusRoundRecord.lessonRead(topicKey: "akkusativ", seconds: 95, at: Self.t(816_700_100))
        lesson.roundKey = "0B0B0B0B-0B0B-4B0B-8B0B-0B0B0B0B0B0B"
        #expect(lesson.payload == Self.golden("KasusRound", "lesson"))
        #expect(KasusRoundRecord(payload: Self.golden("KasusRound", "legacy")).key == "816700200.0|dat-markt-2|dativ|fill")
    }

    /// A drill round played on Android is the row iOS's `recordRound` inserts for the same result,
    /// and reads back as the same facts (progress, Verlauf and Verwechslungs-Paare use them).
    @Test func drillRoundMatchesIOS() {
        func item(_ sentence: String, _ phrase: String, _ answer: String, _ pick: String, _ genus: Gender,
                  _ outcome: KasusItemOutcome) -> KasusItemResult {
            let record = KasusRoundItem(sentence: sentence, phraseStart: 0, phrase: phrase, answer: answer, pick: pick,
                                        kasus: .dativ, genus: genus, outcome: outcome, explanation: "{dat:Dativ} nach mit.")
            return KasusItemResult(kasus: .dativ, genus: genus, firstTry: outcome == .right,
                                   slip: outcome == .genderSlip, record: record)
        }
        var result = KasusRoundResult(
            storyID: KasusRoundStep.quick.roundID(topicKey: "dativ"), topic: .kasus(.dativ), step: .quick,
            items: [item("Mit dem Hund.", "dem Hund", "dem", "dem", .der, .right),
                    item("Mit der Katze.", "der Katze", "der", "dem", .die, .genderSlip),
                    item("Mit dem Kind.", "dem Kind", "dem", "das", .das, .caseMiss)],
            durationSeconds: 42)
        result.id = UUID(uuidString: "0F0F0F0F-0F0F-4F0F-8F0F-0F0F0F0F0F0F")!
        let record = KasusRoundRecord(result: result, date: Self.t(816_700_300))
        #expect(record.payload == Self.golden("KasusRound", "drill"))

        let read = KasusRoundRecord(payload: Self.golden("KasusRound", "drill"))
        #expect(read.isQuickRound && read.isListed && read.unit == .dativ)
        #expect(read.items.map(\.outcome) == [.right, .genderSlip, .caseMiss])
        #expect(read.perCase == [.dativ: KasusCaseTally(asked: 3, firstTry: 1)])
        #expect(KasusProgress(rounds: [read]).quickRoundDone(.dativ))

        // Lösung zeigen afterwards (iOS KasusRound.applyAnswersShown): the misses are flagged as
        // shown, the right answer stays as it was, and the round keeps its key.
        var shown = read
        shown.applyAnswersShown()
        #expect(shown.revealedAnswers && shown.key == read.key)
        #expect(shown.items.map(\.wasRevealed) == [false, true, true])
        #expect(shown.items.map(\.outcome) == [.right, .genderSlip, .caseMiss])
        #expect(KasusRoundRecord(payload: shown.payload).items.map(\.wasRevealed) == [false, true, true])
    }

    /// One question of each kind; the same as iOS's SyncGoldenTests `storyQuestions()`.
    static func storyQuestions() -> [StoryQuestion] {
        [
            StoryQuestion(kind: .multipleChoice, question: "Was kauft Anna?", options: ["Äpfel", "Birnen", "Brot"],
                          correctIndex: 0, answer: "Äpfel", evidence: "Was kosten die Äpfel?"),
            StoryQuestion(kind: .fillInBlank, question: "Zwei Euro das ______.", options: [], correctIndex: nil,
                          answer: "Kilo", evidence: "Zwei Euro das Kilo."),
            StoryQuestion(kind: .fillInBlankChoices, question: "Was ______ die Äpfel?", options: ["kosten", "sind", "haben"],
                          correctIndex: 0, answer: "kosten", evidence: nil),
            StoryQuestion(kind: .freeResponse, question: "Wie viel kostet ein Kilo?", options: [], correctIndex: nil,
                          answer: "Zwei Euro.", evidence: "Zwei Euro das Kilo."),
        ]
    }

    /// A story kept on Android is the row iOS's `StoryStudyService` writes for the same story, and
    /// reads back as the same facts; likewise a reading stretch and a quiz.
    @Test func storiesMatchIOS() throws {
        var story = StudyStoryRecord(topic: "Ein Tag am Markt", level: .a2, genre: .dialog, createdAt: Self.t(817_200_000))
        story.id = try #require(UUID(uuidString: "5A5A5A5A-5A5A-4A5A-8A5A-5A5A5A5A5A5A"))
        story.title = "Auf dem Markt"
        story.storyText = "Anna: Guten Morgen! Was kosten die Äpfel?\n\nTom: Zwei Euro das Kilo."
        story.englishText = "Anna: Good morning! How much are the apples?\n\nTom: Two euros a kilo."
        story.setGlossary([GlossaryEntry(german: "der Apfel", english: "apple"), GlossaryEntry(german: "kosten", english: "to cost")])
        story.setQuestions(Self.storyQuestions())
        story.setSpeakers([StorySpeaker(name: "Anna", role: .female), StorySpeaker(name: "Tom", role: .boy)])
        story.setImages([StoryImageRecord(fileName: "00.png", prompt: "a market stall", paragraphAnchorIndex: nil),
                         StoryImageRecord(fileName: "01.png", prompt: "apples", paragraphAnchorIndex: 1)])
        story.recordLookup(german: "Kilo", english: "kilo")
        story.recordLookup(german: "Morgen", english: "morning")
        story.modelRaw = MLXModel.gemma4_E4B_german.rawValue
        story.deckIDRaw = "5B5B5B5B-5B5B-4B5B-8B5B-5B5B5B5B5B5B"
        story.generationComplete = true
        story.bestScore = 75
        story.lastStudiedAsListening = true
        story.setKeyPoints(["Anna buys apples.", "They cost two euros a kilo."])
        story.easyReading = true
        #expect(story.payload == Self.golden("StudyStory", "full"))

        var bare = StudyStoryRecord(topic: "Im Zoo", level: .b1, genre: .alltag, createdAt: Self.t(817_200_100))
        bare.id = try #require(UUID(uuidString: "5C5C5C5C-5C5C-4C5C-8C5C-5C5C5C5C5C5C"))
        #expect(bare.payload == Self.golden("StudyStory", "bare"))

        let read = StudyStoryRecord(payload: Self.golden("StudyStory", "full"))
        #expect(read.level == .a2 && read.genre == .dialog)
        #expect(read.questions == Self.storyQuestions())
        #expect(read.lookups.map(\.german) == ["Morgen", "Kilo"])
        #expect(read.coverImage?.fileName == "00.png" && read.headerImage?.fileName == "00.png")
        #expect(read.keyPoints.count == 2 && read.hasKeyPoints)
        #expect(read.wordCount == 12)

        var reading = StoryReadingSessionRecord(storyID: story.id, storyTitle: story.title, levelRaw: story.levelRaw,
                                                seconds: 95, wasListening: false, lookups: 2, wordsSaved: 1, date: Self.t(817_200_500))
        reading.id = try #require(UUID(uuidString: "5D5D5D5D-5D5D-4D5D-8D5D-5D5D5D5D5D5D"))
        reading.wordsRead = 12
        #expect(reading.payload == Self.golden("StoryReadingSession", "full"))

        var quiz = StoryQuizAttemptRecord(storyID: story.id, storyTitle: story.title, levelRaw: story.levelRaw,
                                          questionCount: 4, correctCount: 3, durationSeconds: 140, wasListening: true,
                                          writtenCount: 1, date: Self.t(817_200_700))
        quiz.id = try #require(UUID(uuidString: "5E5E5E5E-5E5E-4E5E-8E5E-5E5E5E5E5E5E"))
        #expect(quiz.payload == Self.golden("StoryQuizAttempt", "full"))
        #expect(quiz.scorePercentage == 75 && !quiz.isPerfect)

        let summary = StoryProgressService.summary(sessions: [reading], attempts: [quiz], asOf: Self.t(817_200_800))
        #expect(summary.totalSeconds == 95 && summary.quizCount == 1 && summary.questionsCorrect == 3)
        #expect(StoryReadingTotals.secondsByStory([reading, reading]) == [story.id: 190])
    }

    /// A checked essay's check; the same as iOS's SyncGoldenTests `journalCheck()`.
    static func journalCheck() -> WritingCheck {
        WritingCheck(
            sentences: [
                WritingSentenceCheck(index: 0, original: "Am Samstag bin ich früh aufgestanden.", outcome: .ok),
                WritingSentenceCheck(index: 1, original: "Ich habe mit meine Eltern telefoniert.", outcome: .fix,
                                     corrected: "Ich habe mit meinen Eltern telefoniert.", reason: "Dativ plural after mit",
                                     categoryRaw: "dativ", applied: true),
            ],
            comment: "Clear and well ordered; watch the Dativ after mit.",
            score: WritingScore(ok: 1, fix: 1, unsure: 0, skipped: 0, words: 12, targetMin: 110, targetMax: 180),
            modelID: "test/model",
            checkedAt: t(817_300_200)
        )
    }

    /// An entry kept on Android is the row iOS's Schreiben room writes for the same writing, and
    /// reads back as the same facts.
    @MainActor @Test func journalMatchesIOS() throws {
        var essay = JournalEntryRecord(kind: .aufsatz, level: .b1, day: Self.t(817_300_000), now: Self.t(817_300_000))
        essay.id = try #require(UUID(uuidString: "6A6A6A6A-6A6A-4A6A-8A6A-6A6A6A6A6A6A"))
        essay.updatedAt = Self.t(817_300_400)
        essay.title = "Mein Wochenende"
        essay.text = "Am Samstag bin ich früh aufgestanden. Ich habe mit meinen Eltern telefoniert."
        essay.promptID = "b1-aufsatz-wochenende"
        essay.promptDE = "Was hast du am Wochenende gemacht?"
        essay.promptEN = "What did you do at the weekend?"
        essay.promptSourceRaw = JournalPromptSource.bank.rawValue
        essay.promptFocusRaw = GrammarFocus.perfekt.rawValue
        essay.targetMin = 110
        essay.targetMax = 180
        essay.inkHeight = 1536
        essay.inkStrokeCount = 42
        essay.inkPaperRaw = "sepia"
        essay.transcriptConfirmedAt = Self.t(817_300_100)
        essay.record(Self.journalCheck(), checkedText: essay.text, now: Self.t(817_300_400))
        essay.sharedWithCoachAt = Self.t(817_300_300)
        essay.setLookups([JournalLookup(german: "telefonieren", english: "to phone", at: Self.t(817_300_050))])
        essay.creditedWords = 12
        #expect(essay.payload == Self.golden("JournalEntry", "essay"))

        var page = JournalEntryRecord(kind: .tagebuch, level: .a2, day: Self.t(817_300_000), now: Self.t(817_300_500))
        page.id = try #require(UUID(uuidString: "6B6B6B6B-6B6B-4B6B-8B6B-6B6B6B6B6B6B"))
        #expect(page.payload == Self.golden("JournalEntry", "bare"))

        let read = JournalEntryRecord(payload: Self.golden("JournalEntry", "essay"))
        #expect(read.kind == .aufsatz && read.level == .b1 && read.promptFocus == .perfekt && read.promptSource == .bank)
        #expect(read.check == Self.journalCheck() && read.hasCheck && !read.checkIsStale)
        #expect(read.lookups.map(\.german) == ["telefonieren"])
        #expect(read.hasPrompt && read.hasTarget && read.hasInk && read.wordCount == 12)
        #expect(read.displayTitle == "Mein Wochenende")
        #expect(read.day == Calendar.current.startOfDay(for: Self.t(817_300_000)))
        var edited = read
        edited.text += " Es war schön."
        #expect(edited.checkIsStale)
        #expect(JournalEntries.todayTagebuch(in: [read, page], now: Self.t(817_300_000))?.id == page.id)
    }

    /// Local midnight of a calendar date (iOS's SyncGoldenTests `day`).
    static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// The same as iOS's SyncGoldenTests `classWords()` / `classCorrections()` / `classQuestions()`.
    static func classWords() -> [ClassWord] {
        [ClassWord(id: UUID(uuidString: "7E7E7E7E-7E7E-4E7E-8E7E-7E7E7E7E7E01")!, german: "der Schrank", english: "wardrobe", addedToDeck: true),
         ClassWord(id: UUID(uuidString: "7E7E7E7E-7E7E-4E7E-8E7E-7E7E7E7E7E02")!, german: "hängen")]
    }

    static func classCorrections() -> [TeacherCorrection] {
        [TeacherCorrection(id: "corr-1", said: "Ich stelle die Lampe auf dem Tisch.", better: "Ich stelle die Lampe auf den Tisch.",
                           note: "wohin? + Akkusativ", at: t(817_400_250))]
    }

    static func classQuestions() -> [String: ClassQuestion] {
        ["q-1": ClassQuestion(id: "q-1", text: "Warum „auf den Tisch“?", context: "Übung Dativ D1",
                              createdAt: t(817_400_150), at: t(817_400_150))]
    }

    /// A course, an entry and a pasted handout made on Android through the editors' writes are the
    /// rows iOS's Deutschkurs room writes for them, and read back as the same facts.
    /// The pasted posting of iOS's golden samples, built as Android's paste saves it.
    @MainActor @Test func jobPrepMatchesIOS() throws {
        var posting = JobPostingRecord(id: try #require(UUID(uuidString: "8A8A8A8A-8A8A-4A8A-8A8A-8A8A8A8A8A8A")),
                                       title: "Softwareentwickler (m/w/d)",
                                       text: "Wir suchen ab sofort eine:n Entwickler:in.\nFundierte Kenntnisse in Swift.",
                                       createdAt: Self.t(817_500_000))
        posting.company = "Kartei GmbH"
        posting.location = "Berlin"
        posting.recordLookup(german: "ab sofort", english: "starting immediately")
        posting.recordLookup(german: " fundiert ", english: "solid")
        posting.deckID = try #require(UUID(uuidString: "8D8D8D8D-8D8D-4D8D-8D8D-8D8D8D8D8D8D"))
        posting.readingSeconds = 95
        posting.lastOpenedAt = Self.t(817_500_300)
        posting.updatedAt = Self.t(817_500_200)
        #expect(posting.payload == Self.golden("JobPosting", "paste"))

        let read = JobPostingRecord(payload: Self.golden("JobPosting", "paste"))
        #expect(read == posting)
        #expect(read.lookups.map(\.german) == ["fundiert", "ab sofort"])
        #expect(read.detailLine == "Kartei GmbH · Berlin" && read.wordCount == 10 && read.sourceKind == .paste)

        // The résumé stays on the device: its own kind, never in a sync list.
        var resume = ResumeRecord(now: Self.t(817_500_400))
        resume.fullText = "Lebenslauf"
        resume.facts = [ResumeFact(id: "f1", text: "5 Jahre iOS")]
        let back = ResumeRecord(payload: resume.payload)
        #expect(back == resume && back.facts.map(\.text) == ["5 Jahre iOS"])
        resume.facts = []
        #expect(resume.factsJSON == nil)
        #expect(!SyncKinds.all.contains { $0.kind == ResumeRecord.spec.kind })
        #expect((resume as Any) is LocalOnlyRecord)
    }

    /// The songs of iOS's golden samples, built as Android's add sheet, reader and translator
    /// write them.
    @MainActor @Test func songsMatchIOS() throws {
        let match = LyricsMatch(id: 4242, trackName: "Haltestelle", artistName: "Die Kartei", albumName: "Lieder",
                                duration: 185, plainLyrics: "Ich hab' dich gestern noch geseh'n\nAn der Haltestelle\n\nIs' schon okay",
                                syncedLyrics: "[00:01.00]Ich hab' dich gestern noch geseh'n")
        var song = SongRecord.from(match, link: .spotify, url: URL(string: "https://open.spotify.com/track/6aIHRl2E7HJ148v0zSE5xq"),
                                   reference: nil, now: Self.t(817_600_000))
        song.id = try #require(UUID(uuidString: "5A5A5A5A-5A5A-4A5A-8A5A-5A5A5A5A5A5A"))
        song.recordLookup(german: "Haltestelle", english: "stop")
        song.setTranslations(SongLineGloss.upsert(song.lineTranslations, german: "Ich hab' dich gestern noch geseh'n",
                                                  english: "I saw you just yesterday"))
        song.setTranslations(SongLineGloss.upsert(song.lineTranslations, german: "An der Haltestelle", english: "At the stop"))
        song.setNote("„geseh'n“ is „gesehen“ with the e left off.", for: "Ich hab' dich gestern noch geseh'n")
        song.translationModelRaw = MLXModel.gemma4_E2B_german.rawValue
        song.modelRaw = MLXModel.gemma4_E2B_german.rawValue
        song.deckID = try #require(UUID(uuidString: "5D5D5D5D-5D5D-4D5D-8D5D-5D5D5D5D5D5D"))
        song.readingSeconds = 120
        song.lastOpenedAt = Self.t(817_600_300)
        song.updatedAt = Self.t(817_600_200)
        #expect(song.payload == Self.golden("Song", "full"))

        let read = SongRecord(payload: Self.golden("Song", "full"))
        #expect(read == song)
        #expect(read.sourceKind == .spotify && read.lookups.map(\.german) == ["Haltestelle"])
        #expect(read.english(for: "an der haltestelle") == "At the stop")
        #expect(read.untranslatedLines == ["Is' schon okay"])
        #expect(read.noteIndex.count == 1 && read.deckTitle == "Lied: Haltestelle")
        #expect(SongMatch.existing(match, in: [read])?.id == read.id)

        var pasted = SongRecord.pasted(title: "Ohne Link", artist: "", lyrics: "Nur ein Satz", link: nil, url: nil,
                                       reference: nil, now: Self.t(817_600_400))
        pasted.id = try #require(UUID(uuidString: "5B5B5B5B-5B5B-4B5B-8B5B-5B5B5B5B5B5B"))
        #expect(pasted.payload == Self.golden("Song", "paste"))
    }

    @MainActor @Test func classNotesMatchIOS() throws {
        let edit = ClassCourseEdit(
            name: " Deutsch A2 an der Uni ", kind: .course, teacher: "Frau Müller", teacherEmail: "mueller@uni.example",
            courseURL: "moodle.uni.example/a2", goal: "B1 bis zum Sommer", levelRaw: "A2", hasDates: true,
            startDate: Self.day(2026, 10, 12), endDate: Self.day(2027, 1, 17), isArchived: false, weekdays: [4, 2],
            hasTime: true, time: Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: Self.day(2026, 11, 1))!,
            hasNextSession: false, nextSession: Self.day(2026, 11, 6)
        )
        var course = ClassCourseRecord(edit: edit, sortOrder: 2, now: Self.t(817_400_000))
        course.id = try #require(UUID(uuidString: "7A7A7A7A-7A7A-4A7A-8A7A-7A7A7A7A7A7A"))
        course.deckIDRaw = "7D7D7D7D-7D7D-4D7D-8D7D-7D7D7D7D7D7D"
        course.nextSessionAt = Self.t(815_634_000)
        course.questionsJSON = ClassRecordJSON.encoded(Self.classQuestions())
        course.updatedAt = Self.t(817_400_500)
        #expect(course.payload == Self.golden("ClassCourse", "full"))

        var bare = ClassCourseRecord(courseName: "Deutschkurs", now: Self.t(817_400_100))
        bare.id = try #require(UUID(uuidString: "7B7B7B7B-7B7B-4B7B-8B7B-7B7B7B7B7B7B"))
        #expect(bare.payload == Self.golden("ClassCourse", "bare"))

        let entryID = try #require(UUID(uuidString: "7C7C7C7C-7C7C-4C7C-8C7C-7C7C7C7C7C7C"))
        var entry = ClassEntryRecord(course: course.id, date: Self.day(2026, 11, 2), id: entryID, now: Self.t(817_400_200))
        entry.apply(ClassEntryEdit(
            date: Self.day(2026, 11, 2), title: "Kapitel 4 · Wechselpräpositionen ", foci: [.dativ, .wechselpraepositionen],
            topics: ["Wohnen", "Im Zimmer"], words: Self.classWords() + [ClassWord(german: "  ")],
            notes: "Wo? + Dativ, wohin? + Akkusativ.\n", homework: "Arbeitsbuch S. 42, Übung 3", hasDue: true,
            due: Self.day(2026, 11, 4)
        ), now: Self.t(817_400_300))
        entry.recallJSON = ClassRecordJSON.encoded(["Wechselpräpositionen", "der Schrank"])
        entry.teacherCorrectionsJSON = ClassRecordJSON.encoded(Self.classCorrections())
        #expect(entry.payload == Self.golden("ClassEntry", "full"))

        var handout = ClassMaterialRecord(id: try #require(UUID(uuidString: "7F7F7F7F-7F7F-4F7F-8F7F-7F7F7F7F7F7F")),
                                          entry: entryID, title: "Wohnungsanzeige",
                                          text: "Schöne 2-Zimmer-Wohnung, die Miete ist 800 Euro.", now: Self.t(817_400_400))
        handout.setLookups([GlossaryEntry(german: "die Miete", english: "rent")])
        #expect(handout.payload == Self.golden("ClassMaterial", "paste"))

        let readCourse = ClassCourseRecord(payload: Self.golden("ClassCourse", "full"))
        #expect(readCourse.courseName == "Deutsch A2 an der Uni" && readCourse.kind == .course)
        #expect(readCourse.startDate == Self.day(2026, 10, 12) && readCourse.endDate == Self.day(2027, 1, 17))
        #expect(readCourse.level == .a2 && readCourse.meetingWeekdays == [2, 4] && readCourse.meetingMinutes == 18 * 60)
        #expect(readCourse.subtitleLine == "Course · Frau Müller")
        #expect(readCourse.pageURL?.absoluteString == "https://moodle.uni.example/a2")
        #expect(readCourse.teacherMailURL?.absoluteString == "mailto:mueller@uni.example")
        #expect(readCourse.totalWeeks == ClassCourseDates.weeks(start: Self.day(2026, 10, 12), end: Self.day(2027, 1, 17), calendar: .current))
        #expect(readCourse.openQuestions.map(\.text) == ["Warum „auf den Tisch“?"])

        let read = ClassEntryRecord(payload: Self.golden("ClassEntry", "full"))
        #expect(read.date == Self.day(2026, 11, 2) && read.homeworkDue == Self.day(2026, 11, 4))
        #expect(read.words == Self.classWords() && read.teacherCorrections == Self.classCorrections())
        #expect(read.recall == ["Wechselpräpositionen", "der Schrank"])
        #expect(read.grammarFoci == GrammarFocus.allCases.filter { [.wechselpraepositionen, .dativ].contains($0) })
        #expect(read.hasOpenHomework && !read.isEmpty)
        #expect(read.displayTitle(courseStart: nil) == "Kapitel 4 · Wechselpräpositionen")
        #expect(read.summaryParts(materialCount: 1).count == 5)
        #expect(ClassMaterialRecord(payload: Self.golden("ClassMaterial", "paste")).lookups.map(\.german) == ["die Miete"])
    }

    /// Hören items as the drills record them; the same as iOS's SyncGoldenTests `hoerenItems()`.
    static func hoerenItems() -> (zahlen: [HoerenItem], diktat: [HoerenItem]) {
        var number = HoerenItem(id: 0, expected: "24", spoken: "Das kostet vierundzwanzig Euro.")
        number.typed = "42"
        number.replays = 1
        number.numberKindRaw = "small"
        number.numberValue = .integer(24)
        number.typedValue = .integer(42)
        number.confusionRaw = "tensUnitsSwap"
        var time = HoerenItem(id: 1, expected: "7:30", spoken: "halb acht")
        time.typed = "7:30"
        time.correct = true
        time.numberKindRaw = "time"
        time.numberValue = .time(hour: 7, minute: 30)
        time.typedValue = .time(hour: 7, minute: 30)
        let sentence = "Ich fahre mit dem Bus."
        var dictated = HoerenItem(id: 0, expected: sentence, spoken: sentence)
        dictated.typed = "Ich fahre mit den Bus."
        dictated.replays = 2
        dictated.slow = true
        dictated.diktat = DiktatScorer.score(reference: sentence, typed: dictated.typed, focusByWord: ["dem": .dativ])
        dictated.sentenceSourceRaw = "kasus"
        dictated.headword = "der Bus"
        dictated.headwordEnglish = "bus"
        return ([number, time], [dictated])
    }

    /// A Hören round saved on Android is the row iOS's `HoerenScoringService.save` inserts for the
    /// same round, and reads back as the same facts (Zuletzt, Verlauf and the stats use them).
    @Test func hoerenRoundsMatchIOS() {
        let items = Self.hoerenItems()
        var zahlen = HoerenRoundRecord(kind: .zahlen, date: Self.t(817_000_000.5), roundKey: "1B1B1B1B-1B1B-4B1B-8B1B-1B1B1B1B1B1B")
        zahlen.modeRaw = "carrier"
        zahlen.playbackRaw = "singlePass"
        zahlen.levelRaw = "A2"
        zahlen.sourceRaw = "check:small,time"
        zahlen.askedCount = 2
        zahlen.correctCount = 1
        zahlen.firstPassCount = 1
        zahlen.replayCount = 1
        zahlen.durationSeconds = 41
        zahlen.setItems(items.zahlen)
        #expect(zahlen.payload == Self.golden("HoerenRound", "zahlen"))

        var diktat = HoerenRoundRecord(kind: .diktat, date: Self.t(817_000_100), roundKey: "1A1A1A1A-1A1A-4A1A-8A1A-1A1A1A1A1A1A")
        diktat.playbackRaw = "study"
        diktat.levelRaw = "A1"
        diktat.sourceRaw = "kasus,perfekt,vocab"
        diktat.askedCount = 1
        diktat.replayCount = 2
        diktat.durationSeconds = 75
        diktat.setItems(items.diktat)
        #expect(diktat.payload == Self.golden("HoerenRound", "diktat"))

        let read = HoerenRoundRecord(payload: Self.golden("HoerenRound", "zahlen"))
        #expect(read.kind == .zahlen && read.isCheck && read.level == .a2)
        #expect(read.items == items.zahlen)
        #expect(read.summaryLine == "1/2 right · 1 replay")
        #expect(read.rowTitle == "Zahlen-Diktat · A2")
        let readDiktat = HoerenRoundRecord(payload: Self.golden("HoerenRound", "diktat"))
        #expect(readDiktat.items == items.diktat)
        #expect(readDiktat.summaryLine == "1 sentences · 80% of words · 2 replays")
    }

    /// The profile is one record on every device, whatever the row.
    @Test func learnerProfileIsASingleton() {
        let full = LearnerProfileRecord(payload: Self.golden("LearnerProfile", "full"))
        #expect(full.name == SyncKinds.learnerProfileName)
        #expect(full.name.description == Self.id("learnerProfile"))
        #expect(full.payload["id"] == nil)
        #expect(full.sessionCount == 4)
    }

    /// A field a newer build added survives a read and a write on an older one.
    @Test func unknownFieldsPassThrough() {
        var p = Self.golden("SavedCard", "full")
        p["futureField"] = .string("from a newer iOS build")
        var card = CardRecord(payload: p)
        card.interval = 9
        #expect(card.payload["futureField"] == .string("from a newer iOS build"))
        #expect(card.payload["interval"] == .int(9))
    }

    /// What travels: composed on this device's slot, flattened on the other side, it is the
    /// same record (counters credited to the slot, nothing else changed).
    @Test(arguments: records.indices)
    func composedCopiesFlattenBackToTheRecord(_ i: Int) throws {
        let g = Self.records[i]
        let spec = try #require(SyncKinds.byKind[g.kind])
        let composed = SyncMerge.compose(base: nil, known: g.payload, spec: spec, slot: "android-1", now: 1)
        let flat = SyncMerge.flatten(composed, spec: spec)
        // Nulls and zero counters don't travel; readers take them as nil and 0 (as the codecs do).
        let expected = g.payload.filter { key, value in
            value != .null && !(spec.rule(for: key) == .counter && value.int64Value == 0)
        }
        #expect(flat == expected, "\(g.kind) \(g.label)")
        #expect(Self.roundTripFlat(g.kind, flat) == g.payload, "\(g.kind) \(g.label) reads back whole")
        for (field, rule) in spec.rules where rule == .counter {
            let value = g.payload[field]?.int64Value ?? 0
            if value > 0 { #expect(SyncCounter(json: composed[field]).p["android-1"] == value) }
        }
    }
}
