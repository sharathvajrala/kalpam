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
`step`). Each phase sets the camera framing.

| Order | Phase anchor | Framing | Clip to bind (from PADI-SPOKEN-RENDER-LIST.md) |
|---|---|---|---|
| 1 | `opening` | full staircase | opening instructions clip(s) |
| 2 | `sankalpam` | full staircase | Sankalpam clip(s) |
| 3–20 | `step` + `step: 1..18` | gentle focus on step n | step n salutation |
| 21 | `closing` | full staircase, all 18 lamps + idol | closing clip(s) |
| (22) | `song` | full staircase | **SONG slot: wired but hidden.** No song asset ships and no song UI is shown. Reserved anchor only. |

27 clips total per the render list (opening + Sankalpam + 18 salutations +
closing); the table above is where each id gets its anchor.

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
2. Devotee taps step n. Unity sends `{"type":"padiStepTapped","value":n}`.
   - Taps are accepted only in Hands-on, only in phase `step`, only on the
     active step, once. Everything else is inert (logged, nothing sent):
     other steps, guardians, idol, any tap during opening/Sankalpam/closing,
     a second tap while the salutation plays, any tap in Darshan.
   - Taps arrive either as Unity's own touch or as
     `{"type":"effect","effect":"tap:x,y"}` (viewport fractions, top-left
     origin). A duplicate from both paths is harmless (second is inert).
3. Flutter plays the step n salutation clip.
4. On clip end Flutter sends `{"type":"padiCompleteStep","step":n}` → lamp n
   lights (and stays lit), Unity sends `{"type":"padiStepLit","value":n}`,
   step n+1 becomes active and the focus moves to it. Flutter then sends
   `padiPhase step n+1` (either order is fine).
5. After step 18 is lit Unity also sends `{"type":"padiComplete","value":18}`.
   Flutter sends `padiPhase closing` → full framing with all 18 lamps + idol.

Darshan: identical messages, but Flutter auto-advances: `padiPhase step n`,
play salutation, `padiCompleteStep n`, next. No tap is needed or accepted.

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
| `Plates/padi/guardian_karuppu.png` (512×1024, placeholder) | 30.0 KB | 128 KB |
| `Plates/padi/guardian_valiya_kadutha.png` (512×1024, placeholder) | 32.9 KB | 128 KB |
| Steps, lamps, walls | none (procedural geometry, KalpamBaked shader) | 0 |
| **Total added** | **62.9 KB** | **≈ 256 KB** (budget 5 MB) |

Both `.meta` files are committed with the iPhone and Android ASTC 8×8
overrides (same pattern as `Plates/ayyappa/*.png.meta`), and the files sit
under `Resources/Plates/` so `KalpamTextureImport` applies. A founder plate
replaces a PNG in place; keep its `.meta`. At the 2048 cap a 1:2 plate
ships as 1024×2048, ≈ 512 KB each at ASTC 8×8 (both ≈ 1 MB, still in budget).

## Review captures

`unity-export.yml` with `targets=["linux-demo"]`, `padi=true` runs
`PadiDemo` (desktop player, software GL) at 750×1334 (bottom inset 0.55) and
1170×2532 (bottom inset 0.43), drawing the app's panel zones, and publishes
to the `captures` branch under `captures/padi-<run>-<sha>/`.
