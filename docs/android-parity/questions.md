# Questions for Kyle (overnight parity run)

From tasks 3.1–6.2. Each has my pick; write your answer after **Answer:** (a word is enough).

## Content and copy

1. **Home tile subtitles** (3.1). Android uses iOS's subtitles. Card Matching is now on Android
   (5.6), so only Spiele's "Kreuzworträtsel" is untrue there.
   Keep iOS's wording, or give Spiele an Android subtitle until the crossword exists?
   *My pick:* Android subtitle for Spiele only.
   **Answer:**

2. **"3D" wording** (5.5). The endings table says "3D" in a footer and on a close button, but
   Android draws a flat word. Reword on Android ("Bau das Wort")?
   *My pick:* yes.
   **Answer:**

## Look

3. **Library picker** (3.3). Decks / Chats / Phrases sits under the "Library" title on Android; in
   the top bar it cut the title off. OK as is?
   *My pick:* OK as is.
   **Answer:**

4. **Perfekt drill colours** (3.4). Android's own Perfekt drill still uses green/red (iOS has no
   such drill to copy). Switch it to the gender/case fill the other drills use?
   *My pick:* yes.
   **Answer:**

5. **Dark-mode contrast, both apps** (3.7, 5.7). Two things are hard to see in dark mode, on iOS
   too: the Zahlen play button (white on light ochre) and the grey figures in the scene stills.
   Fix on both apps?
   *My pick:* yes, the button now; the stills need new renders, so later.
   **Answer:**

## Behaviour

6. **Interview posting limit** (3.6). Android caps a pasted posting at 3,000 characters to fit the
   tutor's 3,072-token window. Keep?
   *My pick:* keep.
   **Answer:**

7. **Wizard's tutor on 8 GB phones** (4.2). Following iOS, onboarding suggests E4B on 8 GB phones;
   you run E2B on the Pixel. Suggest E2B on Android unless the phone has 12 GB?
   *My pick:* E2B below 12 GB. Since 7.1 it's one number: `TutorAdvice.androidE4BFromRAMGB` (8 now).
   **Answer:**

8. **Paused Wortschatz session** (5.3). iOS offers an old paused session even after Start has picked
   new cards; Android only offers it when the cards match. Make iOS do the same?
   *My pick:* yes.
   **Answer:**

9. **Word badges** (6.2). Both apps award the 100 / 500 / 1,000-word badges as soon as the Goethe
   box exists, so they come with the first session. Count only words you've reviewed?
   *My pick:* yes, on both apps.
   **Answer:**

10. **Card style on the start screen** (3.5). As on iOS, the style picked there is for that session
    only; the default is in Settings ▸ Flashcards. (Before, Android's in-session menu changed the
    default.) Fine?
    *My pick:* fine.
    **Answer:**

## Bigger calls

11. **Wiktionary on Android** (5.1, 5.6). Shipping the 42 MB database would bring Dictionary
    Shuffle, "From Your Coach", and the dictionary checks on AI-written Kasus stories. The app is
    already ~217 MB (debug) with the tutor separate. Ship it, ship it as an optional download, or
    leave it out?
    *My pick:* optional download, like the voices.
    **Answer:**

12. **Possible iOS bug** (5.2). Reading the code, iOS's drill shell shows the summary before it
    saves the round, so Schnellrunde, Bau das Wort and Rollen rounds may never be recorded on
    iOS. (Android had the same problem and is fixed.) Should I check it on the simulator and fix
    it on main?
    *My pick:* yes.
    *Done:* checked and fixed on android-port in 5f37dfa (on the simulator no round was saved
    before, one after); it reaches main with the next merge. Follow-up: question 24.
    **Answer:**

13. **Rate row** (3.2). Left out on Android (no store listing); a Version row is there instead.
    Link it to Play once there's a listing?
    *My pick:* yes, later.
    **Answer:**

14. **VoiceOver on iOS.** Sharing files meant hiding decorative icons from VoiceOver on iOS
    (e.g. the level card's star) and a few new spoken labels ("Correct"/"Wrong", "Selected").
    Fine to keep?
    *My pick:* keep.
    **Answer:**

15. **Reminders "turned off" card** (6.3). If notifications are off, Settings ▸ Reminders shows a
    card with a button to the system settings. On both apps it stays until you reopen the screen,
    even after you turn notifications on. Refresh it when you come back (changes iOS too)?
    *My pick:* yes.
    **Answer:**

16. **Voice ids across the apps** (7.2). Both apps save the chosen voice under the same key, but an
    Android voice name means nothing on iOS (and the other way round). If Drive sync comes, the
    other app would show "missing voice". Adopt the v1 voice plan's `system:` / `kartei:` ids
    before sync?
    *My pick:* yes, with the sync work.
    **Answer:**

17. **"Your report" row** (7.5). Reopening a finished chat on Android shows a "Your report" row
    (it replaced the old inline report card). iOS has no such row. Keep it, or remove for parity?
    *My pick:* keep on Android, and consider it for iOS.
    **Answer:**

18. **Swipe deletes a chat without asking** (found in 7.4). A long swipe on a saved chat deletes it
    at once; that's how two of your Pixel chats got deleted in testing (both restored, checked).
    Ask before deleting, or turn off the full swipe, on both apps?
    *My pick:* turn off the full swipe (a short swipe shows Delete, a tap confirms).
    **Answer:**

19. **"Tipp vom Tutor" in Galgenmännchen** (7.7). The setup switch exists on both apps but does
    nothing during a round. Wire it up (the tutor gives a hint after a few misses), or hide it?
    *My pick:* hide it until it works.
    **Answer:**

20. **The CJK clean-up in tutor JSON never ran** (found in 8.1). `MLXGenerationService`'s
    `sanitizeModelJSON` (now `ModelJSON.sanitize`) removes stray Chinese/Japanese/Korean characters
    with a pattern written `\u{3000}-…`, which ICU doesn't accept, so Apple's Foundation skips the
    step and has done so all along. Android now skips it too. Fix the pattern (`\x{3000}`) on both
    apps, so stray CJK from the model is removed as the comment intends?
    *My pick:* yes, with a test; it changes iOS card and story parsing slightly, so on its own
    commit.
    **Answer:**

21. **Story key points thrown out** (8.1). Writing a story, the small Gemma tutor wrote the key
    points in German, and the English-only check dropped them. iOS uses the same prompt and check,
    so it likely happens there too (not tried). Keep German key points when that's all the model
    gives, or retry once asking for English?
    *My pick:* retry once, then keep what came back.
    **Answer:**

22. **Gboard autocorrect in Schreiben** (8.2). On Android, Gboard still corrects German as you
    type ("komme" became "kommen") even though the field asks it not to, which hides the mistakes
    the check is for. A no-suggestions keyboard mode stops it, but the keyboard then shows no
    suggestions at all. Use it in Schreiben?
    *My pick:* yes, in Schreiben and Diktat only.
    **Answer:**

23. **"richtig" with a changed sentence** (8.2). The small tutor often marks a line "richtig" but
    still writes a corrected version. Count that as "prüfen" (a change to look at)? The rule is
    shared, so iOS would change too.
    *My pick:* yes.
    **Answer:**

24. **Show the last answer's verdict before the summary?** (5.2). The drill shell has an unused
    „Ergebnis · Results“ button meant for that. Since the 5f37dfa fix both apps go straight to the
    summary after the last answer, as iOS always did (the summary lists the misses with their
    explanations). Showing the last verdict first costs one tap per round.
    *My pick:* leave it as it is.
    **Answer:**
