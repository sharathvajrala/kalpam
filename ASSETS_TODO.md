# ASSETS_TODO — media the app is built around but does not yet have

Every item below has a working placeholder in the app (`placeholder://…` MediaRef). The UI shows a small
"recording coming soon" chip where audio is missing; features never break.

## 3D (Unity, URP, low-poly, baked lighting, ≤25k tris/scene, 1×2048² atlas)
| id | item | needed by | notes |
|---|---|---|---|
| 3d.ayyappa.idol | Ayyappa idol (Yogasana with Chinmudra, patta-bandha) + 3 alankarams (daily, Mandala, Makaravilakku Thiruvabharanam) | Phase A | Stylized, devotional, not photoreal. Needs priest/elder review. |
| 3d.ayyappa.sanctum | Sabarimala-inspired sreekovil, golden roof, 18 steps (Pathinettampadi), Ponnambalamedu hill backdrop for Makara Jyothi | A / B (steps, jyothi) | Do not replicate trademarked TDB imagery. |
| 3d.props | Deepam (oil lamp, live flame shader), aarti plate, bell, shankh, coconut (break anim), abhishekam vessels (water/milk/panchamrutam/ghee), flower particles, naivedyam plates, curtains | A | Shared across all sanctums. |
| 3d.{ganapathy,shiva,venkateswara,lakshmi,durga,hanuman,subrahmanya} | 7 idols + sanctum themes + festival alankarams (Navratri 9-day Devi, Karthika 365-wick deepam, Shivratri 4-jaama) | B | |

### Status of the code-first Unity sanctum (unity/kalpam-unity, added 28 Nov 2026)
Everything in the Unity scene is generated in code from primitives (no textures, no external models).
That makes it real and running, but the art is still a stand-in for the commissioned items above:
| slot | what ships now | status |
|---|---|---|
| 3d.ayyappa.idol | Primitive-built Ayyappa (lathe/box/sphere limbs, yogapatta, chin mudra, crown, garland) | PLACEHOLDER: no face detail, no sculpt, needs commissioned idol + priest review |
| 3d.ayyappa.sanctum | Procedural sreekovil, pyramid roof, 18 steps with lamps, peetham, prabhavali | Stand-in geometry, vertex-colour "baked" lighting, no textures or atlas |
| 3d.props | Procedural deepam, kuthuvilakku, bell, shankh, coconut, kindi, aarti plate, flowers, curtains | Stand-in geometry; flame/smoke/flower physics are real |
| sfx.sanctum.bell / .shankh / .crack | Synthesised in code (SanctumAudio.cs) | PLACEHOLDER: replace with licensed recordings |
| 3d.textures | None (gamma vertex colour only) | TODO: 1×2048² atlas when real art lands |

### Day God plate sanctums (plates v2 from Puppy, 29 Nov 2026)
Painted plates cut into the 2.5D layer rig by `tool/plates/cut_plate.py` (Resources/Plates/<god>/); the
interactive items stay real 3D and are re-anchored per god from each layout.json. Source plates:
`/mnt/project-files/kalpam/plates/` and `project-docs/plates/day-god-plates-v2/`.
| god (weekday) | plate | status |
|---|---|---|
| surya (Sun) | plate-surya.webp | cut; AWAITING founder frame approval |
| shiva (Mon) | plate-shiva.webp (Lingam) | cut; AWAITING founder frame approval |
| hanuman (Tue) | plate-hanuman.webp (Bajrang Bali, standing) | cut; AWAITING founder frame approval |
| ganapathy (Wed) | plate-ganesha.webp | cut; AWAITING founder frame approval |
| sai_baba (Thu) | plate-saibaba.webp | cut; AWAITING founder frame approval |
| lakshmi (Fri) | plate-lakshmi.webp | cut; AWAITING founder frame approval |
| venkateswara (Sat) | plate-venkateswara.webp | plate approved 28 Nov; cut AWAITING frame approval |
| subrahmanya | (plate to follow from Puppy) | stand-in sanctum |

## Day God voice and song gaps (29 Nov 2026)
Male voice is Guruswamy files only. These gods have none yet, so their Sannidhanam steps, Sankalpam and
Archana show the text silently (see `project-docs/plates/GANESHA-GURUSWAMY-TEXT.md` for the Wednesday list).
| id | item | status |
|---|---|---|
| audio.gs.ganapathy.* | Ganesha Sankalpam, 5-minute pooja steps and 16-name Archana in Guruswamy's voice | PENDING Guruswamy render |
| stotra-om_gam_ganapataye-001.mp3 | Wednesday after-Archana song, founder-confirmed "Om Gam Ganapataye Namah" (29 Nov) | PENDING Guruswamy render by Puppy (no licence to source); shown as silent text until then |

## Everyday flow audio (audit 29 Nov 2026, Puppy's content debts; not invented by the builder)
Founder decision G (29 Nov): where no Guruswamy or licensed recording exists the text is shown silently;
no device voice, and never another god's recording.
| id | item | status |
|---|---|---|
| moola_mantram_* (9 gods) | Moola mantram opening every everyday Archana, in Guruswamy's voice (Hanuman, Ganesha, Sai Baba, Lakshmi, Venkateswara, Surya, Ayyappa, Durga, Subrahmanya). Exact texts in `captures/guruswamy/text-requests.md` (section "Moola mantram"). Shiva plays `audio.free.om_namah_shivaya` (5 s) now | PENDING Guruswamy render |
| moola_mantram_* Telugu | Telugu script of the founder's mantram texts (written by the builder from the founder's roman text; Durga and Subrahmanya as given by the founder) | PENDING verification |
| audio.gs.ayyappa.archana_closing | Archana closing render (Sarve Jana Sukhino Bhavantu + completion); manifest entry flagged `pending`, screen shows the line until it lands | PENDING Guruswamy render |
| aarti recordings | Shiva, Hanuman, Ganesha, Sai Baba, Surya aarti steps are silent. The bundled Sanskrit aarti is a Govinda aarti, so it stays Venkateswara's only | PENDING licensed recordings |
| Ganapathy chanting | Ganesha's Today chanting and evening chant use his Ashtottaram (silent text) until a Ganapathy chanting pack with a recording exists | PENDING content |
| Sankalpam (7 gods) | Non-Ayyappa Sankalpam is shown for the devotee to read; Guruswamy fragments are on the request list | PENDING Guruswamy render |
| full name lists | Ashtottarams hold the first 16 names only (complete: false) | PENDING verified texts |
| full stotra texts | Chant cards with no recording show sample lines; recordings play with title only (no sample lines) | PENDING verified texts |

## Licensed / commissioned audio (NEVER scraped; each needs a license block in the pack)
| id | item | needed by |
|---|---|---|
| audio.voiceguide.{te,en} | Voice guide prompts for every upachara (≈40 lines × 2 langs) and recorded Sankalpam segments (device TTS was REJECTED by the founder on 28 Nov 2026; TTS stays only as a labelled placeholder) | A |
| audio.ayyappa.harivarasanam | Harivarasanam (closing) — commissioned recording, not the K.J. Yesudas version | A |
| audio.ayyappa.saranam108 | Ayyappa 108 Saranams (sung + slow learn) | A |
| audio.ayyappa.bhajans | 8–12 Ayyappa bhajans with lyrics and cue points | A |
| audio.stotra.vishnu_sahasranamam | sung + learn, cue points per line | A |
| audio.stotra.lalitha_sahasranamam | sung + learn | A |
| audio.stotra.hanuman_chalisa | sung + learn | A |
| audio.sfx | bell, shankh, coconut crack, curtain, temple ambience loops (can be CC0 / recorded) | A |
| audio.{deity}.suprabhatam / ashtottaram / signature chanting | for 7 other gods | B |
| audio.stotra.* | Remaining canon (Shiva Sahasranamam, Aditya Hridayam, Kanakadhara, Lingashtakam, Bilvashtakam, Rama Raksha, Bajrang Baan, Sankatmochan, Durga Saptashati, Soundarya Lahari selections, Govinda Namalu) | B |

## Texts (public domain, but need verification by a pandit before launch)
| id | item | status |
|---|---|---|
| text.ayyappa.saranam108 | Telugu + translit + meaning | **Partial sample in pack; full verified text needed** |
| text.harivarasanam | full 8 verses | DONE 1 Dec 2026: Puppy's verified IAST + Telugu (content/lyrics) shown in Grantham AND Bhajans; no measured cues yet (paced by verse) |
| text.vishnu_sahasranamam / lalitha_sahasranamam | full 1000 names + dhyanam + phalasruti | **Opening lines only in pack; full verified text needed** |
| text.hanuman_chalisa | Telugu script of Awadhi original + translit + meaning | DONE 1 Dec 2026: full 86 lines (roman + Telugu) with Puppy's measured cues; meanings only for L1–L8 (rest owed) |
| text.ayyappa.katha | Ayyappa katha chapters mapped to 41 days | Needed (we have chapter structure + 3 sample chapters) |
| text.sankalpam.template | Telugu Sankalpam template (samvatsara/ayana/ritu/masa/paksha/tithi/vasara) | Built; needs pandit review |

## Images / art
| id | item | needed by |
|---|---|---|
| art.{deity}.icon/card/hero | Deity art for cards (S1 style) | A (Ayyappa), B (others) |
| art.app_icon, store screenshots, feature graphic | | A |
| art.certificate | Udyapanam certificate template | A |

## Data feeds
| id | item | notes |
|---|---|---|
| feed.sabarimala_live | Nada open/closed, current pooja, notices | Needs a source: official TDB notices are manually curated by Kalpam ops into Firestore. No scraping. |
| feed.annadanam | Annadanam locations + live serving status | Crowd/organiser submitted, moderated |
| data.temples | Ayyappa temples + Padi Pooja schedule | Curated |

## Grantham core (added 27 Nov 2026) — verified text + licensed audio slots
Every item below shows a "Sample" flag in the library and a "Sample text" chip in the player until verified content lands. Nothing unverified is presented as verified.

| Slot | Bundled now | Needed |
|---|---|---|
| text.ayyappa_saranam_108 | 12 saranams | full 108, pandit-verified (Telugu + translit + meaning) |
| text.harivarasanam | ~~5 lines~~ full 8 verses + closing (verified) | cues (verse starts) from the recording, optional |
| text.maladharana_mantram | 6 lines | verified |
| text.vishnu_sahasranamam | opening 6 lines | full text (dhyanam + 107 shlokas + phalashruti), verified |
| text.lalitha_sahasranamam | opening 4 lines | full text, verified |
| text.hanuman_chalisa | ~~doha + 3 chaupais~~ full 86 lines (verified) | meanings for L9–L86 |
| text.{god}_ashtottaram | first 16 names each | full 108 per god, verified |
| text.{god}_suprabhatam | Venkatesa opening only | others pending verification + licence check |
| audio.stotra.*.sung / learn | none (placeholder) | commissioned recordings with per-line cue points (tSung / tLearn); the player already reads cue points |
| player.background_playback | DONE 28 Nov 2026 (lib/core/audio): audio_service + just_audio, lock-screen controls, background chant sync + japa | per-line cue points for every recording (Lingashtakam's lines are spread across the recording by syllable count until cue points land); proof recording of the Android emulator's SOUND is still missing (CI emulator audio never reached the capture sink; behaviour proven by logs + lock-screen screenshots only) |
| player.offline_downloads | text packs are bundled (offline today) | audio pack download manager with the recordings |

## Bhajans core (added 27 Nov 2026)
| Slot | Bundled now | Needed |
|---|---|---|
| audio.bhajan.* (all 10) | none (placeholder) | commissioned recordings + license block per pack (the loader rejects real audio without one) and per-line cue points |
| lyrics: ayyappa_saranaghosham, ayyappa_padi_ghosham, ayyappa_swamy_namavali, govinda_namalu, shiva_panchakshari, sri_rama_jaya_rama, haro_hara | short traditional chant lines, flagged "Sample" | verified full lyrics |
| lyrics: sai_namo_namah | 2 lines, flagged | verification + licence check |
| lyrics: hare_rama_maha_mantra | complete (Kali-Santarana Upanishad) | recording only |
| bhajans for Lakshmi, Durga, Surya | none | Phase B packs |
| offline audio downloads | lyrics already offline; free recordings bundled | download manager for the commissioned packs (background / lock-screen playback is done, 28 Nov 2026) |

## Guruswamy voice: every male voice is a pre-rendered MP3; device TTS is OFF (founder decision, 28 Nov 2026, 23:03 UTC)

All spoken pooja / chant / guidance audio is "Guruswamy" (project-files kalpam/audio/guruswamy/VOICE-SPEC.md):
an Indian male voice at 125% pace over a real tanpura (CC0, Sankalp Gulati, Freesound 153262) about 10 dB under it.
It cannot be synthesized in the app. `VoiceGuide.deviceTts = false`: lines without a Guruswamy file are SHOWN, not
spoken, with the label `placeholderVoice` ("Guruswamy's voice for this is coming. Follow the text on screen.").

- WIRED (bundled in assets/audio/guruswamy/, manifest ids audio.gs.ayyappa.*):
  - The Ayyappa Archana (stotra ayyappa_saranam_108 → archana-108-names-guruswamy.mp3). It plays whole in the
    morning ritual while flowers are offered at the devotee's pace.
  - Every step of every Ayyappa pooja (nitya5, nitya15, shodasha) plays the matching vidhanam step. Bell, coconut
    and shankh have no step, so they are silent.
  - New Ayyappa pooja "Nitya Pooja with Guruswamy" (guruswamy_nitya): all 36 steps.
  - A finished step waits for Guruswamy to finish speaking it.
- NOT BUNDLED: ayyappa-nitya-pooja-full-voiceover.mp3 (21 min, 7.6 MB). It is the same audio as the 36 steps, and
  Play's 200 MB download cap leaves no room for it.
- OPEN:
  - The on-screen text for the 36 steps is the step title plus the generic upachara instruction. The words
    Guruswamy speaks are in ayyappa-nitya-pooja-vidhanam-tts-script.md, which is not in the repo; add it so the
    screen can show them.
  - Sankalpam (founder decision, revised 28 Nov 23:52 UTC):
    - Play step-05a, then step-05-prompt-guruswamy.mp3 (Guruswamy asks for the gotram and name), then pause.
    - The pause shows "{gotram} గోత్రోద్భవస్య {name} నామధేయస్య" in Telugu plus its transliteration. Without a saved
      name and gotram it shows the prompt line instead.
    - On Android, a male Telugu device voice (te-in-x-tem) speaks the filled phrase. This is the one approved
      exception, and the app never imitates Guruswamy. On iOS nothing is spoken: the devotee says it.
    - Step-05b resumes on a tap or after 6 s. Until 05a and 05b are bundled, the whole step-05 plays.
    - Files received and bundled 29 Nov 2026 (00:53 UTC re-mix): 05a, 05b and the prompt.
  - Ayyappa Archana Short 16 plays archana-16-names-guruswamy.mp3 (stotra audio.short); Full plays the 108.
  - 29 Nov 2026: the whole set was re-mixed with the tanpura at 0.17 gain (VOICE-SPEC.md). The 41 bundled files are
    byte-identical to project-files kalpam/audio/guruswamy/, and no older copies remain (test guruswamy_test).
  - Every other god, the ritual Sankalpam, chant-along stotras, bhajans without a recording, and Elder Mode
    read-outs are now silent until their Guruswamy files arrive. Elder Mode's spoken "today" digest is built at
    run time, so it cannot be pre-rendered as one file.
  - Exact text for every missing file: captures/guruswamy/text-requests.md (`python3 tool/guruswamy_requests.py`).

## (Superseded 28 Nov 23:03 UTC by the Guruswamy section above) Device TTS is a PLACEHOLDER everywhere (founder decision, 28 Nov 2026)

The founder rejected device TTS voices for pooja and chanting. Nothing read by TTS ships as final.
Every screen below shows the label "Placeholder voice (device TTS). Licensed recording coming."
(`placeholderVoice`) while it depends on TTS. Each item has its own recording slot; when a licensed
recording lands in that slot, `Recitation` (lib/core/voice/recitation.dart) plays it and the label
goes away for that item. Background / lock-screen playback is wired (lib/core/audio, 28 Nov 2026).

Placeholder voice settings (28 Nov 2026, founder spec): te-IN voice for the Telugu UI, en-IN for the
English UI, warmest female voice available (lib/core/audio/voice_select.dart), rate 0.43, pitch 0.9,
0.75 s breath between lines, 0.9 s between archana names, 0.5 s between Sankalpam phrases. When a
device has no te-IN voice the en-IN voice reads the transliteration (and the English Sankalpam). This
is still TTS: still PLACEHOLDER, still labelled, still to be replaced by recordings.

Recordings wired from assets/audio/manifest.json (play instead of TTS once the MP3 is bundled).
All 22 manifest tracks are wired; the track-by-track list, with what is bundled, is
captures/audio-wiring.md (regenerate: `python3 tool/audio_wiring_report.py`).
- 11 Wikimedia / Internet Archive tracks: bundled and live.
- 11 YouTube CC-BY tracks (audio.cc.*): bundled 28 Nov (fetched on a home connection; every page showed the CC-BY licence).
  GitHub Actions is refused by YouTube ("Sign in to confirm you're not a bot"): re-run
  tool/fetch_audio.py from a normal connection. It reads each page's licence first and refuses anything not CC.
- App size (28 Nov, founder choice): the 6 tracks over 10 min are 64 kbps mono (manifest `encoding`), the rest 128 kbps. Bundled audio 174 MB; Play's base download cap is 200 MB, so any new long recording must be a download (or Play asset pack), not bundled.
- Hanuman Chalisa (audio.cc.hanuman_chalisa) is from an AI-assisted channel: founder to approve the voice.
- Stotra texts for Hanuman Chalisa, Vishnu / Lalitha Sahasranamam, Lingashtakam, Harivarasanam are still
  samples (opening portion). With a full recording the line highlight is spread over the sample lines by
  syllable count: needs the full verified text + per-line cue points.
- Recording-only songs: see "Bhajan verification" below (1 Dec 2026). Guru Stotram and Sai Baba
  Chalisa now carry verified scripts; Sai Saranam and Lakshmi Aarti still play text-free.
- Gayatri and Maha Mrityunjaya mantra texts added (full mantra, pending pandit verification).
- The Sanskrit female aarti is a Govinda aarti: used as Venkateswara's closing only.
- Om (single) and shankh play in the Sannidhanam (sanctum_sounds.dart, 3D Sannidhanam branch).

| Screen | What TTS reads today | Recording slot that replaces it |
|---|---|---|
| Morning / evening ritual: Sankalpam step (lib/features/rituals/ritual_screen.dart) | The full personalised Sankalpam (auto-spoken when the step opens, "Speak the Sankalpam" button) | audio.voiceguide.* recorded Sankalpam segments (fixed parts + name/gotra/god/panchang inserts) |
| Morning ritual: Archana step | Each name (Full 108 / Short 16), "Read all names aloud" and per-flower | stotra `audio.sung` of each god's namavali (e.g. ayyappa_saranam_108, shiva_ashtottaram …) |
| Morning ritual: Suprabhatam / morning chant step | Every line | stotra `audio.sung` (venkateswara_suprabhatam, aditya_hridayam) |
| Evening ritual: chant step | Every line | stotra `audio.sung` |
| Sannidhanam pooja (lib/features/sannidhanam/pooja_screen.dart, Hands-on + Watch Mode) | Each upachara instruction + mantra, Sankalpam, archana names | pooja step `voice` per upachara in each deity pack |
| Grantham chant player (lib/features/grantham/chant_player_screen.dart) | Each line while the stotra has no `audio.sung` | stotra `audio.sung` / `audio.learn` |
| Bhajan player (lib/features/bhajans/bhajan_player_screen.dart) | Each lyric line while the bhajan has no `audio` | bhajan `audio` |
| Elder Mode: "Listen to today", voice-command replies (lib/features/elder/elder_mode.dart) | Panchangam digest and short prompts (UI readout, not pooja content) | audio.voiceguide.* digest prompts (or keep TTS for UI readouts only, founder to confirm) |

## Sankalpam generic wording (28 Nov 2026)
| text.sankalpam.generic | Wording when name and/or gotram are not given: te "భక్తుడనైన నేను," / "{gotra} గోత్రోద్భవుడనైన భక్తుడనైన నేను,"; en "I, your devotee," / "I, your devotee of {gotra} gotra,". Needs pandit review with text.sankalpam.template. | A |

## Build-21 audit (1 Dec 2026)
- Founder decision D-A: no device-TTS voice anywhere. A stotra with no recording shows its text with the
  "voice coming" chip and no play control; Elder "Listen to today" is hidden. 13 Grantham stotras are text-only:
  aditya_hridayam, maladharana_mantram, sai_baba_namajapam, surya_dwadasa_namavali, venkateswara_suprabhatam
  and the 8 ashtottarams. Each needs a Guruswamy render (Puppy) before it gets a play button.
- Removed from the manifest (not bundled since the 29 Nov size fix): audio.cc.harivarasanam_alt,
  audio.cc.vishnu_sahasranamam_alt, audio.cc.lalitha_sahasranamam_alt, audio.cc.lalitha_sahasranamam_peetika.
  Re-add the track AND bundle the MP3 together if an alternate rendition is wanted again.
- 108 Saranams: its play is Guruswamy's 16-name Archana (audio.short). That recording recites the first 16
  Ayyappa Ashtottaram names (transcript: captures branch transcripts-2), NOT the saranam lines on screen.
  OWED: the exact 16-name text sent for that render, so the Archana screens can show the words being heard.
- No Learn recordings exist for any stotra; the Sung/Learn toggle is hidden until one lands.
- Durga sanctum plate: not found in the repo or project files (assets/plates has no durga.jpg); her sanctum
  stays closed, her Sannidhanam greeting is her own. Subrahmanya greeting is neutral until his plate lands.

## Bhajan verification (audits/BHAJAN-VERIFICATION-2026-11-30.md, applied 1 Dec 2026)
- DONE: guru_stotram (Sanskrit, 28 lines, 28 cues) and sai_baba_chalisa (Telugu, 87 lines, 87 cues) built from
  Puppy's content/lyrics packages; lyricsVerified true; the player highlights line by line. Sai Chalisa cues are
  mostly "estimated" (54 s verse cycle), six blocks anchored; Guru Stotram L2/L4 interpolated.
- DONE: subrahmanya_ahvanam shown as a chant: "Subrahmanyam" once per sung block (0-28, 43-58, 76-97 s).
- DONE: Grantham Harivarasanam shows the full verified text. OWED: the 3-question listening check (all 8 verses
  in order? any repeated? how many closing "Saranam Ayyappa"?) before as-sung script + cues; no timings until then.
- FLAGGED, no script: lakshmi_aarti (language now Hindi; Appendix B draft blocked on one listen at 0:26-0:35).
- FLAGGED, no script: sai_saranam (Appendix A as-sung draft needs a Telugu speaker's proof-listen).
- REMOVED from Bhajans: shiva_panchakshari (a 5 s "Om Namah Shivaya" clip) and sai_telugu_songs (64-min Sai
  Ashtottara Namavali loop, not songs). Thursday after the Archana = Guru Stotram, then Sai Saranam (audio only,
  founder 1 Dec 2026).
- DONE (founder 1 Dec 2026): one 108-name cycle (0.00-767.25 s) cut from that loop is the Grantham Sai Ashtottaram
  audio (audio.cc.sai_ashtottaram, audio.sung: every surface since 1 Dec 22:15 UTC); the full 30 MB track is no longer bundled. OWED: the full 108-name
  text (the pack shows 16; names 10-12 timings are estimates).
- Lyrics never shown: the dead pack `lyrics[]` lines of every other bhajan stay unused.
