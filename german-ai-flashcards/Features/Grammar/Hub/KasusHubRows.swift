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

/// A grammar row's words, the same on both apps' hubs: the German name as the title, the English
/// role (and the row's example line, if any) as the subtitle. One phrase per line, so neither
/// wraps in the middle („Akkusativ · The / direct object“ did, UI_POLISH.md Phase 5).
enum GrammarShelfText {
    /// "The direct object" over "den Hund · einen Hund".
    static func subtitle(role: String, detail: String?) -> String {
        guard let detail, !detail.isEmpty else { return role }
        return "\(role)\n\(detail)"
    }

    /// ①–⑤: the case path reads as a path, even entered mid-way through a deep link.
    static func waypoint(_ unit: KasusUnit) -> String {
        let marks = ["①", "②", "③", "④", "⑤"]
        guard let index = KasusUnit.allCases.firstIndex(of: unit), index < marks.count else { return "" }
        return marks[index]
    }

    /// "② Akkusativ": a case's row title on the hub.
    static func title(_ unit: KasusUnit) -> String {
        "\(waypoint(unit)) \(unit.germanTitle)"
    }

    /// "The direct object" over "den Hund · einen Hund": a case's row subtitle on the hub.
    static func subtitle(_ unit: KasusUnit) -> String {
        subtitle(role: unit.englishRole, detail: unit.exampleForms)
    }
}

/// The hero row's label: the task drawing (or the unit's chip for a story), the title, the steps
/// or cases ahead, the coach's flame, and a play or book glyph.
struct KasusHeroRow: View {
    let hero: KasusHero

    /// A story's steps take about this long end to end, for the subtitle.
    static let storyMinutes: [KasusStep: Int] = [.lesen: 8, .finden: 6, .einsetzen: 4]

    var body: some View {
        // At big text the drawing and the play glyph share the top line, the words the full width.
        RowOrStack {
            if let art = heroArt {
                GrammarTaskArtView(art: art, tint: hero.unit.color)
            } else {
                GrammarRowChip(symbol: heroSymbol, tint: hero.unit.color, size: 44)
            }
        } content: {
            VStack(alignment: .leading, spacing: 2) {
                WholeWordsText(heroTitle)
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
        } trailing: {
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
                Text(verbatim: BilingualLabel.text("Geschichten · Stories"))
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

/// A unit's „Mehr dazu · Also for this case“: the preposition cards opened on its group (and the
/// two-way ones for Dativ), or der · die · das for the Nominativ, whose form is the one the
/// dictionary gives. `articles` is each app's der · die · das setup screen (nil leaves it out).
struct KasusMoreSection: View {
    let unit: KasusUnit
    var articles: AnyView? = nil

    @Environment(\.appTheme) var appTheme

    /// Where else this case gets practised: the preposition cards opened on its group (and the
    /// two-way ones for Dativ), or der · die · das for the Nominativ, whose form is the one the
    /// dictionary gives.
    enum MoreLink: Hashable {
        case cards(PrepositionCase?)
        case articles
    }

    var moreLinks: [MoreLink] {
        let articles: [MoreLink] = self.articles != nil ? [.articles] : []
        switch unit {
        case .nominativ:  return articles
        case .akkusativ:  return [.cards(.akkusativ)]
        case .dativ:      return [.cards(.dativ), .cards(.wechsel)]
        case .genitiv:    return [.cards(.genitiv)]
        case .alleFaelle: return [.cards(nil)] + articles
        }
    }

    var body: some View {
        let links = moreLinks
        if !links.isEmpty {
            Section {
                ForEach(links, id: \.self) { link in
                    NavigationLink {
                        moreDestination(link)
                    } label: {
                        moreRow(link)
                    }
                }
            } header: {
                Text(verbatim: BilingualLabel.text("Mehr dazu · Also for this case"))
                    .themedSectionHeader()
            } footer: {
                Text(links == [.articles]
                     ? "The Nominativ is the dictionary form, so knowing a noun's gender is knowing its article."
                     : "Cards with a 3D scene for each preposition: what it means, its case, and examples.")
            }
        }
    }

    @ViewBuilder
    func moreDestination(_ link: MoreLink) -> some View {
        switch link {
        case .cards(let group):
            PrepositionCardsView(initialGroup: group)
        case .articles:
            articles
        }
    }

    /// A tile for the still, the title, one line under it.
    func moreRow(_ link: MoreLink) -> some View {
        HStack(spacing: 12) {
            moreIcon(link)
            VStack(alignment: .leading, spacing: 2) {
                Text(moreTitle(link))
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                Text(kasusRich: moreSubtitle(link))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 2)
    }

    func moreTitle(_ link: MoreLink) -> String {
        switch link {
        case .cards(.akkusativ?): "Präpositionen mit Akkusativ"
        case .cards(.dativ?):     "Präpositionen mit Dativ"
        case .cards(.wechsel?):   BilingualLabel.text("Wo oder Wohin? · Two-way")
        case .cards(.genitiv?):   "Präpositionen mit Genitiv"
        case .cards(nil):         BilingualLabel.text("Alle Präpositionen · Every group")
        case .articles:           "Der · Die · Das"
        }
    }

    /// In the `KasusRich` markup, so case words and forms carry their colors.
    func moreSubtitle(_ link: MoreLink) -> String {
        switch link {
        case .cards(.wechsel?):
            return "{wechsel:Wo?} → {dat:Dativ} · {wechsel:Wohin?} → {akk:Akkusativ}"
        case .cards(.akkusativ?):
            return "für · ohne · durch · gegen · um"
        case .cards(.dativ?):
            return "mit · nach · bei · seit · von · zu · aus"
        case .cards(.genitiv?):
            return "wegen · trotz · während · statt"
        case .cards(nil):
            return "{akk:Akk} · {dat:Dat} · {wechsel:Wechsel} · {gen:Gen}, in 3D"
        case .articles:
            return "Every noun's gender: {m:der}, {f:die} or {n:das}"
        }
    }

    /// Which render a row shows, and where its subject sits: the renders leave a wide empty
    /// margin, and each one's subject sits somewhere else in it.
    struct Still {
        let word: String
        let state: String
        let zoom: CGFloat
        /// The subject's center, as a fraction of the render.
        let focus: CGPoint
    }

    func sceneStill(for link: MoreLink) -> Still? {
        switch link {
        case .cards(.akkusativ?): Still(word: "für", state: "dat", zoom: 1.3, focus: CGPoint(x: 0.46, y: 0.56))
        case .cards(.dativ?):     Still(word: "mit", state: "dat", zoom: 1.5, focus: CGPoint(x: 0.62, y: 0.56))
        case .cards(.wechsel?):   Still(word: "wohinwo", state: "akk", zoom: 1.3, focus: CGPoint(x: 0.4, y: 0.5))
        case .cards(.genitiv?):   Still(word: "wegen", state: "dat", zoom: 1.05, focus: CGPoint(x: 0.5, y: 0.55))
        case .cards(nil):         Still(word: "auf", state: "dat", zoom: 1.25, focus: CGPoint(x: 0.42, y: 0.6))
        case .articles:           nil
        }
    }

    /// A still of the group's scene on a tile, never a live canvas (one RealityKit view per
    /// screen). A plain chip when there is no still.
    @ViewBuilder
    func moreIcon(_ link: MoreLink) -> some View {
        let tile = RoundedRectangle(cornerRadius: appTheme.innerRadius(8), style: .continuous)
        let side: CGFloat = 60
        let still = sceneStill(for: link)
        if let still, let image = PrepositionScene.image(for: still.word, state: still.state) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: side, height: side)
                .scaleEffect(still.zoom)
                .offset(x: (0.5 - still.focus.x) * side * still.zoom,
                        y: (0.5 - still.focus.y) * side * still.zoom)
                .frame(width: side, height: 46)
                .background(Color.secondary.opacity(0.06))
                .clipShape(tile)
                .accessibilityHidden(true)
        } else {
            Image(systemName: link == .articles ? "textformat.abc" : "arrow.triangle.branch")
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 60, height: 46)
                .background(.tint.opacity(0.12), in: tile)
                .accessibilityHidden(true)
        }
    }
}
