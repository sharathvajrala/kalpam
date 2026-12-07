# Padi Pooja: clip ↔ scene binding table (build 1.2.0)

The Flutter wiring for the Padi scene (SCENE-CONTRACT.md), filled from
PADI-SPOKEN-RENDER-LIST.md. The render list's 35 entries govern — NOT the
contract's "27 clips total" line, which counts only the new renders. Of
the 35: **27 are new Guruswamy renders** (`audio.gs.ayyappa.padi.*`),
**6 are reuses** of clips already in the app, **1 is the Sankalpam
name-insert mechanism** (no clip), and **1 is an interim reuse** (the
avahanam mantra, entry 9).

Implemented in `lib/features/padi/padi_flow.dart` (sequence + state
machine) and `lib/features/padi/padi_pooja_screen.dart` (scene, audio,
panel). Entry points: the Ayyappa pooja setup card (`pooja-choice-padi`)
and the Grantham library card (`grantham-padi-pooja`).

## Sequence binding

| # | Render-list entry | Clip id | Scene message around it |
|---|---|---|---|
| 1 | instr_opening | `audio.gs.ayyappa.padi.instr_opening` | `padiPhase opening` sent first |
| 2 | instr_ganapati | `audio.gs.ayyappa.padi.instr_ganapati` | `padiPhase sankalpam` sent first |
| 3 | REUSE Ganapati dhyanam | `audio.gs.ayyappa.step_06` | — |
| 4 | REUSE Sankalpam 05a (shared, all gods) | `audio.gs.ayyappa.step_05a` | — |
| 5 | REUSE name prompt | `audio.gs.ayyappa.step_05_prompt` | — |
| 6 | NAME MECHANISM | — no clip — | The everyday Sankalpam pause, unchanged: the gotram-and-name line is shown (and spoken by the device voice when the profile carries both) for exactly 5.0 s; no tap ends it. Skips cleanly when name/gotram are empty (the prompt line shows instead). |
| 7 | sankalpam_05b (Padi's own) | `audio.gs.ayyappa.padi.sankalpam_05b` | — |
| 8 | instr_avahanam | `audio.gs.ayyappa.padi.instr_avahanam` | — |
| 9 | avahanam mantra — AWAITING SOURCE, interim reuse | `audio.gs.ayyappa.step_09` | Never composed; replaced when the sourced mantra lands |
| 10 | instr_steps | `audio.gs.ayyappa.padi.instr_steps` | — |
| 11–28 | per step n = 1..18: salutation, then the step-action instruction | `audio.gs.ayyappa.padi.step_NN_salutation`, then `audio.gs.ayyappa.padi.instr_step_action` (one render, every step) | `padiPhase step n` at the step's start; Hands-on then waits for `padiStepTapped n` (or the panel dot on the stand-in); then `padiCompleteStep n`; the step counts lit on `padiStepLit n` (or a 1.2 s settle if the scene is silent) |
| 29 | THE SONG (whole, one phase) | `audio.padi.song` | `padiPhase song` first; skippable from the panel; feature-detected — absent binary, no phase |
| 30 | instr_ghosha | `audio.gs.ayyappa.padi.instr_ghosha` | `padiPhase closing` sent first |
| 31 | REUSE sharana ghosha | `audio.gs.ayyappa.step_34` | — |
| 32 | REUSE Harivarasanam | `audio.cc.harivarasanam_sailaja` | — |
| 33 | instr_aarathi | `audio.gs.ayyappa.padi.instr_aarathi` | — |
| 34 | REUSE neerajanam | `audio.gs.ayyappa.step_29` | — |
| 35 | instr_closing | `audio.gs.ayyappa.padi.instr_closing` | flow complete |

## Why the song is one phase, not 18 verses

The render list's per-step block is salutation → Padam verse → action.
The Padam (శ్రీ అయ్యప్ప మెట్ల పాట) ships as ONE 260 s live recording —
the only founder-verified Telugu rendition — and **no verified per-verse
cue timings exist**. Slicing it would invent timings, which the lyrics
rule forbids (words on screen = words sung; never invent timings). So
each step sounds its salutation and the action instruction, and the song
sounds whole after the 18th lamp, in the contract's reserved `song`
phase, before the closing section. If verified verse timings are ever
sourced, the verses can move into the steps without touching the scene.

## Step anchors and meanings

Steps 1–18 bind to the contract's anchors `padi_step_01_panchendriya_1`
… `padi_step_18_avidya` (lamps `padi_lamp_01..18`); the bilingual
meanings (Panchendriyas 1–5, Ashtaragas 6–13, Trigunas 14–16, Vidya 17,
Avidya 18) live in `padiSteps` in padi_flow.dart and render in the
panel — the scene deliberately does not bake them in.

## Modes

Both modes run the identical sequence (contract). Hands-on waits for
the step tap after the action instruction; Darshan auto-advances.
`padiMode` is sent on load and on every toggle; switching to Darshan
mid-step releases a pending tap wait, as the contract specifies.
