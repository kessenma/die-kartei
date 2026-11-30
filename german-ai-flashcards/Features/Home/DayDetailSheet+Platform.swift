//
//  DayDetailSheet+Platform.swift
//  german-ai-flashcards
//
//  iOS's loader for the streak calendar's day sheet (DayDetailSheet.swift, shared with Android):
//  the timestamped SwiftData records that fall on the day, and its time from the `StudyDay` row.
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
            out.append(DayExercise(
                time: c.createdAt,
                icon: "bubble.left.and.bubble.right.fill",
                tint: .green,
                title: c.title.isEmpty ? "Conversation" : c.title,
                subtitle: "Conversation practice"
            ))
        }

        // Matching rounds.
        let rounds = (try? context.fetch(FetchDescriptor<MatchingRound>(
            predicate: #Predicate<MatchingRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in rounds {
            var parts = ["\(r.pairCount) pairs", "\(r.firstTryCount)/\(r.pairCount) first try"]
            if r.durationSeconds > 0 { parts.append("\(r.durationSeconds)s") }
            out.append(DayExercise(
                time: r.date,
                icon: "square.grid.2x2.fill",
                tint: .orange,
                title: r.topic.isEmpty ? "Card matching" : "Matching · \(r.topic)",
                subtitle: parts.joined(separator: " · ")
            ))
        }

        // Der/die/das article rounds.
        let articleRounds = (try? context.fetch(FetchDescriptor<ArticleRound>(
            predicate: #Predicate<ArticleRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in articleRounds {
            var parts = ["\(r.questionCount) nouns", "\(r.firstTryCount)/\(r.questionCount) first try"]
            if r.durationSeconds > 0 { parts.append("\(r.durationSeconds)s") }
            out.append(DayExercise(
                time: r.date,
                icon: "textformat.abc",
                tint: .indigo,
                title: r.topic.isEmpty ? "Der · Die · Das" : "Der · Die · Das · \(r.topic)",
                subtitle: parts.joined(separator: " · ")
            ))
        }

        // Preposition Kasus rounds.
        let prepositionRounds = (try? context.fetch(FetchDescriptor<PrepositionRound>(
            predicate: #Predicate<PrepositionRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in prepositionRounds {
            var parts = ["\(r.questionCount) prepositions", "\(r.firstTryCount)/\(r.questionCount) first try"]
            if r.durationSeconds > 0 { parts.append("\(r.durationSeconds)s") }
            out.append(DayExercise(
                time: r.date,
                icon: "arrow.triangle.branch",
                tint: .purple,
                title: r.topic.isEmpty ? "Präpositionen" : "Präpositionen · \(r.topic)",
                subtitle: parts.joined(separator: " · ")
            ))
        }

        // Hören: a Zahlen-Diktat or Diktat set, or one story's Worum geht's?.
        let hoerenRounds = (try? context.fetch(FetchDescriptor<HoerenRound>(
            predicate: #Predicate<HoerenRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in hoerenRounds {
            guard let kind = r.kind else { continue }
            var subtitle = r.summaryLine
            if r.durationSeconds > 0 { subtitle += " · \(r.durationSeconds / 60 > 0 ? "\(r.durationSeconds / 60) min" : "\(r.durationSeconds)s")" }
            out.append(DayExercise(
                time: r.date,
                icon: kind.systemImage,
                tint: .brown,
                title: "Hören · \(kind.germanLabel)",
                subtitle: subtitle
            ))
        }

        // Kasus path: a story's Markieren or Endungen (Finden or Einsetzen on older days), or a
        // unit's Schnellrunde. The title is looked up from the story id, so a renamed story still
        // reads right on old days.
        let kasusRounds = (try? context.fetch(FetchDescriptor<KasusRound>(
            predicate: #Predicate<KasusRound> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in kasusRounds {
            // The two story steps count by the round's own state; every other step by its meta.
            // A step this build doesn't know counts plain answers.
            let step = r.step
            let noun: String = switch step {
            case .find?:      r.isMarkingRound ? "words" : "phrases"
            case .fill?:      r.isLegacyStoryRound ? "articles" : "endings"
            case let known?:  known.meta.countNoun.en
            case nil:         "answers"
            }
            var parts: [String] = []
            if step?.meta.filing == .lesson {
                // A read lesson: nothing asked, so „gelesen“ instead of 0/0.
                parts.append("gelesen")
            } else if let score = r.markScore {
                parts.append("\(r.askedCount) \(noun)")
                parts.append(score.scoreLabel)
            } else {
                parts.append("\(r.askedCount) \(noun)")
                parts.append("\(r.firstTryCount)/\(r.askedCount) first try")
            }
            if let hint = r.hintLevel { parts.append(hint.germanLabel) }
            if r.revealedAnswers { parts.append("Lösung angezeigt") }
            if r.durationSeconds > 0 { parts.append("\(r.durationSeconds)s") }
            // "Kasus · Der verlorene Schlüssel · Markieren · Dativ", "Kasus · Schnellrunde · Dativ",
            // "Kasus · Rollen · Dativ" (Verstehen), "Kasus · Lektion · Dativ".
            let title: [String?] = if let step, step.meta.filing != .story {
                ["Kasus", step.germanLabel, r.topic?.germanTitle]
            } else {
                ["Kasus", KasusStoryBank.bundled.story(id: r.storyID)?.title
                          ?? KasusStoryStore.title(id: r.storyID, in: context), r.stepLabel]
            }
            out.append(DayExercise(
                time: r.date,
                icon: r.topic?.symbol ?? "checklist",
                tint: r.topic?.color ?? .purple,
                title: title.compactMap { $0 }.joined(separator: " · "),
                subtitle: parts.joined(separator: " · ")
            ))
        }

        // Story reading / listening stretches.
        let reading = (try? context.fetch(FetchDescriptor<StoryReadingSession>(
            predicate: #Predicate<StoryReadingSession> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for r in reading {
            var parts = [r.formattedDuration]
            if r.lookups > 0 { parts.append("\(r.lookups) looked up") }
            if r.wordsSaved > 0 { parts.append("\(r.wordsSaved) saved") }
            out.append(DayExercise(
                time: r.date,
                icon: r.wasListening ? "ear" : "book.pages",
                tint: .pink,
                title: r.wasListening ? "Hören · \(r.storyTitle)" : r.storyTitle,
                subtitle: parts.joined(separator: " · ")
            ))
        }

        // Story comprehension quizzes.
        let storyQuizzes = (try? context.fetch(FetchDescriptor<StoryQuizAttempt>(
            predicate: #Predicate<StoryQuizAttempt> { $0.date >= dayStart && $0.date < end }
        ))) ?? []
        for q in storyQuizzes {
            var parts = ["\(q.questionCount) questions", "\(q.scorePercentage)%"]
            if q.durationSeconds > 0 { parts.append(StoryProgressService.formatShort(q.durationSeconds)) }
            out.append(DayExercise(
                time: q.date,
                icon: "checklist",
                tint: .pink,
                title: "Fragen · \(q.storyTitle)",
                subtitle: parts.joined(separator: " · ")
            ))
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
