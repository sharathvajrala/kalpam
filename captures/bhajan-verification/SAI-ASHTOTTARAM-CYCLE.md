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

## Wiring
- Grantham → Sai Baba Ashtottaram (`stotras/sai_baba_ashtottaram.json`, `audio.grantham`) plays it,
  one tap, with a play control instead of the "voice coming" chip.
- Grantham-only: the Thursday ritual Archana, the sanctum 5-min Archana, My God → Chanting and the
  Bhajans tab do not use it (they read `audio.sung`, still a placeholder).
- The 16 names on screen carry measured timings (names 10–12 estimated); after name 16 (111.98 s) no line
  is lit and the screen says the remaining names are being chanted and their text is coming.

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
