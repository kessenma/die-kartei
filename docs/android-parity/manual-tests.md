# Android: what needs a person to test

Things the emulator checks can't cover: a real voice, a real phone, files from another
device. Each entry says how to test it and what should happen. Tick it off (`[x]`, with the
date and the phone) once it's done; add a line under it if it didn't behave.

The emulator is `Medium_Phone_API_37.0`; `cd DieKarteiAndroid && skip app launch --android`
installs the current build.

## Speaking to the tutor (since `6795c71`)

- [ ] **A real sentence.** Restart the emulator with the Mac's microphone
  (`emulator -avd Medium_Phone_API_37.0 -allow-host-audio`, allow the macOS prompt) or use a
  phone. Home ▸ Gespräch ▸ Gespräch beginnen, tap the mic, say "Ich habe heute einen Kaffee
  getrunken", tap stop. *Expect:* the words appear while you speak, and the tutor answers.
- [ ] **A pause mid-sentence.** Say "Ich glaube", wait two seconds, then "dass es regnet", stop.
  *Expect:* one turn, "Ich glaube dass es regnet": the first half isn't lost or sent alone.
- [ ] **Marks and redo.** While talking, tap "?" (the sentence ends in "?"), then "Neu sagen"
  (the text clears and it keeps listening).
- [ ] **On-device German.** On a phone with German speech downloaded (Settings ▸ System ▸
  Languages ▸ Speech / on-device recognition), turn on airplane mode and speak.
  *Expect:* it still works. Without the pack: it asks Android to download it and works online.
- [ ] **Permission denied.** Deny the microphone prompt. *Expect:* a message saying so, and
  typing still works.

## Decks from iOS (step 8, emulator-checked with a file in iOS's format)

- [ ] **A deck sent from the iPhone.** On iOS: Library ▸ a deck ▸ Share ▸ send the `.kartei`
  file to the phone (email, Drive, Nearby Share). Open it on the phone. *Expect:* Die Kartei is
  offered, the deck and its cards appear, and studied cards keep their schedule.
- [ ] **The same deck again.** Send it a second time. *Expect:* the choice to replace it or keep
  both, as on iOS.
- [ ] **A deck from Android to the iPhone.** On Android: Library ▸ the deck ▸ Share, send it to
  the iPhone and open it there. *Expect:* iOS imports it with the same cards and schedule.
- [ ] **Open with, while the app is open.** With Die Kartei already open, open a `.kartei` from
  Gmail or Files. *Expect:* the import sheet, not just the app coming to the front. (Checked on
  the emulator only with the app closed.)
- [ ] **Classic and Anki on a phone.** Library ▸ a deck, switch Classic/Anki in the top bar, run
  a session. *Expect:* Anki brings a "Didn't know" card back three cards later; ⓘ shows the result.

## Backup and restore (step 9, emulator-checked with the local transport)

- [ ] **Google backup on a phone.** On a phone signed in to Google with backup on: study a few
  cards, then Settings ▸ System ▸ Backup ▸ Back up now. Uninstall Die Kartei, install it again.
  *Expect:* decks, chats, phrases, the streak and settings are back; the tutor model needs
  downloading again (that's on purpose: it's too big for Android's backup).
- [ ] **A new phone.** Set up a second phone (or a reset one) from the first phone's backup or a
  cable/phone-to-phone transfer, then install Die Kartei. *Expect:* the same as above.
- [ ] **Backup size.** Settings ▸ Google ▸ Backup ▸ App data (or Storage ▸ Backup) lists Die
  Kartei at well under 1 MB, not GBs.


## The voice's finish (1.4, since `4c5a30f`)

- [ ] **Stopp follows the voice.** On a phone with sound on: Library ▸ a saved conversation ▸
  Vorlesen under a tutor reply. *Expect:* you hear the whole reply, the button reads Stopp the
  whole time, and it turns back into Vorlesen right when the voice ends (not before, not seconds
  after). Tap Vorlesen again, then Stopp halfway: the voice stops at once.

## Background work (0.4, since `e6b5ded`)

- [ ] **On battery.** Unplug the phone, Settings ▸ About ▸ Background check (debug build), Hold:
  Transfer, Start, lock the screen, wait 3 minutes. *Expect:* 36 of 36 answered (USB power was
  the only case checked; on battery Android's Doze may step in).
- [ ] **The notifications look right.** During a run, pull down the shade. *Expect:* "Background
  check" under Silent, with a progress bar for Transfer and "Round n of 36" for Tutor service;
  tapping it opens the app; it disappears when the run ends.

## Accessibility and small mismatches (1.5, 1.6)

- [ ] **TalkBack reads words.** On the Pixel, Settings ▸ Accessibility ▸ TalkBack on. Swipe through
  Home, Karteikarten (flip a card: the two round buttons), Spiele ▸ Galgenmännchen, and a
  Gespräch (mic, keyboard). *Expect:* every control says a word ("Anhören", "Knew it", "Speak",
  "B"), never a symbol name like "speaker.wave.2.fill". (Checked with a UI dump, not with
  TalkBack itself.)
- [ ] **Coach's Notes grammar rows.** After a few coached conversations with grammar slips,
  Settings ▸ Conversation ▸ Coach's Notes. *Expect:* each structure shows its German and English
  name, "Solid / Getting there / Needs work" in green / yellow / orange, a bar, and the latest
  sample, as on iOS. (No test phone had grammar data yet.)

## iOS views on Android (2.1)

- [ ] **Galgenmännchen keys on the Pixel.** Home ▸ Spiele ▸ Galgenmännchen, guess a few letters.
  *Expect:* three rows of ten, a right letter fills with the accent, a wrong one fades, both stop
  responding; TalkBack reads the letter. (Checked on the emulator; not played on the Pixel so its
  study log stays clean.)
- [ ] **Library filters with several chats.** With two or more saved conversations of different
  types: Library ▸ Filter. *Expect:* pills with icons; a tapped one fills, shows ✕ and narrows the
  list; tapping it again clears. (The Pixel has one chat, so no strip; checked on the emulator.)
- [ ] **iOS unchanged.** On the iPhone: the Galgenmännchen keyboard, the conversation library's
  filter pills, and der/die/das's rules sheet (the ? in the game) look and work as before.

## The theme on both apps (2.2)

- [ ] **iOS themes unchanged.** On the iPhone, Settings ▸ Theme: switch through System, Soft,
  Notebook and Bauhaus. *Expect:* each looks as before (grounds, cards, Notebook's ruled lines,
  Bauhaus's square corners and Futura titles), in light and dark. The theme code moved into
  shared files; nothing should look different.
- [ ] **Exam links open.** Home ▸ Vocabulary ▸ Wortschatz ▸ ⓘ, tap A1 · Start Deutsch 1.
  *Expect:* the browser opens Goethe's A1 word list PDF. (The sheet itself was checked on the
  Pixel in dark mode; the links weren't tapped.)

## The tutor's status (2.3)

- [ ] **Cancel a load.** On the Pixel after a restart (so the model isn't cached): Settings ▸
  Model & Downloads ▸ Load the model, then Cancel at once. *Expect:* "Not loaded." stays, also after a
  few seconds (the finished load is dropped); Load the model works again. (On the emulator the
  load takes under a second, too quick to cancel.)
- [ ] **The chat's loading banner.** After a restart, start a Gespräch. *Expect:* while the tutor
  loads, a spinner and "Loading Gemma … into memory…" sit in the chat, then the first reply.
- [ ] **iOS loading UI unchanged.** On the iPhone, load a tutor (Settings ▸ Model, and the
  chat): the panel, ring and banner look and behave as before.


## The shared voice (2.4)

- [ ] **Hören on the Pixel, by ear.** Hören ▸ Telefonnummern: the number is read, Langsam reads it
  slower, Stopp cuts it off. *Expect:* the button says Stopp exactly while the voice is audible;
  after a stop the item stays put. (Checked on the Pixel by reading the screen, not by ear.)
- [ ] **A chat still reads replies aloud.** On the Pixel, a short Gespräch with auto-play on.
  *Expect:* each reply is read, the next waits for the first to finish (the voice class was
  renamed to `GermanVoicePlayer`, nothing else changed).
- [ ] **iOS voice unchanged.** On the iPhone: a card's speaker, Hören ▸ Zahlen-Diktat, a story read
  aloud. *Expect:* same voice, speed and highlighting as before.

## Shims and more shared views (2.5)

- [ ] **The rhythm lens's beats, by hand.** Grammar ▸ Die vier Fälle ▸ Takt · Rhythm, tap a row.
  *Expect:* four light taps of the vibration, one per form (`sensoryFeedback`, which SkipFuseUI
  maps to Android haptics). The emulator has no vibration to feel.
- [ ] **TalkBack on the table.** With TalkBack on, swipe through Die vier Fälle. *Expect:* gender
  and case words without symbol names; each form is read on its own (iOS reads a row as one).
- [ ] **iOS screens unchanged.** On the iPhone: Grammar ▸ case endings table (all three lenses),
  a reflexive topic's Merkhilfe, Stories ▸ style sheet, Settings ▸ Your Level, the Hören /
  Schreiben / Zeichnen tiles. *Expect:* they look as before (the files only lost `private`,
  gained `#Preview` guards, or moved). With VoiceOver: decorative icons beside text are now
  skipped, the multiple-choice quiz's ✓/✗ is read as "Correct"/"Wrong", and a story style card
  says "Selected".

## Home (3.1)

- [ ] **The tutor card while a tutor downloads.** On a phone without a tutor, Home ▸ Get the
  teacher ▸ Download. Back on Home *expect:* "Your tutor is loading" with the bar and bytes, and
  the card gone once the download is done. (Checked: the "Kein Tutor geladen" card and its
  button, on the emulator with the model file moved away.)
- [ ] **Up Next on the Pixel.** Home ▸ For You. *Expect:* "Wortschatz · N due + M new" with the
  same counts Karteikarten opens with ("Karte 1 von N+M"); a shaky grammar point from chats shows
  as "… practice" under Also good right now.
- [ ] **iOS Home unchanged.** On the iPhone: For You (tutor card with `-onboarding.debugTier none`,
  Up Next, Also good right now) and All Activities. *Expect:* as before. With VoiceOver, the
  icons in the Up Next rows, tiles and the tutor card are skipped (they repeat the text).

## Settings (3.2)

- [ ] **The tab badge during a real download.** On the Pixel, Settings ▸ Model & Downloads ▸
  Download a tutor you don't have, then go to Home. *Expect:* a small "↓" on the Settings tab and
  a filling pie on the Model & Downloads row; both gone when the download ends or is stopped.
  (Checked on the emulator, with Stop.)
- [ ] **Send Feedback from the Pixel.** Settings ▸ Send Feedback ▸ Report a bug. *Expect:* GitHub's
  bug form, its diagnostics filled with the app version, "Google Pixel 9a · Android 16", the RAM and
  the loaded tutor. (On the emulator: "Google sdk_gphone64_arm64 · Android 17".)
- [ ] **TalkBack on Settings.** Swipe through the list. *Expect:* each row read as its title and
  summary ("Your Level, A1 · Beginner"), no symbol names.
- [ ] **iOS Settings unchanged.** On the iPhone: Settings (all groups, the Model row while a model
  downloads), What's New, Send Feedback, any pushed screen's header, and the tab bar's download pie.
  *Expect:* as before. With VoiceOver, the header's icon and the Feedback header's GitHub mark are
  skipped (they repeat the title).

## Library (3.3)

- [ ] **A studied deck on the Pixel.** After a deck session on the phone: Library ▸ Decks.
  *Expect:* the row shows "Last: c/t — % — time" with the card-style icon, and ⓘ opens Overview and
  Quiz History. (Checked on the emulator, and after a restart.)
- [ ] **TalkBack on the Library.** Swipe through Decks and Chats. *Expect:* rows read as their text,
  ⓘ as "Results", no symbol names; the Examples / Verbs / Conjugations badges read as words.
- [ ] **iOS Library unchanged.** On the iPhone: Library ▸ Decks (a deck with a result, one drawing
  pictures, one on a course, one from a story), its ⓘ sheet, Chats with the filter pills, and Job
  prep's interview list. *Expect:* as before. With VoiceOver, the chat row's icon and model logo
  are skipped.

## Drills (3.4)

- [ ] **The buzz on the Pixel.** Grammar ▸ Der · Die · Das, answer a few. *Expect:* a short buzz on
  a right answer and a stronger one on a miss; no crash. (Checked on the emulator, which has no
  vibrator; the Pixel was only looked at, since a finished round logs study time.)
- [ ] **A whole round on the Pixel.** Play one Der · Die · Das and one Kasus drill round to the
  end. *Expect:* a right tap moves on by itself after a moment, a miss waits for Weiter, the summary
  card is solid (not see-through) and lists the misses; Home's streak counts the day.
- [ ] **TalkBack in a round.** *Expect:* Close and Rules read as words, the buttons as "der,
  maskulin", "Akkusativ, always accusative"; in a lesson the dots read "Card 2 of 6".
- [ ] **Re-tap a tab.** Push a screen on Grammar and on Settings, then tap the active tab again.
  *Expect:* back at the tab's first screen. The Library keeps its place; Home always opens on its
  first screen.
- [ ] **iOS drills unchanged.** On the iPhone: a Der · Die · Das round and a Kasus drill round (a
  right tap, a miss with its shake, the timer ticking, the summary), the prepositions' rules sheet,
  and re-tapping Home, Grammar, Settings and Library. *Expect:* as before. With VoiceOver, the
  round's ✕ and ? read "Close" and "Rules".

## Cards (3.5)

- [ ] **A deck session on the Pixel.** Library ▸ a deck: the start screen, Start, a few cards in
  each study mode, pause, ✕, open the deck again. *Expect:* "N cards ready", the mode picker
  (Default / Anki / Leitner), "You have a paused session" with Continue and Start Fresh after ✕,
  and Continue lands on the same card with the clock where it was. (Checked on the emulator; on the
  Pixel only the screens were opened, since a rating changes study data.)
- [ ] **TalkBack in a session.** *Expect:* ✕, Pause, Card options, ‹ and › read as words; a
  picked rating reads as selected; the counter and the clock read as text.
- [ ] **A deck studied on both.** Share a deck from the iPhone after a Leitner session, study it in
  Leitner on the phone. *Expect:* the same boxes on both; the box due this session matches iOS's
  (session number = the deck's saved results).
- [ ] **iOS cards unchanged.** On the iPhone: a deck in Default, Anki and Leitner (start screen,
  counter, box badge, Review Missed, Try Again, pause and Continue). *Expect:* as before.

## Gespräch and Interview (3.6)

- [ ] **A spoken chat on the Pixel.** Home ▸ a chat, speak two turns, one with a slip. *Expect:* the
  scenario's name as the title and the time running beside it; the flag appears next to the mic
  after your first turn; play, slow, translate and copy under each reply (slow is audibly slower;
  copy pastes the reply elsewhere); Hear it and Slow under the correction speak the corrected line.
- [ ] **Umlauts on the Pixel.** Type mode, tap the field, tap ü in the row. *Expect:* ü at the end
  of the line, the keyboard stays up, you keep typing after it.
- [ ] **An interview from a real posting.** Paste a posting copied from a job site (with umlauts),
  title and company, Technical round, Phone call. *Expect:* the meter turns orange past 3,000; the
  recruiter opens with a short check that it's a good moment, asks about points from the posting,
  in Sie; the briefcase shows the details and the text; End & get my report gives a report.
- [ ] **TalkBack in a chat.** *Expect:* the reply icons read Play / Play slowly / Translate / Copy,
  the flag "End and get my report", the menu "Conversation options", the umlaut keys "Insert ä".
- [ ] **iOS interview unchanged.** On the iPhone: Interview from a link and from pasted text, with
  and without the résumé. *Expect:* the meter, the saved chat's title, company and round as
  before; the briefcase sheet still offers the saved PDF copy.

## Zahlen-Diktat (3.7)

- [ ] **A round by ear on the Pixel.** Hören ▸ a kind, listen, type a wrong answer, then a right
  one, replay once. *Expect:* the number plays once on its own; "Nicht ganz" with your answer struck
  through, the number big and its spelling in italics; the replay counted ("Replayed 1×", ↻1 in the
  summary); End closes the drill. In dark mode every button is readable.
- [ ] **Study mode's slow switch.** Study mode, a phone number, switch on Langsam, replay. *Expect:*
  audibly slower.
- [ ] **TalkBack in the drill.** *Expect:* the circle reads Play / Stop / Play again, the summary's
  ticks read Right / Wrong, no symbol names.
- [ ] **iOS Zahlen-Diktat unchanged.** On the iPhone (and an iPad): a round, wrong and right
  answers, the summary, Another round, then Hören ▸ Statistik. *Expect:* as before; the round is in
  the stats and Verlauf; on the iPad the column is still capped in width.
- [ ] **A chat's row after a visit.** Library ▸ Chats, open a saved chat, send a line, go back.
  *Expect:* the chat at the top with its new time and counts, without restarting the app.

## Onboarding and the placement check (4.1, 4.2)

- [ ] **No wizard after the update.** Install the new build over the old one on the Pixel.
  *Expect:* the app opens where it was (Home), no "Willkommen"; Settings ▸ Your Level still shows
  your level, with "Take the three-minute check" under Nicht sicher?.
- [ ] **A fresh install.** On a second phone (or after clearing the app's data): open the app.
  *Expect:* Willkommen ▸ Dein Tutor (Download or Maybe later) ▸ Wo stehst du?; Close works on every
  step; after Close, or a finished check, a restart opens Home, not the wizard.
- [ ] **The check by hand.** Take it from Settings ▸ Your Level with Answers on. *Expect:* each
  tap shows ✓ or ✗ for a moment (and the right answer on a miss), a short buzz; the last paragraph's
  gaps show their marks on Finish; the result's level is now ticked in Your Level, and Flashcards,
  Grammar and Hören open at it after a restart. See what you missed lists the answers.
- [ ] **Download from the wizard.** Settings ▸ Developer ▸ Show onboarding again, then Download on
  Dein Tutor. *Expect:* the download strip above the questions, the download carries on with the
  screen locked, and the result page says the tutor is ready once it lands.
- [ ] **TalkBack in the check.** *Expect:* choices read as their text, a mark reads Right / Wrong,
  the switch reads "Show right or wrong after each answer"; no symbol names.
- [ ] **iOS unchanged.** On the iPhone: a fresh install's wizard (all three steps), a retake from
  Settings ▸ Your Level, Set my level myself, and the Your answers review. *Expect:* as before
  (die Figur, the level climb, the Bauplan card, the share button on an attempt). The welcome
  page's tutor line now has a space in "AI coaching".


## Kasus path, first slice (task 5.2)

- [ ] **A round on the phone.** Grammar ▸ ② Akkusativ ▸ Schnellrunde, play all ten, tap
  „Ergebnis · Results“. *Expect:* the summary; back on the unit, Deine Runden shows the round and
  the Akkusativ row on the Grammar tab gains a filled dot; both still there after a restart.
- [ ] **Bau das Wort and Rollen to the end.** *Expect:* the ending snaps on (flat, no 3D), the
  word chips wrap inside the screen, Rollen's Ja/Nein steps lead to the phrase's role.
- [ ] **The lesson.** Die Regel ▸ Lektion, page to the end, Üben. *Expect:* Rollen starts once
  the sheet has gone; the Lektion row shows done.
- [ ] **TalkBack on a drill.** *Expect:* the answer buttons read their word and „Your pick,
  right“ / „The answer“; the dots read „n right of m answered“; no symbol names.
- [ ] **iOS: a Schnellrunde is recorded now** (since 5f37dfa). On the iPhone play a Schnellrunde
  to the end, then look at the unit's Deine Runden. *Expect:* the new row is there (before the
  fix it never was), and Home's grammar time moved.

## Kasus stories, Verlauf, Fortschritt (task 5.2)

- [ ] **A story on the phone.** Grammar ▸ ③ Dativ ▸ „Der verlorene Schlüssel“: read, answer the
  question, Markieren (tap the Dativ words, Prüfen), Endungen to Ergebnis. *Expect:* the words
  wrap inside the screen, the tray's buttons stay on screen, and the story row shows ✓ ✓ after.
- [ ] **TalkBack in a story.** *Expect:* a gap reads „Gap, d blank, Schlüssel“; the step bar reads
  Lesen / Markieren / Endungen; no symbol names.
- [ ] **Fortschritt and Verlauf.** Grammar ▸ Fortschritt after a few rounds. *Expect:* today's cell
  shaded, Zeit pro Übung rows, the per-case bars; Verlauf ▸ a round opens its answers.
- [ ] **Mix-up card.** After several rounds that keep confusing dem and den. *Expect:* „Dein
  Verwechslungs-Paar“ under Weiter, its Üben starts a two-button drill on those forms.


## Wortschatz hub (task 5.3)

- [ ] **A session on the phone.** Home ▸ Vocabulary ▸ Wortschatz · Goethe ▸ Start, rate a few
  cards, Close. *Expect:* „Paused session · Card n of m“ above Start, Heute lists the words rated
  (missed first), the Karteikasten bars moved; Resume opens the same card; all still there after
  a restart.
- [ ] **Learn 10 more.** Once Fällig heute reads „All done for today“ with words still unseen.
  *Expect:* the dashed „Learn 10 more new words“ starts ten new words.
- [ ] **Same box on both apps.** After a sync transport exists: rate words on one device.
  *Expect:* the other's hub shows the same Heute, chart and status badges.
- [ ] **iOS unchanged.** On the iPhone: the Wortschatz hub (all sections, Options open, the
  Settings link), See all from today, Browse with its chips and the word sheet. *Expect:* as
  before; VoiceOver reads today's marks as Right / Missed.

## Präpositionen (task 5.4)

- [ ] **Tricky ones on the phone.** Play All Prepositions twice, missing the same two or three
  each time. *Expect:* the summary says „missed ×2“ and „You keep putting it in the …“; Your
  Progress counts them; from four tricky ones „Drill the ones you keep missing“ appears and
  plays only those. All still there after a restart.
- [ ] **Wiederholen.** Verb + Präposition ▸ Wiederholen, rate a few, finish the session.
  *Expect:* „Fertig · n reviews“, missed pairs listed, the hub row then shows what's due; the
  rated pairs come back on their day.
- [ ] **Same history on both apps.** After a sync transport exists: play rounds on one device.
  *Expect:* the other's hub shows the same rounds, accuracy and tricky count.
- [ ] **iOS unchanged.** On the iPhone: the Präpositionen hub on both tracks (Options open,
  matching rows, In Arbeit), a Kasus round's summary, Verb-Karten, Wiederholen to the end.
  *Expect:* as before; VoiceOver reads the cards' buttons as Anhören, Shuffle, Next card.

## Endings reference and Die Tabelle (task 5.5)

- [ ] **Drag on the phone.** Die Tabelle ▸ Ganze Tabelle ▸ Starten; drag tiles with a thumb, fast
  and slow, onto cells near the edges. *Expect:* the cell under the tile lights up, the drop lands
  there, a drop off the chart puts the tile back; tap-then-cell works too.
- [ ] **TalkBack on the table.** Endungstabelle and Die Tabelle with TalkBack. *Expect:* cells read
  as „Dativ, masculine: dem“, no symbol names; the tray tiles read „der, 3 left“.
- [ ] **iOS unchanged.** On the iPhone: the Endungstabelle (tap a cell, switch der/ein/…), the
  Werkstatt (Durchblättern, Bau das Wort), Die Tabelle with a drag. *Expect:* as before.

## Der · Die · Das and Card Matching (task 5.6)

- [ ] **Tricky words on the phone.** Play der/die/das twice with the same misses (Play again
  replays the round). *Expect:* „missed ×2“ and „You keep reaching for …“; Your Progress counts
  them; the next round with Bring back tricky nouns on brings them back. Same for Card Matching:
  „You keep pairing it with …“ and the pair in Tricky Pairs. All still there after a restart.
- [ ] **Buzz.** Card Matching with Haptics on All. *Expect:* a short buzz on each match, a
  stronger one on a wrong pair; none on Play again.
- [ ] **Same history on both apps.** After a sync transport exists: play rounds on one device.
  *Expect:* the other's setup screen and picker show the same rounds, accuracy and tricky counts.
- [ ] **iOS unchanged.** On the iPhone: Der · Die · Das setup (all sources, the AI topic), a round
  and its summary; Card Matching picker, a round, Tricky Pairs (swipe, reset); the Präpositionen
  matching rows (tinted tiles and legend). *Expect:* as before.

## 3D stills (task 5.7)

- [ ] **Stills on the phone.** Präpositionen ▸ All Prepositions with Show pictures, then Teaching
  mode, then Text only; Preposition Cards and Verb-Karten flipped; Akkusativ ▸ Lektion page 3.
  *Expect:* a grey scene on the question, coloured once answered (coloured from the start in
  Teaching mode, none in Text only); the lesson's cat and dog fully in their box; no lag when
  paging cards quickly.
- [ ] **Dark mode.** The same screens in dark mode, on both phones. *Expect:* the figures can be
  made out; if they're too dark on both, the stills need a lighter look (iOS too).
- [ ] **iOS unchanged.** On the iPhone: a preposition drill, the cards, the rules sheet and a Kasus
  lesson with „Abspielen“. *Expect:* live scenes as before; with Reduce Motion, the stills.

## XP, level card, goal ring (task 6.1)

- [ ] **The ring over a day.** On the phone with a 10-minute goal: study a few minutes, look at
  Home, then past ten. *Expect:* „N of 10 minutes today“ with an orange arc, then a closed green
  ring with a check, „goal met“ and „Geschafft! · Done!“; the „+N“ beside the level grows after
  each finished round; tomorrow it starts empty.
- [ ] **TalkBack.** Home ▸ For You with TalkBack. *Expect:* „Level … (…)“, the bar, „Daily goal, N
  percent“; no symbol names.
- [ ] **iOS unchanged.** On the iPhone: Home's Fortschritt card (level, ring, pyramid), Settings ▸
  Gamification (all switches, the placement section, Your checks). *Expect:* as before; the
  level's star is no longer read by VoiceOver.

## Badges, celebrations, streak calendar (task 6.2)

- [ ] **A real celebration.** On the phone, close the daily goal or finish a perfect matching
  round, then open Home (goal) or Fortschritt (badge). *Expect:* the card with falling shapes,
  gone after about three seconds or on a tap; it doesn't come back.
- [ ] **TalkBack.** Home ▸ Your Streak and Fortschritt with TalkBack. *Expect:* days read with
  their date and „N items studied, M min“; badges by name; „Previous“/„Next“ on the pager.
- [ ] **iOS unchanged.** On the iPhone: Your Streak (all four ranges, the day sheet), Fortschritt
  (badges, pyramid, Dein Weg) and a celebration. *Expect:* as before; the icons beside them are no
  longer read by VoiceOver.

## Reminders (task 6.3)

- [ ] **A real reminder.** On the phone, Settings ▸ Reminders on with „1 day“, then don't study
  for a day. *Expect:* „Time for some German?“ the next day between 9:00 and 21:00, maybe up to
  half an hour after the time; a tap opens the app; studying before then moves it to the day after.
- [ ] **After a restart.** With reminders on, restart the phone and run `adb shell dumpsys
  jobscheduler | grep ReminderJob`. *Expect:* the jobs are still there.
- [ ] **On battery overnight.** Leave the phone unplugged with a reminder due in the night.
  *Expect:* nothing at night; it comes after 9:00.
- [ ] **iOS unchanged.** On the iPhone: Settings ▸ Reminders (switch, checkpoints, the row's
  summary) and a reminder. *Expect:* as before; the warning's icon is no longer read by VoiceOver.

## RAM check and model advice (task 7.1)

- [ ] **A smaller phone.** On an Android phone with 6 GB or less (or a 4 GB emulator image), open
  Settings ▸ Model & Downloads. *Expect:* „This phone · 6 GB RAM“, E2B marked Recommended and
  first, E4B last with „May struggle“; Download on E4B opens Memory Check before anything starts.
- [ ] **A big tutor anyway.** On that phone, „Use It Anyway“ on E4B, let it download and chat.
  *Expect:* slow but working; if Android closes the app, decks and progress are still there.
- [ ] **iOS unchanged.** On the iPhone: Settings ▸ Model & Downloads (lead card, Other sizes,
  „May struggle“), a tutor over the phone's tier (the Memory Check sheet, Use It Anyway, Use …
  Instead) and Stories' model picker. *Expect:* as before; the sheet's icons are no longer read by
  VoiceOver.

## Voices (task 7.2)

- [ ] **Hear the voices.** Settings ▸ Voice, play each sample. *Expect:* „Woman 1/2“ sound female,
  „Man 1/2“ male; the online ones sound the same speaker, a little different.
- [ ] **The voice everywhere.** Pick „Man 2“, then play a card, a Hören round and a tutor reply.
  *Expect:* all in the same male voice; System Default brings the old voice back.
- [ ] **A real download.** On a phone without German voice data (or after deleting it in Google's
  voice screen), pick a voice. *Expect:* a spinner, then the voice plays within a minute or so;
  the „Download your voice“ card goes away by itself.
- [ ] **Google's newer voices.** On the Pixel, check now and then whether the footer still says
  „8 newer German voices … can't download“. *Expect:* if Android installs them some day, they
  appear as „New voice 2“ … and play.
- [ ] **A Samsung phone.** Settings ▸ Voice with Samsung's engine as default. *Expect:* Google's
  voices if Google's engine is installed; otherwise Samsung's, named by their codes.
- [ ] **iOS unchanged.** On the iPhone: Settings ▸ Voice. *Expect:* as before.

## Conversation setup (task 7.3)

- [ ] **A deck chat on the phone.** Import a deck (a `.kartei` from the iPhone), then Home ▸
  Speaking ▸ Gespräch ▸ New Conversation ▸ From Decks, pick it, Start and chat a few turns.
  *Expect:* the tutor brings in words from the deck; the chat is named after the deck.
- [ ] **The warm-up on a cold start.** Restart the app, start an interview. *Expect:* „Joining the
  video call…“ with the load bar while the tutor loads, then „The recruiter is opening the
  conversation…“, then the first question; Cancel during the load stops it.
- [ ] **iOS unchanged.** On the iPhone: New Conversation (every type, Browse all scenarios, the
  grammar info, the name field and its Done key) and an interview's warm-up. *Expect:* as before.

## Stammtisch (task 7.4)

- [ ] **Hear the noise.** New Conversation ▸ Freestyle ▸ Stammtisch with Background noise, Speak,
  and let a few replies play. *Expect:* a soft, rising and falling murmur under the voice only,
  quiet enough to follow the tutor; silence while you talk, no click every eight seconds or so.
- [ ] **The timer with a real voice.** Same chat with Reply timer at 20 s. *Expect:* the
  countdown starts when the voice stops, not when the text appears; turning to speak or typing
  stops it; at 0 the tutor carries on with a new question.
- [ ] **iOS unchanged.** On the iPhone: the Stammtisch section (timer, noise, listener phrases)
  and a Stammtisch chat. *Expect:* as before.

## Chat report (task 7.5)

- [ ] **End a real chat on the phone.** A short chat with a word saved, then End & get my report.
  *Expect:* the report, Words you saved, and the deck builder opening on „I saved“; a deck made
  there shows up in the Library.
- [ ] **Same deck on both apps.** Once decks sync: add words from a chat to a deck on one phone.
  *Expect:* the words on the other device too, without doubles.
- [ ] **iOS unchanged.** On the iPhone: a report after a chat and from the list, and Build a
  flashcard deck (each source, new deck, merge). *Expect:* as before.


## Hören: Diktat, stats, Hör-Check (task 7.6)

- [ ] **A Diktat with a real voice.** Hören ▸ Diktat, Study mode, 3 sentences, with Langsam on
  for one. *Expect:* each sentence plays once on its own, slower with Langsam; a replay is
  counted; typing ä/ö/ü with the buttons works.
- [ ] **A round on the phone shows up.** Finish a Zahlen-Diktat or a Diktat. *Expect:* it's in
  Zuletzt and in Statistik ▸ Verlauf, and still there after a restart.
- [ ] **Rounds reach iOS.** Once sync runs on Android: a round from the phone. *Expect:* the same
  row in the iPhone's Hören ▸ Zuletzt, with the same summary line.
- [ ] **iOS unchanged.** On the iPhone: Hören hub, Zahlen and Diktat setup (with a course, if you
  have one), a Diktat round, Statistik, and the Hör-Check from Today. *Expect:* as before.

## Galgenmännchen (task 7.7)

- [ ] **A round on the phone.** Spiele ▸ Galgenmännchen ▸ Goethe A1, play all 20 words.
  *Expect:* „Ergebnis“ on the last word, and the summary counts all 20 (e.g. „12/20 gelöst“), the
  last word listed too; the day's games time grows.
- [ ] **A thin deck.** Pick a deck with fewer than 8 single words. *Expect:* the „Zu wenige
  Wörter“ sheet; „Aus Goethe A1“ starts a round, and the summary says „topped up from A1“.
- [ ] **Tutor hint switch.** With the tutor downloaded. *Expect:* „Tipp vom Tutor“ in the setup
  (it has no effect in the round yet, on either app).
- [ ] **iOS: the count.** On the iPhone, a 20-word round. *Expect:* „x/20 gelöst“, not x/19.
- [ ] **iOS unchanged otherwise.** Galgenmännchen setup (motifs, Hinweis, decks, a course), the
  shortfall sheet and a round with a card picture as the clue. *Expect:* as before.
- [ ] **Hören fields focus.** Zahlen-Diktat and Diktat on the phone. *Expect:* the keyboard comes
  up after the number or sentence plays; typing and Check work; no flicker.

## Stories (task 8.1, steps 1–2)

- [ ] **A story from iOS reads the same.** Once sync runs on Android: a finished iOS story.
  *Expect:* in Reading ▸ Read a Short Story with the same title, level, words and best score; the
  reader shows its text, English, glossary and looked-up words.
- [ ] **Reading time.** Open a story on the phone for a minute, go back. *Expect:* „1 min“ on the
  row, the clock continues from there next time, and the day's time grows (when Settings' story
  time switch is on, as on iOS).
- [ ] **A quiz with the tutor.** With the tutor downloaded, answer a free-response question.
  *Expect:* a grade with a short English line (and a „Besser:“ line for a shaky answer); at the end
  the best score on the row and, for a first quiz, the Buchwurm badge on Fortschritt.
- [ ] **iOS unchanged.** On the iPhone: the story list (filters, rows, delete), a story's reader
  (glossary, looked-up words, Start Questions) and a full quiz with a written answer. *Expect:* as
  before; VoiceOver reads the speaker buttons as „Listen“.

## Stories (task 8.1: New Story, read-aloud, Worum geht's?)

- [ ] **A story on the phone.** With the tutor downloaded: Short Stories ▸ New Story, a topic, B1,
  Dialogue, 6 questions with two kinds, „Translate into English“ on, Write My Story. *Expect:* the
  overlay (warming up, writing with a token count, questions, glossary), then the story opens; the
  English appears under Englisch a little later; the quiz has 6 questions.
- [ ] **Screen off while it writes.** Start a story, lock the phone for a minute. *Expect:* the
  „Writing your story“ notification; the story is in the list after unlocking.
- [ ] **Stop.** Stop during writing. *Expect:* no new story in the list.
- [ ] **Vorlesen & mitlesen with a real voice.** Open a story, Vorlesen & mitlesen, play.
  *Expect:* each word turns bold and coloured as the voice says it, the sentence row is tinted and
  scrolls along; pause, skip, Langsam and a tap on a sentence work.
- [ ] **Worum geht's? on the phone.** Hören ▸ Worum geht's? ▸ a story: name two words, Los,
  hören, write a summary, compare, tick the points, Fertig · Save. *Expect:* the text stays hidden
  until the summary; the round appears under Zuletzt and in Statistik.
- [ ] **iOS unchanged.** On the iPhone: New Story (form, style sheet, Surprise me, Write, the
  overlay, Batch queue button), a story's Hören mode (predict, summary, compare, save), and the
  glossary words marked in a story. *Expect:* as before.

## Schreiben (task 8.2: Tagebuch, Aufsatz, Prüfen)

- [ ] **Autocorrect on the phone's keyboard.** Home ▸ All Activities ▸ Schreiben ▸ Heute schreiben,
  type „Ich habe mit meine Freunde gespielt.“ with Gboard. *Expect:* the words stay as typed
  (iOS turns autocorrect off here). On the emulator Gboard still changed „meine“ to „meinem“.
- [ ] **A check on the Pixel.** Write three or four German sentences with a slip, Prüfen ▸ Prüfen ·
  Check my writing. *Expect:* each sentence marked (✓, ✗ with the fix struck through and
  underlined, ? or – for English), a comment, and for an essay a score; Übernehmen puts the fix
  into the text. Takes about half a minute per six sentences.
- [ ] **Screen off during a check.** Start a check on a long entry and lock the phone. *Expect:*
  the result is there after unlocking, or the sentences say „didn't answer“ (no foreground service
  holds the tutor for a check yet).
- [ ] **iOS unchanged.** On the iPhone: Schreiben hub, a new entry and essay (all four prompt tabs,
  Bank by topic), Prüfen with a tutor (Übernehmen, lesson chip, „Edited since the last check.“),
  Alle Einträge with its filter, and the Today row „Schreib ein paar Zeilen“. *Expect:* as before;
  VoiceOver reads a sentence's mark as „Correct“, „Corrected“, „Unsure“ or „Left alone“.

## Schreibblatt (task 8.3: pick, setup, PDF, Fertig, cards)

- [ ] **Print a sheet.** Home ▸ All Activities ▸ Schreibblatt ▸ Neues Blatt, tick a few words,
  Weiter, Blatt erstellen, share ▸ PDF mit Heftlinien ▸ Print (or open it in Drive). *Expect:* A4
  pages with the title and „1 / 2“, the Vorlage and the numbered tables, pale blue ruling around
  them; the German fits its column.
- [ ] **Umlauts and long phrases in the PDF.** A sheet with „Übung“, „die Möglichkeit“ and a long
  phrase. *Expect:* umlauts print; a long English shrinks or ends in „…“ inside its cell.
- [ ] **Fertig and the cards on the Pixel.** On a sheet of your own words: Fertig ▸ Karten üben,
  answer them, close. *Expect:* the checkpoint again („Karten geübt“, Mehr Karten); each deck's
  stats show a „Mix · n of N cards“ result.
- [ ] **iOS unchanged.** On the iPhone: Schreibblatt ▸ Neues Blatt (all four lenses, the Decks
  menu), setup (all four formats), a sheet's share menu and Fertig ▸ checkpoint ▸ Karten üben ▸
  Abschließen; on the iPad a sheet written with the Pencil and its PDF. *Expect:* as before;
  VoiceOver says „selected“ on ticked words.

## Deutschkurs (task 8.4: courses, entries, homework, pasted handouts, the report)

- [ ] **A class logged on the Pixel.** Home ▸ All Activities ▸ Deutschkurs ▸ Log your first class:
  a title, two grammar points, „Paste a list“ with a few words (one with an „ä“), notes, homework
  with a due date, Save. *Expect:* the entry opens; the hub shows the course, the homework and the
  entry under „This week“; „Add n to the course deck“ puts the words into a deck that is also in
  Library ▸ Decks.
- [ ] **A course from the iPhone.** Once sync runs, a course made on the iPhone with dates, a
  schedule, an entry with words and a handout. *Expect:* the same „Woche N“, chips, words and
  handout on the phone; ticking the homework on one shows on the other.
- [ ] **The report.** A course with a schedule ▸ Bericht für die Lehrerin ▸ Share as PDF ▸ Drive
  or Print. *Expect:* one A4 page (more for a long report) with the text as shown, umlauts and „·“
  printed, nothing past the margins.
- [ ] **iOS unchanged.** On the iPhone: Deutschkurs hub, a new course (all three kinds, dates with
  Quarter/Semester, weekdays), Log a class (paste a list, topics, homework), the entry page, a
  handout (PDF, photo, paste), the homework tick, Bericht ▸ Share as PDF, Diktat with a course.
  *Expect:* as before; VoiceOver reads „In the deck“ on a saved word.

## Job prep (task 8.5: pasted postings, Collect, Häufige Wörter, Lebenslauf)

- [ ] **A real posting on the Pixel.** Copy a German job ad from the browser ▸ Job prep ▸ Study a
  job ad ▸ paste (long-press) ▸ Next ▸ Study. *Expect:* the title from the first line, the text in
  paragraphs, the Formeln listed and underlined; Collect makes every word tappable without lag
  worth noticing.
- [ ] **The tutor in the save sheet.** Collect five words ▸ Add to deck ▸ „Translate n with …“.
  *Expect:* English and dictionary forms („Kenntnissen“ → „die Kenntnis“) within a minute; Add
  puts them into the posting's deck.
- [ ] **Lebenslauf with the tutor.** Paste a résumé ▸ Write it with the tutor ▸ Split the facts ▸
  Career words to a deck. *Expect:* a German Kurzprofil under 500 characters, one fact per line,
  up to 12 words in the „Lebenslauf“ deck.
- [ ] **An interview with the résumé.** Job prep ▸ Interview practice with „Use my résumé“ and no
  posting. *Expect:* the recruiter asks about your own roles by name; reopening the chat from
  Past interviews keeps going.
- [ ] **A posting from the iPhone.** Once sync runs, a posting pasted on the iPhone with lookups.
  *Expect:* it lists here with its lookups under „Unbekannte Wörter“; the résumé never travels.
- [ ] **iOS unchanged.** On the iPhone: Job prep hub rows, a posting's reader (Collect, Formeln,
  save sheet with the tutor), Häufige Wörter, Lebenslauf. *Expect:* as before; VoiceOver no
  longer reads the row icons.

## Lernpyramide, This Week, Monatsbericht (task 6.2, part 2)

- [ ] **The pyramid with real history.** On the Pixel: Home ▸ Deine Pyramide, then Fortschritt ▸
  Der Weg ▸ Lernpyramide. *Expect:* the same percentages and layer lines as the iPhone shows for
  the same history (once sync runs); each layer opens its room; Wo du stehst's taps open the
  drill, the hub or the lesson.
- [ ] **A layer completes.** Finish a layer (or lower a goal in a debug build). *Expect:* the
  „fertig!“ card once, and the „Fundament gelegt“ badge for the first layer.
- [ ] **The Monatsbericht, a month on.** Four weeks after installing this build, Home ▸ For You.
  *Expect:* „Monatsbericht · Your month“ under This Week, with only earned progress in it.
- [ ] **The day sheet.** Tap a busy day in Your Streak. *Expect:* one row per round (Kasus,
  Präpositionen, der/die/das, matching, Hören, stories, chats) at its time; flashcards and Spiele
  as one totals row each.
- [ ] **iOS unchanged.** On the iPhone: Lernpyramide (3D, layers, Wo du stehst, Einstufung),
  Fortschritt ▸ Der Weg, This Week (range, recap), the Monatsbericht, a day sheet, the placement
  result's Bauplan card. *Expect:* as before; VoiceOver no longer reads the pyramid's icons.

## Dein Weg, the check history, the drill deck (task 6.2, done)

- [ ] **„Weißt du es noch?“ on a real history.** A slip the coach let go more than 30 days ago,
  Fortschritt ▸ Dein Weg. *Expect:* the one-question card on top; right adds „… sitzt noch“ to
  the timeline, wrong puts the slip back under Coach's Notes; the card doesn't come back for a
  week; the switch in Settings ▸ Gamification hides it.
- [ ] **Dein Weg against the iPhone.** Same history on both (once sync runs). *Expect:* the same
  rows by month, the same Start and Heute lines.
- [ ] **Send to the coach, twice.** Your answers ▸ Send …, leave, come back. *Expect:* „Everything's
  been sent“; a new check offers only its own misses.
- [ ] **iOS unchanged.** On the iPhone: Dein Weg (the climb, probe, timeline), Your checks (share,
  swipe to use or delete, send to the coach), Build a drill deck (new and merged), a chat's
  review deck. *Expect:* as before; VoiceOver no longer reads the history's row icons.


## Stories: a voice per speaker (8.1 part 3)
- [ ] Settings ▸ Voice ▸ Dialogue Voices: give the two roles different voices, open a Dialogue story,
  Vorlesen & mitlesen ▸ Play: each speaker reads in their own voice; narration in the app's voice.

## Stories: queue, notices, progress (8.1 done)
- [ ] **Batch queue overnight.** Queue two or three stories (New Story ▸ Add to Batch Queue instead),
  Short Stories ▸ Batch Queue ▸ Run, lock the phone. *Expect:* the „Running your batch queue“
  notification while it works, then „Your batch queue is finished“; the stories are in Short Stories.
- [ ] **Story ready.** New Story ▸ Write My Story, switch to another app. *Expect:* „Your story is
  ready“ with the title; with the app open, the notice sits in the shade without a sound.
- [ ] **Reading progress against the iPhone.** Same history on both (once sync runs). *Expect:* the
  same totals, levels and recent sessions.

## Answer haptics (UI polish M3)

A real phone (the emulator has no vibration motor); Settings ▸ Haptics on „All“.
- [ ] **A slip ticks, a miss buzzes.** Grammar ▸ ③ Dativ ▸ Schnellrunde. Pick the right case but the
  wrong gender (e.g. „einer“ for a masculine noun; the card says „Fast“), then a plainly wrong
  article on the next sentence. *Expect:* the slip gives one short, light tick; the miss three
  falling low taps, clearly stronger. Same in Hangman (a wrong letter: the light tick).
- [ ] **Right and wrong in der/die/das.** Grammar ▸ Der · Die · Das ▸ a deck: a right article, then a
  wrong one. *Expect:* a click with a soft second tap for right, the three low taps for wrong; the
  word shakes sideways on the wrong one.
- [ ] **Remove animations.** Settings ▸ Accessibility ▸ Remove animations on, repeat a miss and a hit
  in a Kasus drill. *Expect:* no shake and no pop, but the colours and the haptics as before. Turn
  it off again.

## The tutor as a scorer (on-device AI ▸ 1)

On the Pixel with the E2B tutor downloaded; a deck with Schreiben on, or with phrase cards.
- [ ] **Passt auch on a real card.** A deck whose card sentence has a near-synonym (e.g. *anfangen*
  in „Der Film soll um acht Uhr _____.“): write „beginnen“, Aufdecken. *Expect:* a moment's
  „Prüfe … · Checking“, then „Passt auch · Also fits — The card wanted anfangen. Rate it yourself.“
  with no rating chosen; a clearly wrong word („Tisch“) keeps „Not the card's word“ and Didn't know.
- [ ] **1 nat feels right?** A week of Schreiben with the switch on. *Expect:* Passt auch only on
  words that really fit the sentence; note any that it lets through or misses (S4, S16).
- [ ] **Vetted gaps.** A deck of phrases (verb + preposition), Gaps on phrase cards on. *Expect:*
  no board where two choices both read as right; a card may wait a moment („Prüfe die Auswahl …“)
  the first time; with Settings ▸ Developer ▸ „Scorer: show the numbers“ on, the yellow line says
  what was swapped.
- [ ] **A deck with the switch on (not checked on the Pixel: it has no Library decks).** Import a
  deck with Schreiben on or phrase cards, open it. *Expect:* „Passt auch prüfen · Tutor checks“
  on its start screen naming Gemma 4 E2B; Start loads the tutor in the background (a few seconds,
  the cards work meanwhile); `adb shell dumpsys meminfo com.kessenma.diekartei` about 3.2 GB PSS.
- [ ] **Busy tutor.** Start a story or a chat reply, then open a Schreiben deck at once. *Expect:*
  the cards work as before (no Passt auch while the tutor writes), no stall.

## Nacherzählen · Retell (on-device AI ▸ 5)

On the Pixel with the E2B tutor; a story (the Pixel had none when this was built, so none of these
ran there).
- [ ] **A retell with the real tutor.** Open a story ▸ last row „Nacherzählen · Retell“. *Expect:*
  the title, „Text verborgen“, up to 6 glossary words as cues; type 3–5 sentences, Prüfen: „Prüft …“
  then each sentence ✓, ✎ (word diff) or „prüfen“, the counts line and a comment; note the seconds
  from Prüfen to the result (the emulator took 8 s with the tutor loaded, 15–16 s with the load).
- [ ] **Hold to peek.** Hold „kurz zeigen“. *Expect:* the story over the screen while the finger is
  down, gone when it lifts; a quick tap flashes it.
- [ ] **Spoken.** Sprechen, say two German sentences, Stopp. *Expect:* the microphone prompt the first
  time, „Hört zu“ with the words appearing, then a „Gehört · Heard“ card to fix; Prüfen waits until
  Übernehmen or Verwerfen; Übernehmen puts the words after the typed text, no hint words added.
- [ ] **Key points and Fertig.** Tick Ja · Teilweise · Nein, Text zeigen, Fertig. *Expect:* the
  story shows below and the list scrolls to it; Fertig goes back to the story; Home's writing for
  today grows by the words written; with „Share story words with the coach“ on, a one-word fix shows
  up in Coach's Notes.
- [ ] **Back without Fertig.** Write, Prüfen, then Back. *Expect:* nothing credited; the text is
  still there when you come back (the draft stays on the phone until Fertig).
- [ ] **TalkBack.** *Expect:* the sentence marks read „Correct“, „Corrected“, „Unsure …“; „kurz
  zeigen“ can't be used from TalkBack (N12).
- [ ] **Gboard.** Type German into the retell field. *Expect (known):* Gboard may still correct
  words („Markt“ → „Market“) although the field asks for no autocorrect; the emulator did.

## Verstanden? · Read it aloud (on-device AI ▸ 3)

On the Pixel, a Diktat round with Verstanden? on (Diktat's setup ▸ „Verstanden? · Read it aloud“,
or Settings ▸ Voice ▸ Hören ▸ Diktat). Checked without a person: the emulator (stand-in WAVs) and
the Pixel's microphone with the Mac's speaker reading in the Developer probe.
- [ ] **First reading.** Reveal a sentence, tap the red mic. *Expect:* the microphone prompt once;
  the bars move while you read; Stopp; about a second later the words, green or struck grey, and
  „Heard: …“ for the missed ones.
- [ ] **Du, Stimme, Beide.** *Expect:* Du plays your own reading (a little louder than you spoke:
  it's levelled), Stimme the Diktat voice, Beide you, a breath, then the voice; ⏹ stops each.
- [ ] **Start late.** Tap the mic, wait three seconds, then read. *Expect:* still heard (the silence
  before the voice is cut before recognising).
- [ ] **A planted slip.** Read „Der Hund“ as „Die Hund“. *Expect:* often „Die“ shows as not
  understood with „Heard: **die** Hund …“; sometimes the recognizer repairs it (the probe measures
  how often).
- [ ] **Airplane mode.** *Expect:* works the same (the Pixel recognises German on the device).
- [ ] **The finish and Statistik.** *Expect:* „Laut gelesen · Read aloud · N% of words understood“
  on the finish; Hören ▸ Statistik ▸ Diktat „Laut gelesen · Read aloud: N · X% understood“;
  nothing else in the Diktat numbers changes.
- [ ] **The probe for real (V12).** Settings ▸ Developer ▸ Vorlese-Probe, all 40 in your own voice,
  then Share. *Expect:* a report like iOS's, with „Route: file · on device · segmented“.
- [ ] **TalkBack.** *Expect:* the mic reads „Record yourself reading the sentence“ / „Stop
  recording“; missed words read „…, not understood“.

## Lautpaare · Sound pairs (on-device AI ▸ 4)

On the Pixel: Hören ▸ Lautpaare. Checked without a person: a full round on the emulator (no sound
there), the first word of three drills on the Pixel (left before answering), and every word
rendered in the Pixel's voices and scored by the tutor as a listener (VOICE_CHECK.md ▸ Android).
- [ ] **A round by ear.** Play a whole round (20 words). *Expect:* each word clear and whole from its
  first sound, also the short ones (in, den, Bett, Buch, für), on the speaker and on headphones
  (L14); a new voice for each word, its name under the speaker; about two minutes.
- [ ] **Each voice.** *Expect:* in Man 1, Man 2, Woman 1 and Woman 2 the two words of a pair sound
  different; tell me any pair that sounds the same in a voice (L1, L12).
- [ ] **Hear both.** After an answer, tap each word below. *Expect:* both in the item's voice.
- [ ] **Saving.** Finish a round. *Expect:* the start screen shows percent and rounds per contrast and
  „Heute: … come first“; Hören ▸ Zuletzt „Lautpaare · 17/20 right“; Statistik ▸ Lautpaare „Words
  told apart“; today's Hören minutes on Home go up.
- [ ] **Hide and show.** Swipe the row left, Ausblenden; then ⋯ ▸ Lautpaare zeigen. *Expect:* gone,
  then back.
- [ ] **TalkBack.** *Expect:* the speaker reads „Play the word“ / „Hear it again“, the choices the word and its English („Buch,
  book“), the ⋯ button „Optionen · Options“; no symbol names.
