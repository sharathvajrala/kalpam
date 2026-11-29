# Everyday flow audio proof (29 Nov 2026)

`KALPAM_QUEUE.txt` is what each weekday god's morning and evening ritual plays, step by step,
built from the real packs and the MP3s actually in `assets/` (test/app/everyday_audio_test.dart,
`KALPAM_PROOF_OUT=... flutter test test/app/everyday_audio_test.dart --plain-name Proof`).
The app logs the same line (`KALPAM_QUEUE ritual-steps:<god>:<slot>`) when a ritual opens.

- `=assets/...` the recording that plays at that step (each file once per ritual).
- `=silent` the text is shown with no audio (no Guruswamy or licensed recording yet; no device voice).
- Ayyappa's morning line is the one gapless Guruswamy queue; `mantram:...=silent-text` marks the
  moola mantram shown at the top of the Archana (not queued until its recording exists).

This is a unit-level proof (real packs, real file list, fake players), not a device capture.
