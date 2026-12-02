#!/usr/bin/env python3
"""Generates the bundled base content packs in assets/packs/.

Source of truth for Phase A pack data. Re-run after editing:
    python3 tool/build_packs.py
Texts are public-domain stotras; sample portions only where marked
complete=false (see ASSETS_TODO.md).
"""
import json, os, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "packs"
DATE = "2026-11-27"

def L(en, te, **more):
    d = {"en": en, "te": te}; d.update(more); return d

LYRICS = ROOT.parent.parent / "content" / "lyrics"

def song_lyrics(sid):
    """content/lyrics/<id>.md (supplied by Puppy) -> {"verses": [[line]], ...}.
    The letters are kept exactly as written; numbered verses under
    "## Verses", then the "## Closing" lines as a last verse."""
    f = LYRICS / f"{sid}.md"
    if not f.exists():
        return None
    verses, section, cur = [], None, None
    for raw in f.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line.startswith("## "):
            section = line[3:].strip().lower(); cur = None
            if section.startswith("closing"):
                cur = []; verses.append(cur)
            continue
        if section is None or not line:
            continue
        if section.startswith("verses"):
            head = line.split(". ", 1)
            if head[0].isdigit() and len(head) == 2:
                cur = [head[1].strip()]; verses.append(cur)
            elif cur is not None:
                cur.append(line)
        elif section.startswith("closing"):
            cur.append(line)
    verses = [v for v in verses if v]
    script = "iast" if "IAST" in f.read_text(encoding="utf-8") else "te"
    return {"script": script, "source": f"content/lyrics/{sid}.md", "verses": verses} if verses else None

TE_DIGITS = str.maketrans("౦౧౨౩౪౫౬౭౮౯", "0123456789")

def te_verses(sid):
    """content/lyrics/<id>-te.md: the Telugu-script variant of a verse-form
    text (build-21 audit N9). Numbered verse markers ("౧." on its own line,
    or "1. text"), then the closing section ("## ముగింపు" / "## Closing")
    as a last verse; "## Notes" ends the text."""
    f = LYRICS / f"{sid}-te.md"
    if not f.exists():
        return None
    verses, cur, started, closing = [], None, False, False
    for raw in f.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line.startswith("## "):
            name = line[3:].strip().lower()
            if name.startswith("notes"):
                break
            started = True
            closing = name.startswith(("closing", "ముగింపు"))
            cur = [] if closing else None
            if closing:
                verses.append(cur)
            continue
        if not started or not line:
            continue
        head = line.translate(TE_DIGITS).split(".", 1)
        if not closing and head[0].isdigit():
            cur = []; verses.append(cur)
            if head[1].strip():
                cur.append(head[1].strip())
        elif cur is not None:
            cur.append(line)
    return [v for v in verses if v] or None

def numbered_lines(f):
    """L1..Ln full texts (the Chalisa format): {n: text}."""
    out = {}
    if not f.exists():
        return out
    for raw in f.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line.startswith("## notes"):
            break
        if line[:1] == "L" and ". " in line:
            n, text = line[1:].split(". ", 1)
            if n.isdigit():
                out[int(n)] = text.strip()
    return out

def full_text(sid, per_line=False):
    """A verified full text with its Telugu variant and measured cues
    (content/lyrics/<id>.md + <id>-te.md + <id>.cues.json, the Chalisa
    format, supplied by Puppy 30 Nov 2026). Returns (lines, songLyrics).
    per_line (bhajans, bhajan verification 30 Nov 2026): every line is its
    own unit with its own measured cue, so the highlight follows the
    singing line by line (cue count == line count)."""
    roman = numbered_lines(LYRICS / f"{sid}.md")
    if not roman:
        return None
    te = numbered_lines(LYRICS / f"{sid}-te.md")
    cf = LYRICS / f"{sid}.cues.json"
    cues = json.loads(cf.read_text(encoding="utf-8")) if cf.exists() else {}
    starts = {int(k[1:]): v["tSung"] for k, v in cues.get("lines", {}).items()}
    total = cues.get("duration_s")
    n = max(roman)
    assert sorted(roman) == list(range(1, n + 1)), f"{sid}: line numbers must run L1..L{n}"
    lines = []
    for i in range(1, n + 1):
        ln = {"id": f"L{i}", "te": te.get(i, roman[i]), "translit": roman[i]}
        if i in starts:
            end = starts.get(i + 1, total)
            if end is not None:
                ln["tSung"] = [round(starts[i] * 1000), round(end * 1000)]
        lines.append(ln)
    # Units of two half-lines (doha / chaupai) are the song's verses.
    step = 1 if per_line else 2
    pairs = [list(range(k, min(k + step, n + 1))) for k in range(1, n + 1, step)]
    song = {"script": "iast", "source": f"content/lyrics/{sid}.md",
            "verses": [[roman[i] for i in u] for u in pairs],
            "teVerses": [[te.get(i, roman[i]) for i in u] for u in pairs] if te else None}
    if starts and all(u[0] in starts for u in pairs):
        song["cues"] = [round(starts[u[0]] * 1000) for u in pairs]
    return lines, {k: v for k, v in song.items() if v is not None}

def write(rel, obj):
    sid = obj.get("id", "") if isinstance(obj, dict) else ""
    if rel.startswith(("stotras/", "bhajans/")) and (ft := full_text(sid, per_line=rel.startswith("bhajans/"))):
        lines, sl = ft
        if rel.startswith("stotras/"):
            # Build-21 R1: the verified full text REPLACES the sample; the
            # sample's meanings stay on the lines they were written for.
            old = {l.get("translit"): l.get("meaning") for l in obj.get("lines", [])}
            for l in lines:
                if old.get(l["translit"]):
                    l["meaning"] = old[l["translit"]]
            obj = {**obj, "lines": lines, "complete": True, "verifiedBy": "Puppy (content/lyrics, 30 Nov 2026)",
                   "source": obj.get("source", "").split(" Opening portion")[0] + f" Full text: content/lyrics/{sid}.md (Puppy, verified); line timings measured from the recording ({sid}.cues.json)."}
        else:
            # Bhajan verification (30 Nov 2026) fix 1: the supplied text,
            # Telugu script and measured cues make the script verified.
            obj = {**obj, "lyricsVerified": True, "lines": lines,
                   "source": f"Full text: content/lyrics/{sid}.md (Puppy, verified against this recording, audits/BHAJAN-VERIFICATION-2026-11-30.md); line timings measured from the recording ({sid}.cues.json)."}
        obj = {**obj, "songLyrics": sl}
    elif rel.startswith(("stotras/", "bhajans/")) and isinstance(obj, dict) and (sl := song_lyrics(sid)):
        if (tv := te_verses(sid)) and sl.get("script") != "te":
            sl = {**sl, "teVerses": tv}
        if rel.startswith("stotras/"):
            # Build-21 N8: one song, one text. The Grantham player shows the
            # same verified text as the Bhajans player, never the sample.
            tv = sl.get("teVerses")
            lines = []
            for v, verse in enumerate(sl["verses"]):
                for k, line in enumerate(verse):
                    te = tv[v][k] if tv and v < len(tv) and k < len(tv[v]) else line
                    lines.append({"id": f"v{v + 1}.{k + 1}", "te": te, "translit": line, "verse": v})
            obj = {**obj, "lines": lines, "complete": True, "verifiedBy": "Puppy (content/lyrics)",
                   "source": f"Full text: content/lyrics/{sid}.md (Puppy, verified)."}
        obj = {**obj, "songLyrics": sl}
    p = ROOT / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(obj, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")

# --------------------------------------------------------------- upacharas
# id: (title, instruction, mantra-suffix, action, target, autoSec)
U = {
 "sankalpam": (L("Sankalpam", "సంకల్పం"), L("Hold akshatas in your right palm and listen to your Sankalpam.", "కుడి అరచేతిలో అక్షతలు పట్టుకుని మీ సంకల్పం వినండి."), None, "tap", 1, 25),
 "dhyanam":   (L("Dhyanam", "ధ్యానం"), L("Fold your hands and meditate on the form of the Lord.", "చేతులు జోడించి స్వామి రూపాన్ని ధ్యానించండి."), L("dhyayami", "ధ్యాయామి"), "tap", 1, 15),
 "avahanam":  (L("Avahanam", "ఆవాహనం"), L("Invite the Lord into the sanctum. Tap the idol.", "స్వామిని ఆహ్వానించండి. విగ్రహాన్ని తాకండి."), L("avahayami", "ఆవాహయామి"), "tap", 1, 8),
 "asanam":    (L("Asanam", "ఆసనం"), L("Offer a seat. Tap the peetham.", "ఆసనం సమర్పించండి. పీఠాన్ని తాకండి."), L("asanam samarpayami", "ఆసనం సమర్పయామి"), "tap", 1, 6),
 "padyam":    (L("Padyam", "పాద్యం"), L("Offer water to wash the Lord's feet.", "పాదాలకు జలం సమర్పించండి."), L("padyam samarpayami", "పాద్యం సమర్పయామి"), "tap", 1, 6),
 "arghyam":   (L("Arghyam", "అర్ఘ్యం"), L("Offer water to the hands.", "హస్తాలకు జలం సమర్పించండి."), L("arghyam samarpayami", "అర్ఘ్యం సమర్పయామి"), "tap", 1, 6),
 "achamaniyam": (L("Achamaniyam", "ఆచమనీయం"), L("Offer water for achamanam.", "ఆచమనానికి జలం సమర్పించండి."), L("achamaniyam samarpayami", "ఆచమనీయం సమర్పయామి"), "tap", 1, 6),
 "abhishekam": (L("Abhishekam", "అభిషేకం"), L("Choose the offering and tilt the vessel to pour it over the Lord.", "ద్రవ్యాన్ని ఎంచుకుని పాత్రను వంచి అభిషేకం చేయండి."), L("snapayami", "స్నపయామి"), "pour", 1, 20),
 "vastram":   (L("Vastram", "వస్త్రం"), L("Offer the new cloth. Tap to drape it.", "నూతన వస్త్రం సమర్పించండి."), L("vastram samarpayami", "వస్త్రం సమర్పయామి"), "tap", 1, 6),
 "yagnopavitam": (L("Yagnopavitam", "యజ్ఞోపవీతం"), L("Offer the sacred thread.", "యజ్ఞోపవీతం సమర్పించండి."), L("yagnopavitam samarpayami", "యజ్ఞోపవీతం సమర్పయామి"), "tap", 1, 6),
 "gandham":   (L("Gandham", "గంధం"), L("Apply sandal paste and kumkum. Tap the forehead of the idol.", "గంధం, కుంకుమ అలంకరించండి."), L("gandham samarpayami", "గంధం సమర్పయామి"), "tap", 1, 6),
 "pushpam":   (L("Pushpam", "పుష్పం"), L("Shower flowers: swipe up three times.", "పుష్పాలు సమర్పించండి: మూడుసార్లు పైకి స్వైప్ చేయండి."), L("pushpaih pujayami", "పుష్పైః పూజయామి"), "shower", 3, 12),
 "dhoopam":   (L("Dhoopam", "ధూపం"), L("Wave the incense: draw three circles.", "ధూపం: మూడు వలయాలు గీయండి."), L("dhoopam aaghrapayami", "ధూపం ఆఘ్రాపయామి"), "drag_circle", 3, 10),
 "deepam":    (L("Deepam", "దీపం"), L("Light the deepam. Tap the wick.", "దీపం వెలిగించండి. వత్తిని తాకండి."), L("deepam darshayami", "దీపం దర్శయామి"), "tap", 1, 8),
 "naivedyam": (L("Naivedyam", "నైవేద్యం"), L("Place the naivedyam before the Lord.", "నైవేద్యం సమర్పించండి."), L("naivedyam samarpayami", "నైవేద్యం సమర్పయామి"), "tap", 1, 10),
 "tambulam":  (L("Tambulam", "తాంబూలం"), L("Offer betel leaves and nuts.", "తాంబూలం సమర్పించండి."), L("tambulam samarpayami", "తాంబూలం సమర్పయామి"), "tap", 1, 6),
 "coconut":   (L("Coconut", "కొబ్బరికాయ"), L("Break the coconut: swipe down firmly.", "కొబ్బరికాయ కొట్టండి: గట్టిగా కిందికి స్వైప్ చేయండి."), L("narikelam samarpayami", "నారికేళం సమర్పయామి"), "swipe_down", 1, 6),
 "bell":      (L("Ghanta", "ఘంటానాదం"), L("Ring the bell: shake your phone (or tap the bell).", "గంట మోగించండి: ఫోన్ ఊపండి (లేదా గంటను తాకండి)."), None, "shake", 3, 5),
 "shankh":    (L("Shankha Nadam", "శంఖనాదం"), L("Blow into the microphone, or press and hold the shankh.", "మైక్‌లోకి ఊదండి లేదా శంఖాన్ని నొక్కి పట్టుకోండి."), None, "blow", 1, 6),
 "aarti":     (L("Nirajanam", "నీరాజనం"), L("Wave the aarti plate in three clockwise circles.", "హారతి పళ్ళెంతో మూడు సవ్య వలయాలు తిప్పండి."), L("nirajanam samarpayami", "నీరాజనం సమర్పయామి"), "drag_circle", 3, 20),
 "mantrapushpam": (L("Mantrapushpam", "మంత్రపుష్పం"), L("Offer flowers with folded hands.", "చేతులు జోడించి మంత్రపుష్పం సమర్పించండి."), L("mantrapushpam samarpayami", "మంత్రపుష్పం సమర్పయామి"), "shower", 1, 15),
 "pradakshina": (L("Pradakshina", "ప్రదక్షిణ"), L("Walk around the Lord three times: swipe around the sanctum.", "మూడు ప్రదక్షిణలు: గర్భగుడి చుట్టూ స్వైప్ చేయండి."), L("pradakshina namaskaran samarpayami", "ప్రదక్షిణ నమస్కారాన్ సమర్పయామి"), "walk_around", 3, 15),
 "namaskaram": (L("Namaskaram", "నమస్కారం"), L("Bow down and offer your prayer.", "సాష్టాంగ నమస్కారం చేసి ప్రార్థించండి."), L("namaskaromi", "నమస్కరోమి"), "tap", 1, 10),
 "closing":   (L("Closing", "ముగింపు"), L("Receive the Lord's blessings.", "స్వామి ఆశీస్సులు స్వీకరించండి."), None, "none", 1, 30),
}

LENGTHS = {
 "nitya5":  (L("5-min Nitya Pooja", "5 నిమిషాల నిత్య పూజ"), 5,
             ["sankalpam", "bell", "deepam", "pushpam", "naivedyam", "aarti", "namaskaram", "closing"]),
 "nitya15": (L("15-min Pooja", "15 నిమిషాల పూజ"), 15,
             ["sankalpam", "dhyanam", "bell", "abhishekam", "gandham", "pushpam", "dhoopam", "deepam",
              "naivedyam", "coconut", "aarti", "shankh", "pradakshina", "namaskaram", "closing"]),
 "shodasha": (L("Shodashopachara Pooja", "షోడశోపచార పూజ"), 35,
             ["sankalpam", "dhyanam", "bell", "avahanam", "asanam", "padyam", "arghyam", "achamaniyam",
              "abhishekam", "vastram", "yagnopavitam", "gandham", "pushpam", "dhoopam", "deepam",
              "naivedyam", "tambulam", "coconut", "aarti", "shankh", "mantrapushpam", "pradakshina",
              "namaskaram", "closing"]),
}

# ------------------------------------------------- Guruswamy voice (28 Nov 2026)
# Every male voice in the app is a pre-rendered Guruswamy MP3 (VOICE-SPEC.md);
# the device TTS no longer speaks. First delivery: the Ayyappa nitya pooja
# vidhanam (36 steps) and the Ayyappa Archana. Each app upachara plays the
# matching step; upacharas with no step (bell, coconut, shankh) have no voice.
GS_STEPS = [  # (n, file slug, app upachara or None, title en, title te, action)
 (1, "prarthana", None, "Prarthana", "ప్రార్థన", "none"),
 (2, "achamanam", None, "Achamanam", "ఆచమనం", "none"),
 (3, "deeparadhana", "deepam", "Deeparadhana", "దీపారాధన", "tap"),
 (4, "pranayamam", None, "Pranayamam", "ప్రాణాయామం", "none"),
 (5, "sankalpam", "sankalpam", "Sankalpam", "సంకల్పం", "tap"),
 (6, "ganapathi-dhyanam", None, "Ganapathi Dhyanam", "గణపతి ధ్యానం", "none"),
 (7, "punah-sankalpam", None, "Punah Sankalpam", "పునః సంకల్పం", "none"),
 (8, "dhyanam", "dhyanam", "Dhyanam", "ధ్యానం", "tap"),
 (9, "avahanam", "avahanam", "Avahanam", "ఆవాహనం", "tap"),
 (10, "asanam", "asanam", "Asanam", "ఆసనం", "tap"),
 (11, "padyam", "padyam", "Padyam", "పాద్యం", "tap"),
 (12, "arghyam", "arghyam", "Arghyam", "అర్ఘ్యం", "tap"),
 (13, "achamaniyam", "achamaniyam", "Achamaniyam", "ఆచమనీయం", "tap"),
 (14, "madhuparkam", None, "Madhuparkam", "మధుపర్కం", "none"),
 (15, "panchamruta-snanam", "abhishekam", "Panchamruta Snanam", "పంచామృత స్నానం", "pour"),
 (16, "shuddhodaka-snanam", None, "Shuddhodaka Snanam", "శుద్ధోదక స్నానం", "none"),
 (17, "vastram", "vastram", "Vastram", "వస్త్రం", "tap"),
 (18, "yajnopaveetam", "yagnopavitam", "Yajnopaveetam", "యజ్ఞోపవీతం", "tap"),
 (19, "parimala-dravyani", "gandham", "Parimala Dravyani", "పరిమళ ద్రవ్యాణి", "tap"),
 (20, "akshatalu", None, "Akshatalu", "అక్షతలు", "none"),
 (21, "anga-pooja", None, "Anga Pooja", "అంగ పూజ", "none"),
 (22, "moolamantram", None, "Moola Mantram", "మూల మంత్రం", "none"),
 (23, "namaskaram", "namaskaram", "Namaskaram", "నమస్కారం", "tap"),
 (24, "pushpam-archana", "pushpam", "Pushpam, Archana", "పుష్పం, అర్చన", "shower"),
 (25, "dhoopam", "dhoopam", "Dhoopam", "ధూపం", "drag_circle"),
 (26, "deepam", None, "Deepam", "దీపం", "none"),
 (27, "naivedyam", "naivedyam", "Naivedyam", "నైవేద్యం", "tap"),
 (28, "tambulam", "tambulam", "Tambulam", "తాంబూలం", "tap"),
 (29, "neerajanam", "aarti", "Neerajanam", "నీరాజనం", "drag_circle"),
 (30, "pancharatna-namaskaram", None, "Pancharatna Namaskaram", "పంచరత్న నమస్కారం", "none"),
 (31, "mantrapushpam", "mantrapushpam", "Mantrapushpam", "మంత్రపుష్పం", "shower"),
 (32, "pradakshina", "pradakshina", "Pradakshina", "ప్రదక్షిణ", "walk_around"),
 (33, "kshama-prarthana", None, "Kshama Prarthana", "క్షమా ప్రార్థన", "none"),
 (34, "sharanu-ghosha", None, "Sharanu Ghosha", "శరణు ఘోష", "none"),
 (35, "udvasanam", None, "Udvasanam", "ఉద్వాసనం", "none"),
 (36, "ending", "closing", "Closing", "ముగింపు", "none"),
]
GS_BY_UPACHARA = {"ayyappa": {u: n for (n, _, u, *_r) in GS_STEPS if u}}

# Step 24 (Pushpam, the 108-name Archana) plays ONLY inside the Guruswamy
# Nitya Pooja (founder's repetition guard, 29 Nov 2026); the short poojas
# use the 16-name Archana instead.
NITYA_ONLY = {24}

# Every god's everyday flow runs on the Ayyappa template (founder, 29 Nov
# 2026): the same Guruswamy step numbers and track ids, audio.gs.<god>.*
# (tool/gs_slots.py puts the slots in the manifest). A slot is wired as soon
# as its MP3 is in the repo; until then the step shows its text silently.
UP_TO_STEP = {u: n for (n, _, u, *_r) in GS_STEPS if u}

def gs(did, slot):
    """manifest:// ref of god [did]'s Guruswamy slot once its MP3 exists, else None."""
    tid = f"audio.gs.{did}.{slot}"
    t = MANIFEST.get(tid)
    return rec(tid) if t and (ROOT.parent.parent / t["file"]).exists() else None

def gs_voice(did, u):
    n = UP_TO_STEP.get(u)
    if n in NITYA_ONLY:
        n = None
    return (gs(did, f"step_{n:02d}") if n else None) or f"placeholder://audio/voiceguide/{u}"

def add_split(did, st):
    """Sankalpam: 05a, the gotram-and-name pause, 05b (founder decision,
    28 Nov 2026). The app falls back to the whole step 05 until both halves
    are bundled."""
    a, b, pr = gs(did, "step_05a"), gs(did, "step_05b"), gs(did, "step_05_prompt")
    # 05a and the prompt are god-neutral (shared files); 05b is the god's own
    # half and joins the moment its render lands.
    # Ayyappa only: Swamiye Saranam Ayyappa x3 opens the Sankalpam (founder,
    # 29 Nov 2026, 16:01 MST: openings only, never inside a step).
    op = gs(did, "opening")
    if st["upachara"] == "sankalpam" and a:
        st["voiceSplit"] = {**({"opening": op} if op else {}), "beforeName": a, **({"afterName": b} if b else {}), **({"prompt": pr} if pr else {})}
        # The step lasts 05a + prompt + the 5.0 s name pause + 05b.
        if did != "ayyappa":
            st["autoDurationSec"] = round(sum(MANIFEST[f"audio.gs.{did}.{x}"]["duration_sec"] for x in ("opening", "step_05a", "step_05b", "step_05_prompt")
                                              if gs(did, x)) + 5.0, 2)

LISTEN = L("Listen to Guruswamy and follow along.", "గురుస్వామి చెప్పినట్లు అనుసరించండి.")

def guruswamy_pooja(deity):
    steps = []
    for n, slug, u, en, te, action in GS_STEPS:
        tid = f"audio.gs.{deity['id']}.step_{n:02d}"
        known = u in U
        st = {"upachara": u if known else slug.replace("-", "_"), "title": L(en, te),
              "instruction": U[u][1] if known else LISTEN, "mantra": {"en": "", "te": ""},
              "voice": rec(tid), "action": action, "target": U[u][4] if known and action != "none" else 1,
              "autoDurationSec": max(5, MANIFEST[tid]["duration_sec"])}
        if u == "abhishekam":
            st["options"] = deity["liquids"]
        add_split(deity["id"], st)
        steps.append(st)
    mins = round(sum(s["autoDurationSec"] for s in steps) / 60)
    return {"id": "guruswamy_nitya", "name": L(f"Nitya Pooja with Guruswamy ({mins} min)", f"గురుస్వామితో నిత్య పూజ ({mins} నిమిషాలు)"),
            "lengthMin": mins, "steps": steps}

def pooja(deity, pid):
    name, mins, ids = LENGTHS[pid]
    steps = []
    for u in ids:
        title, instr, suffix, action, target, auto = U[u]
        mantra = {"en": "", "te": ""}
        if u == "dhyanam":
            mantra = deity["dhyana"]
        elif suffix:
            mantra = {"en": f'{deity["mantra"]["en"]} — {suffix["en"]}', "te": f'{deity["mantra"]["te"]} {suffix["te"]}'}
        st = {"upachara": u, "title": title, "instruction": instr, "mantra": mantra,
              "voice": gs_voice(deity["id"], u), "action": action, "target": target,
              "autoDurationSec": auto}
        # Founder brief, 29 Nov 2026 (D13): the Archana pooja's timings are
        # the real ones. Sankalpam = 05a + prompt + 5.0 s pause + 05b as
        # measured (96.46 s); the Pushpam step speaks step 31 (17.59 s),
        # since step 24 is Nitya-only.
        if pid == "nitya5" and deity["id"] == "ayyappa" and u == "sankalpam":
            st["autoDurationSec"] = 96.46
        if pid == "nitya5" and gs(deity["id"], "step_31"):
            if u == "pushpam":
                # Founder, 29 Nov 2026 15:16 UTC: Guruswamy's step 31
                # (Mantrapushpam) is this step's voice; no silent step.
                # One-file-once holds per session (nitya5 has no step 31).
                st["voice"] = gs(deity["id"], "step_31")
                st["autoDurationSec"] = MANIFEST[f"audio.gs.{deity['id']}.step_31"]["duration_sec"] if deity["id"] != "ayyappa" else 17.59
        if u == "abhishekam":
            st["options"] = deity["liquids"]
        add_split(deity["id"], st)
        steps.append(st)
    return {"id": pid, "name": name, "lengthMin": mins, "steps": steps}

DEITIES = [
 dict(id="ayyappa", name=L("Swamy Ayyappa", "స్వామి అయ్యప్ప", ta="சுவாமி ஐயப்பன்", ml="സ്വാമി അയ്യപ്പൻ"),
      epithet=L("Hariharasutha, Dharma Sastha", "హరిహరసుతుడు, ధర్మశాస్త"),
      greeting=L("Swamiye Saranam Ayyappa", "స్వామియే శరణం అయ్యప్ప", ta="சுவாமியே சரணம் ஐயப்பா", ml="സ്വാമിയേ ശരണം അയ്യപ്പാ"),
      weekdays=[], colors={"primary": "#1B1A3A", "accent": "#D4AF37"}, glyph="అ",
      mantra=L("Om Sri Dharma Sasthre Namaha", "ఓం శ్రీ ధర్మశాస్త్రే నమః"),
      dhyana=L("Bhutanatha sadananda sarvabhuta dayapara, raksha raksha mahabaho shastre tubhyam namo namah",
               "భూతనాథ సదానంద సర్వభూత దయాపర । రక్ష రక్ష మహాబాహో శాస్త్రే తుభ్యం నమో నమః ॥"),
      liquids=["water", "milk", "panchamrutam", "ghee"],
      closing={"type": "curtains", "audio": "placeholder://audio/ayyappa/harivarasanam",
               "name": L("Harivarasanam — Nada closes", "హరివరాసనం — నడ మూసివేత")},
      alankarams=[{"id": "daily", "name": L("Daily", "నిత్య")}, {"id": "mandala", "name": L("Mandala Kalam", "మండల కాలం"), "season": "ayyappa_mandala_2026"},
                  {"id": "thiruvabharanam", "name": L("Thiruvabharanam (Makaravilakku)", "తిరువాభరణం (మకరవిళక్కు)"), "season": "ayyappa_mandala_2026"}],
      peaks=[{"id": "makara_jyothi_2027", "name": L("Makara Jyothi", "మకర జ్యోతి"), "startsAt": "2027-01-14T18:30:00+05:30", "durationMin": 45}],
      chantings=["harivarasanam", "ayyappa_saranam_108"], stotras=["ayyappa_saranam_108", "harivarasanam", "maladharana_mantram"],
      bhajans=["ayyappa_saranaghosham", "ayyappa_padi_ghosham", "ayyappa_swamy_namavali"]),
 dict(id="ganapathy", name=L("Sri Ganapathy", "శ్రీ గణపతి"), epithet=L("Vighneswara", "విఘ్నేశ్వరుడు"),
      greeting=L("Om Gam Ganapataye Namaha", "ఓం గం గణపతయే నమః"), weekdays=[3], colors={"primary": "#7A2E0E", "accent": "#E39B2D"}, glyph="గ",
      mantra=L("Om Sri Mahaganadhipataye Namaha", "ఓం శ్రీ మహాగణాధిపతయే నమః"),
      dhyana=L("Shuklambaradharam vishnum shashivarnam chaturbhujam, prasanna vadanam dhyayet sarva vighnopashantaye",
               "శుక్లాంబరధరం విష్ణుం శశివర్ణం చతుర్భుజమ్ । ప్రసన్నవదనం ధ్యాయేత్ సర్వవిఘ్నోపశాంతయే ॥"),
      liquids=["water", "milk", "panchamrutam"], closing={"type": "aarti", "audio": "placeholder://audio/ganapathy/mangala_aarti", "name": L("Mangala Aarti", "మంగళ హారతి")},
      alankarams=[{"id": "daily", "name": L("Daily", "నిత్య")}], peaks=[], chantings=["ganapathy_ashtottaram"], stotras=[], bhajans=[]),
 dict(id="shiva", name=L("Lord Shiva", "శ్రీ శివుడు"), epithet=L("Parameswara", "పరమేశ్వరుడు"),
      greeting=L("Om Namah Shivaya", "ఓం నమః శివాయ"), weekdays=[1], colors={"primary": "#22313F", "accent": "#C9A227"}, glyph="శి",
      mantra=L("Om Namah Shivaya", "ఓం నమః శివాయ"),
      dhyana=L("Dhyayen nityam mahesham rajatagiri nibham charu chandravatamsam",
               "ధ్యాయేన్నిత్యం మహేశం రజతగిరినిభం చారుచంద్రావతంసం"),
      liquids=["water", "milk", "panchamrutam", "bilva_water"], closing={"type": "aarti", "audio": "placeholder://audio/shiva/aarti", "name": L("Mangala Aarti", "మంగళ హారతి")},
      alankarams=[{"id": "daily", "name": L("Daily", "నిత్య")}], peaks=[], chantings=["lingashtakam", "maha_mrityunjaya"], stotras=["maha_mrityunjaya"], bhajans=[]),
 dict(id="venkateswara", name=L("Sri Venkateswara", "శ్రీ వేంకటేశ్వరుడు"), epithet=L("Srinivasa, Govinda", "శ్రీనివాసుడు, గోవిందుడు"),
      greeting=L("Om Namo Venkatesaya", "ఓం నమో వేంకటేశాయ"), weekdays=[6], colors={"primary": "#3B1E54", "accent": "#D4AF37"}, glyph="వేం",
      mantra=L("Om Namo Venkatesaya", "ఓం నమో వేంకటేశాయ"),
      dhyana=L("Shantakaram bhujagashayanam padmanabham suresham", "శాంతాకారం భుజగశయనం పద్మనాభం సురేశం"),
      liquids=["water", "milk", "panchamrutam"], closing={"type": "aarti", "audio": "placeholder://audio/venkateswara/aarti", "name": L("Mangala Aarti", "మంగళ హారతి")},
      alankarams=[{"id": "daily", "name": L("Daily", "నిత్య")}, {"id": "rama", "name": L("Sri Rama", "శ్రీ రామ")}, {"id": "krishna", "name": L("Sri Krishna", "శ్రీ కృష్ణ")}, {"id": "satyanarayana", "name": L("Satyanarayana", "సత్యనారాయణ")}],
      peaks=[], chantings=["vishnu_sahasranamam"], stotras=["vishnu_sahasranamam"], bhajans=[]),
 dict(id="lakshmi", name=L("Sri Mahalakshmi", "శ్రీ మహాలక్ష్మి"), epithet=L("Sri Devi", "శ్రీదేవి"),
      greeting=L("Om Sri Mahalakshmyai Namaha", "ఓం శ్రీ మహాలక్ష్మ్యై నమః"), weekdays=[5], colors={"primary": "#7B1A3A", "accent": "#E8B84A"}, glyph="ల",
      mantra=L("Om Sri Mahalakshmyai Namaha", "ఓం శ్రీ మహాలక్ష్మ్యై నమః"),
      dhyana=L("Padmasana padmakare sarva lokaika pujite", "పద్మాసనే పద్మకరే సర్వలోకైక పూజితే"),
      liquids=["water", "milk", "panchamrutam"], closing={"type": "aarti", "audio": "placeholder://audio/lakshmi/aarti", "name": L("Mangala Aarti", "మంగళ హారతి")},
      alankarams=[{"id": "daily", "name": L("Daily", "నిత్య")}], peaks=[], chantings=["lalitha_sahasranamam"], stotras=[], bhajans=[]),
 dict(id="durga", name=L("Sri Durga Devi", "శ్రీ దుర్గాదేవి"), epithet=L("Kanaka Durga, Lalitha", "కనకదుర్గ, లలిత"),
      greeting=L("Om Sri Durgayai Namaha", "ఓం శ్రీ దుర్గాయై నమః"), weekdays=[5], colors={"primary": "#8B1E1E", "accent": "#E0A526"}, glyph="దు",
      mantra=L("Om Sri Durgayai Namaha", "ఓం శ్రీ దుర్గాయై నమః"),
      dhyana=L("Sarva mangala mangalye shive sarvartha sadhike", "సర్వమంగళ మాంగల్యే శివే సర్వార్థ సాధికే"),
      liquids=["water", "milk", "panchamrutam", "turmeric_water"], closing={"type": "aarti", "audio": "placeholder://audio/durga/aarti", "name": L("Mangala Aarti", "మంగళ హారతి")},
      alankarams=[{"id": "daily", "name": L("Daily", "నిత్య")}], peaks=[], chantings=["lalitha_sahasranamam"], stotras=["lalitha_sahasranamam"], bhajans=[]),
 dict(id="hanuman", name=L("Sri Hanuman", "శ్రీ ఆంజనేయస్వామి"), epithet=L("Anjaneya, Maruti", "ఆంజనేయుడు, మారుతి"),
      greeting=L("Jai Sri Ram, Jai Hanuman", "జై శ్రీరామ్, జై హనుమాన్"), weekdays=[2, 6], colors={"primary": "#8A2D0A", "accent": "#F08A24"}, glyph="హ",
      mantra=L("Om Sri Anjaneyaya Namaha", "ఓం శ్రీ ఆంజనేయాయ నమః"),
      dhyana=L("Manojavam maruta tulya vegam jitendriyam buddhimatam varishtam", "మనోజవం మారుత తుల్యవేగం జితేంద్రియం బుద్ధిమతాం వరిష్ఠమ్"),
      liquids=["water", "milk", "sindoor_oil"], closing={"type": "aarti", "audio": "placeholder://audio/hanuman/aarti", "name": L("Mangala Aarti", "మంగళ హారతి")},
      alankarams=[{"id": "daily", "name": L("Daily", "నిత్య")}], peaks=[], chantings=["hanuman_chalisa"], stotras=["hanuman_chalisa"], bhajans=[]),
 dict(id="subrahmanya", name=L("Sri Subrahmanya", "శ్రీ సుబ్రహ్మణ్యస్వామి"), epithet=L("Kartikeya, Murugan", "కార్తికేయుడు, షణ్ముఖుడు"),
      greeting=L("Om Saravanabhava", "ఓం శరవణభవ"), weekdays=[2], colors={"primary": "#5A1A0E", "accent": "#D98E04"}, glyph="సు",
      mantra=L("Om Sri Subrahmanyaya Namaha", "ఓం శ్రీ సుబ్రహ్మణ్యాయ నమః"),
      dhyana=L("Shadananam kumkuma raktavarnam mahamatim divya mayura vahanam", "షడాననం కుంకుమ రక్తవర్ణం మహామతిం దివ్య మయూర వాహనమ్"),
      liquids=["water", "milk", "panchamrutam"], closing={"type": "aarti", "audio": "placeholder://audio/subrahmanya/aarti", "name": L("Mangala Aarti", "మంగళ హారతి")},
      alankarams=[{"id": "daily", "name": L("Daily", "నిత్య")}], peaks=[], chantings=[], stotras=[], bhajans=[]),
]


# Daily ritual data per god (DAILY RITUALS): purpose line for the Sankalpam,
# Suprabhatam, archana names (full + short count), evening chant.
RITUALS = {
 "ayyappa": {"purpose": L("for the strength to keep my vows and the well-being of my family", "మమ వ్రత నియమ పాలన శక్తి సిద్ధ్యర్థం, సకుటుంబస్య క్షేమ స్థైర్య సిద్ధ్యర్థం"),
             "suprabhatam": None, "archana": "ayyappa_saranam_108", "shortCount": 16, "eveningChant": "harivarasanam", "afterArchana": ["harivarasanam"]},
 "ganapathy": {"purpose": L("for the removal of all obstacles and success in every good undertaking", "సర్వ విఘ్న నివారణార్థం, సర్వ కార్య సిద్ధ్యర్థం"),
               "suprabhatam": None, "archana": "ganapathy_ashtottaram", "shortCount": 16, "eveningChant": "ganapathy_ashtottaram",
               # Founder, 29 Nov 2026: the Ganapathy signature song after the
               # Wednesday Archana. Plays once its recording is bundled.
               "afterArchana": ["om_gam_ganapataye"]},
 "shiva": {"purpose": L("for peace of mind and freedom from sorrow", "మనశ్శాంతి సిద్ధ్యర్థం, సర్వ దుఃఖ నివారణార్థం"),
           "suprabhatam": None, "archana": "shiva_ashtottaram", "shortCount": 16, "eveningChant": "lingashtakam", "afterArchana": ["lingashtakam"]},
 "venkateswara": {"purpose": L("for prosperity and the protection of my family", "సకుటుంబస్య ఐశ్వర్యాభివృద్ధ్యర్థం, రక్షణ సిద్ధ్యర్థం"),
                  "suprabhatam": "venkateswara_suprabhatam", "archana": "venkateswara_ashtottaram", "shortCount": 16, "eveningChant": "vishnu_sahasranamam", "afterArchana": ["vishnu_sahasranamam"]},
 "lakshmi": {"purpose": L("for prosperity and auspiciousness in my home", "గృహే ఐశ్వర్య మంగళాభివృద్ధ్యర్థం"),
             "suprabhatam": None, "archana": "lakshmi_ashtottaram", "shortCount": 16, "eveningChant": "lalitha_sahasranamam", "afterArchana": ["lakshmi_aarti", "lalitha_sahasranamam"]},
 "durga": {"purpose": L("for protection from all dangers and courage in every difficulty", "సర్వాపన్నివారణార్థం, ధైర్య సిద్ధ్యర్థం"),
           "suprabhatam": None, "archana": "durga_ashtottaram", "shortCount": 16, "eveningChant": "lalitha_sahasranamam", "afterArchana": ["lakshmi_aarti", "lalitha_sahasranamam"]},
 "hanuman": {"purpose": L("for strength, courage and freedom from fear", "బల ధైర్య సిద్ధ్యర్థం, సర్వ భయ నివారణార్థం"),
             "suprabhatam": None, "archana": "hanuman_ashtottaram", "shortCount": 16, "eveningChant": "hanuman_chalisa", "afterArchana": ["hanuman_chalisa"]},
 "subrahmanya": {"purpose": L("for good health and victory over difficulties", "ఆరోగ్య సిద్ధ్యర్థం, సర్వ కష్ట నివారణార్థం"),
                 "suprabhatam": None, "archana": "subrahmanya_ashtottaram", "shortCount": 16, "eveningChant": None},
 "sai_baba": {"purpose": L("for faith and patience (shraddha and saburi)", "శ్రద్ధా సబూరీ సిద్ధ్యర్థం"),
              "suprabhatam": None, "archana": "sai_baba_ashtottaram", "shortCount": 16, "eveningChant": "sai_baba_namajapam", "afterArchana": ["guru_stotram", "sai_saranam"]},
 "surya": {"purpose": L("for long life, good health and a bright mind", "ఆయురారోగ్య తేజస్సిద్ధ్యర్థం"),
           "suprabhatam": None, "morningChant": "aditya_hridayam", "morningOffering": "arghyam",
           "archana": "surya_dwadasa_namavali", "shortCount": 12, "eveningChant": "surya_dwadasa_namavali"},
}

# Founder, 29 Nov 2026: every everyday Archana opens with the god's moola
# mantram, chanted. One-line stotra packs (moola_mantram_<god>); the
# recording plays where one exists (Shiva today), otherwise the line is
# shown silently and its Guruswamy file is on the text request list.
MOOLA = {
 "shiva": ("ఓం నమః శివాయ", "Om Namah Shivaya", L("Salutations to Shiva", "శివునికి నమస్కారం")),
 "hanuman": ("ఓం హనుమతే నమః", "Om Hanumate Namah", L("Salutations to Hanuman", "హనుమంతునికి నమస్కారం")),
 "ganapathy": ("ఓం గం గణపతయే నమః", "Om Gam Ganapataye Namah", L("Salutations to Ganapathy", "గణపతికి నమస్కారం")),
 "sai_baba": ("ఓం సాయి రామ్", "Om Sai Ram", L("Om, Sai Ram", "ఓం సాయి రామ్")),
 "lakshmi": ("ఓం శ్రీం మహాలక్ష్మ్యై నమః", "Om Shreem Mahalakshmyai Namah", L("Salutations to Mahalakshmi", "మహాలక్ష్మికి నమస్కారం")),
 "venkateswara": ("ఓం నమో వేంకటేశాయ", "Om Namo Venkatesaya", L("Salutations to Venkatesa", "వేంకటేశునికి నమస్కారం")),
 "surya": ("ఓం సూర్యాయ నమః", "Om Suryaya Namah", L("Salutations to Surya", "సూర్యునికి నమస్కారం")),
 # Founder-chosen, 29 Nov 2026 (Telugu as given by Sharath).
 "durga": ("ఓం దుం దుర్గాయై నమః", "Om Dum Durgayai Namah", L("Salutations to Durga", "దుర్గకు నమస్కారం")),
 "subrahmanya": ("ఓం శరవణభవాయ నమః", "Om Saravanabhavaya Namah", L("Salutations to Saravanabhava (Subrahmanya)", "శరవణభవునికి నమస్కారం")),
 "ayyappa": ("స్వామియే శరణం అయ్యప్ప", "Swamiye Saranam Ayyappa", L("Swamy, you are my refuge, Ayyappa", "స్వామీ, నీవే శరణం, అయ్యప్పా")),
}
for _g in MOOLA:
    RITUALS[_g]["moolaMantram"] = f"moola_mantram_{_g}"

# ------------------------------------------------- recordings (assets/audio/manifest.json)
# Every free-licensed / CC-BY recording in the manifest is wired here. The app
# plays one only when its MP3 is bundled; otherwise the item stays on the
# flagged TTS placeholder (recording-only songs are hidden until then).
MANIFEST = {t["id"]: t for t in json.loads((ROOT.parent / "audio/manifest.json").read_text(encoding="utf-8"))["tracks"]}

def rec(tid):
    assert tid in MANIFEST, tid
    return f"manifest://{tid}"

def lic(tid):
    t = MANIFEST[tid]
    return {"holder": t["artist"], "license": t["license"], "source": t.get("source_page") or t["source_url"], "track": tid}

# Recordings that ARE the stotra (primary first, then alternate renditions).
RECORDED = {
 "lingashtakam": ["audio.free.lingashtakam"],
 # ayyappa_saranam_108: no whole-stotra recording on purpose. Guruswamy's
 # 108-name file is the same audio as Nitya Pooja step 24 and is never
 # queued as a separate track (founder's sequence contract, 29 Nov 2026);
 # the daily Archana is the 16-name recording below.
 "hanuman_chalisa": ["audio.cc.hanuman_chalisa"],
 # Build-21 N6: the alternate renditions (harivarasanam_alt,
 # vishnu_sahasranamam_alt, lalitha_sahasranamam_alt, the Lalitha peetika)
 # are not bundled (app size, 29 Nov 2026), so they are gone from the
 # manifest and from here: no track the build cannot play.
 "harivarasanam": ["audio.cc.harivarasanam_sailaja"],
 "vishnu_sahasranamam": ["audio.cc.vishnu_sahasranamam"],
 "lalitha_sahasranamam": ["audio.cc.lalitha_sahasranamam"],
 "gayatri_mantra": ["audio.free.gayatri_mantra"],
 "maha_mrityunjaya": ["audio.free.maha_mrityunjaya"],
 # Founder, 1 Dec 2026: one 108-name cycle cut from the Sai Ashtottara loop
 # plays EVERYWHERE the Sai Ashtottaram appears (Grantham, Thursday ritual
 # Archana, sanctum Archana, My God -> Chanting, Bhajans). One file, no variants.
 "sai_baba_ashtottaram": ["audio.cc.sai_ashtottaram"],
}

# Short-form archana recordings (the ritual's Short 16), Guruswamy: each
# god's audio.gs.<god>.archana_16 once its file lands.
SHORT_RECORDING = {"ayyappa_saranam_108": "audio.gs.ayyappa.archana_16"}
for _g, _r in RITUALS.items():
    if _r.get("archana") and gs(_g, "archana_16"):
        SHORT_RECORDING[_r["archana"]] = f"audio.gs.{_g}.archana_16"
# Moola mantram: Guruswamy's render (Puppy, 29 Nov 2026), x3, for every god.
# Shiva's old 5 s library japa loop is replaced, not kept as an alternate.
for _g in MOOLA:
    if gs(_g, "moola_mantram"):
        RECORDED[f"moola_mantram_{_g}"] = [f"audio.gs.{_g}.moola_mantram"]
# Wednesday's after-Archana song, Om Gam Ganapataye Namah (founder-confirmed),
# is Ganesha's moola mantram render (founder brief, 29 Nov 2026).
if gs("ganapathy", "moola_mantram"):
    RECORDED["om_gam_ganapataye"] = ["audio.gs.ganapathy.moola_mantram"]

# Closing chant / aarti per god (the pooja closing and the ritual's aarti
# step). The Sanskrit aarti is a Govinda aarti, so it goes to Venkateswara
# only; other gods keep their placeholder until their aarti is recorded.
CLOSING = {
 "ayyappa": "audio.cc.harivarasanam_sailaja",
 "lakshmi": "audio.free.lakshmi_aarti",
 "durga": "audio.free.lakshmi_aarti",
 "venkateswara": "audio.free.aarti_sanskrit_female",
}

def closing(d):
    c = dict(d["closing"])
    if d["id"] in CLOSING:
        c["audio"] = rec(CLOSING[d["id"]])
    return c


EXTRA_BHAJANS = {"venkateswara": ["govinda_namalu", "hare_rama_maha_mantra"], "shiva": ["shiva_panchakshari"],
                 "hanuman": ["sri_rama_jaya_rama"], "ganapathy": ["om_gam_ganapataye"],
                 "subrahmanya": ["haro_hara", "subrahmanya_ahvanam"], "lakshmi": ["lakshmi_aarti"], "durga": ["lakshmi_aarti"]}

# Founder decision, 29 Nov 2026 (bhajans reset): the Bhajans tab holds only
# the recordings delivered in PR 1. A bhajan without a bundled recording is
# not shipped (no TTS-read bhajans, no placeholder tracks).
# Bhajan verification (30 Nov 2026, audits/BHAJAN-VERIFICATION-2026-11-30.md):
# shiva_panchakshari (one 5 s "Om Namah Shivaya" clip) and sai_telugu_songs
# (a 64-min Sai Ashtottara Namavali loop, not songs) are out of Bhajans.
SHIPPED_BHAJANS = {"guru_stotram", "sai_saranam", "sai_baba_chalisa", "lakshmi_aarti", "subrahmanya_ahvanam"}

def keep_bhajans(ids):
    return [b for b in ids if b in SHIPPED_BHAJANS]

for d in DEITIES:
    write(f"deities/{d['id']}.json", {
        "schema": "kalpam.deity/1", "id": d["id"], "version": 1, "updatedAt": DATE, "minAppVersion": "1.0.0",
        "name": d["name"], "epithet": d["epithet"], "greeting": d["greeting"], "weekdays": d["weekdays"],
        "colors": d["colors"], "idolGlyph": d["glyph"],
        "art": {"icon": f"placeholder://art/{d['id']}/icon", "hero": f"placeholder://art/{d['id']}/hero"},
        "sanctum": {"sceneId": f"sanctum_{d['id']}", "defaultAlankaram": "daily", "alankarams": d["alankarams"],
                    "closing": closing(d), "abhishekamLiquids": d["liquids"], "peakEvents": d["peaks"]},
        "poojas": [pooja(d, p) for p in LENGTHS] + ([guruswamy_pooja(d)] if d["id"] in GS_BY_UPACHARA else []),
        "chantings": d["chantings"],
        "stotras": list(dict.fromkeys(d["stotras"] + [x for x in (RITUALS[d["id"]].get(k) for k in ("archana", "suprabhatam", "eveningChant")) if x] + [x for x in RITUALS[d["id"]].get("afterArchana", []) if x in RECORDED])),
        "bhajans": keep_bhajans(d["bhajans"] + EXTRA_BHAJANS.get(d["id"], [])),
        "rituals": RITUALS[d["id"]],
        "status": "complete" if d["id"] == "ayyappa" else "phase_a_minimum",
    })

# --------------------------------------------------------------- stotras

# Recordings played ONLY by the Grantham chant player (audio.grantham), never
# by a ritual, the sanctum Archana or the Bhajans tab. Empty: the Sai
# Ashtottaram cycle was Grantham-only for an hour, then the founder put it on
# every surface (RECORDED above, 1 Dec 2026).
GRANTHAM_ONLY = {}
# Measured starts (s) of the pack's lines in that recording (speech
# recognition word timings, captures/bhajan-verification/SAI-ASHTOTTARAM-CYCLE.md).
GRANTHAM_CUES = {"sai_baba_ashtottaram": [0.0, 8.16, 14.76, 23.40, 30.60, 39.14, 46.04, 52.70, 58.98,
                                          67.20, 73.30, 78.96,  # names 10-12: estimated (glued recognition words)
                                          84.46, 91.62, 97.82, 104.98,
                                          111.98]}  # end of name 16 = name 17 starts

def stotra(sid, title, deities, cat, days, source, lines, complete=False):
    recs = RECORDED.get(sid, []) + ([GRANTHAM_ONLY[sid]] if sid in GRANTHAM_ONLY else [])
    cues = GRANTHAM_CUES.get(sid)
    rows = []
    for i, (te, tr, m) in enumerate(lines):
        row = {"id": f"l{i+1}", "te": te, "translit": tr, "meaning": m}
        if cues and i + 1 < len(cues):
            row["tSung"] = [round(cues[i] * 1000), round(cues[i + 1] * 1000)]
        rows.append(row)
    write(f"stotras/{sid}.json", {"schema": "kalpam.stotra/1", "id": sid, "version": 1, "title": title,
        "deityIds": deities, "category": cat, "parayanamDays": days, "source": source, "verifiedBy": None,
        "complete": complete,
        "audio": {"sung": rec(RECORDED[sid][0]) if sid in RECORDED else f"placeholder://audio/stotra/{sid}/sung",
                  **({"short": rec(SHORT_RECORDING[sid])} if sid in SHORT_RECORDING else {}),
                  **({"grantham": rec(GRANTHAM_ONLY[sid])} if sid in GRANTHAM_ONLY else {}),
                  "alternates": [rec(x) for x in RECORDED.get(sid, [])[1:]], "learn": f"placeholder://audio/stotra/{sid}/learn"},
        **({"license": [lic(x) for x in recs]} if recs else ({"license": [lic(SHORT_RECORDING[sid])]} if sid in SHORT_RECORDING else {})),
        "lines": rows})

SAR = [
 ("స్వామియే శరణం అయ్యప్ప", "Swamiye saranam Ayyappa", L("Lord, you are my refuge, Ayyappa", "స్వామీ, నీవే నాకు శరణు")),
 ("హరిహర సుతనే శరణం అయ్యప్ప", "Harihara sutane saranam Ayyappa", L("Son of Hari and Hara, my refuge", "హరిహరుల పుత్రుడా, శరణు")),
 ("అన్నదాన ప్రభువే శరణం అయ్యప్ప", "Annadana prabhuve saranam Ayyappa", L("Lord of food-giving, my refuge", "అన్నదాన ప్రభువా, శరణు")),
 ("ఆరియంగావు అయ్యావే శరణం అయ్యప్ప", "Ariyangavu ayyave saranam Ayyappa", L("Lord of Ariyankavu, my refuge", "ఆరియంగావు స్వామీ, శరణు")),
 ("అచ్చన్‌కోవిల్ అరసే శరణం అయ్యప్ప", "Achankovil arase saranam Ayyappa", L("King of Achankovil, my refuge", "అచ్చన్‌కోవిల్ రాజా, శరణు")),
 ("కుళత్తుపుళ బాలకనే శరణం అయ్యప్ప", "Kulathupuzha balakane saranam Ayyappa", L("Child-Lord of Kulathupuzha, my refuge", "కుళత్తుపుళ బాలకా, శరణు")),
 ("ఎరుమేలి శాస్తావే శరణం అయ్యప్ప", "Erumeli sasthave saranam Ayyappa", L("Sastha of Erumeli, my refuge", "ఎరుమేలి శాస్తా, శరణు")),
 ("వావర్ స్వామియే శరణం అయ్యప్ప", "Vavar swamiye saranam Ayyappa", L("Vavar Swamy, my refuge", "వావర్ స్వామీ, శరణు")),
 ("కన్నిమూల గణపతి భగవానే శరణం అయ్యప్ప", "Kannimoola Ganapathi bhagavane saranam Ayyappa", L("Lord Ganapathi of Kannimoola, my refuge", "కన్నిమూల గణపతీ, శరణు")),
 ("మాళికప్పురత్తు మంజమ్మ దేవియే శరణం అయ్యప్ప", "Malikappurathu Manjamma deviye saranam Ayyappa", L("Devi Manjamma of Malikappuram, my refuge", "మాళికప్పురం మంజమ్మ దేవీ, శరణు")),
 ("పదునెట్టాంపడియే శరణం అయ్యప్ప", "Pathinettampadiye saranam Ayyappa", L("The holy eighteen steps, my refuge", "పవిత్ర పదునెట్టాంపడీ, శరణు")),
 ("మకరజ్యోతియే శరణం అయ్యప్ప", "Makarajyothiye saranam Ayyappa", L("The Makara Jyothi, my refuge", "మకరజ్యోతీ, శరణు")),
]
stotra("ayyappa_saranam_108", L("Ayyappa 108 Saranams", "అయ్యప్ప 108 శరణాలు", ta="ஐயப்பன் 108 சரணம்", ml="അയ്യപ്പ 108 ശരണം"), ["ayyappa"], "saranam", [3],
       "Traditional Sabarimala saranaghosham (public domain). Sample of 12; full 108 pending verification.", SAR)
stotra("harivarasanam", L("Harivarasanam", "హరివరాసనం"), ["ayyappa"], "keertana", [],
       "Kumbakudi Kulathur Iyer (1920s, public domain lyric). Recording must be commissioned.", [
 ("హరివరాసనం విశ్వమోహనం", "Harivarasanam vishwamohanam", L("Seated on the lion throne, enchanter of the universe", "సింహాసనాసీనుడు, విశ్వమోహనుడు")),
 ("హరిదధీశ్వరం ఆరాధ్యపాదుకం", "Haridadhiswaram aaradhyapadhukam", L("Lord of all directions, whose sandals are worshipped", "దిక్కులకు అధిపతి, పూజనీయ పాదుకలవాడు")),
 ("అరివిమర్దనం నిత్యనర్తనం", "Arivimardhanam nithyanarthanam", L("Destroyer of enemies, ever dancing", "శత్రు సంహారకుడు, నిత్య నర్తకుడు")),
 ("హరిహరాత్మజం దేవమాశ్రయే", "Hariharathmajam devamashraye", L("I take refuge in the son of Hari and Hara", "హరిహరాత్మజుని ఆశ్రయిస్తున్నాను")),
 ("శరణం అయ్యప్ప స్వామి శరణం అయ్యప్ప", "Saranam Ayyappa swami saranam Ayyappa", L("Refuge, Ayyappa", "శరణం అయ్యప్ప")),
])
stotra("maladharana_mantram", L("Maladharana Mantram", "మాలధారణ మంత్రం"), ["ayyappa"], "mantram", [],
       "Traditional (public domain). Pending pandit verification.", [
 ("జ్ఞానముద్రాం శాస్త్రముద్రాం గురుముద్రాం నమామ్యహం", "Jnanamudram shastramudram gurumudram namamyaham", L("I bow to the mala of wisdom, scripture and the Guru", "జ్ఞాన, శాస్త్ర, గురు ముద్రకు నమస్కారం")),
 ("వనముద్రాం శుద్ధముద్రాం రుద్రముద్రాం నమామ్యహం", "Vanamudram shuddhamudram rudramudram namamyaham", L("To the mala of the forest, of purity, of Rudra", "వన, శుద్ధ, రుద్ర ముద్రకు నమస్కారం")),
 ("శాంతముద్రాం సత్యముద్రాం వ్రతముద్రాం నమామ్యహం", "Shantamudram satyamudram vratamudram namamyaham", L("To the mala of peace, truth and the vow", "శాంతి, సత్య, వ్రత ముద్రకు నమస్కారం")),
 ("శబర్యాశ్రమ సత్యేన ముద్రాం పాతు సదాపి మే", "Shabaryashrama satyena mudram patu sadapi me", L("By the truth of Sabari's abode, may this mala protect me always", "శబరి ఆశ్రమ సత్యంతో ఈ ముద్ర నన్ను కాపాడుగాక")),
 ("గురుదక్షిణయా పూర్వం తస్యానుగ్రహ కారిణే", "Gurudakshinaya purvam tasyanugraha karine", L("Having first offered dakshina to the Guru, for his grace", "గురుదక్షిణ సమర్పించి, ఆయన అనుగ్రహం కొరకు")),
 ("శరణాగత ముద్రాఖ్యం త్వన్ముద్రాం ధారయామ్యహం", "Sharanagata mudrakhyam tvanmudram dharayamyaham", L("I wear your mala, the sign of surrender", "శరణాగత ముద్ర అయిన నీ మాలను ధరిస్తున్నాను")),
])
stotra("vishnu_sahasranamam", L("Vishnu Sahasranamam", "విష్ణు సహస్రనామం"), ["venkateswara"], "sahasranamam", [4, 6],
       "Mahabharata, Anushasana Parva (public domain). Opening portion; full text pending verification.", [
 ("శుక్లాంబరధరం విష్ణుం శశివర్ణం చతుర్భుజమ్", "Shuklambaradharam vishnum shashivarnam chaturbhujam", L("Clad in white, all-pervading, moon-hued, four-armed", "శ్వేత వస్త్రధారి, సర్వవ్యాపి, చంద్రవర్ణుడు, చతుర్భుజుడు")),
 ("ప్రసన్నవదనం ధ్యాయేత్ సర్వవిఘ్నోపశాంతయే", "Prasannavadanam dhyayet sarvavighnopashantaye", L("Meditate on that serene face to remove all obstacles", "ప్రసన్న వదనుని ధ్యానిస్తే విఘ్నాలు తొలగుతాయి")),
 ("ఓం విశ్వం విష్ణుర్వషట్కారో భూతభవ్యభవత్ప్రభుః", "Om vishvam vishnur vashatkaro bhuta bhavya bhavat prabhuh", L("He is the universe, all-pervading, lord of past, future and present", "విశ్వమే ఆయన, సర్వవ్యాపి, త్రికాల ప్రభువు")),
 ("భూతకృద్భూతభృద్భావో భూతాత్మా భూతభావనః", "Bhutakrid bhutabhrid bhavo bhutatma bhutabhavanah", L("Creator and sustainer of beings, their very Self", "జీవుల సృష్టికర్త, పోషకుడు, ఆత్మ")),
 ("పూతాత్మా పరమాత్మా చ ముక్తానాం పరమా గతిః", "Putatma paramatma cha muktanam parama gatih", L("The pure Self, the Supreme Self, final goal of the liberated", "పవిత్రాత్మ, పరమాత్మ, ముక్తుల పరమగతి")),
 ("అవ్యయః పురుషః సాక్షీ క్షేత్రజ్ఞోఽక్షర ఏవ చ", "Avyayah purushah sakshi kshetrajno akshara eva cha", L("Imperishable, the Person, the witness, knower of the field, eternal", "అవ్యయుడు, పురుషుడు, సాక్షి, క్షేత్రజ్ఞుడు, అక్షరుడు")),
])
stotra("lalitha_sahasranamam", L("Lalitha Sahasranamam", "లలితా సహస్రనామం"), ["durga", "lakshmi"], "sahasranamam", [5],
       "Brahmanda Purana (public domain). Opening portion; full text pending verification.", [
 ("ఓం శ్రీమాతా శ్రీమహారాజ్ఞీ శ్రీమత్సింహాసనేశ్వరీ", "Om shrimata shrimaharajni shrimat simhasaneshvari", L("The Divine Mother, the great Empress, Queen of the lion throne", "శ్రీమాత, మహారాజ్ఞి, సింహాసనేశ్వరి")),
 ("చిదగ్నికుండసంభూతా దేవకార్యసముద్యతా", "Chidagnikunda sambhuta devakarya samudyata", L("Born of the fire of consciousness, intent on the gods' purpose", "చిదగ్నికుండం నుండి ఉద్భవించి దేవకార్యానికి ఉద్యుక్తురాలు")),
 ("ఉద్యద్భానుసహస్రాభా చతుర్బాహుసమన్వితా", "Udyadbhanu sahasrabha chaturbahu samanvita", L("Radiant as a thousand rising suns, four-armed", "వేయి ఉదయసూర్యుల కాంతి, చతుర్భుజి")),
 ("రాగస్వరూపపాశాఢ్యా క్రోధాకారాంకుశోజ్జ్వలా", "Ragasvarupa pashadhya krodhakarankushojjvala", L("Holding the noose of love and the shining goad of wrath", "రాగ పాశం, క్రోధ అంకుశం ధరించినది")),
])
stotra("hanuman_chalisa", L("Hanuman Chalisa", "హనుమాన్ చాలీసా"), ["hanuman"], "chalisa", [2, 6],
       "Goswami Tulsidas (16th c., public domain), Awadhi in Telugu script. Opening portion; full 40 chaupais pending verification.", [
 ("శ్రీగురు చరన సరోజ రజ నిజ మను ముకుర సుధారి", "Shri guru charana saroja raja nija manu mukura sudhari", L("With the dust of the Guru's lotus feet I cleanse the mirror of my mind", "గురు పాదధూళితో నా మనస్సు అద్దాన్ని శుభ్రం చేసుకుని")),
 ("బరనఉఁ రఘుబర బిమల జసు జో దాయకు ఫల చారి", "Baranau raghubara bimala jasu jo dayaku phala chari", L("I sing the pure glory of Rama, giver of the four fruits", "నాలుగు ఫలాలనిచ్చే శ్రీరాముని కీర్తిని గానం చేస్తాను")),
 ("బుద్ధిహీన తను జానికే సుమిరౌఁ పవన కుమార", "Buddhihina tanu janike sumirau pavana kumara", L("Knowing myself unwise, I remember the Son of the Wind", "బుద్ధిహీనుడనని తెలిసి పవనకుమారుని స్మరిస్తాను")),
 ("బల బుధి బిద్యా దేహు మోహి హరహు కలేస బికార", "Bala budhi bidya dehu mohi harahu kalesa bikara", L("Grant me strength, wisdom and learning; remove my sorrows and flaws", "బలం, బుద్ధి, విద్య ఇచ్చి నా కష్టాలు తొలగించు")),
 ("జయ హనుమాన జ్ఞాన గుణ సాగర", "Jaya hanumana jnana guna sagara", L("Victory to Hanuman, ocean of wisdom and virtue", "జ్ఞాన గుణ సాగరుడైన హనుమకు జయం")),
 ("జయ కపీస తిహుఁ లోక ఉజాగర", "Jaya kapisa tihun loka ujagara", L("Victory to the Lord of monkeys, who illumines the three worlds", "ముల్లోకాలను ప్రకాశింపజేసే కపీశునికి జయం")),
 ("రామదూత అతులిత బల ధామా", "Ramaduta atulita bala dhama", L("Messenger of Rama, abode of matchless strength", "రామదూత, అసమాన బలధాముడు")),
 ("అంజనిపుత్ర పవనసుత నామా", "Anjaniputra pavanasuta nama", L("Known as Anjani's son and the Son of the Wind", "అంజనీపుత్రుడు, పవనసుతుడు")),
])

# --------------------------------------------------------------- bhajans (traditional chants; audio to be commissioned)
def bhajan(bid, title, deities, lines, seasons, dur, source="Traditional chant (public domain). Lyrics pending verification; recording to be commissioned.", verified=False, track=None,
           language="te", kind="song", chant=None):
    if bid not in SHIPPED_BHAJANS or not track:
        return
    t = MANIFEST[track] if track else None
    obj = {"schema": "kalpam.bhajan/1", "id": bid, "version": 1, "title": title, "deityIds": deities,
        "language": language, "kind": kind, "artist": t["artist"] if t else "commissioned", "audio": rec(track) if track else f"placeholder://audio/bhajan/{bid}",
        "license": lic(track) if track else None,
        "durationSec": (t.get("duration_sec") or dur) if t else dur, "seasons": seasons, "source": source, "lyricsVerified": verified,
        "lyrics": [{"te": te, "translit": tr} for te, tr in lines]}
    if chant:
        # A nama-japa chant (bhajan verification 30 Nov 2026, fix 6): the
        # script is the one name, shown once per sung block, highlighted
        # from the block's measured start. No multi-line lyrics.
        (en, te), blocks = chant
        obj["songLyrics"] = {"script": "iast", "source": "audits/BHAJAN-VERIFICATION-2026-11-30.md (item 5)",
                             "verses": [[en] for _ in blocks], "teVerses": [[te] for _ in blocks],
                             "cues": [round(a * 1000) for a, _ in blocks]}
        obj["chantBlocks"] = [[round(a * 1000), round(b * 1000)] for a, b in blocks]
    write(f"bhajans/{bid}.json", obj)

bhajan("ayyappa_saranaghosham", L("Saranaghosham (call and response)", "శరణఘోష"), ["ayyappa"], [
 ("స్వామియే — శరణం అయ్యప్ప", "Swamiye — Saranam Ayyappa"),
 ("హరిహర సుతనే — శరణం అయ్యప్ప", "Harihara sutane — Saranam Ayyappa"),
 ("కలియుగ వరదనే — శరణం అయ్యప్ప", "Kaliyuga varadane — Saranam Ayyappa"),
 ("పంబా వాసనే — శరణం అయ్యప్ప", "Pamba vasane — Saranam Ayyappa"),
 ("శబరిగిరీశనే — శరణం అయ్యప్ప", "Sabarigirisane — Saranam Ayyappa"),
], ["ayyappa_mandala_2026"], 300)
bhajan("ayyappa_padi_ghosham", L("Padi Ghosham — the 18 steps", "పడి ఘోష — పదునెట్టాంపడి"), ["ayyappa"], [
 ("ఒన్నాం తిరుప్పడి శరణం పొన్నయ్యప్పా", "Onnam thiruppadi saranam ponnayyappa"),
 ("రండాం తిరుప్పడి శరణం పొన్నయ్యప్పా", "Randam thiruppadi saranam ponnayyappa"),
 ("మూన్నాం తిరుప్పడి శరణం పొన్నయ్యప్పా", "Moonnam thiruppadi saranam ponnayyappa"),
 ("నాలాం తిరుప్పడి శరణం పొన్నయ్యప్పా", "Nalam thiruppadi saranam ponnayyappa"),
 ("అంజాం తిరుప్పడి శరణం పొన్నయ్యప్పా", "Anjam thiruppadi saranam ponnayyappa"),
], ["ayyappa_mandala_2026"], 360)
bhajan("ayyappa_swamy_namavali", L("Swamy Namavali", "స్వామి నామావళి"), ["ayyappa"], [
 ("ఓం శ్రీ ధర్మశాస్త్రే నమః", "Om Sri Dharma Sasthre Namaha"),
 ("ఓం హరిహర పుత్రాయ నమః", "Om Harihara Putraya Namaha"),
 ("ఓం మణికంఠాయ నమః", "Om Manikanthaya Namaha"),
 ("ఓం భూతనాథాయ నమః", "Om Bhutanathaya Namaha"),
 ("ఓం శబరిగిరీశాయ నమః", "Om Sabarigirishaya Namaha"),
], ["ayyappa_mandala_2026"], 240)

bhajan("govinda_namalu", L("Govinda Namalu", "గోవింద నామాలు"), ["venkateswara"], [
 ("శ్రీనివాసా గోవిందా శ్రీ వేంకటేశా గోవిందా", "Srinivasa Govinda Sri Venkatesa Govinda"),
 ("భక్తవత్సల గోవిందా భాగవతప్రియ గోవిందా", "Bhaktavatsala Govinda Bhagavatapriya Govinda"),
 ("నిత్యనిర్మల గోవిందా నీలమేఘశ్యామ గోవిందా", "Nityanirmala Govinda Nilameghashyama Govinda"),
 ("గోవిందా హరి గోవిందా గోకులనందన గోవిందా", "Govinda Hari Govinda Gokulanandana Govinda"),
], [], 420)
bhajan("hare_rama_maha_mantra", L("Hare Rama Hare Krishna", "హరే రామ హరే కృష్ణ"), ["venkateswara"], [
 ("హరే రామ హరే రామ రామ రామ హరే హరే", "Hare Rama Hare Rama Rama Rama Hare Hare"),
 ("హరే కృష్ణ హరే కృష్ణ కృష్ణ కృష్ణ హరే హరే", "Hare Krishna Hare Krishna Krishna Krishna Hare Hare"),
], [], 300, source="Kali-Santarana Upanishad maha mantra (public domain). Recording to be commissioned.", verified=True)
bhajan("shiva_panchakshari", L("Om Namah Shivaya", "ఓం నమః శివాయ"), ["shiva"], [
 ("ఓం నమః శివాయ ఓం నమః శివాయ", "Om Namah Shivaya Om Namah Shivaya"),
 ("హర హర మహాదేవ శంభో శంకర", "Hara Hara Mahadeva Shambho Shankara"),
 ("శివాయ నమః ఓం శివాయ నమః", "Shivaya Namah Om Shivaya Namah"),
], ["shiva_shivratri_2027"], 300, track="audio.free.om_namah_shivaya",
   source="Om Namah Shivaya (public domain mantra). Recording: see Audio credits; it is short, so it loops under the japa counter.")
bhajan("sri_rama_jaya_rama", L("Sri Rama Jaya Rama", "శ్రీ రామ జయ రామ"), ["hanuman"], [
 ("శ్రీ రామ జయ రామ జయ జయ రామ", "Sri Rama Jaya Rama Jaya Jaya Rama"),
 ("సీతా రామ జయ సీతా రామ", "Sita Rama Jaya Sita Rama"),
], [], 300)
bhajan("haro_hara", L("Haro Hara", "హరోం హర"), ["subrahmanya"], [
 ("హరోం హర హర హరోం హర", "Harom Hara Hara Harom Hara"),
 ("వేల్ మురుగా వేల్ వేల్ మురుగా", "Vel Muruga Vel Vel Muruga"),
], [], 240)
bhajan("sai_namo_namah", L("Om Sai Namo Namah", "ఓం సాయి నమో నమః"), ["sai_baba"], [
 ("ఓం సాయి నమో నమః శ్రీ సాయి నమో నమః", "Om Sai Namo Namah Sri Sai Namo Namah"),
 ("జయ జయ సాయి నమో నమః సద్గురు సాయి నమో నమః", "Jaya Jaya Sai Namo Namah Sadguru Sai Namo Namah"),
], [], 300, source="Devotional chant in common use. Lyrics and licence pending verification; recording to be commissioned.")

# --------------------------------------------------------------- vratam: Ayyappa Mandala Deeksha
CK = lambda i, en, te: {"id": i, "text": L(en, te)}
write("vratams/ayyappa_mandala.json", {
 "schema": "kalpam.vratam/1", "id": "ayyappa_mandala", "version": 1, "updatedAt": DATE, "deityId": "ayyappa", "kind": "mala",
 "name": L("Ayyappa Mandala Deeksha", "అయ్యప్ప మండల దీక్ష", ta="ஐயப்ப மண்டல விரதம்", ml="അയ്യപ്പ മണ്ഡല വ്രതം"),
 "summary": L("The 41-day mala vratam of discipline, devotion and surrender, culminating in the Sabarimala yatra.",
              "క్రమశిక్షణ, భక్తి, శరణాగతితో కూడిన 41 రోజుల మాల వ్రతం — శబరిమల యాత్రతో పూర్తి."),
 "mala": {"defaultDays": 41, "minDays": 1, "maxDays": 90,
   "morningChecklist": [CK("wake", "Wake before sunrise", "సూర్యోదయానికి ముందే మేల్కొనడం"), CK("bath", "Cold-water bath", "చన్నీటి స్నానం"),
     CK("vibhuti", "Vibhuti / chandanam on forehead", "నుదుట విభూది / చందనం"), CK("pooja", "Morning pooja and Saranaghosham", "ఉదయ పూజ, శరణఘోష"),
     CK("mala", "Mala worn, black or blue clothes", "మాల ధారణ, నలుపు/నీలం వస్త్రాలు")],
   "eveningChecklist": [CK("bath", "Evening bath", "సాయంత్ర స్నానం"), CK("deepam", "Light the deepam", "దీపారాధన"),
     CK("bhajan", "Bhajan or 108 Saranams", "భజన లేదా 108 శరణాలు"), CK("harivarasanam", "Harivarasanam before sleep", "నిద్రకు ముందు హరివరాసనం"),
     CK("food", "Single sattvic meal kept today", "నేడు సాత్విక ఏకభుక్తం")],
   "rules": [L("Observe brahmacharya", "బ్రహ్మచర్యం పాటించాలి"), L("No meat, alcohol, tobacco", "మాంసం, మద్యం, పొగాకు నిషిద్ధం"),
     L("Address every devotee as Swamy", "ప్రతి భక్తుని స్వామీ అని పిలవాలి"), L("Sleep on the floor, walk barefoot where possible", "నేలపై నిద్ర, వీలైనంత చెప్పులు లేకుండా"),
     L("No haircut or shaving during deeksha", "దీక్షలో క్షౌరం చేయరాదు"), L("Avoid anger and harsh words", "కోపం, కఠిన మాటలు వదలాలి")]},
 "samagri": [
   {"id": "mala", "name": L("Tulasi or rudraksha mala", "తులసి / రుద్రాక్ష మాల"), "qty": L("1 (108 beads)", "1 (108 పూసలు)")},
   {"id": "clothes", "name": L("Black / blue / saffron clothes", "నలుపు / నీలం / కాషాయ వస్త్రాలు"), "qty": L("2–3 sets", "2–3 జతలు")},
   {"id": "vibhuti", "name": L("Vibhuti, chandanam, kumkum", "విభూది, చందనం, కుంకుమ")},
   {"id": "camphor", "name": L("Camphor and agarbatti", "కర్పూరం, అగరుబత్తి")},
   {"id": "ghee_lamp", "name": L("Ghee lamp and wicks", "నెయ్యి దీపం, వత్తులు")},
   {"id": "flowers", "name": L("Flowers and tulasi", "పూలు, తులసి")},
   {"id": "coconut", "name": L("Coconuts", "కొబ్బరికాయలు"), "qty": L("2", "2")},
   {"id": "fruits", "name": L("Bananas and fruits", "అరటిపండ్లు, పండ్లు")},
   {"id": "photo", "name": L("Swamy photo or idol", "స్వామి పటం / విగ్రహం"), "optional": True}],
 "fasting": [L("One sattvic meal a day (ekabhuktam); light fruit or milk in the evening.", "రోజుకు ఒకసారి సాత్విక భోజనం; సాయంత్రం పండ్లు లేదా పాలు."),
             L("Food without onion and garlic.", "ఉల్లి, వెల్లుల్లి లేని ఆహారం.")],
 "sankalpam": {"purpose": L("to observe the Mandala Deeksha of Swamy Ayyappa with purity and devotion, and to receive his darshan at Sabarimala",
                           "శ్రీ అయ్యప్ప స్వామి మండల దీక్షను నిష్ఠతో ఆచరించి శబరిమలలో స్వామి దర్శనం పొందుటకు")},
 "vidhanamPoojaId": "shodasha",
 "katha": [
   {"chapter": 1, "title": L("The child of Pampa", "పంబా తీర బాలుడు"), "audio": "placeholder://audio/ayyappa/katha/1",
    "text": L("King Rajasekhara of Pandalam, childless and praying for an heir, was hunting by the river Pampa when he heard a baby crying. He found a radiant child with a golden bell around his neck. A sage told him to raise the boy as his own, and the King named him Manikandan, the one with the bell at his neck.",
              "సంతానం లేని పందళ రాజు రాజశేఖరుడు పంబా నది తీరాన వేటకు వెళ్ళినప్పుడు ఒక శిశువు ఏడుపు విన్నాడు. మెడలో బంగారు గంటతో వెలిగిపోతున్న బాలుని చూశాడు. ఒక ముని సూచనతో ఆ బాలుని తన కుమారునిగా పెంచి మణికంఠుడు అని పేరు పెట్టాడు.")},
   {"chapter": 2, "title": L("The tigress milk", "పులిపాల కథ"), "audio": "placeholder://audio/ayyappa/katha/2",
    "text": L("When the Queen feigned an illness that only tigress milk could cure, young Manikandan went alone into the forest. There he defeated the demoness Mahishi and returned riding a tigress, with the gods following as tigers. The King then understood that his son was divine.",
              "పులిపాలు మాత్రమే నయం చేస్తాయని రాణి అస్వస్థత నటించగా బాల మణికంఠుడు ఒంటరిగా అడవికి వెళ్ళాడు. అక్కడ మహిషిని సంహరించి, పులిపై స్వారీ చేస్తూ, దేవతలు పులులుగా వెంటరాగా తిరిగి వచ్చాడు. తన కుమారుడు దైవస్వరూపుడని రాజు గ్రహించాడు.")},
   {"chapter": 3, "title": L("The temple on Sabarimala", "శబరిమల ఆలయం"), "audio": "placeholder://audio/ayyappa/katha/3",
    "text": L("Manikandan told the King he would dwell on the hill of Sabari, and asked that a temple be built where his arrow fell. He promised to bless every devotee who came after the 41-day vratam, climbing the eighteen holy steps with the irumudi on their head.",
              "తాను శబరి కొండపై నివసిస్తానని, తన బాణం పడిన చోట ఆలయం నిర్మించమని మణికంఠుడు రాజుతో చెప్పాడు. 41 రోజుల వ్రతం చేసి, ఇరుముడి తలపై పెట్టుకుని పదునెట్టాంపడి ఎక్కి వచ్చే ప్రతి భక్తుని అనుగ్రహిస్తానని వాగ్దానం చేశాడు.")}],
 "udyapanam": {"steps": [
   {"upachara": "sankalpam", "title": L("Udyapana Sankalpam", "ఉద్యాపన సంకల్పం"), "instruction": L("Listen to the closing Sankalpam of your deeksha.", "దీక్ష ముగింపు సంకల్పం వినండి."), "action": "tap", "autoDurationSec": 20},
   {"upachara": "aarti", "title": L("Final Nirajanam", "చివరి నీరాజనం"), "instruction": L("Wave the aarti three times.", "మూడుసార్లు హారతి ఇవ్వండి."), "action": "drag_circle", "target": 3, "autoDurationSec": 20},
   {"upachara": "namaskaram", "title": L("Remove the mala", "మాల విసర్జన"), "instruction": L("With your Guruswamy's blessing, remove the mala and offer it to the Lord.", "గురుస్వామి ఆశీస్సులతో మాల తీసి స్వామికి సమర్పించండి."), "action": "tap", "autoDurationSec": 15}],
   "certificateTemplate": "placeholder://art/certificate/ayyappa"},
 "extras": {
   "irumudiFront": [CK("neyy_thenga", "Ghee-filled coconut (Neyy Thenga)", "నెయ్యి కొబ్బరికాయ"), CK("rice", "Raw rice", "బియ్యం"),
     CK("coconuts", "Coconuts", "కొబ్బరికాయలు"), CK("betel", "Betel leaves and nuts", "తమలపాకులు, వక్కలు"), CK("camphor", "Camphor", "కర్పూరం"),
     CK("turmeric", "Turmeric, kumkum, vibhuti", "పసుపు, కుంకుమ, విభూది"), CK("honey", "Honey and jaggery", "తేనె, బెల్లం"),
     CK("kalkandam", "Kalkandam, dry grapes, dates", "కలకండ, కిస్మిస్, ఖర్జూరం"), CK("rose_water", "Rose water", "పన్నీరు"), CK("agarbatti", "Agarbatti", "అగరుబత్తి")],
   "irumudiBack": [CK("food_rice", "Rice for the journey", "ప్రయాణానికి బియ్యం"), CK("padi_coconut", "Coconut to break at the 18 steps", "పదునెట్టాంపడి వద్ద కొట్టే కొబ్బరికాయ"),
     CK("erumeli", "Items for Erumeli Petta Thullal", "ఎరుమేలి పేట తుళ్ళల్ సామగ్రి"), CK("towel", "Towel and spare clothes", "తువాలు, అదనపు బట్టలు")],
   "maladharanaStotra": "maladharana_mantram",
   "virtualQueueUrl": "https://sabarimalaonline.org",
   "sabarimalaFeed": "firestore://sabarimala_live/current",
   "annadanamFeed": "firestore://annadanam"}
})

# --------------------------------------------------------------- flagship calendar
def S(sid, deity, title, subtitle, start, end, peak_id, peak_at, peak_title, fmt="season", days=0, vratam=None,
      prio="hero", quiet=False, live=False, milestones=(), nxt=None, chanting=None, bhajans=()):
    return {"id": sid, "deityId": deity, "vratamId": vratam, "title": title, "subtitle": subtitle, "format": fmt, "malaDays": days,
            "start": start, "end": end, "teaserDays": 30, "priority": prio, "quiet": quiet,
            "peak": {"id": peak_id, "at": peak_at, "title": peak_title, "liveAarti": live},
            "daily": {"kathaFromVratam": vratam is not None, "bhajanSet": keep_bhajans(bhajans), "chanting": chanting},
            "milestones": [{"date": d, "name": n} for d, n in milestones], "next": nxt}

CAL = [
 S("ayyappa_mandala_2026", "ayyappa", L("Ayyappa Mandala Deeksha", "అయ్యప్ప మండల దీక్ష", ta="ஐயப்ப மண்டல விரதம்", ml="അയ്യപ്പ മണ്ഡല വ്രതം"),
   L("41-day mala · Makaravilakku 14 Jan", "41 రోజుల మాల · మకరవిళక్కు జనవరి 14"), "2026-11-16", "2027-01-20",
   "makara_jyothi_2027", "2027-01-14T18:30:00+05:30", L("Makara Jyothi", "మకర జ్యోతి"), "mala", 41, "ayyappa_mandala", live=True,
   milestones=[("2026-12-27", L("Mandala Pooja", "మండల పూజ")), ("2027-01-14", L("Makaravilakku", "మకరవిళక్కు")), ("2027-01-15", L("Makara Sankranti", "మకర సంక్రాంతి"))],
   nxt="shiva_shivratri_2027", chanting="ayyappa_saranam_108", bhajans=["ayyappa_saranaghosham", "ayyappa_padi_ghosham", "ayyappa_swamy_namavali"]),
 S("dhanurmasam_2026", "venkateswara", L("Dhanurmasam", "ధనుర్మాసం"), L("Early-morning Vishnu pooja", "బ్రాహ్మీ ముహూర్త విష్ణు పూజ"),
   "2026-12-16", "2027-01-14", "vaikuntha_ekadashi_2026", "2026-12-20T05:00:00+05:30", L("Vaikuntha Ekadashi", "వైకుంఠ ఏకాదశి"), prio="secondary",
   milestones=[("2026-12-20", L("Vaikuntha Ekadashi", "వైకుంఠ ఏకాదశి")), ("2026-12-22", L("Hanumad Vratam", "హనుమద్వ్రతం"))], chanting="vishnu_sahasranamam"),
 S("shiva_shivratri_2027", "shiva", L("Om Namah Shivaya Mala", "ఓం నమః శివాయ మాల"), L("21-day mala · Maha Shivratri 6 Mar", "21 రోజుల మాల · మహాశివరాత్రి మార్చి 6"),
   "2027-02-14", "2027-03-07", "maha_shivratri_2027", "2027-03-06T18:30:00+05:30", L("Maha Shivratri — 4-jaama pooja", "మహాశివరాత్రి — చతుర్యామ పూజ"), "mala", 21, live=True,
   nxt="rama_hanuman_2027"),
 S("rama_hanuman_2027", "venkateswara", L("Sri Rama Navami Season", "శ్రీరామ నవమి ఉత్సవాలు"), L("Ugadi · Chaitra Navratri · Ramayana parayanam", "ఉగాది · చైత్ర నవరాత్రి · రామాయణ పారాయణం"),
   "2027-04-07", "2027-04-21", "rama_navami_2027", "2027-04-15T12:00:00+05:30", L("Sri Rama Navami", "శ్రీరామ నవమి"),
   milestones=[("2027-04-07", L("Ugadi", "ఉగాది")), ("2027-04-15", L("Sri Rama Navami", "శ్రీరామ నవమి")), ("2027-04-20", L("Hanuman Jayanti", "హనుమాన్ జయంతి"))], nxt="hanuman_telugu_2027"),
 S("hanuman_telugu_2027", "hanuman", L("Hanuman Chalisa Mala", "హనుమాన్ చాలీసా మాల"), L("11-day mala · Hanuman Jayanti 31 May", "11 రోజుల మాల · హనుమాన్ జయంతి మే 31"),
   "2027-05-21", "2027-06-01", "hanuman_jayanti_te_2027", "2027-05-31T07:00:00+05:30", L("Hanuman Jayanti", "హనుమాన్ జయంతి"), "mala", 11, chanting="hanuman_chalisa", nxt="ekadashi_japa_2027"),
 S("ekadashi_japa_2027", "venkateswara", L("Ekadashi & Japa Season", "ఏకాదశి — జప మాసం"), L("108-japa sankalpam · Nirjala Ekadashi", "108 జప సంకల్పం · నిర్జల ఏకాదశి"),
   "2027-06-02", "2027-07-13", "nirjala_ekadashi_2027", "2027-06-14T06:00:00+05:30", L("Nirjala Ekadashi", "నిర్జల ఏకాదశి"), nxt="guru_shravanam_2027"),
 S("guru_shravanam_2027", "venkateswara", L("Guru Purnima", "గురు పౌర్ణమి"), L("Devshayani Ekadashi · Guru Purnima", "తొలి ఏకాదశి · గురు పౌర్ణమి"),
   "2027-07-14", "2027-08-02", "guru_purnima_2027", "2027-07-18T07:00:00+05:30", L("Guru Purnima", "గురు పౌర్ణమి"),
   milestones=[("2027-07-14", L("Tholi Ekadashi", "తొలి ఏకాదశి"))], nxt="lakshmi_shravana_2027"),
 S("lakshmi_shravana_2027", "lakshmi", L("Shravana Masam", "శ్రావణ మాసం"), L("Varalakshmi Vratam · Mangala Gauri", "వరలక్ష్మీ వ్రతం · మంగళగౌరీ"),
   "2027-08-03", "2027-08-31", "varalakshmi_2027", "2027-08-13T09:00:00+05:30", L("Varalakshmi Vratam", "వరలక్ష్మీ వ్రతం"),
   milestones=[("2027-08-25", L("Krishna Janmashtami", "శ్రీకృష్ణ జన్మాష్టమి"))], nxt="ganapathy_2027"),
 S("ganapathy_2027", "ganapathy", L("Ganesh Mala", "గణేశ మాల"), L("Vinayaka Chavithi · 11 days to Nimajjanam", "వినాయక చవితి · 11 రోజుల నిమజ్జనం వరకు"),
   "2027-09-04", "2027-09-14", "ganesh_chaturthi_2027", "2027-09-04T10:00:00+05:30", L("Vinayaka Chavithi", "వినాయక చవితి"), "mala", 11, nxt="devi_navratri_2027",
   milestones=[("2027-09-14", L("Nimajjanam", "నిమజ్జనం"))]),
 S("pitru_paksham_2027", "venkateswara", L("Pitru Paksham — Tarpanam", "పితృ పక్షం — తర్పణం"), L("A quiet seva for our ancestors", "పితృదేవతలకు నిశ్శబ్ద సేవ"),
   "2027-09-16", "2027-09-29", "mahalaya_2027", "2027-09-29T12:00:00+05:30", L("Mahalaya Amavasya", "మహాలయ అమావాస్య"), prio="secondary", quiet=True),
 S("devi_navratri_2027", "durga", L("Devi Navaratrulu", "దేవీ నవరాత్రులు"), L("9-day mala · 9 alankarams · Dasara", "9 రోజుల మాల · 9 అలంకారాలు · దసరా"),
   "2027-09-30", "2027-10-09", "vijayadashami_2027", "2027-10-09T10:00:00+05:30", L("Vijayadashami", "విజయదశమి"), "mala", 9, chanting="lalitha_sahasranamam", nxt="lakshmi_diwali_2027"),
 S("lakshmi_diwali_2027", "lakshmi", L("Deepavali Lakshmi Pooja", "దీపావళి లక్ష్మీ పూజ"), L("Lakshmi Pooja 29 Oct", "లక్ష్మీ పూజ అక్టోబర్ 29"),
   "2027-10-10", "2027-10-29", "diwali_2027", "2027-10-29T18:30:00+05:30", L("Deepavali", "దీపావళి"), live=True, nxt="karthika_2027"),
 S("karthika_2027", "shiva", L("Karthika Masam", "కార్తీక మాసం"), L("Somavarams · 365 wicks · Karthika Pournami", "సోమవారాలు · 365 వత్తులు · కార్తీక పౌర్ణమి"),
   "2027-10-30", "2027-11-16", "karthika_pournami_2027", "2027-11-13T18:00:00+05:30", L("Karthika Pournami", "కార్తీక పౌర్ణమి"), live=True, nxt="ayyappa_mandala_2027"),
 S("ayyappa_mandala_2027", "ayyappa", L("Ayyappa Mandala Deeksha", "అయ్యప్ప మండల దీక్ష"), L("41-day mala · Makaravilakku", "41 రోజుల మాల · మకరవిళక్కు"),
   "2027-11-17", "2028-01-20", "makara_jyothi_2028", "2028-01-15T18:30:00+05:30", L("Makara Jyothi", "మకర జ్యోతి"), "mala", 41, "ayyappa_mandala", live=True,
   chanting="ayyappa_saranam_108", bhajans=["ayyappa_saranaghosham"]),
]
write("flagship/calendar.json", {"schema": "kalpam.flagship/1", "id": "calendar", "version": 1, "updatedAt": DATE, "seasons": CAL,
  # Founder-frozen weekday map (Day God mode uses the first god of each day).
  # 29 Nov 2026: Wednesday is GANESHA (was Ayyappa); Ayyappa leads only when
  # chosen or pinned.
  "weeklyGods": {"1": ["shiva"], "2": ["hanuman"], "3": ["ganapathy"], "4": ["sai_baba"], "5": ["lakshmi", "durga"], "6": ["venkateswara"], "7": ["surya"]},
  "parayanam": {"vishnu_sahasranamam": [4, 6], "lalitha_sahasranamam": [5], "hanuman_chalisa": [2, 6]},
  "recurring": [
    {"id": "ekadashi", "name": L("Ekadashi", "ఏకాదశి"), "tithis": [11, 26], "deityId": "venkateswara"},
    {"id": "sankashti", "name": L("Sankashti Chaturthi", "సంకష్టహర చతుర్థి"), "tithis": [19], "deityId": "ganapathy"},
    {"id": "pradosham", "name": L("Pradosham", "ప్రదోషం"), "tithis": [13, 28], "deityId": "shiva"},
    {"id": "masa_shivratri", "name": L("Masa Shivaratri", "మాస శివరాత్రి"), "tithis": [29], "deityId": "shiva"},
    {"id": "pournami_satyanarayana", "name": L("Pournami Satyanarayana Vratam", "పౌర్ణమి సత్యనారాయణ వ్రతం"), "tithis": [15], "deityId": "venkateswara"}]})

# --------------------------------------------------------------- DAILY RITUALS (Nitya Archana)
# Ashtottaram archana names: Telugu script, transliteration, simple English meaning.
# Sample portions (first 16, or the 12 Dwadasa names for Surya) flagged
# complete=false until the verified 108 lands; the app reads the count from
# the pack, so the full list fills in with no code change.
def namavali(sid, title, deities, rows, source, cat="ashtottaram", complete=False):
    stotra(sid, title, deities, cat, [], source,
           [(f"ఓం {te} నమః", f"Om {tr} Namaha", {"en": m}) for te, tr, m in rows], complete=complete)

namavali("ganapathy_ashtottaram", L("Ganapathy Ashtottaram", "గణపతి అష్టోత్తర శతనామావళి"), ["ganapathy"], [
 ("గజాననాయ", "Gajananaya", "To the elephant-faced Lord"), ("గణాధ్యక్షాయ", "Ganadhyakshaya", "To the leader of the ganas"),
 ("విఘ్నరాజాయ", "Vighnarajaya", "To the king over obstacles"), ("వినాయకాయ", "Vinayakaya", "To the Lord without a superior"),
 ("ద్వైమాతురాయ", "Dvaimaturaya", "To the one with two mothers"), ("ద్విముఖాయ", "Dvimukhaya", "To the two-faced one"),
 ("ప్రముఖాయ", "Pramukhaya", "To the foremost"), ("సుముఖాయ", "Sumukhaya", "To the one with a gracious face"),
 ("కృతినే", "Krutine", "To the accomplished one"), ("సుప్రదీపాయ", "Supradipaya", "To the brilliant one"),
 ("సుఖనిధయే", "Sukhanidhaye", "To the treasure of happiness"), ("సురాధ్యక్షాయ", "Suradhyakshaya", "To the lord of the gods"),
 ("సురారిఘ్నాయ", "Surarighnaya", "To the destroyer of the gods' foes"), ("మహాగణపతయే", "Mahaganapataye", "To the great Ganapathy"),
 ("మాన్యాయ", "Manyaya", "To the honoured one"), ("మహాకాలాయ", "Mahakalaya", "To the great lord of time"),
], "Traditional namavali (public domain). First 16 of 108; full text pending verification.")
namavali("shiva_ashtottaram", L("Shiva Ashtottaram", "శివ అష్టోత్తర శతనామావళి"), ["shiva"], [
 ("శివాయ", "Shivaya", "To the auspicious one"), ("మహేశ్వరాయ", "Maheshvaraya", "To the great Lord"),
 ("శంభవే", "Shambhave", "To the source of joy"), ("పినాకినే", "Pinakine", "To the bearer of the Pinaka bow"),
 ("శశిశేఖరాయ", "Shashishekharaya", "To the one crowned with the moon"), ("వామదేవాయ", "Vamadevaya", "To the gracious god"),
 ("విరూపాక్షాయ", "Virupakshaya", "To the one with the uncommon eye"), ("కపర్దినే", "Kapardine", "To the one with matted locks"),
 ("నీలలోహితాయ", "Nilalohitaya", "To the blue-red one"), ("శంకరాయ", "Shankaraya", "To the giver of peace"),
 ("శూలపాణయే", "Shulapanaye", "To the bearer of the trident"), ("ఖట్వాంగినే", "Khatvangine", "To the bearer of the khatvanga"),
 ("విష్ణువల్లభాయ", "Vishnuvallabhaya", "To the beloved of Vishnu"), ("శిపివిష్టాయ", "Shipivishtaya", "To the one pervaded by light"),
 ("అంబికానాథాయ", "Ambikanathaya", "To the Lord of Ambika"), ("శ్రీకంఠాయ", "Shrikanthaya", "To the one with the glorious throat"),
], "Traditional namavali (public domain). First 16 of 108; full text pending verification.")
namavali("venkateswara_ashtottaram", L("Venkateswara Ashtottaram", "వేంకటేశ్వర అష్టోత్తర శతనామావళి"), ["venkateswara"], [
 ("శ్రీ వేంకటేశాయ", "Sri Venkateshaya", "To the Lord of Venkatam"), ("శ్రీనివాసాయ", "Srinivasaya", "To the abode of Sri"),
 ("లక్ష్మీపతయే", "Lakshmipataye", "To the consort of Lakshmi"), ("అనామయాయ", "Anamayaya", "To the one beyond all ills"),
 ("అమృతాంశాయ", "Amrutamshaya", "To the source of nectar"), ("జగద్వంద్యాయ", "Jagadvandyaya", "To the one the world worships"),
 ("గోవిందాయ", "Govindaya", "To Govinda"), ("శాశ్వతాయ", "Shashvataya", "To the eternal one"),
 ("ప్రభవే", "Prabhave", "To the Master"), ("శేషాద్రినిలయాయ", "Sheshadrinilayaya", "To the dweller on Seshadri"),
 ("దేవాయ", "Devaya", "To the shining god"), ("కేశవాయ", "Keshavaya", "To Keshava"),
 ("మధుసూదనాయ", "Madhusudanaya", "To the slayer of Madhu"), ("అమృతాయ", "Amrutaya", "To the immortal one"),
 ("మాధవాయ", "Madhavaya", "To Madhava"), ("కృష్ణాయ", "Krishnaya", "To Krishna"),
], "Traditional namavali (public domain). First 16 of 108; full text pending verification.")
namavali("lakshmi_ashtottaram", L("Lakshmi Ashtottaram", "లక్ష్మీ అష్టోత్తర శతనామావళి"), ["lakshmi"], [
 ("ప్రకృత్యై", "Prakrutyai", "To Nature herself"), ("వికృత్యై", "Vikrutyai", "To the many-formed one"),
 ("విద్యాయై", "Vidyayai", "To wisdom"), ("సర్వభూతహితప్రదాయై", "Sarvabhutahitapradayai", "To the giver of good to all beings"),
 ("శ్రద్ధాయై", "Shraddhayai", "To faith"), ("విభూత్యై", "Vibhutyai", "To splendour"),
 ("సురభ్యై", "Surabhyai", "To the fragrant one"), ("పరమాత్మికాయై", "Paramatmikayai", "To the Supreme Self"),
 ("వాచే", "Vache", "To speech"), ("పద్మాలయాయై", "Padmalayayai", "To the one who dwells in the lotus"),
 ("పద్మాయై", "Padmayai", "To the lotus"), ("శుచయే", "Shuchaye", "To the pure one"),
 ("స్వాహాయై", "Svahayai", "To Svaha"), ("స్వధాయై", "Svadhayai", "To Svadha"),
 ("సుధాయై", "Sudhayai", "To nectar"), ("ధన్యాయై", "Dhanyayai", "To the blessed one"),
], "Traditional namavali (public domain). First 16 of 108; full text pending verification.")
namavali("durga_ashtottaram", L("Durga Ashtottaram", "దుర్గా అష్టోత్తర శతనామావళి"), ["durga"], [
 ("దుర్గాయై", "Durgayai", "To Durga, the unassailable"), ("శివాయై", "Shivayai", "To the auspicious one"),
 ("మహాలక్ష్మ్యై", "Mahalakshmyai", "To the great Lakshmi"), ("మహాగౌర్యై", "Mahagauryai", "To the great radiant one"),
 ("చండికాయై", "Chandikayai", "To the fierce one"), ("సర్వజ్ఞాయై", "Sarvajnayai", "To the all-knowing"),
 ("సర్వాలోకేశాయై", "Sarvalokeshayai", "To the ruler of all worlds"), ("సర్వకర్మఫలప్రదాయై", "Sarvakarmaphalapradayai", "To the giver of the fruit of all deeds"),
 ("సర్వతీర్థమయ్యై", "Sarvatirthamayyai", "To the one who is every holy place"), ("పుణ్యాయై", "Punyayai", "To the holy one"),
 ("దేవయోనయే", "Devayonaye", "To the source of the gods"), ("అయోనిజాయై", "Ayonijayai", "To the unborn one"),
 ("భూమిజాయై", "Bhumijayai", "To the one born of the earth"), ("నిర్గుణాయై", "Nirgunayai", "To the one beyond qualities"),
 ("ఆధారశక్త్యై", "Adharashaktyai", "To the supporting power"), ("అనీశ్వర్యై", "Anishvaryai", "To the one with no ruler above her"),
], "Traditional namavali (public domain). First 16 of 108; full text pending verification.")
namavali("hanuman_ashtottaram", L("Hanuman Ashtottaram", "ఆంజనేయ అష్టోత్తర శతనామావళి"), ["hanuman"], [
 ("ఆంజనేయాయ", "Anjaneyaya", "To the son of Anjana"), ("మహావీరాయ", "Mahaviraya", "To the great hero"),
 ("హనుమతే", "Hanumate", "To Hanuman"), ("మారుతాత్మజాయ", "Marutatmajaya", "To the son of the Wind"),
 ("తత్త్వజ్ఞానప్రదాయ", "Tattvajnanapradaya", "To the giver of true knowledge"), ("సీతాదేవిముద్రాప్రదాయకాయ", "Sitadevimudrapradayakaya", "To the one who gave Rama's ring to Sita"),
 ("అశోకవనికాచ్ఛేత్రే", "Ashokavanikachchhetre", "To the one who uprooted the Ashoka grove"), ("సర్వమాయావిభంజనాయ", "Sarvamayavibhanjanaya", "To the breaker of every illusion"),
 ("సర్వబంధవిమోక్త్రే", "Sarvabandhavimoktre", "To the one who frees from all bonds"), ("రక్షోవిధ్వంసకారకాయ", "Rakshovidhvamsakarakaya", "To the destroyer of demons"),
 ("పరవిద్యాపరీహారాయ", "Paravidyapariharaya", "To the remover of hostile spells"), ("పరశౌర్యవినాశనాయ", "Parashauryavinashanaya", "To the one who ends the enemy's might"),
 ("పరమంత్రనిరాకర్త్రే", "Paramantranirakartre", "To the one who repels hostile mantras"), ("పరయంత్రప్రభేదకాయ", "Parayantraprabhedakaya", "To the one who breaks hostile yantras"),
 ("సర్వగ్రహవినాశినే", "Sarvagrahavinashine", "To the one who removes all planetary afflictions"), ("భీమసేనసహాయకృతే", "Bhimasenasahayakrute", "To the helper of Bhima"),
], "Traditional namavali (public domain). First 16 of 108; full text pending verification.")
namavali("subrahmanya_ashtottaram", L("Subrahmanya Ashtottaram", "సుబ్రహ్మణ్య అష్టోత్తర శతనామావళి"), ["subrahmanya"], [
 ("స్కందాయ", "Skandaya", "To Skanda"), ("గుహాయ", "Guhaya", "To the one hidden in the heart"),
 ("షణ్ముఖాయ", "Shanmukhaya", "To the six-faced one"), ("ఫాలనేత్రసుతాయ", "Phalanetrasutaya", "To the son of the three-eyed Lord"),
 ("ప్రభవే", "Prabhave", "To the Master"), ("పింగళాయ", "Pingalaya", "To the golden one"),
 ("కృత్తికాసూనవే", "Krittikasunave", "To the son of the Krittikas"), ("శిఖివాహనాయ", "Shikhivahanaya", "To the rider of the peacock"),
 ("ద్విషడ్భుజాయ", "Dvishadbhujaya", "To the twelve-armed one"), ("ద్విషణ్ణేత్రాయ", "Dvishannetraya", "To the twelve-eyed one"),
 ("శక్తిధరాయ", "Shaktidharaya", "To the bearer of the spear"), ("పిశితాశప్రభంజనాయ", "Pishitashaprabhanjanaya", "To the destroyer of demons"),
 ("తారకాసురసంహారిణే", "Tarakasurasamharine", "To the slayer of Tarakasura"), ("రక్షోబలవిమర్దనాయ", "Rakshobalavimardanaya", "To the crusher of demon armies"),
 ("మత్తాయ", "Mattaya", "To the one rapt in bliss"), ("ప్రమత్తాయ", "Pramattaya", "To the one rapt in great bliss"),
], "Traditional namavali (public domain). First 16 of 108; full text pending verification.")
namavali("sai_baba_ashtottaram", L("Sai Baba Ashtottaram", "సాయిబాబా అష్టోత్తర శతనామావళి"), ["sai_baba"], [
 ("సాయినాథాయ", "Sainathaya", "To Sainath"), ("లక్ష్మీనారాయణాయ", "Lakshminarayanaya", "To the one who is Lakshmi Narayana"),
 ("కృష్ణరామశివమారుత్యాదిరూపాయ", "Krishnarama shiva marutyadi rupaya", "To the one seen as Krishna, Rama, Shiva and Hanuman"), ("శేషశాయినే", "Sheshashayine", "To the one who rests on Shesha"),
 ("గోదావరీతటశిరడీవాసినే", "Godavaritata shiradivasine", "To the dweller of Shirdi near the Godavari"), ("భక్తహృదాలయాయ", "Bhaktahrudalayaya", "To the one who lives in devotees' hearts"),
 ("సర్వహృన్నిలయాయ", "Sarvahrunnilayaya", "To the one who dwells in every heart"), ("భూతావాసాయ", "Bhutavasaya", "To the abode of all beings"),
 ("భూతభవిష్యద్భావవర్జితాయ", "Bhutabhavishyadbhavavarjitaya", "To the one beyond past and future"), ("కాలాతీతాయ", "Kalatitaya", "To the one beyond time"),
 ("కాలాయ", "Kalaya", "To Time itself"), ("కాలకాలాయ", "Kalakalaya", "To the Lord of time"),
 ("కాలదర్పదమనాయ", "Kaladarpadamanaya", "To the one who humbles death"), ("మృత్యుంజయాయ", "Mrutyunjayaya", "To the conqueror of death"),
 ("అమర్త్యాయ", "Amartyaya", "To the immortal one"), ("మర్త్యాభయప్రదాయ", "Martyabhayapradaya", "To the one who frees mortals from fear"),
], "Devotional namavali in common temple use. First 16 of 108; source and licence pending verification before launch.")
namavali("surya_dwadasa_namavali", L("Surya Dwadasa Namavali", "సూర్య ద్వాదశ నామావళి"), ["surya"], [
 ("మిత్రాయ", "Mitraya", "To the friend of all"), ("రవయే", "Ravaye", "To the shining one"),
 ("సూర్యాయ", "Suryaya", "To the one who moves all"), ("భానవే", "Bhanave", "To the radiant one"),
 ("ఖగాయ", "Khagaya", "To the one who moves through the sky"), ("పూష్ణే", "Pushne", "To the nourisher"),
 ("హిరణ్యగర్భాయ", "Hiranyagarbhaya", "To the golden womb of creation"), ("మరీచయే", "Marichaye", "To the Lord of rays"),
 ("ఆదిత్యాయ", "Adityaya", "To the son of Aditi"), ("సవిత్రే", "Savitre", "To the life-giver"),
 ("అర్కాయ", "Arkaya", "To the one worthy of praise"), ("భాస్కరాయ", "Bhaskaraya", "To the maker of light"),
], "The twelve names of Surya Namaskaram (public domain). Complete.", cat="namavali", complete=True)

stotra("venkateswara_suprabhatam", L("Sri Venkatesa Suprabhatam", "శ్రీ వేంకటేశ సుప్రభాతం"), ["venkateswara"], "suprabhatam", [],
       "Prativadi Bhayankara Annan (15th c., public domain). Opening verses; full text pending verification.", [
 ("కౌసల్యా సుప్రజా రామ పూర్వా సంధ్యా ప్రవర్తతే", "Kausalya supraja rama purva sandhya pravartate", L("Rama, dear son of Kausalya, the eastern dawn is breaking", "కౌసల్యా పుత్రా రామా, తూర్పు సంధ్య ఉదయిస్తోంది")),
 ("ఉత్తిష్ఠ నరశార్దూల కర్తవ్యం దైవమాహ్నికమ్", "Uttishtha narashardula kartavyam daivamahnikam", L("Arise, best of men; the day's sacred duties await", "లేవయ్యా పురుషోత్తమా, నేటి దైవ కర్తవ్యాలు ఉన్నాయి")),
 ("ఉత్తిష్ఠోత్తిష్ఠ గోవింద ఉత్తిష్ఠ గరుడధ్వజ", "Uttishthottishtha govinda uttishtha garudadhvaja", L("Arise, Govinda; arise, Lord whose banner bears Garuda", "లే గోవిందా, లే గరుడధ్వజా")),
 ("ఉత్తిష్ఠ కమలాకాంత త్రైలోక్యం మంగళం కురు", "Uttishtha kamalakanta trailokyam mangalam kuru", L("Arise, beloved of Lakshmi, and bless the three worlds", "లే కమలాకాంతా, ముల్లోకాలకు మంగళం చేయి")),
])
stotra("aditya_hridayam", L("Aditya Hridayam", "ఆదిత్య హృదయం"), ["surya"], "stotram", [7],
       "Valmiki Ramayana, Yuddha Kanda (public domain). Opening verses; full 31 verses pending verification.", [
 ("తతో యుద్ధపరిశ్రాంతం సమరే చింతయా స్థితమ్", "Tato yuddhaparishrantam samare chintaya sthitam", L("Rama stood on the battlefield, weary from war and lost in thought", "యుద్ధంతో అలసి రణభూమిలో ఆలోచనలో ఉన్న రాముని")),
 ("రావణం చాగ్రతో దృష్ట్వా యుద్ధాయ సముపస్థితమ్", "Ravanam chagrato drushtva yuddhaya samupasthitam", L("seeing Ravana before him, ready for battle", "ఎదుట యుద్ధానికి సిద్ధమైన రావణుని చూసి")),
 ("దైవతైశ్చ సమాగమ్య ద్రష్టుమభ్యాగతో రణమ్", "Daivataishcha samagamya drashtumabhyagato ranam", L("Having come with the gods to witness the battle", "దేవతలతో కలిసి యుద్ధం చూడ వచ్చిన")),
 ("ఉపాగమ్యాబ్రవీద్రామమగస్త్యో భగవాన్ ఋషిః", "Upagamyabravid ramam agastyo bhagavan rishih", L("the holy sage Agastya approached Rama and spoke", "భగవాన్ అగస్త్య మహర్షి రాముని సమీపించి చెప్పాడు")),
])
stotra("lingashtakam", L("Lingashtakam", "లింగాష్టకం"), ["shiva"], "stotram", [1],
       "Traditional, attributed to Adi Shankara (public domain). Opening verse; full text pending verification.", [
 ("బ్రహ్మమురారి సురార్చిత లింగం", "Brahma murari surarchita lingam", L("The Linga worshipped by Brahma, Vishnu and the gods", "బ్రహ్మ విష్ణు దేవతలు పూజించే లింగం")),
 ("నిర్మలభాసిత శోభిత లింగం", "Nirmala bhasita shobhita lingam", L("Pure, radiant and beautiful", "నిర్మలంగా ప్రకాశించే శోభాయమాన లింగం")),
 ("జన్మజ దుఃఖ వినాశక లింగం", "Janmaja duhkha vinashaka lingam", L("That ends the sorrow of birth", "జన్మ దుఃఖాన్ని నాశనం చేసే లింగం")),
 ("తత్ప్రణమామి సదాశివ లింగం", "Tat pranamami sadashiva lingam", L("To that Sadashiva Linga I bow", "ఆ సదాశివ లింగానికి నమస్కరిస్తున్నాను")),
])
stotra("sai_baba_namajapam", L("Om Sai Ram Namajapam", "ఓం సాయి రామ్ నామజపం"), ["sai_baba"], "namajapam", [4],
       "Traditional name chant (public domain).", [
 ("ఓం సాయి శ్రీ సాయి జయ జయ సాయి", "Om Sai Sri Sai Jaya Jaya Sai", L("Om Sai, glorious Sai, victory to Sai", "ఓం సాయి, శ్రీ సాయి, జయ జయ సాయి")),
 ("సద్గురు సాయినాథ మహారాజ్ కీ జై", "Sadguru Sainath Maharaj ki jai", L("Glory to the true Guru, Sainath Maharaj", "సద్గురు సాయినాథ మహారాజుకు జయం")),
], complete=True)


# Recording-only songs (no lyrics bundled yet; the recording carries them).
REC_ONLY = "Recording only: lyrics to follow after verification. See Audio credits for the recording's licence."
bhajan("guru_stotram", L("Guru Stotram", "గురు స్తోత్రం"), ["sai_baba"], [], [], 240, source=REC_ONLY, track="audio.free.guru_stotram", language="sa")
bhajan("sai_saranam", L("Sai Saranam", "సాయి శరణం"), ["sai_baba"], [], [], 300, source=REC_ONLY, track="audio.cc.sai_saranam")
bhajan("sai_baba_chalisa", L("Sai Baba Chalisa (Telugu)", "సాయిబాబా చాలీసా"), ["sai_baba"], [], [], 600, source=REC_ONLY, track="audio.cc.sai_baba_chalisa_telugu")
# sai_telugu_songs: pulled from Bhajans (a mislabelled Ashtottara loop). Its
# full 64-min track is no longer bundled; one 108-name cycle cut from it is the
# Grantham Sai Ashtottaram (GRANTHAM_ONLY below, founder 1 Dec 2026).
bhajan("lakshmi_aarti", L("Lakshmi Aarti", "లక్ష్మీ హారతి"), ["lakshmi", "durga"], [], [], 240, source=REC_ONLY, track="audio.free.lakshmi_aarti",
       language="hi")  # Hindi aarti, title unchanged; script only after the Appendix B proof-listen
bhajan("subrahmanya_ahvanam", L("Subrahmanya Ahvanam", "సుబ్రహ్మణ్య ఆవాహనం"), ["subrahmanya"], [], [], 120,
       source="Nama-japa chant: the name \"Subrahmanyam\" sung in three blocks (0-28 s, 43-58 s, 76-97 s), verified against the recording (audits/BHAJAN-VERIFICATION-2026-11-30.md).",
       verified=True, track="audio.free.subrahmanya_chant", kind="chant",
       chant=(("Subrahmanyam", "సుబ్రహ్మణ్యం"), [(0, 28), (43, 58), (76, 97)]))

stotra("gayatri_mantra", L("Gayatri Mantram", "గాయత్రీ మంత్రం"), ["surya"], "mantram", [7],
       "Rig Veda 3.62.10 (public domain). Full mantra; pending pandit verification.", [
 ("ఓం భూర్భువస్సువః", "Om bhur bhuvas suvah", L("Om. Earth, sky and heaven", "ఓం. భూమి, అంతరిక్షం, స్వర్గం")),
 ("తత్సవితుర్వరేణ్యం", "Tat savitur varenyam", L("That most excellent light of the Sun", "ఆ శ్రేష్ఠమైన సవితృ తేజస్సును")),
 ("భర్గో దేవస్య ధీమహి", "Bhargo devasya dhimahi", L("We meditate on the radiance of the divine", "ఆ దేవుని ప్రకాశాన్ని ధ్యానిస్తున్నాము")),
 ("ధియో యో నః ప్రచోదయాత్", "Dhiyo yo nah prachodayat", L("May it inspire our minds", "అది మా బుద్ధులను ప్రేరేపించుగాక")),
], complete=True)
stotra("maha_mrityunjaya", L("Maha Mrityunjaya Mantram", "మహా మృత్యుంజయ మంత్రం"), ["shiva"], "mantram", [1],
       "Rig Veda 7.59.12 (public domain). Full mantra; pending pandit verification.", [
 ("ఓం త్ర్యంబకం యజామహే", "Om tryambakam yajamahe", L("We worship the three-eyed Lord", "ముక్కంటి స్వామిని పూజిస్తున్నాము")),
 ("సుగంధిం పుష్టివర్ధనం", "Sugandhim pushtivardhanam", L("Fragrant, who nourishes all", "సుగంధుడు, అందరినీ పోషించువాడు")),
 ("ఉర్వారుకమివ బంధనాత్", "Urvarukamiva bandhanat", L("As the ripe cucumber is freed from its vine", "పండిన దోసపండు తీగ నుండి విడినట్లు")),
 ("మృత్యోర్ముక్షీయ మాఽమృతాత్", "Mrityor mukshiya mamritat", L("Free us from death, not from immortality", "మృత్యువు నుండి విముక్తి, అమృతత్వం నుండి కాదు")),
], complete=True)

# Wednesday's after-Archana song, confirmed by the founder 29 Nov 2026:
# Om Gam Ganapataye Namah. Puppy renders it in the Guruswamy voice (no
# licence to source); until the file lands the ritual's song step shows it
# as silent text ("recording pending"). No placeholder audio.
stotra("om_gam_ganapataye", L("Om Gam Ganapataye Namah", "ఓం గం గణపతయే నమః"), ["ganapathy"], "mantram", [],
       "Founder-confirmed Wednesday after-Archana song (29 Nov 2026). Guruswamy recording to be rendered by Puppy.",
       [("ఓం గం గణపతయే నమః", "Om Gam Ganapataye Namah", L("Salutations to Ganapathy", "గణపతికి నమస్కారం"))], complete=True)

for _g, (_te, _tr, _m) in MOOLA.items():
    stotra(f"moola_mantram_{_g}", L(f"Moola mantram: {_tr}", f"మూల మంత్రం: {_te}"), [_g], "moolamantram", [],
           "Founder-specified opening mantram for the daily Archana (29 Nov 2026). Telugu script pending verification.",
           [(_te, _tr, _m)], complete=True)

# Light packs: Day God mode only (aarti, signature chant, archana names).
for d in [
 dict(id="sai_baba", name=L("Sri Shirdi Sai Baba", "శ్రీ షిర్డీ సాయిబాబా"), epithet=L("Sainath, Sadguru", "సాయినాథుడు, సద్గురువు"),
      greeting=L("Om Sai Ram", "ఓం సాయి రామ్"), weekdays=[4], colors={"primary": "#7A3E12", "accent": "#E0A526"}, glyph="సా",
      closing={"type": "aarti", "audio": "placeholder://audio/sai_baba/aarti", "name": L("Sai Aarti", "సాయి హారతి")},
      chantings=["sai_baba_namajapam"], stotras=["sai_baba_ashtottaram", "sai_baba_namajapam"]),
 dict(id="surya", name=L("Sri Surya Narayana", "శ్రీ సూర్యనారాయణుడు"), epithet=L("Aditya, Bhaskara", "ఆదిత్యుడు, భాస్కరుడు"),
      greeting=L("Om Suryaya Namaha", "ఓం సూర్యాయ నమః"), weekdays=[7], colors={"primary": "#8A3A05", "accent": "#F2A33A"}, glyph="సూ",
      closing={"type": "aarti", "audio": "placeholder://audio/surya/aarti", "name": L("Surya Aarti", "సూర్య హారతి")},
      chantings=["aditya_hridayam", "gayatri_mantra"], stotras=["aditya_hridayam", "surya_dwadasa_namavali", "gayatri_mantra"]),
]:
    write(f"deities/{d['id']}.json", {
        "schema": "kalpam.deity/1", "id": d["id"], "version": 1, "updatedAt": DATE, "minAppVersion": "1.0.0",
        "name": d["name"], "epithet": d["epithet"], "greeting": d["greeting"], "weekdays": d["weekdays"],
        "colors": d["colors"], "idolGlyph": d["glyph"],
        "art": {"icon": f"placeholder://art/{d['id']}/icon", "hero": f"placeholder://art/{d['id']}/hero"},
        "sanctum": {"closing": closing(d)},
        # Day God plates v2 (29 Nov 2026): every Day God sanctum runs the same
        # 8-icon flow, so the light packs carry the 5-minute nitya pooja too
        # (mantra = the pack's own greeting; voice slots stay silent until
        # Guruswamy files exist).
        "poojas": [pooja({**d, "mantra": d["greeting"]}, "nitya5")], "chantings": d["chantings"], "stotras": d["stotras"], "bhajans": keep_bhajans(["sai_namo_namah", "sai_saranam", "sai_baba_chalisa", "guru_stotram"]) if d["id"] == "sai_baba" else [],
        "rituals": RITUALS[d["id"]], "status": "light",
    })

# index
idx = []
for p in sorted(ROOT.rglob("*.json")):
    if p.name == "index.json": continue
    j = json.loads(p.read_text(encoding="utf-8"))
    idx.append({"path": str(p.relative_to(ROOT)), "id": j["id"], "version": j["version"], "schema": j["schema"]})
write("index.json", {"schema": "kalpam.index/1", "id": "index", "version": 1, "packs": idx})
print(f"wrote {len(idx)} packs")
