// FlashCardView.swift
// Classic index card flash card UI component

import SwiftUI

/// How a card's AI picture is presented on the German side. Persisted (shared with the deck's
/// toolbar toggle) via `FlashcardImageStyle.defaultsKey`.
enum FlashcardImageStyle: String, CaseIterable, Identifiable {
    /// Full-bleed picture, minimal bottom gradient, white word floated over it.
    case immersive
    /// Full-bleed picture with a solid dark bar behind the word — less arty, maximum legibility.
    case highContrast

    var id: String { rawValue }
    static let defaultsKey = "flashcardImageStyle"
    var label: String { self == .immersive ? "Immersive" : "High contrast" }
    var systemImage: String { self == .immersive ? "photo.fill" : "rectangle.bottomthird.inset.filled" }
}

/// Which side of a card its picture takes over. Persisted (shared with the deck's toolbar picker)
/// via `FlashcardPictureSide.defaultsKey`.
///
/// Both sides is the default: the picture is what the card looks like, and seeing it again with the
/// answer closes the loop. German only is the stricter setting — with English first, a picture on
/// the question side is a hint toward the German the learner is being asked for.
enum FlashcardPictureSide: String, CaseIterable, Identifiable {
    case german
    case english
    case both

    var id: String { rawValue }
    static let defaultsKey = "flashcardPictureSide"

    var label: String {
        switch self {
        case .german: "Pictures on German side"
        case .english: "Pictures on English side"
        case .both: "Pictures on both sides"
        }
    }

    var systemImage: String {
        switch self {
        case .german: "d.circle"
        case .english: "e.circle"
        case .both: "square.on.square"
        }
    }
}

/// Which flip the deck's flashcard uses. Docs/UI_POLISH.md Phase M1 item 5 is Kyle's call:
/// today's flip (the whole card turns with a spring, its face counter-rotated and picked at the
/// tap) or the shared `FlipCard` both apps' Präpositionen cards use (each side turns once with an
/// ease-in-out, the back appears when the card is edge-on).
enum FlashCardFlip {
    /// `false` keeps today's flip. Flip to `true` to adopt the shared `FlipCard`.
    static let adoptsSharedFlipCard = false

    /// The setting in effect. Debug builds can try the other flip for one launch with
    /// `-flip.sharedCard 1` (or `0`), so the two can be compared side by side.
    static var usesSharedCard: Bool {
        #if DEBUG
        if let forced = UserDefaults.standard.object(forKey: "flip.sharedCard") as? Bool { return forced }
        if let forced = UserDefaults.standard.string(forKey: "flip.sharedCard") { return forced == "1" }
        #endif
        return adoptsSharedFlipCard
    }

    /// The animation that turns the card. The shared flip needs `FlipMotion`'s symmetric ease so
    /// its faces switch at 90°; today's flip keeps its spring.
    static var animation: Animation {
        usesSharedCard ? FlipMotion.animation : .spring(response: 0.5, dampingFraction: 0.7)
    }

    /// For the deck's Question/Answer button, which has always turned the card faster.
    static var buttonAnimation: Animation {
        usesSharedCard ? FlipMotion.animation : .easeInOut(duration: 0.2)
    }
}

extension View {
    /// Hidden, not absent: the view keeps its slot in the column while `shown` is false, so the
    /// card above doesn't move when it turns (either flip). Out of reach for taps and VoiceOver
    /// while hidden. Android's player does the same inline (CardPlayerView).
    func keepsPlace(shown: Bool) -> some View {
        self
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(shown)
            .accessibilityHidden(!shown)
    }
}

struct FlashCardView: View {
    @Binding var isFlipped: Bool
    var germanWord: String = "Haus"
    var englishWord: String = "House"
    var article: String? = nil
    var showGermanFirst: Bool = true
    var badgeLogoName: String? = nil
    /// The model that generated this card's deck, when known — drives subtle brand accents and the
    /// corner logo badge. `nil` keeps the plain index-card look.
    var model: MLXModel? = nil

    // Optional verb grammar fields — when set, the back shows rich Perfekt info
    var auxiliaryVerb: String? = nil
    var pastParticiple: String? = nil
    var isSeparable: Bool? = nil
    var verbPrefix: String? = nil
    var isRegular: Bool? = nil
    var exampleSentence: String? = nil

    /// This card's AI-generated picture (`SavedCard.imageFileName`) and the deck it's filed under.
    /// Both are needed to find the file; either being nil means the card has no picture.
    var imageFileName: String? = nil
    var imageDeckID: UUID? = nil

    /// "der / die / das?": keep a noun's article off the German side until the flip, so the card
    /// asks for the gender before it shows it. Nothing else on the card may give it away either.
    var hidesArticleUntilFlipped: Bool = false
    /// A noun's plural or a verb's forms, shown under the German word once it is revealed.
    var forms: String? = nil

    /// Handed the decoded picture when the learner taps expand, for a screen that wants to present
    /// the full-screen viewer itself — a deck keeps its grading and its prev/next over the picture
    /// that way, which a cover owned by the card cannot: the card is rebuilt per index, and that
    /// tears its own cover down on the first tap of next. `nil` keeps the card's plain viewer.
    var onExpandPicture: ((UIImage) -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Named `appTheme` because `theme` is already this view's `ModelTheme` (the two coexist by design).
    @Environment(\.appTheme) private var appTheme
    @AppStorage(FlashcardImageStyle.defaultsKey) private var imageStyle: FlashcardImageStyle = .immersive
    @AppStorage(FlashcardPictureSide.defaultsKey) private var pictureSide: FlashcardPictureSide = .both

    /// Loaded from disk by the card itself, so a picture that finishes generating mid-session
    /// appears as soon as SwiftData hands down the new file name.
    @State private var cardImage: UIImage?
    /// Bumped when this card's picture file arrives through iCloud after the card itself
    /// (MAC-PICTURES), so the image task runs again for a name that didn't change.
    @State private var imageLandings = 0
    @State private var showingFullScreenImage = false
    /// Set on the first flip, so turning the card back over shows the article the learner just
    /// checked instead of asking again. The player recreates the view per card, so it resets.
    @State private var revealed = false

    private var theme: ModelTheme? { model?.theme }

    /// Top-right corner badge image: the generating model's logo when known, else the deck's asset
    /// badge (e.g. Goethe), else nothing.
    private var makerBadge: Image? {
        if let model { return model.logoImage }
        if let badgeLogoName { return Image(badgeLogoName) }
        return nil
    }

    /// Klar keeps the hand-tuned index-card paper; the identity themes draw the card on their own
    /// surface so it belongs to the same world as the chrome around it. The ruled lines stay in
    /// every theme — they're the index-card motif, not chrome.
    private var cardColor: Color {
        if appTheme != .klar { return appTheme.surface }
        return colorScheme == .dark
            ? Color(red: 0.18, green: 0.18, blue: 0.20)
            : Color(red: 0.98, green: 0.96, blue: 0.93)
    }

    private var cardRadius: CGFloat { appTheme.innerRadius(16) }

    /// Klar keeps the model's brand hairline (or plain grey); the bordered themes assert their own
    /// ink line / black rule, which is stronger than a 35%-opacity accent would be.
    private var cardStroke: Color {
        if appTheme.cardBorderWidth > 0 { return appTheme.cardBorderColor }
        return theme?.accent.opacity(0.35) ?? Color.gray.opacity(colorScheme == .dark ? 0.5 : 0.3)
    }

    private var hasGender: Bool { article.flatMap(Gender.init(article:)) != nil }

    // The helpers below take the side they draw (`flipped`) rather than reading `isFlipped`:
    // with the shared flip (`FlashCardFlip`) both faces are on screen during a turn.

    /// Whether the article counts as already checked on a given face. With the shared flip the
    /// front is still visible for the first half of the turn, so it keeps its question until the
    /// card has been turned over *and back*.
    private func countsAsRevealed(flipped: Bool) -> Bool {
        FlashCardFlip.usesSharedCard && !flipped ? (revealed && !isFlipped) : revealed
    }

    /// The article is being withheld right now: quiz on, German side up, not yet flipped on this
    /// card, and there is an article to withhold.
    private func articleHidden(flipped: Bool) -> Bool {
        ArticleQuiz.withholds(quizOn: hidesArticleUntilFlipped, germanSideUp: showGermanFirst,
                              flipped: flipped, revealed: countsAsRevealed(flipped: flipped),
                              hasGender: hasGender)
    }

    /// The English side of a quizzed noun carries the answer, since with German first the flip is
    /// the only place the learner can check the gender they just guessed.
    private func revealsGenderOnBack(flipped: Bool) -> Bool {
        hidesArticleUntilFlipped && showGermanFirst && flipped && hasGender
    }

    /// This card's grammatical gender, when it's a noun with a readable article. Nil while the
    /// article is withheld, which is the one switch that silences the tab and the badge too.
    private func gender(flipped: Bool) -> Gender? {
        articleHidden(flipped: flipped) ? nil : article.flatMap(Gender.init(article:))
    }

    /// The noun without any article, including one baked into the word by an older deck
    /// ("der Absender" stored as the word), so the question never contains its own answer.
    private var bareGerman: String { ArticleQuiz.bareNoun(germanWord) }

    /// What the card says out loud and captions with: the bare noun while the article is withheld.
    private var spokenGerman: String { spokenGerman(flipped: isFlipped) }
    private func spokenGerman(flipped: Bool) -> String {
        articleHidden(flipped: flipped) ? bareGerman : germanDisplay
    }

    /// The German word as the card shows it: gender-colored article + noun, or the bare noun under
    /// the "der · die · das?" prompt.
    private func germanText(flipped: Bool) -> Text {
        articleHidden(flipped: flipped) ? Text(bareGerman) : Text.gendered(germanWord, article: article)
    }

    /// The question, on its own line so it cannot be read as part of the word.
    private var articlePrompt: some View {
        Text("der · die · das?")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.secondary.opacity(0.12), in: appTheme.pillShape)
            .accessibilityLabel("Which article?")
    }

    /// The forms caption belongs to the answer, so it waits with the article.
    private func showsForms(flipped: Bool) -> Bool {
        isShowingGerman(flipped: flipped) && !articleHidden(flipped: flipped) && forms != nil
    }
    private var lineColor: Color {
        colorScheme == .dark
            ? Color(red: 0.35, green: 0.38, blue: 0.45).opacity(0.3)
            : Color(red: 0.78, green: 0.82, blue: 0.90).opacity(0.4)
    }
    private var redRuleColor: Color {
        colorScheme == .dark
            ? Color(red: 0.70, green: 0.30, blue: 0.30).opacity(0.4)
            : Color(red: 0.85, green: 0.35, blue: 0.35).opacity(0.5)
    }

    private var germanDisplay: String {
        germanWord.withArticle(article)
    }
    private var frontText: String { showGermanFirst ? germanDisplay : englishWord }
    private var backText: String { showGermanFirst ? englishWord : germanDisplay }
    private var frontLabel: String { showGermanFirst ? "GERMAN" : "ENGLISH" }
    private var backLabel: String { showGermanFirst ? "ENGLISH" : "GERMAN" }

    /// Whether the German side is currently showing.
    private func isShowingGerman(flipped: Bool) -> Bool {
        (showGermanFirst && !flipped) || (!showGermanFirst && flipped)
    }

    /// The picture is a memory hook for the German word, and `pictureSide` decides which faces it
    /// takes over: both (the default), the German side only, or the English side only.
    ///
    /// A verb's answer side is the one face it never takes, whatever the setting: the Perfekt panel
    /// there (auxiliary, participle, trennbar) is grammar that can't be floated over a picture.
    private func showsImageFace(flipped: Bool) -> Bool {
        guard cardImage != nil else { return false }
        if flipped && auxiliaryVerb != nil { return false }
        switch pictureSide {
        case .both: return true
        case .german: return isShowingGerman(flipped: flipped)
        case .english: return !isShowingGerman(flipped: flipped)
        }
    }

    /// The English side is the answer on a German-first card, so repeating the German over the
    /// picture there is a check — and with the der/die/das quiz on, it is *the* answer. With
    /// English first that side is the question, and nothing German may appear on it.
    private func showsGermanUnderEnglish(flipped: Bool) -> Bool {
        showGermanFirst && !isShowingGerman(flipped: flipped)
    }

    /// Whether this card has a picture at all — not whether one is showing. Every size below is
    /// keyed off this, so the card doesn't resize halfway through the flip.
    private var hasPicture: Bool { cardImage != nil }

    /// An iPad (or a wide Mac window) is not a bigger phone here: a generated picture is square
    /// (512², `ImageGenModel.outputResolution`) and the picture face *is* the card, so a card
    /// stretched to the window at 360 pt tall became a ~1340×360 letterbox that cropped three
    /// quarters of the picture away. Regular width caps the card's width and spends the room on
    /// height instead, keeping the card close to the picture's own proportions.
    private var isWideLayout: Bool {
        #if os(macOS)
        // The Mac has no size classes (`horizontalSizeClass` is always nil there), and its window
        // is never phone-narrow, so it takes the wide layout unconditionally.
        return true
        #else
        return horizontalSizeClass == .regular
        #endif
    }

    /// Nil on the phone, where the card has always filled the width it is given.
    private var cardMaxWidth: CGFloat? {
        guard isWideLayout else { return nil }
        return hasPicture ? 560 : 520
    }

    /// Deliberately a fixed height rather than a flexible range: the deck screens stack the card
    /// with fixed chrome (badges, rating buttons, prev/next) in a plain `VStack`, and a card that
    /// grew to fill the screen would squeeze that chrome off the bottom on a short window
    /// (iPad mini in landscape has about 520 pt to give). 500 fits there and leaves the picture
    /// nearly uncropped.
    private var cardHeight: CGFloat {
        if isWideLayout { return hasPicture ? 500 : 300 }
        return hasPicture ? 360 : 280
    }

    @ViewBuilder
    private var verbBackContent: some View {
        VStack(spacing: 6) {
            Text(englishWord)
                .font(.system(size: 22, weight: .bold, design: .serif))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)

            if let aux = auxiliaryVerb, let pp = pastParticiple {
                Text("\(aux == "sein" ? "ist" : "hat") \(pp)")
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }

            // Neutral pills: sein green / haben blue read as das / der (UI_POLISH Phase 4).
            HStack(spacing: 6) {
                if let aux = auxiliaryVerb {
                    Text(aux)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .neutralPill()
                }
                if isSeparable == true {
                    let label = verbPrefix.map { "trennbar: \($0)-" } ?? "trennbar"
                    Text(label)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .neutralPill()
                }
                if isRegular == false {
                    Text("unregelmäßig")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .neutralPill()
                }
            }
            .padding(.top, 2)

            if let example = exampleSentence {
                Text(example)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                    .padding(.top, 4)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 8)
    }

    /// The figure glyph stays, but its color now comes from `GenderPalette` instead of the old
    /// blue/pink/purple — those read as a *third* gender coding next to the article text and the
    /// corner tab. One palette, three places.
    private func genderBadge(flipped: Bool) -> (symbol: String, color: Color)? {
        guard isShowingGerman(flipped: flipped), let gender = gender(flipped: flipped) else { return nil }
        guard gender != .plural else { return nil }
        return (gender.symbol, gender.color)
    }

    /// A slim colored tab down the card's leading edge — der blue, die red, das green — so gender is
    /// legible at a glance even while the word itself is being read.
    ///
    /// German side only: on the answer side of an English→German card it would hand over half the
    /// answer, which is the same reason `genderBadge` is gated.
    @ViewBuilder
    private func genderTab(flipped: Bool) -> some View {
        if isShowingGerman(flipped: flipped), let gender = gender(flipped: flipped) {
            HStack(spacing: 0) {
                Rectangle()
                    .fill(gender.color)
                    .frame(width: 6)
                Spacer(minLength: 0)
            }
            .clipShape(RoundedRectangle(cornerRadius: cardRadius, style: .continuous))
            .allowsHitTesting(false)
            .accessibilityHidden(true)   // the article is already spoken as part of the word
        }
    }

    var body: some View {
        Group {
            if FlashCardFlip.usesSharedCard {
                // Each side is a whole card turned once by the shared `FlipCard`.
                FlipCard(isFlipped: $isFlipped) {
                    cardSide(flipped: false)
                } back: {
                    cardSide(flipped: true)
                }
            } else {
                todaysCard
            }
        }
        .frame(maxWidth: cardMaxWidth)
        .frame(height: cardHeight)
        .task(id: "\(imageFileName ?? "")#\(imageLandings)") {
            guard let imageFileName, let imageDeckID else {
                cardImage = nil
                return
            }
            // Off the main actor: this used to be a synchronous PNG decode on every card advance.
            // The card fills a wide frame, so the cap is the file's own size — no downsampling
            // is possible here, only the thread it happens on. The full-screen viewer shares the
            // same bitmap rather than decoding a second copy.
            let decoded = await Task.detached(priority: .userInitiated) {
                CardImageStore.loadImage(fileName: imageFileName, deckID: imageDeckID, maxPixelSize: 512)
            }.value
            guard !Task.isCancelled else { return }
            cardImage = decoded
        }
        .onReceive(NotificationCenter.default.publisher(for: .syncedFileLanded)) { note in
            guard let imageFileName, let path = note.userInfo?["path"] as? String,
                  path.hasSuffix("/\(imageFileName)") else { return }
            imageLandings += 1
        }
        .onDisappear { cardImage = nil }
        .shadow(
            color: theme?.accent.opacity(0.28) ?? .black.opacity(0.1),
            radius: theme == nil ? 8 : 12, x: 0, y: 4
        )
        .padding(.horizontal)
        .contentShape(RoundedRectangle(cornerRadius: cardRadius, style: .continuous))
        .onTapGesture {
            withAnimation(FlashCardFlip.animation) {
                isFlipped.toggle()
            }
        }
        .onChange(of: isFlipped) { _, flipped in
            if flipped { revealed = true }
        }
        .rotation3DEffect(.degrees(!FlashCardFlip.usesSharedCard && isFlipped ? 180 : 0),
                          axis: (x: 0, y: 1, z: 0))
        .fullScreenCover(isPresented: $showingFullScreenImage) {
            if let cardImage {
                FullScreenImageView(image: cardImage, caption: spokenGerman)
            }
        }
    }

    /// Today's flip: the whole card turns (the outer `rotation3DEffect` in `body`), with the face
    /// picked from `isFlipped` and counter-rotated so it reads the right way round.
    private var todaysCard: some View {
        ZStack {
            // Card background — the base for the ruled (text) face; the image face covers it.
            RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                .fill(cardColor)
            RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                .stroke(
                    cardStroke,
                    lineWidth: appTheme.cardBorderWidth > 0 ? appTheme.cardBorderWidth : 1
                )

            // The two faces, counter-rotated together so text/word reads correctly on the flip.
            Group {
                if showsImageFace(flipped: isFlipped) {
                    imageFace(flipped: isFlipped)
                } else {
                    textFace(flipped: isFlipped)
                }
            }
            .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))

            // Above both faces so it reads over the picture too.
            genderTab(flipped: isFlipped)

            // Maker badge in the top-right corner: the generating model's logo when known,
            // otherwise the deck's asset badge (e.g. Goethe).
            makerBadgeCorner
        }
    }

    /// One side of the card for the shared flip: paper, border, the side's face, its gender tab and
    /// the maker badge, all turning together.
    private func cardSide(flipped: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                .fill(cardColor)
            RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                .stroke(
                    cardStroke,
                    lineWidth: appTheme.cardBorderWidth > 0 ? appTheme.cardBorderWidth : 1
                )

            if showsImageFace(flipped: flipped) {
                imageFace(flipped: flipped)
            } else {
                textFace(flipped: flipped)
            }

            genderTab(flipped: flipped)
            makerBadgeCorner
        }
    }

    /// Maker badge in the top-right corner: the generating model's logo when known, otherwise the
    /// deck's asset badge (e.g. Goethe).
    @ViewBuilder
    private var makerBadgeCorner: some View {
        if let badge = makerBadge {
            VStack {
                HStack {
                    Spacer()
                    badge
                        .resizable()
                        .scaledToFit()
                        .frame(height: 22)
                        .accessibilityHidden(true)   // decoration; VoiceOver read the asset name
                        .padding(7)
                        .background(
                            Circle()
                                .fill(.white)
                                .opacity(0.55)
                                .blur(radius: 6)
                        )
                        .padding(8)
                }
                Spacer()
            }
        }
    }

    // MARK: - Image face (German side, full-bleed picture)

    @ViewBuilder
    private func imageFace(flipped: Bool) -> some View {
        if let cardImage {
            ZStack(alignment: .bottom) {
                // The picture fills an overlay on a sizeless base so it can't grow the ZStack. A bare
                // `scaledToFill()` reports its overflowing size: on a wide iPad card a square picture
                // grows the stack far taller than the card, and the bottom-aligned word lands below
                // the clip, out of sight.
                Color.clear
                    .overlay {
                        Image(uiImage: cardImage)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()

                scrim

                // Word + pronunciation, floated over the picture. The article keeps its gender color
                // here too — only the noun takes the white the photo needs.
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        if isShowingGerman(flipped: flipped) {
                            if articleHidden(flipped: flipped) {
                                articlePrompt
                                    .environment(\.colorScheme, .dark)
                            }
                            germanText(flipped: flipped)
                                .font(.system(size: 32, weight: .bold, design: .serif))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.55), radius: 4, x: 0, y: 1)
                                .lineLimit(2)
                                .minimumScaleFactor(0.6)
                            if showsForms(flipped: flipped), let forms {
                                Text(forms)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.85))
                                    .shadow(color: .black.opacity(0.5), radius: 3)
                                    .lineLimit(1)
                            }
                        } else {
                            // The English side, when the picture carries it too: the answer leads,
                            // with the German under it where that side is the answer side.
                            Text(englishWord)
                                .font(.system(size: 32, weight: .bold, design: .serif))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.55), radius: 4, x: 0, y: 1)
                                .lineLimit(2)
                                .minimumScaleFactor(0.6)
                            if showsGermanUnderEnglish(flipped: flipped) {
                                Text.gendered(germanWord, article: article)
                                    .font(.system(size: 19, weight: .semibold, design: .serif))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .shadow(color: .black.opacity(0.5), radius: 3)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                        }
                    }

                    if isShowingGerman(flipped: flipped) || showsGermanUnderEnglish(flipped: flipped) {
                        Button {
                            SpeechService.shared.speak(spokenGerman(flipped: flipped))
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.title3)
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.5), radius: 3)
                                .minimumTapTarget()
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Listen")
                    }

                    Spacer(minLength: 0)

                    if let badge = genderBadge(flipped: flipped) {
                        Image(systemName: badge.symbol)
                            .font(.title2)
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.5), radius: 3)
                            .accessibilityHidden(true)   // the article is spoken with the word
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 18)

                // Expand-to-fullscreen affordance, top-left (clear of the maker badge).
                VStack {
                    HStack {
                        Button {
                            if let onExpandPicture {
                                onExpandPicture(cardImage)
                            } else {
                                showingFullScreenImage = true
                            }
                        } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(9)
                                .background(.ultraThinMaterial, in: Circle())
                                .environment(\.colorScheme, .dark)
                                .minimumTapTarget()
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Show picture full screen")
                        Spacer()
                    }
                    Spacer()
                }
                .padding(10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: cardRadius, style: .continuous))
        }
    }

    /// Legibility scrim under the word. Immersive keeps the picture clear except for a soft bottom
    /// fade; high-contrast lays down a near-solid dark bar.
    @ViewBuilder
    private var scrim: some View {
        switch imageStyle {
        case .immersive:
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.5),
                    .init(color: .black.opacity(0.7), location: 1.0),
                ],
                startPoint: .top, endPoint: .bottom
            )
        case .highContrast:
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.62),
                    .init(color: .black.opacity(0.86), location: 0.74),
                    .init(color: .black.opacity(0.86), location: 1.0),
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    // MARK: - Text face (ruled index card: answer side, or cards without a picture)

    private func textFace(flipped: Bool) -> some View {
        ZStack {
            // Ruled lines
            VStack(spacing: 0) {
                Rectangle()
                    .fill(redRuleColor)
                    .frame(height: 1.5)
                    .padding(.top, 60)
                Spacer()
            }
            .clipShape(RoundedRectangle(cornerRadius: cardRadius, style: .continuous))

            VStack(spacing: 28) {
                ForEach(0..<6, id: \.self) { _ in
                    Rectangle()
                        .fill(lineColor)
                        .frame(height: 0.5)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 70)
            .clipShape(RoundedRectangle(cornerRadius: cardRadius, style: .continuous))

            VStack(spacing: 0) {
                Text(flipped ? backLabel : frontLabel)
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .tracking(1.5)
                    .foregroundStyle(.secondary)
                    .padding(.top, 20)

                Spacer()

                if flipped && auxiliaryVerb != nil {
                    verbBackContent
                } else {
                    if articleHidden(flipped: flipped) {
                        articlePrompt
                            .padding(.bottom, 8)
                    }

                    HStack(spacing: 10) {
                        // Only the German side carries an article to color; the English side is a
                        // plain word, so it renders through the same helper unchanged.
                        (isShowingGerman(flipped: flipped)
                            ? germanText(flipped: flipped)
                            : Text(flipped ? backText : frontText))
                            .font(.system(size: 38, weight: .bold, design: .serif))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)

                        if isShowingGerman(flipped: flipped) {
                            Button {
                                SpeechService.shared.speak(spokenGerman(flipped: flipped))
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.title3)
                                    .foregroundStyle(theme?.accent ?? .blue)
                                    .minimumTapTarget()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Listen")
                        }
                    }

                    if showsForms(flipped: flipped), let forms {
                        Text(forms)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.top, 2)
                    }

                    // The answer to "der · die · das?", where the flip lands.
                    if revealsGenderOnBack(flipped: flipped) {
                        Text.gendered(bareGerman, article: article)
                            .font(.system(size: 20, weight: .semibold, design: .serif))
                            .foregroundStyle(.secondary)
                            .padding(.top, 6)
                    }

                    if let badge = genderBadge(flipped: flipped) {
                        Image(systemName: badge.symbol)
                            .font(.title2)
                            .foregroundStyle(badge.color)
                            .padding(.bottom, 4)
                            .accessibilityHidden(true)   // the article is spoken with the word
                    }
                }

                Spacer()

                Text(flipped ? "Tap to see Question" : "Tap to see Answer")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 16)
            }
        }
    }
}

#Preview("Default") {
    FlashCardView(isFlipped: .constant(false))
}

#Preview("der / die / das?") {
    VStack(spacing: 20) {
        FlashCardView(isFlipped: .constant(false), germanWord: "Wohnung", englishWord: "flat",
                      article: "die", hidesArticleUntilFlipped: true, forms: "Plural: -en")
        FlashCardView(isFlipped: .constant(true), germanWord: "Wohnung", englishWord: "flat",
                      article: "die", showGermanFirst: false, hidesArticleUntilFlipped: true, forms: "Plural: -en")
    }
}

#Preview("Gender colors · 4 themes") {
    // One noun per theme so the four grounds/faces and the der(blue)/die(red)/das(green) article
    // coloring + the leading gender tab all show at once.
    let samples: [(de: String, en: String, article: String)] = [
        ("Tisch", "table", "der"),
        ("Blume", "flower", "die"),
        ("Haus", "house", "das"),
        ("Hund", "dog", "der"),
    ]
    return ScrollView {
        VStack(spacing: 20) {
            ForEach(Array(AppTheme.allCases.enumerated()), id: \.element) { i, appTheme in
                VStack(spacing: 6) {
                    Text(appTheme.label.uppercased())
                        .font(.caption2).tracking(1).foregroundStyle(.secondary)
                    FlashCardView(
                        isFlipped: .constant(false),
                        germanWord: samples[i].de,
                        englishWord: samples[i].en,
                        article: samples[i].article
                    )
                }
                .environment(\.appTheme, appTheme)
            }
        }
        .padding(.vertical)
    }
}
