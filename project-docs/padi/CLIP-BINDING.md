# Padi Pooja: clip ↔ scene binding table

The Flutter wiring for the Padi scene (SCENE-CONTRACT.md), filled from
PADI-SPOKEN-RENDER-LIST.md. The render list's 35 entries govern — NOT the
contract's "27 clips total" line, which counts only the new renders. Of
the 35: **27 are new Guruswamy renders** (`audio.gs.ayyappa.padi.*`),
**6 are reuses** of clips already in the app, **1 is the Sankalpam
name-insert mechanism** (no clip), and **1 is an interim reuse** (the
avahanam mantra, entry 9).

**Scene-completion batch (8 Dec 2026) additions:** the 18 fuller
step-meaning clips (`audio.gs.ayyappa.padi.step_NN_meaning`,
files/PADI-MEANING-TEXTS.md) play between each salutation and the
step-action instruction; and the flow now follows the **Atlanta
booklet's programme order** (Item F; files/PADI-VIDHANAM-STUDY.md §6),
which inserts the abhishekam, archana and naivedyam phases and a
bhajans section, all bound to the everyday Ayyappa template's verified
clips plus two new Padi narration clips the study prescribes
(`instr_abhishekam` G-2, `instr_naivedyam` G-3). The extended binding
is the second table below.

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
| 11–28 | per step n = 1..18: salutation, then the fuller meaning, then the step-action instruction | `audio.gs.ayyappa.padi.step_NN_salutation`, `audio.gs.ayyappa.padi.step_NN_meaning`, then `audio.gs.ayyappa.padi.instr_step_action` (one render, every step) | `padiPhase step n` at the step's start; a tap on the active step counts from the step's first clip on (buffered — Item 0); Hands-on then waits for `padiStepTapped n` (or the panel lamp); then `padiCompleteStep n` (lamp + flowers); the step counts lit on `padiStepLit n` (or a 1.2 s settle if the scene is silent) |
| 29 | THE SONG (whole, one phase) | `audio.padi.song` | `padiPhase song` first; skippable from the panel; feature-detected — absent binary, no phase. In the booklet order it sounds after the bhajans section, before the closing |
| 30 | instr_ghosha | `audio.gs.ayyappa.padi.instr_ghosha` | `padiPhase bhajans` sent first (the ghosha moved from the closing into the bhajans section, Item F) |
| 31 | REUSE sharana ghosha | `audio.gs.ayyappa.step_34` | — |
| 32 | REUSE Harivarasanam | `audio.cc.harivarasanam_sailaja` | `padiPhase closing` sent first |
| 33 | instr_aarathi | `audio.gs.ayyappa.padi.instr_aarathi` | then the aarathi cues `bell` + `aartiCircle` (Item C) |
| 34 | REUSE neerajanam | `audio.gs.ayyappa.step_29` | — |
| 35 | instr_closing | `audio.gs.ayyappa.padi.instr_closing` | flow complete |

## Extended binding — the booklet phases (Item F, 8 Dec 2026)

In flow order, between the steps (rows 11–28) and the bhajans (row 30).
All clips are reuses of the everyday Ayyappa template except the two
new Padi narration renders. Hands-on holds at each phase's offering
moment (`awaitingAction`; the panel's offering button or a scene tap
releases it, then the phase's cue fires); Darshan never holds.

| Phase | Clips (in order) | Scene messages |
|---|---|---|
| abhishekam | `audio.gs.ayyappa.padi.instr_abhishekam` (G-2 narration), then REUSE `step_10` asanam, `step_11` padyam, `step_12` arghyam, `step_13` achamaniyam, `step_14` madhuparkam, `step_15` panchamruta snanam, `step_16` shuddhodaka snanam, `step_17` vastram, `step_18` yajnopaveetam | `padiPhase abhishekam`; offering wait; `cue pour` (arg `panchamrutam`) before the run |
| archana | REUSE `step_19` parimala dravyani, `step_20` akshatalu, `step_21` anga pooja, `step_22` moola mantram, `step_24` pushpam archana, `audio.gs.ayyappa.archana_16`, `audio.gs.ayyappa.archana_closing`, `step_25` dhoopam, `step_26` deepam | `padiPhase archana`; offering wait; `cue flowers` (arg 20) before the run |
| naivedyam | `audio.gs.ayyappa.padi.instr_naivedyam` (G-3 narration), then REUSE `step_27` naivedyam, `step_28` tambulam | `padiPhase naivedyam`; offering wait; `cue offerTray` (arg `naivedyam`) before the pair |
| bhajans | rows 30–31 above, then REUSE `audio.gs.ayyappa.saranam_108_song` (the Saranam 108 song version — the founder's 6 Dec ruling: the song version only) | `padiPhase bhajans` |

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
the step tap (a tap from the step's first clip on counts — it is
buffered until the wait) and for the devotee's offering action in the
abhishekam, archana and naivedyam phases; Darshan auto-advances.
`padiMode` is sent on load and on every toggle; switching to Darshan
releases any pending tap or offering wait, as the contract specifies.
