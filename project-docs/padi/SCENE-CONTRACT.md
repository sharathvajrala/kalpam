# Padi Pooja scene contract (Unity side)

Status: scene built on `puppy/build28`; founder phone review is the last gate.
This file is what the Flutter wiring binds to. Flutter owns audio, timing and
the step sequence; the scene renders what it is told and reports taps.

> Pending: the governing docs (PADI-POOJA-REQUIREMENTS-2026-12-03.md,
> PADI-SPOKEN-RENDER-LIST.md, BUILD28-REPORT.md Phase 4) were not in the repo
> when this was written. The exact `audio.gs.ayyappa.padi.*` clip ids below
> are a binding table to fill from the render list; anchor and phase names
> are final unless the requirements doc says otherwise.

## Load

```json
{"type":"loadSanctum","sceneId":"padi_pooja","deityId":"ayyappa"}
{"type":"setInsets","top":0.04,"bottom":<panel share, ≤0.55>}
{"type":"padiMode","mode":"handsOn"}            // or "darshan"
```

- `sceneId` `padi_pooja` always builds at Ayyappa's own sannidhanam: the
  Ayyappa plate set (walls, curtains, idol, front floor) is loaded from
  `Resources/Plates/ayyappa/` (referenced, not copied).
- Mode is **not** locked (the vratam Darshan-only rule does not apply).
  `padiMode` can be sent at any time; it clears a pending tap.
- `setInsets` works as in the sannidhanam (bottom capped at 0.55). Both
  framings fit their content into the band between the insets.

Unity answers `{"type":"padiReady","value":18}` after building.

## Phases (anchors for clip binding)

Sent as `{"type":"padiPhase","phase":<name>,"step":<n>}` (`step` only for
`step`). Each phase sets the camera framing (full staircase for every
non-step phase; gentle focus for `step`).

The phase order is the **Atlanta Ayyappa Temple Home Padi Pooja
Booklet's programme** (founder decision, 8 Dec 2026; study:
files/PADI-VIDHANAM-STUDY.md §2.1 + §6 app mapping):

| Order | Phase anchor | What plays / happens |
|---|---|---|
| 1 | `opening` | opening instruction |
| 2 | `sankalpam` | Ganapati instruction + dhyanam, Sankalpam 05a → prompt → 5 s name pause → Padi 05b, avahanam instruction + interim avahanam (step_09 reuse) |
| 3–20 | `step` + `step: 1..18` | per step: salutation → fuller meaning → step-action instruction → (Hands-on) the devotee's tap → completion (lamp + flowers) |
| 21 | `abhishekam` | G-2 instruction narration; Hands-on offering wait, then the `pour` cue (panchamrutam) and the template snanam run (steps 10–18). The scene un-hides the kindi for this phase |
| 22 | `archana` | Hands-on offering wait, then the `flowers` cue and the main pooja: alankaram (19, 20), anga pooja (21), moola mantram (22), pushpam archana (24), the 16 names + archana closing, dhoopam (25), deepam (26) |
| 23 | `naivedyam` | G-3 instruction narration; Hands-on offering wait, then the `offerTray` cue and steps 27–28. The scene un-hides the tray for this phase |
| 24 | `bhajans` | ghosha instruction, sharana ghosha (step_34), the Saranam 108 song version |
| 25 | `song` | Padi paatu — the Telugu Metla Paata recording, whole, skippable |
| 26 | `closing` | Harivarasanam → aarathi instruction → **the aarathi cues (below)** → neerajanam → prasadam/closing narration |

Booklet phases with no verified material — Ganapathi Homam, Subramanya
Pooja, the Bhoothanatha opening sloka (G-7), the morning
Sabarigireesashtakam (G-8) — are named sourcing gaps in the batch
manifest; they are not silently dropped and nothing was composed to
fill them.

## Steps (1–18) and scene anchor names

Step 1 is at the bottom, step 18 at the top, just below the sannidhanam's
floor. Every step has one deepam at the middle of its tread.

| Step | Meaning group | Scene object / anchor |
|---|---|---|
| 1–5 | Panchendriyas | `padi_step_01_panchendriya_1` … `padi_step_05_panchendriya_5` |
| 6–13 | Ashtaragas | `padi_step_06_ashtaraga_1` … `padi_step_13_ashtaraga_8` |
| 14–16 | Trigunas | `padi_step_14_triguna_1` … `padi_step_16_triguna_3` |
| 17 | Vidya | `padi_step_17_vidya` |
| 18 | Avidya | `padi_step_18_avidya` |

Lamps: `padi_lamp_01` … `padi_lamp_18`. Individual names within a group
(which sense, which raga, which guna) are deliberately not baked into the
scene; the on-screen text comes from Flutter and the requirements doc.

## Per-step flow

Hands-on (primary):
1. Flutter: `padiPhase step n` → camera focuses, step n glows (tap target).
2. Flutter plays the step's clips in order: salutation, fuller meaning,
   step-action instruction. **The step glows for its whole turn, and a
   tap on the active step counts whenever it lands** — during the clips
   or during the tap wait that follows them (scene-completion batch,
   Item 0; the shipped latch that refused every tap after the first,
   combined with the flow dropping taps sent before its wait, hard-stuck
   the founder's phone at step 1):
   - Unity: a tap on the ACTIVE step in phase `step` (Hands-on) sends
     `{"type":"padiStepTapped","value":n}` — and RE-SENDS it on every
     further tap of the active step while awaiting completion. Taps on
     anything else (other steps, guardians, idol), in any other phase,
     or in Darshan are inert (logged, nothing sent).
   - Flutter: a `padiStepTapped` for the current step during its clips
     is buffered and consumed the moment the tap wait begins; during
     the wait it completes the wait at once. Duplicates are harmless.
   - Taps arrive either as Unity's own touch or as
     `{"type":"effect","effect":"tap:x,y"}` (viewport fractions, top-left
     origin).
   - The panel's step lamps are a full second tap path (same handler):
     the current step's lamp is live for the whole step phase, and its
     tap drives the same `padiCompleteStep` → scene state, so Hands-on
     can never be hard-stuck even if scene hit-testing degrades.
3. On completion Flutter sends `{"type":"padiCompleteStep","step":n}` →
   lamp n lights (and stays lit) **and the step receives its flower
   offering** (Item B): a petal scatter drops onto the tread and rests
   there (a restored step shows its petals already resting). Unity
   sends `{"type":"padiStepLit","value":n}`; step n+1 becomes active
   and the focus moves to it. Flutter then sends `padiPhase step n+1`
   (either order is fine).
4. After step 18 is lit Unity also sends `{"type":"padiComplete","value":18}`.

Darshan: identical messages, but Flutter auto-advances: `padiPhase step n`,
play the clips, `padiCompleteStep n`, next. No tap is needed or accepted.

## Closing aarathi

The aarathi plate starts hidden in the Padi scene (with the other
sanctum props). At the aarathi moment of the closing phase Flutter
sends the everyday flow's cue pair, in this order:

```json
{"type":"cue","cue":"bell"}
{"type":"cue","cue":"aartiCircle"}
```

One bell at the round's start (the standing aarathi rule), then the
plate comes out, lit, and circles once before Swamy (3.2 s), resting
visible for the rest of the closing (Item C).

## Other messages

| Message | Effect |
|---|---|
| `{"type":"padiRestore","lit":k}` | Resume: lamps 1..k lit at once, step k+1 active |
| `{"type":"padiReset"}` | All lamps out, step 1 active, phase `opening`, full framing |
| `{"type":"stopAll"}` | As in the sannidhanam; lit lamps stay lit |

## Safe area

Both framings compute an off-centre frustum each frame so that their content
sits inside the band between `top` and `1 - bottom`:

- full: every step, every lamp, both guardians, the idol from base to crown;
- step focus on n: steps 1 … n+2 and their lamps (so every lit lamp).

Steps above n+2 may run off the top during a focus; nothing the framing
promises can sit under the bottom panel at any inset up to the 0.55 cap.

## Assets and size

| New texture | Source PNG | Est. shipped (ASTC 8×8, 2 bpp) |
|---|---|---|
| `Plates/padi/guardian_karuppu.png` (1024×2048, painted plate) | 3,626,876 B | ≈ 512 KB |
| `Plates/padi/guardian_valiya_kadutha.png` (1024×2048, painted plate) | 3,815,135 B | ≈ 512 KB |
| Steps, lamps, walls, per-step petals | none (procedural geometry, KalpamBaked shader) | 0 |
| **Total added** | **7,442,011 B** | **≈ 1 MB** (budget 5 MB) |

Both `.meta` files are committed with the iPhone and Android ASTC 8×8
overrides (same pattern as `Plates/ayyappa/*.png.meta`), and the files sit
under `Resources/Plates/` so `KalpamTextureImport` applies. A founder plate
replaces a PNG in place; keep its `.meta`. At the 2048 cap a 1:2 plate
ships as 1024×2048, ≈ 512 KB each at ASTC 8×8 (both ≈ 1 MB, still in budget).

The painted guardian plates landed in the scene-completion batch
(8 Dec 2026, Item A): Karuppu Swami (right — dark guardian, raised
arival, horse carved on his plinth) and Valiya Kadutha Swami (left —
tall crown, guardian staff, the golden steps behind him), painted in
the sannidhanam reference style (deep maroon + gold, ivory carved
pillars, warm lamplight, no text). Founder-review copies:
`files/sannidhanam-reference/plate-guardian-karuppu.webp` and
`plate-guardian-valiya-kadutha.webp`. The per-step petal scatters are
procedural (merged quad meshes on the baked material) — no textures.

## Review captures

`unity-export.yml` with `targets=["linux-demo"]`, `padi=true` runs
`PadiDemo` (desktop player, software GL) at 750×1334 (bottom inset 0.55) and
1170×2532 (bottom inset 0.43), drawing the app's panel zones, and publishes
to the `captures` branch under `captures/padi-<run>-<sha>/`.
