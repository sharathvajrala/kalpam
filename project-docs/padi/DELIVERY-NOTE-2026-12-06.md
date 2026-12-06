# Padi Pooja scene: delivery note (6 Dec 2026)

Branch `puppy/build28` (draft PR #18). Not "ready": the founder's phone
review is the last gate.

## Gates

| Gate | State | Evidence |
|---|---|---|
| Built | Yes. Unity 6000.3.23f1 export (linux-demo) compiles and builds | Actions run 47598633357 (export job green) |
| Committed to the branch | Yes | 9dde549 scene, 072367d contract + capture fix, 5c92c17 look polish, this note |
| Captures produced | Yes, from the real scene in the Unity player at two phone sizes | `captures` branch: `captures/padi-47598633357-5c92c17/`; copy in project files `kalpam/captures/2026-12-06/padi/` |
| Phone review | Not done (founder) | Flutter wiring is Puppy's next step; then device captures |

## What the scene is

- Ayyappa's own sannidhanam, built from the existing Ayyappa plate set
  (`Resources/Plates/ayyappa/`, referenced, no texture copied).
- 18 panchaloha steps (procedural geometry) rising to the sannidhanam floor,
  stepped stone parapets, outer walls and pillars, the guardians' plinths.
- One brass deepam per step (middle of the tread). A lamp lights when its
  step completes and stays lit; all 18 + the idol are in frame at the end.
- Guardians: Karuppu Swami on the RIGHT, Valiya Kadutha Swami on the LEFT, as
  the devotee faces the steps (screen right / left). Labelled placeholder
  cards (founder decision 6 Dec: plates come from Sharath).
- Hands-on (primary) and Darshan, not locked. Contract:
  `project-docs/padi/SCENE-CONTRACT.md`.

## What I checked in the captures with my own eyes

Small = 750×1334 (iPhone SE class) with the bottom panel at the 0.55 cap;
standard = 1170×2532 with the same panel height in points (0.43). The panel
and top-chip zones are drawn shaded on every frame.

| Frame | Small | Standard |
|---|---|---|
| 01 entry, full staircase | all 18 steps, lamps, both guardians, idol base to crown above the panel line | same |
| 02 mid sequence: focus on step 10, lamps 1–9 lit | 9 lit lamps + glowing step 10 above the panel line | same |
| 03 complete, all 18 lit | 18 flames + idol fully visible, nothing in the panel zone | same |
| 04 Darshan, focus on step 4, lamps 1–3 lit | taps inert, focus follows | same |

Measured by the scene at each capture (viewport, bottom = 0): content y
range always starts above the panel line (small: 0.573–0.936 vs band
0.550–0.960; standard: 0.482–0.899 vs band 0.430–0.960). Guardians: Valiya
Kadutha on screen left, Karuppu on screen right in 01 and 03.

Tap rules (from the run's event log): taps during Sankalpam, on a guardian,
on a non-active step, a second tap while the salutation plays, and any tap
in Darshan were all inert; each active-step tap sent exactly one
`padiStepTapped`.

## Size (new textures)

| Texture | Source PNG | Est. ASTC 8×8 |
|---|---|---|
| guardian_karuppu.png 512×1024 | 30.0 KB | 128 KB |
| guardian_valiya_kadutha.png 512×1024 | 32.9 KB | 128 KB |
| steps / lamps / walls | 0 (geometry, existing shader) | 0 |
| **Total** | **62.9 KB** | **≈ 256 KB** (budget 5 MB) |

Both `.meta` files are committed with iPhone + Android ASTC 8×8 overrides,
copied from the Ayyappa plate pattern; the files sit under
`Resources/Plates/` so `KalpamTextureImport` also applies. I did not add a
tiled step texture: the existing shader's stone/metal shading reads fine and
costs nothing. With the founder's guardian plates at the 2048 cap (1024×2048)
the total would be about 1 MB.

## Flags (please read)

1. **Governing docs not available to me.** PADI-POOJA-REQUIREMENTS-2026-12-03,
   PADI-SPOKEN-RENDER-LIST and BUILD28-REPORT were not in the repo or project
   files. So: guardian sides, step meanings and lamp placement follow the
   brief and are NOT yet checked against the requirements doc; the 27 clip ids
   are not bound in the contract (the phase anchors are). If the doc differs,
   the doc wins and I change the scene.
2. **Guardian art** is a labelled placeholder until the founder's plates land.
3. **Focus framing scope.** The focus keeps steps 1 … active+2 and every lit
   lamp inside the band; steps above that can run off the top of the screen.
   My reading of "no step, lamp or idol base under the panel".
4. **Capture surface.** Desktop Unity player (software GL) at phone
   resolutions with the app's insets drawn, not the app on a phone or
   simulator: the Flutter wiring isn't in this brief.
5. Lamp position (middle of each tread) and steps/guardian look are my
   choices for review.
