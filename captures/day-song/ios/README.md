# Day-song proof, iOS Simulator (CI run 3, 28 Nov 2026)

## What this proves

- `d01` → `d02`: the Monday morning ritual finishes the Archana (16 names) and goes
  straight into the day song, the **Lingashtakam recording**, with no tap in between.
  `app-log.txt`: `after archana: లింగాష్టకం … playing | 1s/198s | bed 0% bedActive=false`,
  then `26s/198s` twenty-five seconds later (the recording's position advancing).
- `d03`: the chant player playing the **Hanuman Chalisa** recording (`7s/377s`).
- `d04`: the chant player playing the **Vishnu Sahasranamam** recording (`8s/3376s`), with the
  Tangirala Lakshmi Murty / Shubhakrith rendition chips.
- `d05`, `d06`: Settings → About → Audio credits showing SOURCES.md, including the 11 CC-BY
  YouTube attributions.
- `app-log.txt`: all 22 manifest recordings bundled in the build.

## What this does NOT prove, plainly

The screen + sound clip is **not** proof and was removed from this folder:

- `simctl recordVideo` captured only the home screen (62 frames in total; none show the app).
- The BlackHole recording held 76 s (the time the app had audio open). Only about 10 s had
  sound, and by its timing that was the Vishnu Sahasranamam. The Archana voice, the
  Lingashtakam and the Hanuman Chalisa came through as digital silence on this CI simulator.
  The earlier background-audio run showed the same partial capture (25 of 131 s).

So audible playback of the Archana → Lingashtakam hand-off has not been recorded yet.
The Android emulator's sound cannot be recorded on CI at all.
Next check: the TestFlight build on a real iPhone.
