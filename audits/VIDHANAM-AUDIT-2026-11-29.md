# Pooja Vidhanam Audit — 2026-11-29 morning
Full-text pass over all 36 step texts + archana-16 (not spot checks), run by Puppy at the founder's request: "check the Pooja vidanam again and get it sorted, it was in a repetitive mode."

## Verdict
The vidhanam texts are nearly clean. The "repetitive mode" the founder experienced was overwhelmingly PLAYBACK, ranked:
1. **Stall → Resume restarts the whole step from the top** (code finding, overnight review). Every stall literally replays everything just heard. Dominant cause.
2. **Archana content queued under multiple identities** — archana-16, step-24, and the byte-identical "archana_108" manifest entry (mislabelled "Daily ritual Archana") — so name sections could be heard again within a session. Handled by the repetition guard + tier design in the consolidated brief.
3. **Step-30's refrain** "Swamiye Saranam Ayyappa" ×12 inside Pancharatna Namaskaram (102 s) — a traditional chorus structure; feels loopy, is by design. Kept.
4. **One doubled name inside the 108** — see below; it is in the traditional source itself.

## Evidence (measured)
- Cross-step repeated sentences in the entire vidhanam: 20 — almost all are the by-design subset relation (the 16 names of the daily Archana are the first 16 of step-24's 108, plus their shared instruction line).
- Name overlaps: step-02 (Achamanam, 21 names) ∩ step-24 = 1 name (Purushottamaya). Step-21 (Anga Pooja, 28 names) ∩ step-24 = 1 name (Mahashastre). Trivial, traditional.
- Step-07 (Punah Sankalpam) shares ZERO 6-word shingles with step-05 (Sankalpam) — it is a distinct short re-dedication, not a repeat.
- Step-05 continuous vs 05a+05b: 111 of 118 shingles shared — the split is faithful; the two forms must simply never be queued together.

## The doubled name — in the source itself
Step-24 holds 108 names, 107 unique: **Mahajnanine (మహాజ్ఞానినే) appears at positions 60 and 84.**
Position check against the source (Stotra Nidhi, Sri Ayyappa Ashtottara Shatanamavali, stotranidhi.com/en/sri-ayyappa-ashtottara-shatanamavali-in-english/): the same name stands at positions 60 and 84 there too (…Mahayogine, Mahamayine, **Mahajnanine**, Mahasthira… and …Purushottamaya, Kalajnanine, **Mahajnanine**, Kamadaya…). Our list is a position-perfect copy of the traditional source, duplicate included.
**Recommendation: leave the list exactly as the source has it.** Do not invent a replacement name. The alternative — a pandit-checked alternate recension for position 84 — is the founder's call, not the builder's or Puppy's.
**FOUNDER DECISION (Nov 29, 07:11 MST): leave the name list as the traditional source has it.** The duplicate stays; no alternate will be sought. This item is closed.

## The sort (actions)
- Content: NO changes to the vidhanam texts. One flagged item (above) stays as the source has it, pending any founder decision.
- Playback: everything that made it FEEL repetitive is already specified in CONSOLIDATED-BRIEF-2026-11-29.md — one-file-once guard, mutually exclusive Archana sources, retire the archana_108 entry + fix its label, watchdog auto-advance instead of Resume-restarts, interruption auto-resume.
- This audit is appended to the consolidated brief as an addendum so Claude receives it in the same single paste.
