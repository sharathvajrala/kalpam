# Sai Ashtottaram: one 108-name cycle (founder decision, 1 Dec 2026)

## Source
`assets/audio/sai-telugu-songs.mp3` (Swansea Creations, CC-BY, 3840.37 s, 64 kbps mono), the Sai
Ashtottara Namavali loop that was mislabelled "Telugu devotional songs".

## Finding the cycle
1. **The track is one recording looped.** Spectral autocorrelation peaks at 767.1 s; a waveform
   envelope cross-correlation pins the repeats at 767.08, 1534.16, 2301.24 and 3068.32 s
   (correlation 0.98 each). So 5 identical cycles of 767.08 s plus a partial sixth.
2. **Where name 1 and name 108 are** (faster-whisper large-v3, Hindi model, word timings; workflow
   `.github/workflows/sai-cycle.yml`, runs 46722450172 on the source and 46725101859 on the cut):
   - 0.00 s: "Om Sri Sainathaya namah" (name 1), 8.16 s "Om Sri Lakshminarayanaya namah" (name 2), …
   - ~751 s: "Om Sri Samartha Sadguru Sainathaya namah" (name 108), then the closing
     "Sri Sachchidananda Sadguru Sainath Maharaj (ki jai)" to 767.08 s.
   - 768.38 s in the source: "Om Sri Sainathaya namah" again, the next cycle (its "Om" onset is at 767.35 s,
     the quiet gap is 767.10 to 767.30 s).
   - Every name read in between is in the published Ashtottara order (e.g. Bhaktahrudalayaya 39 s,
     Kalatitaya ~67 s, Mrutyunjayaya 91.6 s, Siddheshwaraya 598 s, Dakshinamurtaye 678 s).

## The cut
| | |
|---|---|
| Start in source | **0.00 s** (name 1) |
| End in source | **767.25 s** (in the gap after the closing, before the next cycle's first "Om" at 767.35 s; 100 ms fade-out) |
| Duration | **767.29 s (12:47)** |
| File | `assets/audio/sai-ashtottaram.mp3`, 64 kbps mono, 6,138,610 bytes, sha256 prefix c70c2636cd306d11 |
| Manifest | `audio.cc.sai_ashtottaram` (same artist, licence and source page; `derived_from` records the cut) |

## Wiring (founder, 1 Dec 2026, 22:15 UTC: every surface)
The pack's `audio.sung` is the cycle, one file on every surface (no copies, no variants):

```diff
 "audio": {
-  "sung": "placeholder://audio/stotra/sai_baba_ashtottaram/sung",
-  "grantham": "manifest://audio.cc.sai_ashtottaram",
+  "sung": "manifest://audio.cc.sai_ashtottaram",
```
Manifest: `audio.cc.sai_ashtottaram` → `assets/audio/sai-ashtottaram.mp3` (usage: every surface).

| Surface | Plays | Text shown |
|---|---|---|
| Grantham → Sai Baba Ashtottaram | the cycle, one tap | 16 names with measured timings (10–12 estimated); after name 16 (111.98 s) no line lit + "remaining names are being chanted; their text is coming" |
| My God → Chanting (Sai) | the cycle (same chant player, same treatment) | as Grantham. Test proof: `KALPAM_PROOF my-god chanting plays assets/audio/sai-ashtottaram.mp3 (Sai Baba Ashtottaram)` |
| Thursday ritual Archana | the cycle as the queue's `archana-16` segment, then Guru Stotram, Sai Saranam | the 16 names, one flower per name at the devotee's pace (no timed highlight) |
| Sanctum 5-minute Archana | the cycle as the Archana voice; the step ends when it ends (about 13 min) | the 16 names, flower-paced |
| Bhajans tab (Sai) | the cycle, title + god only | no text |

## Bundle size (assets/ as committed)
| | assets/ | assets/audio/ |
|---|---|---|
| Before (5b3fcb5) | 119,058,248 B | 113,174,644 B (incl. sai-telugu-songs.mp3 30,723,178 B) |
| After (this commit) | 94,474,558 B | 88,590,602 B (sai-ashtottaram.mp3 6,138,610 B) |
| Change | **−24,583,690 B (−23.4 MiB)** | the full track is gone |

## Proof in tests
`test/app/day_song_test.dart`: "Grantham Sai Ashtottaram plays its one 108-name cycle…" (KALPAM_PROOF line:
`grantham sai_baba_ashtottaram plays assets/audio/sai-ashtottaram.mp3`) and "the full 64-min Sai track is
gone from the manifest and the bundle".

## Archana labels vs real runtime (founder, 1 Dec 2026, 23:54 UTC)
The sanctum's first pooja choice was "5-minute Archana" for every god. Sai's now reads
**"Sai Baba Archana — with full Ashtottaram"** (Telugu "సాయిబాబా అర్చన — సంపూర్ణ అష్టోత్తరంతో"), no time promise.
The rule is general: any god whose Archana plays its full namavali recording (no short recording) drops the
"5-minute" label.

Measured runtime of each god's first choice (sum of its recordings' real lengths from the MP3 headers, plus the
5 s name pause, against each step's Watch Mode timeline; Hands-on adds the devotee's own tap time to the voice total):

| God | Label | Voice total | Watch Mode | Verdict |
|---|---|---|---|---|
| Ayyappa | 5-minute Archana | 4:42 | **5:08** | over by 8 s in Watch Mode |
| Durga | 5-minute Archana | 2:02 | 4:09 | ok |
| Ganapathy | 5-minute Archana | 2:10 | 4:17 | ok |
| Hanuman | 5-minute Archana | 2:04 | 4:11 | ok |
| Lakshmi | 5-minute Archana | 2:07 | 4:14 | ok |
| Sai Baba | Sai Baba Archana — with full Ashtottaram | 14:51 | 16:18 | renamed |
| Shiva | 5-minute Archana | 2:10 | 4:17 | ok |
| Subrahmanya | 5-minute Archana | 2:05 | 4:12 | ok |
| Surya | 5-minute Archana | 2:05 | 4:02 | ok |
| Venkateswara | 5-minute Archana | 2:14 | 4:21 | ok |
