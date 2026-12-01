//
//  KasusHubRows.swift
//  german-ai-flashcards
//
//  Rows of the Grammatik hub's case path that both apps draw (Android links this file): the
//  „Weiter · Up next“ row's content (`KasusHeroRow`) and a unit's progress dots
//  (`KasusUnitDots`). Each app's hub owns the reads (its rounds, the coach's flames) and the
//  launch; these only show a `KasusHero` or a `KasusProgress`.
//

import SwiftUI

/// The hero row's label: the task drawing (or the unit's chip for a story), the title, the steps
/// or cases ahead, the coach's flame, and a play or book glyph.
struct KasusHeroRow: View {
    let hero: KasusHero

    /// A story's steps take about this long end to end, for the subtitle.
    static let storyMinutes: [KasusStep: Int] = [.lesen: 8, .finden: 6, .einsetzen: 4]

    var body: some View {
        HStack(spacing: 12) {
            if let art = heroArt {
                GrammarTaskArtView(art: art, tint: hero.unit.color)
            } else {
                GrammarRowChip(symbol: heroSymbol, tint: hero.unit.color, size: 44)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(heroTitle)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(heroSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if case .shaky(let focus) = hero.reason {
                    Label("Coach: \(GrammarCase(focus: focus)?.name ?? hero.unit.germanTitle) braucht Übung",
                          decorativeSystemImage: "flame.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            Spacer(minLength: 8)
            Image(systemName: { if case .lesson = hero.action { "book.pages" } else { "play.circle.fill" } }())
                .font(.title2)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    /// The unit's symbol, or the lesson's and an exercise's own. Only a story still reaches this:
    /// every other hero action has a task drawing (`heroArt`).
    var heroSymbol: String {
        switch hero.action {
        case .lesson:                  KasusRoundStep.lesson.meta.symbol
        case .concept(let exercise):   exercise.symbol
        case .story, .quickRound:      hero.unit.symbol
        }
    }

    /// The hero's task drawing, where the row is one task: the lesson, a Verstehen exercise, the
    /// Schnellrunde. A story is three steps rather than one shape, so it keeps the unit's chip.
    var heroArt: GrammarTaskArt? {
        switch hero.action {
        case .lesson:                 KasusRoundStep.lesson.meta.art
        case .concept(let exercise):  exercise.art
        case .quickRound:             KasusRoundStep.quick.meta.art
        case .story:                  nil
        }
    }

    /// Dativ · „Der verlorene Schlüssel“, Akkusativ · Schnellrunde, Dativ · Lektion, Dativ · Rollen.
    var heroTitle: String {
        if let title = hero.storyTitle {
            return "\(hero.unit.germanTitle) · „\(title)“"
        }
        switch hero.action {
        case .lesson:                 return "\(hero.unit.germanTitle) · Lektion"
        case .concept(let exercise):  return "\(hero.unit.germanTitle) · \(exercise.germanTitle)"
        case .story, .quickRound:     return "\(hero.unit.germanTitle) · Schnellrunde"
        }
    }

    /// The steps still ahead in the story and roughly how long they take, or the Schnellrunde's
    /// cases, or the Verstehen piece and its minutes.
    var heroSubtitle: String {
        switch hero.action {
        case .lesson:
            return "Verstehen · What this case is · about 2 min"
        case .concept(let exercise):
            return "Verstehen · \(exercise.englishTitle) · about \(exercise.minutes) min"
        case .story, .quickRound:
            break
        }
        guard let step = hero.step else {
            return "10 Sätze · \(hero.unit.casesInPlay.map(\.short).joined(separator: " + "))"
        }
        let steps = [KasusStep.lesen, .finden, .einsetzen].drop { $0 != step }
        let path = steps.map(\.germanLabel).joined(separator: " → ")
        let minutes = Self.storyMinutes[step] ?? 8
        let line = "\(path) · about \(minutes) min"
        return hero.reason == .review ? "Wiederholen · \(line)" : line
    }
}

/// A unit row's dots: one for Verstehen (the lesson read and every offered drill played), one per
/// story (filled once its Markieren and Endungen are both played) and one for the Schnellrunde.
/// Keyed on (storyID, unit, step), never on a title.
struct KasusUnitDots: View {
    let unit: KasusUnit
    let progress: KasusProgress

    var done: [Bool] {
        [progress.verstehenDone(unit, offered: KasusConceptBank.bundled.offered(for: unit))]
            + KasusStoryBank.bundled.stories(for: unit).map { story in
                progress.isDone(storyID: story.id, unit: unit, step: .find)
                    && progress.isDone(storyID: story.id, unit: unit, step: .fill)
            } + [progress.quickRoundDone(unit)]
    }

    var body: some View {
        let done = self.done
        HStack(spacing: 3) {
            ForEach(Array(done.enumerated()), id: \.offset) { _, filled in
                Circle()
                    .strokeBorder(unit.color, lineWidth: 1.2)
                    .background(Circle().fill(filled ? unit.color : .clear))
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done.filter { $0 }.count) of \(done.count) done")
    }
}

/// A unit's „Geschichten · Stories“: one row per bundled story (Lesen → Markieren → Endungen),
/// with its two steps' marks. Each app launches the session its own way. Units without a story
/// show nothing.
struct KasusStoriesSection: View {
    let unit: KasusUnit
    let progress: KasusProgress
    let onPlay: (KasusSession) -> Void

    @Environment(\.appTheme) var appTheme

    var stories: [KasusStory] { KasusStoryBank.bundled.stories(for: unit) }

    var body: some View {
        let stories = self.stories
        if !stories.isEmpty {
            Section {
                ForEach(stories) { story in
                    storyRow(story)
                }
            } header: {
                Text("Geschichten · Stories")
                    .themedSectionHeader()
            } footer: {
                Text("Read the story, mark the cases, then fill in the endings. About 8 minutes.")
            }
            .themedListRow()
        }
    }

    func storyRow(_ story: KasusStory) -> some View {
        let found = progress.isDone(storyID: story.id, unit: unit, step: .find)
        let filled = progress.isDone(storyID: story.id, unit: unit, step: .fill)
        return Button {
            // Pick up where it was left: Endungen once Markieren is done, otherwise from the top.
            let start: KasusStep = found && !filled ? .einsetzen : .lesen
            onPlay(KasusSession(storyID: story.id, unit: unit, startStep: start))
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "book.pages")
                    .font(.title3)
                    .foregroundStyle(unit.color)
                    .frame(width: 34, height: 34)
                    .background(unit.color.opacity(0.12), in: RoundedRectangle(cornerRadius: appTheme.innerRadius(8), style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("„\(story.title)“")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                    #if os(Android)
                    // SkipUI draws no image inside a Text: the marks sit beside the words.
                    HStack(spacing: 4) {
                        Text("\(story.level) · Markieren")
                        stepMark(found)
                        Text("· Endungen")
                        stepMark(filled)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    #else
                    Text("\(story.level) · Markieren \(stepMark(found)) · Endungen \(stepMark(filled))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    #endif
                }
                Spacer()
                Image(systemName: "play.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(story.title), \(story.level). Markieren \(found ? "done" : "not yet"), Endungen \(filled ? "done" : "not yet").")
    }

    /// ✓ once the step has been played, ○ before.
    func stepMark(_ done: Bool) -> Image {
        Image(systemName: done ? "checkmark.circle.fill" : "circle") // a11y-ok: the row's label says done / not yet
    }
}
