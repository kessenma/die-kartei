# Verstanden? · questions for Kyle

Feature 3 of `docs/ON_DEVICE_AI.md`, built on branch `ai-verstanden` (iOS). Answer like
`1 keep, 2 …`; where you say nothing, the current behaviour stays. Each question says what you'll
see now and what I assumed.

1. **Where the switch lives.** Now: „Verstanden? · Read it aloud“ under Diktat's setup (below
   Strenge Rechtschreibung), in the drill's options sheet (slider button), and in Settings ▸ Voice
   ▸ „Hören ▸ Diktat“ (the app has no Hören settings screen; Voice is where speaking lives). Off by
   default, as you decided. Keep Settings ▸ Voice, or move it?

2. **Sentences only.** Now: the step shows after a sentence in a normal Diktat round (bank or
   course sentences). Not in Diktat ▸ Wörter (single words: a recognizer is poor at one word with
   no sentence around it), not in Diktat als Tabelle (iPad, words, Pencil-first), not in the
   Hör-Check (a test, kept as it is). Keep, or also offer it for Wörter?

3. **The buttons before reading.** The wireframe shows „Überspringen | Weiter“ under the mic. Now:
   „Überspringen · Skip“ and „Aufnehmen · Record“ (which turns into „Stopp · Stop“ while
   recording); after the result: „Nochmal · Again“ (records again at once) and „Weiter · Next“.
   I didn't want a Weiter that does the same as Überspringen. Keep?

4. **Which reading is kept.** Now: the last reading of a sentence (when you press Weiter) is what
   the stats count, plus how many times you read it. Recommended: keep (Nochmal is practice, the
   last try is the one you chose to move on with). Or: count the first reading, like Diktat's
   first try?

5. **The stats.** Now: the finish screen gets a tile „Laut gelesen · Read aloud · N% of words
   understood“ (only after a round with readings), and Hören ▸ Statistik ▸ Diktat a line „Laut
   gelesen · Read aloud: N · X% understood“. Stored on the Diktat item as a small blob field
   (`readAloud`: words, understood, tries), so no sync schema change and older apps ignore it.
   A percentage is still a number: keep it, or show only „N sentences read“?

6. **Nothing of the recording is kept.** Now: the recording is one temp file, overwritten by the
   next reading and never synced; the recognized text isn't stored either (only the counts).
   Keep? (Storing the text would let a later Lautpaare suggestion use it.)

7. **„Beide“ order.** Now: your recording first, then the voice (a short pause between). Or voice
   first, then you?

8. **The Mac.** Now: hidden on the Mac (`DiktatDevice.readAloudAvailable` is iOS only): the Mac's
   microphone path wasn't tried. Turn it on there once you've tried it on the phone?

9. **The heard line.** Now: „Heard: „…zu meiner **Grußmutter** nach **Wirzburg**“ (two words of
   context, the words it didn't line up in bold) and, for a word it left out, „Nothing heard for
   „X““. The wireframe's „— the ü and the long o“ (which sound went missing) isn't built: it needs
   the Lautpaare contrasts (idea 4) to name a sound safely. Later, with Lautpaare?

10. **Microphone purpose text.** iOS shows the app's microphone and speech-recognition purpose
    strings in the permission prompt. They still say „…speak German out loud in AI voice
    conversations“ / „…so the AI can reply and correct you“. I didn't touch the project file
    (other builds are editing it). Suggested wording: „Die Kartei uses the microphone when you
    speak German: in conversations and when you read a Diktat sentence aloud.“ and „Speech
    recognition turns your spoken German into text, on this device where it can.“ OK to change?

11. **Numbers and compounds.** The check counts 50 ↔ fünfzig, 1980 ↔ neunzehnhundertachtzig,
    3. ↔ dritten, Wochen Ende ↔ Wochenende, zuhause ↔ zu Hause, Fussball ↔ Fußball, Email ↔ E-Mail as
    understood. Umlauts are not folded: „schon“ for „schön“ is „nicht verstanden“ (that's the
    point of reading aloud). Clock times written as „8:30“ for „halb neun“ are not matched yet.
    Keep the umlaut rule?

12. **The probe (Settings ▸ Developer ▸ Vorlese-Probe).** 30 bank sentences + 10 planted slips
    (4 endings, 3 articles, 3 verb forms; authored on bank sentences, one word each), a slip after
    every three ordinary sentences, the slipped word in orange. It reports: correctly read words
    missed (on the 30), slips repaired / caught / other, per kind. About 10 minutes. Run it in a
    quiet room once, and once with your normal pace; send the shared text. The numbers decide
    whether the step stays „Verstanden?“ or should say less.
