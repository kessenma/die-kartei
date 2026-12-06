//
//  DayDetailSheet+Platform.swift
//  german-ai-flashcards
//
//  iOS's loader for the streak calendar's day sheet (DayDetailSheet.swift, shared with Android):
//  the timestamped SwiftData records that fall on the day, and its time from the `StudyDay` row.
//  How each kind of round reads is the core's `DayRoundRows`, shared with Android's loader.
//  The Android app has its own file of this name.
//

import SwiftUI
import SwiftData

extension DayDetailSheet {
    func loadDay() -> (exercises: [DayExercise], total: Int, slices: [TimeSlice]) {
        let time = Self.loadTime(dayStart: dayStart, context: context)
        return (Self.load(dayStart: dayStart, context: context), time.total, time.slices)
    }

    /// The day's time on task, split by activity family. Read straight off the `StudyDay` row —
    /// the same numbers the calendar shades and the range summary totals, so the sheet can never
    /// disagree with the grid above it.
    private static func loadTime(dayStart: Date, context: ModelContext) -> (total: Int, slices: [TimeSlice]) {
        let day = (try? context.fetch(FetchDescriptor<StudyDay>(
            predicate: #Predicate<StudyDay> { $0.dayStart == dayStart }
        )))?.first
        guard let day, day.totalSeconds > 0 else { return (0, []) }

        return (day.totalSeconds, DayDetailFacts.timeSlices(day).map(TimeSlice.init))
    }

    private static func load(dayStart: Date, context: ModelContext) -> [DayExercise] {
        let cal = Calendar.current
        guard let end = cal.date(byAdding: .day, value: 1, to: dayStart) else { return [] }
        var out: [DayExercise] = []

        // Flashcard reviews and grammar drills both persist as QuizResult (grammar ones hang off a
        // deck tagged `generatorRaw == "grammar"`).
        let quizzes = (try? context.fetch(FetchDescriptor<QuizResult>(
            predicate: #Predicate<QuizResult> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for q in quizzes {
            let isGrammar = q.deck?.generatorRaw == "grammar"
            let name = q.deck?.topic ?? q.subDeckLabel ?? (isGrammar ? "Grammar drill" : "Flashcards")
            var parts = ["\(q.totalCards) \(isGrammar ? "questions" : "cards")", "\(q.scorePercentage)%"]
            if q.durationSeconds > 0 { parts.append(q.formattedDuration) }
            out.append(DayExercise(
                time: q.date,
                icon: isGrammar ? "checklist" : "rectangle.on.rectangle.angled",
                tint: isGrammar ? .purple : .blue,
                title: isGrammar ? "Grammar · \(name)" : name,
                subtitle: parts.joined(separator: " · ")
            ))
        }

        // Conversations.
        let chats = (try? context.fetch(FetchDescriptor<ChatConversation>(
            predicate: #Predicate<ChatConversation> { $0.createdAt >= dayStart && $0.createdAt < end }
        ))) ?? []
        for c in chats {
            out.append(DayExercise(DayRoundRows.conversation(createdAt: c.createdAt, title: c.title)))
        }

        // Matching rounds.
        let rounds = (try? context.fetch(FetchDescriptor<MatchingRound>(
            predicate: #Predicate<MatchingRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in rounds {
            out.append(DayExercise(DayRoundRows.matching(r, date: r.date)))
        }

        // Der/die/das article rounds.
        let articleRounds = (try? context.fetch(FetchDescriptor<ArticleRound>(
            predicate: #Predicate<ArticleRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in articleRounds {
            out.append(DayExercise(DayRoundRows.article(r, topic: r.topic)))
        }

        // Preposition Kasus rounds.
        let prepositionRounds = (try? context.fetch(FetchDescriptor<PrepositionRound>(
            predicate: #Predicate<PrepositionRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in prepositionRounds {
            out.append(DayExercise(DayRoundRows.preposition(r, topic: r.topic)))
        }

        // Hören: a Zahlen-Diktat or Diktat set, or one story's Worum geht's?.
        let hoerenRounds = (try? context.fetch(FetchDescriptor<HoerenRound>(
            predicate: #Predicate<HoerenRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in hoerenRounds {
            if let row = DayRoundRows.hoeren(r) { out.append(DayExercise(row)) }
        }

        // Kasus path: a story's Markieren or Endungen (Finden or Einsetzen on older days), or a
        // unit's Schnellrunde. The title is looked up from the story id, so a renamed story still
        // reads right on old days.
        let kasusRounds = (try? context.fetch(FetchDescriptor<KasusRound>(
            predicate: #Predicate<KasusRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in kasusRounds {
            out.append(DayExercise(DayRoundRows.kasus(r) {
                KasusStoryBank.bundled.story(id: r.storyID)?.title
                    ?? KasusStoryStore.title(id: r.storyID, in: context)
            }))
        }

        // Story reading / listening stretches.
        let reading = (try? context.fetch(FetchDescriptor<StoryReadingSession>(
            predicate: #Predicate<StoryReadingSession> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in reading {
            out.append(DayExercise(DayRoundRows.reading(r)))
        }

        // Story comprehension quizzes.
        let storyQuizzes = (try? context.fetch(FetchDescriptor<StoryQuizAttempt>(
            predicate: #Predicate<StoryQuizAttempt> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for q in storyQuizzes {
            out.append(DayExercise(DayRoundRows.storyQuiz(q)))
        }

        // Papers and photo scans.
        let papers = (try? context.fetch(FetchDescriptor<StudyPaper>(
            predicate: #Predicate<StudyPaper> { $0.createdAt >= dayStart && $0.createdAt < end }
        ))) ?? []
        for p in papers {
            out.append(DayExercise(
                time: p.createdAt,
                icon: "doc.text.magnifyingglass",
                tint: .teal,
                title: p.title.isEmpty ? "Study material" : p.title,
                subtitle: "Reading / scan"
            ))
        }

        // Fallback: a day the streak counted but that left no per-record trail (a cross-deck
        // Daily Review). Reconstruct rows from the day's totals so the sheet is never emptier
        // than the calendar shade implies.
        if out.isEmpty {
            let day = (try? context.fetch(FetchDescriptor<StudyDay>(
                predicate: #Predicate<StudyDay> { $0.dayStart == dayStart }
            )))?.first
            if let day {
                let kinds: [DayTotalsFact.Kind] = [.cards, .grammar, .conversation, .storyReading]
                out += DayDetailFacts.totals(day).filter { kinds.contains($0.kind) }
                    .map { DayExercise($0, time: day.lastActivityAt) }
            }
        }

        // Schreibblatt sheets, on the day their words went into the log (their first Fertig).
        // Sheets stay on the device that made them, so another device's (or a deleted one) are only
        // in the day's total: one row from it below. After the fallback, which only runs on an
        // otherwise empty day.
        let sheets = (try? context.fetch(FetchDescriptor<SchreibblattSheet>(
            predicate: #Predicate<SchreibblattSheet> { sheet in
                sheet.loggedAt.flatMap { $0 >= dayStart && $0 < end } ?? false
            }
        ))) ?? []
        var sheetWordsHere = 0
        for sheet in sheets {
            guard let loggedAt = sheet.loggedAt else { continue }
            let count = sheet.writtenWords.count
            sheetWordsHere += count
            out.append(DayExercise(
                time: loggedAt,
                icon: "hand.draw",
                tint: SchreibblattTile.tint,
                title: "Schreibblatt · \(sheet.title)",
                subtitle: "\(count) \(count == 1 ? "word" : "words") by hand, each \(sheet.repetitions)×"
            ))
        }
        let dayRow = (try? context.fetch(FetchDescriptor<StudyDay>(
            predicate: #Predicate<StudyDay> { $0.dayStart == dayStart }
        )))?.first
        if let dayRow, dayRow.sheetWordsWritten > sheetWordsHere {
            let more = dayRow.sheetWordsWritten - sheetWordsHere
            out.append(DayExercise(
                time: dayRow.lastActivityAt, icon: "hand.draw", tint: SchreibblattTile.tint,
                title: sheets.isEmpty ? "Schreibblatt" : "Schreibblatt · other sheets",
                subtitle: "\(more) \(sheets.isEmpty ? "" : "more ")\(more == 1 ? "word" : "words") written by hand"
            ))
        }

        return out.sorted { $0.time < $1.time }
    }
}
