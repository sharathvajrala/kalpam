# Bhajan Verification — Nov 30, 2026 (Puppy)

Founder's charge (Nov 30, 19:55 MST): "everything is broken in bhajan…
check and verify the song goes with the script… there are kids and
other people who will learn by listening and reading those bhajans."

## Method — and its limits, stated plainly

Every track in the library was transcribed from the actual recording
(speech recognition with word timings, three language models), and the
transcripts were compared against the text the app carries or would
carry. Where recognition locks on, identity and verse order are
proven. Where a track defeats the recognizer (slow sustained singing,
dense chorus), I say so and do NOT guess — those items carry a scoped
human listening check instead of a fake verdict. A text in this report
is called VERIFIED only when it was checked against its own recording.

## The headline

The founder is right about the state of Bhajans: **today the app shows
a following script for ZERO of the 7 bhajan tracks** — every pack says
`lyricsVerified: false` ("Recording only: lyrics to follow after
verification"), and the pack `lyrics[]` data is dead (nothing renders
it). The one song that does show text anywhere, Harivarasanam, shows
two different texts in two places (9-verse verified text in Bhajans,
a 5-line sample in the Grantham). But the recordings themselves are
mostly GOOD — the failures are labelling, missing scripts, and one
wrong song entirely:

| # | Track | What the recording actually is | Verdict |
|---|-------|-------------------------------|---------|
| 1 | Guru Stotram | The complete traditional Guru Stotram, Sanskrit, all 14 verses in order | ✅ Identity TRUE. Script + cues SUPPLIED (fix pack language: Sanskrit, not Telugu) |
| 2 | Sai Baba Chalisa | The published Telugu Sai Chalisa, all 14 verses + refrain + closing | ✅ Identity TRUE. Full script + cues SUPPLIED |
| 3 | Sai Saranam | A modern Telugu Sai bhajan built on "Saranam Sai" | ✅ Identity TRUE. Script = as-sung draft (Appendix A) — proof-listen before it ships as teaching text |
| 4 | Lakshmi Aarti | A Hindi bhajan-style Lakshmi aarti ("Lakshmi Maiya utare teri aarti") — NOT the classic "Om Jai Lakshmi Mata", NOT Telugu | ⚠️ Real aarti, wrong label (pack says Telugu). Verses reconstructed (Appendix B); refrain tail needs one 10-second human listen |
| 5 | Subrahmanya Ahvanam | A nama-japa chant: "Subrahmanyam" repeated in 3 sung blocks | ✅ Title roughly honest. Script is the single name; present as a chant, not a song with lyrics |
| 6 | Shiva Panchakshari | Exactly ONE "Om Namah Shivaya" (5.1 s) | ⚠️ Truthful but trivial — it is a mantra clip, not a bhajan. Move out of Bhajans |
| 7 | Sai Telugu Songs (64 min) | A Sai **Ashtottara Namavali** (108-names) chanting loop, start to finish | ❌ MISLABELLED — not songs. Pull from Bhajans (re-home option in fix list) |
| 8 | Harivarasanam (Grantham/Ayyappa) | Sailaja's rendition; text = the traditional 8-verse ashtakam | ✅ Text is the verified traditional text. ⚠️ Rendition mechanics (verse repeats, closing count, timings) NOT machine-verifiable — 3 recognition models collapse on this slow track. 3-question listening check below; NO cues shipped rather than fake ones |

## Evidence per song

**1. Guru Stotram (294.6 s, Swami Atmananda, CC0).** Recognition
returned the stotram verse by verse, in order, complete:
Akhandamandalakaram, Ajnana-timirandhasya, Gurur Brahma (2 segments),
Sthavaram jangamam, Chinmayam, Sarva-shruti-shiroratna,
Chaitanyam shashvatam, Jnana-shakti, Aneka-janma, Shoshanam
bhava-sindhoscha, Na guror adhikam, Mannathah Shri Jagannathah,
Gururadir anadishcha, and the closing Tvameva mata (262–291 s).
29 segments ≈ one per half-verse = strong cue anchors. The supplied
text (28 lines) + cues are in `content/lyrics/guru_stotram.md`,
`guru_stotram-te.md`, `guru_stotram.cues.json`.

**2. Sai Baba Chalisa (835.1 s, my Devotional Life, CC-BY).** The
full-track recognizer failed on the dense chorus, but targeted passes
read clean islands, and every island matches the published Telugu Sai
Chalisa (Vaidika Vignanam text, corroborated by Bhakti Nidhi /
Bhakthi TV / Hariome) in order: verse 4 (Baija's seva, Tatya) at
~188 s; refrain at ~216 s; verse 5 (nee dvaramu lo nilichithini,
abhayamunichchi) at ~242 s; verse 6 lines 3–4 (Agnihotri-Shastri
leela, Shyama, snake venom) at ~310–326 s; verse 7 (Bhimaji's
kshaya, Udi vaidyam, Kakaji's Vitthala darshanam, Damu's santanam)
at ~360 s; verse 14 (vandanamayya paramesha… maa manase nee
mandiramu) at ~720 s; closing "Akhilanda koti brahmanda nayaka,
rajadhiraja yogiraja parabrahma" at ~788 s. Verse cycle measures a
steady ~54 s. Full text (87 lines in sung order, refrain at each
occurrence) + cues in `content/lyrics/sai_baba_chalisa.md`,
`sai_baba_chalisa-te.md`, `sai_baba_chalisa.cues.json` (anchored
blocks marked; cycle-interpolated blocks marked estimated).

**3. Sai Saranam (280.8 s, Jignaasa, CC-BY).** The Telugu recognizer
failed outright; the Hindi model reads it. It is a composed Telugu
Sai bhajan: an opening section (~72–141 s), verses at ~141–190 s
("nishabda prardhanalo naa swaram, javabai vinipinchina nive Sai;
shunyamlo padipoina jeevitham purnam chesina nive Sai…"), an
"Om Sai, Shri Sai, Jaya Jaya Sai" passage, then a long closing built
on "Sai Saranam / Saranam Sai" with "naa hrudayamlo nive deepam".
Identity TRUE. Because it is a modern composition, no published text
exists — the only honest script is as-sung. Appendix A is my as-sung
draft from the recognition, with uncertain words flagged; it must be
proof-listened before it becomes a teaching text.

**4. Lakshmi Aarti (300.8 s, Shri Hari Om Sharan).** Recognition
(Hindi) is unambiguous about the content: refrain "Lakshmi Maiya
utare teri aarti", verses "sab ki naiya dukhon se tu hi taarti",
"annadan dene wali tu hi, tu hi jag ko paale", "teri bhakti jaagi
dil mein, nishdin karte vandan", "prem ka deep jala ke Maiya, aarti
teri utaare", "haath jod hum vinati karte, charanan sheesh
jhukaaye". This is a genuine Lakshmi aarti — in **Hindi**. The pack
labels it Telugu, and anyone expecting the classic "Om Jai Lakshmi
Mata" gets a different song. Verses reconstructed in Appendix B;
one refrain tail phrase defeats the recognizer identically every
time — a human listen at 0:26–0:35 settles it.

**5. Subrahmanya Ahvanam (97.1 s).** Recognition hears the name
"Subrahmanyam" repeated in three sung blocks (0–28 s, 43–58 s,
76–97 s) with instrumental gaps. A nama-japa invocation chant. The
honest script is the one name; labelling it as a song with lyrics
would be the only dishonesty available here.

**6. Shiva Panchakshari (5.1 s).** One single "Om Namah Shivaya",
0–5 s, then it ends. As a Bhajans entry it promises a song and
delivers a breath. It belongs with the moola mantram, not Bhajans.

**7. Sai Telugu Songs (3,840.3 s).** Sampled at 0/600/1200/1800/
2400/3000/3600 s: every intelligible window is Sai Ashtottara
Namavali chanting ("Om Shri Sainathaya Namaha, Om Shri Lakshmi
Narayanaya Namaha, …"). Sixty-four minutes of 108-names japa sold
as "Telugu devotional songs". This is the one outright wrong item
in the library.

**8. Harivarasanam (305.9 s, Sailaja Dhoolipala).** The founder's
specific worry — "even Harivarasanam does not have the full script" —
splits in two. The TEXT file I supplied earlier is the complete
traditional 8-verse ashtakam plus closing, and that stands. What I
could not do is verify this rendition's mechanics: three recognition
models (Telugu, Hindi, Malayalam) all collapse into vowel loops on
this slow, veena-heavy track, and the continuous music bed defeats
silence analysis too (vocals appear to begin after a ~20 s
instrumental opening). So: verse repeats, the exact closing
"Saranam Ayyappa" count, and line timings for THIS recording remain
unverified, and I am shipping NO cues file for it rather than
invented timings. The Grantham's separate 5-line sample (audit item
N8) must still be replaced by the full text. Listening check for
Sharath or Laasya, one play-through: (1) all 8 verses sung, in
order? (2) any verse repeated? (3) how many times is "Saranam
Ayyappa Swami Saranam Ayyappa" sung at the end? With those three
answers I produce the exact as-sung script + cues in one pass.

## Fix list (for the builder — also in the paste below)

1. **Ingest the two supplied packages** — `guru_stotram` and
   `sai_baba_chalisa` (`.md`, `-te.md`, `.cues.json` in
   `content/lyrics/`): build the packs from them, set
   `lyricsVerified: true`, and fix the Guru Stotram pack language
   to Sanskrit (`sa`).
2. **Lakshmi Aarti:** fix pack language to Hindi (`hi`); keep the
   title "Lakshmi Aarti" (it is one) — do NOT retitle it "Om Jai
   Lakshmi Mata". Script ships only after the Appendix B draft is
   proof-listened (refrain tail at 0:26–0:35 is the one blocker).
3. **Sai Saranam:** no script until the Appendix A draft is
   proof-listened and signed off; until then it plays text-free,
   which is honest. (Same rule as decision D-A: no fake text.)
4. **Pull `sai_telugu_songs` from Bhajans.** Option, founder's
   call: extract ONE 108-name cycle and use it as the Grantham Sai
   Ashtottaram audio, which is currently a silent placeholder —
   that turns a wrong item into the fix for a known gap.
5. **Remove `shiva_panchakshari` from Bhajans** (single mantra
   clip; the moola mantram already covers it).
6. **Subrahmanya Ahvanam:** keep, presented as a chant — script =
   "Subrahmanyam" with the three sung blocks (0–28, 43–58, 76–97 s);
   no fake multi-line lyrics.
7. **Harivarasanam:** replace the Grantham 5-line sample with the
   full verified text (one song, one text — audit item N8); no
   highlight timings until the listening check lands.
8. Every pack that still has no verified script keeps
   `lyricsVerified: false` and shows no following text — never
   resurrect the dead pack `lyrics[]` data.

## The one paste for Claude (bhajans)

Read audits/BHAJAN-VERIFICATION-2026-11-30.md in this repo end to
end, then execute its fix list exactly: (1) ingest the supplied
guru_stotram and sai_baba_chalisa packages from content/lyrics/
(text, Telugu script, cues) and set lyricsVerified true for both,
with the Guru Stotram pack language corrected to Sanskrit; (2) set
the Lakshmi Aarti pack language to Hindi, title unchanged, no
script yet; (3) remove sai_telugu_songs and shiva_panchakshari
from Bhajans; (4) present subrahmanya_ahvanam as a chant with the
single-name script and its three sung blocks; (5) replace the
Grantham Harivarasanam 5-line sample with the full verified text,
no timings. Do not invent or resurrect any other lyrics. Return
proof per item: the rebuilt pack JSON for both ingested songs
showing lyricsVerified true and the cue count matching the line
count, and the Bhajans index showing the two removals.

## Appendix A — Sai Saranam, as-sung draft (PROOF-LISTEN BEFORE USE)

Reconstructed from recognition of the recording, Nov 30, 2026.
[?] marks words the recognizer could not settle. This draft must
not ship as a teaching text until a Telugu speaker proof-listens
and corrects it.

- 0–~71 s: instrumental / vocalise opening, no words.
- ~72–141 s: opening section built on a repeated line ending
  "…marina[?] nive Sai" (best reading: "ఆశగా మారినా నీవే సాయి"[?]);
  the clearer sample pass also hears verse lines about the wounded
  heart ("gaayam migilina hrudayamlo… nilichinaave Sai") and
  "prapancham vadilesina velalo daggaraga unnaave Sai" — wording
  NOT settled.
- ~141 s: nishabda prardhanalo naa swaram
- ~147 s: javabai vinipinchina nive Sai
- ~153 s: shunyamlo padipoina jeevitham
- ~157 s: purnam chesina nive Sai
- ~162 s: papam punyam daati unna daivam
- ~167 s: premaga nilichina nive Sai
- ~172 s: naa prathi swasalo naa[?] …
- ~178 s: naa … marina[?] nive Sai
- ~185–196 s: Om Sai, Shri Sai, Jaya Jaya Sai (×2)
- ~197 s: Sai Saranam
- ~199 s: naa jeevana aadhaaram[?]
- ~203–222 s: Saranam Sai (repeated); "Sai naa… naa
  shashvata-geetham[?]"
- ~223 s: naa hrudayamlo nive deepam
- ~230 s: nityam nive naa lokam[?]
- ~233–265 s: Saranam Sai (repeated)
- ~247–255 s: Om Sai, Shri Sai, Jaya Jaya Sai
- ~268 s: Sai Saranam / naa jeevana aadhaaram[?]
- ~273–281 s: Saranam Sai (repeated, to end)

## Appendix B — Lakshmi Aarti, as-sung reconstruction (PROOF-LISTEN BEFORE USE)

Hindi bhajan-style aarti, from recognition of the recording,
Nov 30, 2026. One phrase — the refrain tail — is marked [?] and is
the single blocker: settle it with one listen at 0:26–0:35.

- Refrain (~27 s, returns after each verse): "Lakshmi Maiya,
  utare teri aarti, [?]"
- Verse 1 (~35–80 s): sab ki naiya dukhon se tu hi taarti
- Verse 2 (~85–120 s): annadan dene wali tu hi, tu hi jag ko
  paale / daya se tere hum sab jeevein, sab ko tu hi sambhaale
- Verse 3 (~143–180 s): teri bhakti jaagi dil mein, nishdin karte
  vandan / tu hai shakti Parmeshwar ki, kaato sab ke bandhan
- Verse 4 (~192–220 s): prem ka deep jala ke Maiya, aarti teri
  utaare (sung repeatedly)
- Verse 5 (~243–300 s): sharad tihaari[?] aayi Maiya, mangal ki
  …[?] / haath jod hum vinati karte, charanan sheesh jhukaaye;
  closing refrain (a "Shakti Maiya" variant is heard near the end)
