# Nacherzählen: questions for Kyle

Branch `ai-nacherzaehlen`. Each one says what the build does now and what I'd keep. Answer like
`1 keep, 2 …`; where you say nothing, the current behaviour stays.

1. **Pictures or words as cues.** A story with pictures shows them in order (header first, then by
   paragraph, at most 6). A story without pictures shows up to 6 of its glossary words in the order
   the story uses them („1 · der Zug, 2 · besuchen …“). I didn't use the key points as cues: they're
   English, and they're what you tick afterwards. *Recommend: keep.*
2. **How many sentences.** 3–5 is shown as the aim („Noch 2 für eine ganze Nacherzählung“), but
   Prüfen works from one sentence, and only the first 8 go to the tutor. *Recommend: keep; or block
   Prüfen under 3?*
3. **The check's strictness about content.** The tutor never sees the story. If its "correction"
   brings in a noun you didn't write (it adds „Sofa“ to your sentence), that sentence shows
   „prüfen“, not a fix, because it's adding content, not fixing German. *Recommend: keep.*
4. **Which tutor checks.** The story's own tutor if it's downloaded (no model swap from the
   reader), otherwise the Schreiben room's pick. Apple Intelligence is never used, as in Aufsatz.
   With no tutor at all you get „Ohne Prüfung weiter · Key points only“. *Recommend: keep.*
5. **Coach.** On Fertig, one-word fixes (sein → seinen) go to the coach when Settings ▸ Stories ▸
   „Share story words with the coach“ is on (default on), with no extra tap, like the story quiz's
   written answers. Aufsatz asks first (its Share button). *Recommend: keep it automatic; the footer
   says it will happen. Or add a toggle on the result?*
6. **Nothing is saved with the story.** Fertig credits the day (the words as Schreiben counts them,
   plus the time on the screen, at most 30 minutes) and the coach's slips; the retelling, the check
   and your ticks are gone afterwards. Keeping them would mean a new synced field. The unfinished
   draft is kept on this device until Fertig. *Recommend: keep for v1; or show a "last retold" date
   on the story row?*
7. **Score.** No number is shown, only „3 von 4 Sätzen sauber · 1 prüfen“ and the key points
   „2½ of 4“. *Recommend: keep (no grade); or show the Aufsatz points too?*
8. **„kurz zeigen“.** Hold to see the whole text; it hides when you let go. How often you peeked is
   counted but not shown anywhere. *Recommend: keep; show "2× gezeigt" on the result if you want it.*
9. **Pencil.** On the iPad, „Stift“ opens a ruled page; „Lesen · Read my handwriting“ reads it the
   way the Schreiben page does and you confirm line by line before it becomes your text. Writing
   with the Pencil straight into the text field (Scribble) also works. *Needs your iPad: does the
   page size (two thirds of a page) suit five sentences in your hand?*
10. **Where it's offered.** The last row of every story screen (both Lesen and Hören), and a „Weiter:
    Nacherzählen“ button in Hören after Fertig. Not on the quiz's results screen (that screen is
    shared with Android). *Recommend: keep; add it to the quiz results later if you miss it.*

FYI, not questions:

- The Android app compiles the Worum geht's? cards (`StoryGistFlow.swift`); the key-point picker
  moved into its own view there (`KeyPointTicks`). The iOS build and tests pass; the Android build
  of that file wasn't run on this branch.
- Untested here (simulator): the real tutor check, the microphone, the Pencil and holding to peek by
  finger. The screens were checked with canned results (`-stories.debugRetell …`).
