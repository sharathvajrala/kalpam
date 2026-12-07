# Padi Pooja — Requirements (founder request, Dec 3, 2026)

## The vision (founder's words, Dec 3 ~19:00 MST)
Put the 18 steps in front of Ayyappa in the Unity Sannidhanam, and include a full
Padi Pooja in the app. Reason: people can't afford Padi Pooja at their homes
(a Guruswamy/pandit home Padi Pooja runs ₹8,100+ and 3–4 hours) — Kalpam should
let them do it here. Queued for the build after build 27.

## What Padi Pooja is
Worship of the 18 sacred steps (Pathinettam Padi) of Sabarimala. At the temple,
the Tantri performs it on some evenings: the steps are covered with flowers and
silk, lamps are lit on them, and it ends with aarti (~1 hour). In the Telugu
states it is the big night of the Deeksha, led by a Guruswamy: an 18-step shrine
is built and decorated, lamps are lit on each step one by one with the saranam,
padi pattu (songs of the steps) are sung, and it closes with camphor aarti,
bhajans and Harivarasanam.

Standard vidhi order (temple/home, multiple sources agree):
1. Ganapati pooja + Sankalpam
2. Ayyappa avahanam (and abhishekam where the tradition includes it)
3. Padi Pooja proper — deeparadhana (lamp) on each of the 18 steps, one by one,
   with flowers and the saranam for that step
4. Bhajans + sharana ghosha
5. Harivarasanam + aarathi
6. Prasadam / closing

## The 18 steps and what each stands for
Steps 1–5 — Panchendriyas (five senses): 1 Sight, 2 Hearing, 3 Smell, 4 Taste, 5 Touch
Steps 6–13 — Ashtaragas (eight inner enemies): 6 Kama (desire), 7 Krodha (anger),
8 Lobha (greed), 9 Moha (attachment), 10 Asuya (jealousy), 11 Dambha (ego/pretence),
12 Mada (pride), 13 Matsarya (unhealthy rivalry)
Steps 14–16 — Trigunas: 14 Sattva, 15 Rajas, 16 Tamas
Step 17 — Vidya (knowledge). Step 18 — Avidya (ignorance), the last thing crossed
before the Lord. At Sabarimala the steps are panchaloha-clad (gold-shining);
guardians Karuppu Swami (right) and Valiya Kadutha Swami (left) stand at the foot.

## The song — "Padam" verses (founder correction, Dec 3: Padam, not Parma)
The Padi song salutes one step per verse — the traditional Paddhenimidhi Metla
Paata pattern ("Onnam Thiruppadi"): verse n = "<n-th> Thiruppadi Saranam Pon
Ayyappa / Swami Pon Ayyappa, En Ayyane Pon Ayyappa / Swamiyellaadoru
Saranamillaiyyappa", for all 18 steps, closing with "Padi Padinettum Sharanam
Pon Ayyappa". For Kalpam: Puppy renders the Telugu Guruswamy version —
"Okato Padam Saranam Ayyappa, Rendo Padam Saranam Ayyappa, ..." — one verse per
step, sung by Guruswamy. TEXT MUST be verified word-for-word before render
(lyrics rule: screen text = sung words).

## App requirements
### Unity / visual
- 18 gold (panchaloha) steps in front of the Ayyappa sanctum plate, Ayyappa-only
  (other gods' sanctums unchanged).
- Each step individually addressable: lamp that can be lit (flame + glow),
  flower decoration state, step highlight for the current step.
- Camera framing shows steps + sanctum together; guardians at the foot if the
  plate composition allows (optional, founder reviews the plate/scene first,
  per the plate-approval rule).

### Ritual flow (both modes, Ayyappa template rules apply)
- Entry: Ayyappa sanctum + Grantham vidhanam list, beside the Mandala Deeksha.
- Flow: Ganapati dhyanam → Sankalpam (05a/05b pattern, name prompt, 5s pause) →
  Avahanam → the 18 steps, one at a time: Guruswamy speaks the step's
  salutation and what the step stands for, the step's Padam verse plays, the
  lamp lights on that step. Hands-on: the devotee taps the step (or its lamp)
  to light it and move on. Darshan: auto-advances. → Sharana ghosha →
  Harivarasanam (already in the app) → Aarathi → closing.
- No account needed; free; no ads (standing rules).

### Audio — all Puppy Guruswamy renders (VOICE-SPEC standard, bed 0.04)
Render list to build: Padi Sankalpam pair, avahanam line, 18 spoken step
salutations (meaning lines), 18 Padam verses (the song), closing sharana
ghosha set. Harivarasanam + aarathi reuse existing recordings.

## Timing note
Mandala season is now; a Padi Pooja that lands before Makaravilakku
(Jan 14, 2027) serves the Deeksha devotees at the exact right moment.
Sequence: build 27 (songs + blink) first, Padi Pooja is the next workstream —
one consolidated brief, per the standing rule.

## Sources
- svastika.in — Ayyappa Pooja at Home: Vidhi, Samagri, Padi Pooja; 18 Steps of Sabarimala
- stutimandir.com — Ayyappa Padi Pooja vidhi & samagri (cost ₹8,100+, 3–4 hrs)
- pujakarma.com — Ayyappa Padi Puja, Hyderabad (vidhi steps)
- ssbhakthi.com — Paddhenimidhi Metla Paata (Onnam Thiruppadi) full text
- Atlanta Ayyappa Temple — Home Padi Pooja Booklet (setup/samagri detail)
