"""The per-god Guruswamy render list for the everyday flow (Ayyappa template,
founder 29 Nov 2026). Reads the manifest slots (tool/gs_slots.py) and the
content packs and writes project-docs/GURUSWAMY-RENDER-LIST.md: for every
god, every everyday-flow slot still pending, its exact file name and text.

Usage: python3 tool/guruswamy_render_list.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKS = ROOT / "assets/packs"
man = {t["id"]: t for t in json.loads((ROOT / "assets/audio/manifest.json").read_text(encoding="utf-8"))["tracks"]}

GODS = ["shiva", "hanuman", "ganapathy", "sai_baba", "lakshmi", "venkateswara", "surya", "durga", "subrahmanya", "ayyappa"]
DAY = {"shiva": "Monday", "hanuman": "Tuesday", "ganapathy": "Wednesday", "sai_baba": "Thursday", "lakshmi": "Friday",
       "venkateswara": "Saturday", "surya": "Sunday", "durga": "chosen god", "subrahmanya": "chosen god", "ayyappa": "chosen god"}

# The one phrase in Ayyappa's 05b that names him (transcript of step-05 /
# 05b, captures/transcripts-*). Every other word of 05b stays the same.
AYYAPPA_PHRASE = "శ్రీ పూర్ణా పుష్కలాంబా సమేత శ్రీ హరిహరపుత్ర అయ్యప్ప స్వామినః ప్రీత్యర్థం"
# The god's dedication in the same form. PROPOSED (traditional Telugu
# Sankalpam forms); founder / pandit check before rendering.
PHRASE = {
    "shiva": "శ్రీ పార్వతీ సమేత శ్రీ పరమేశ్వర స్వామినః ప్రీత్యర్థం",
    "hanuman": "శ్రీ సీతారామచంద్ర పాదారవింద భక్త శ్రీ ఆంజనేయ స్వామినః ప్రీత్యర్థం",
    "ganapathy": "శ్రీ సిద్ధి బుద్ధి సమేత శ్రీ మహాగణపతి దేవతా ప్రీత్యర్థం",
    "sai_baba": "శ్రీ షిర్డీ సాయినాథ సద్గురు స్వామినః ప్రీత్యర్థం",
    "lakshmi": "శ్రీ మహావిష్ణు సమేత శ్రీ మహాలక్ష్మీ దేవతా ప్రీత్యర్థం",
    "venkateswara": "శ్రీ పద్మావతీ సమేత శ్రీ వేంకటేశ్వర స్వామినః ప్రీత్యర్థం",
    "surya": "శ్రీ ఛాయా సంజ్ఞా సమేత శ్రీ సూర్యనారాయణ స్వామినః ప్రీత్యర్థం",
    "durga": "శ్రీ కనకదుర్గా దేవతా ప్రీత్యర్థం",
    "subrahmanya": "శ్రీ వల్లీ దేవసేనా సమేత శ్రీ సుబ్రహ్మణ్య స్వామినః ప్రీత్యర్థం",
}
# Ayyappa's 05b as heard (CI transcript, captures/transcripts-4-*; Puppy's
# own script is the authority where the two differ).
AYYAPPA_05B = ("మమ సహకుటుంబస్య క్షేమ స్థైర్య ధైర్య విజయ అభయ ఆయురారోగ్య ఐశ్వర్యాభివృద్ధ్యర్థం, ధర్మార్థ కామ మోక్ష చతుర్విధ ఫల పురుషార్థ సిద్ధ్యర్థం, "
               "ధన కనక వస్తు వాహన సమృద్ధ్యర్థం, సర్వాభీష్ట సిద్ధ్యర్థం, " + "{PHRASE}" + ", సంభవద్భిః ద్రవ్యైః సంభవద్భిః ఉపచారైశ్చ సంభవతా నియమేన "
               "సంభవితా ప్రకారేణ యావచ్ఛక్తి ధ్యాన ఆవాహనాది షోడశోపచార పూజాం కరిష్యే. నిర్విఘ్న పూజా పరిసమాప్త్యర్థం ఆదౌ శ్రీ మహాగణపతి పూజాం కరిష్యే.")
# How each god is named inside the step lines (Ayyappa: శ్రీ హరిహరపుత్ర / శ్రీ అయ్యప్ప స్వామి).
NAMED = {"shiva": "శ్రీ పరమేశ్వర", "hanuman": "శ్రీ ఆంజనేయ స్వామి", "ganapathy": "శ్రీ మహాగణపతి", "sai_baba": "శ్రీ సాయినాథ",
         "lakshmi": "శ్రీ మహాలక్ష్మీ అమ్మవారి", "venkateswara": "శ్రీ వేంకటేశ్వర స్వామి", "surya": "శ్రీ సూర్యనారాయణ స్వామి",
         "durga": "శ్రీ కనకదుర్గా అమ్మవారి", "subrahmanya": "శ్రీ సుబ్రహ్మణ్య స్వామి"}
TO = {g: ("అమ్మవారికి" if g in ("lakshmi", "durga") else "స్వామికి") for g in NAMED}
# The god's gayatri for the Mantrapushpam (Ayyappa's step 31 is the Shasta
# gayatri twice, then స్వామియే శరణం అయ్యప్ప). PROPOSED traditional forms.
GAYATRI = {
    "shiva": "ఓం తత్పురుషాయ విద్మహే మహాదేవాయ ధీమహి తన్నో రుద్రః ప్రచోదయాత్",
    "hanuman": "ఓం ఆంజనేయాయ విద్మహే వాయుపుత్రాయ ధీమహి తన్నో హనుమత్ ప్రచోదయాత్",
    "ganapathy": "ఓం ఏకదంతాయ విద్మహే వక్రతుండాయ ధీమహి తన్నో దంతిః ప్రచోదయాత్",
    "sai_baba": "ఓం షిర్డీవాసాయ విద్మహే సచ్చిదానందాయ ధీమహి తన్నో సాయి ప్రచోదయాత్",
    "lakshmi": "ఓం మహాలక్ష్మ్యై చ విద్మహే విష్ణుపత్న్యై చ ధీమహి తన్నో లక్ష్మీః ప్రచోదయాత్",
    "venkateswara": "ఓం నిరంజనాయ విద్మహే నిరాభాసాయ ధీమహి తన్నో శ్రీనివాసః ప్రచోదయాత్",
    "surya": "ఓం భాస్కరాయ విద్మహే మహాద్యుతికరాయ ధీమహి తన్నో ఆదిత్యః ప్రచోదయాత్",
    "durga": "ఓం కాత్యాయనాయ విద్మహే కన్యకుమారి ధీమహి తన్నో దుర్గిః ప్రచోదయాత్",
    "subrahmanya": "ఓం తత్పురుషాయ విద్మహే మహాసేనాయ ధీమహి తన్నో షణ్ముఖః ప్రచోదయాత్",
}
ARCHANA_LEAD = "ఒక్కో నామానికి ఒక్కో పుష్పం సమర్పిస్తూ అర్చన చేద్దాం."  # Ayyappa's archana-16 lead-in (transcript)

STEP_NAMES = {"step_03": "Deepam", "step_31": "Pushpam (Mantrapushpam)", "step_27": "Naivedyam", "step_29": "Aarti (Neerajanam)",
              "step_23": "Namaskaram", "step_36": "Closing"}
U = {"step_03": "deepam", "step_31": "pushpam", "step_27": "naivedyam", "step_29": "aarti", "step_23": "namaskaram", "step_36": "closing"}


def pack(kind, i):
    return json.loads((PACKS / kind / f"{i}.json").read_text(encoding="utf-8"))


def fname(tid):
    return Path(man[tid]["file"]).name


out = ["# Guruswamy render list: every god's everyday flow (Ayyappa template)", "",
       "Founder rule (29 Nov 2026): every spoken line for every god is a Guruswamy recording, rendered by Puppy to",
       "VOICE-SPEC.md (125 %, tanpura bed 0.17). Never device TTS, never a substitute voice.", "",
       "**How a file goes in:** name it exactly as below and put it in `assets/audio/guruswamy/` (copy to project files",
       "`kalpam/audio/guruswamy/`). Its manifest slot (`audio.gs.<god>.*`) already exists with `pending: true`; clear",
       "`pending` and set `duration_sec`. `tool/build_packs.py` wires a slot the moment its MP3 exists, and every CI",
       "build runs it, so no code changes. Generated by `tool/guruswamy_render_list.py`.", "",
       "**Shared, no render needed:** `step-05a-sankalpam-before-name.mp3`, `step-05-prompt-guruswamy.mp3` and",
       "`step-03-deeparadhana.mp3` name no god (CI transcript, captures/transcripts-4), so every god plays Ayyappa's files. Every god's Sankalpam is audible today:",
       "05a, Guruswamy's prompt and the 5.0 s name pause. The god's own 05b joins as soon as it is rendered.", "",
       "**Text status:** the god dedications in 05b are PROPOSED traditional forms, and every Archana list except",
       "Surya's is a 16-name SAMPLE (`complete: false` in its pack). Both need the founder's or a pandit's check",
       "before rendering. The content rule stands: nothing unverified is presented as verified.", ""]
count = 0
for g in GODS:
    d = pack("deities", g)
    r = d["rituals"]
    rows = []

    def row(slot, text, note=""):
        global count
        tid = f"audio.gs.{g}.{slot}"
        if tid not in man or not man[tid].get("pending"):
            return
        count += 1
        rows.append(f"| `{fname(tid)}` | `{tid}` | {text} | {note} |")

    if g != "ayyappa":
        b = AYYAPPA_05B.replace("{PHRASE}", PHRASE[g])
        if g == "ganapathy":
            b = b.replace("నిర్విఘ్న పూజా పరిసమాప్త్యర్థం ఆదౌ శ్రీ మహాగణపతి పూజాం కరిష్యే.", "")
        row("step_05b", f"{b.strip()}<br>(Ayyappa's 05b with ONE phrase changed: «{AYYAPPA_PHRASE}» → «{PHRASE[g]}»)",
            "Sankalpam after the name. The dedication is proposed (check first)."
            + (" Ayyappa's 05b ends «నిర్విఘ్న పూజా పరిసమాప్త్యర్థం ఆదౌ శ్రీ మహాగణపతి పూజాం కరిష్యే»; it is left out for Ganapathy's own pooja." if g == "ganapathy" else ""))
    m = pack("stotras", r["moolaMantram"]) if r.get("moolaMantram") else None
    if m:
        row("moola_mantram", " ".join(x["te"] for x in m["lines"]) + f" ({' '.join(x['translit'] for x in m['lines'])})",
            "Moola mantram, opens the Archana. Founder-given text." + (" Replaces the free japa recording om-namah-shivaya.mp3." if g == "shiva" else ""))
    a = pack("stotras", r["archana"])
    n = min(16, len(a["lines"]))
    names = " · ".join(x["te"] for x in a["lines"][:n])
    if g != "ayyappa":
        row("archana_16", f"{ARCHANA_LEAD} {names}",
            f"Archana, {n} names, one file like archana-16-names-guruswamy.mp3."
            + ("" if a["complete"] else " SAMPLE names: verify first."))
    row("archana_closing", "Same words as Ayyappa's archana-closing-guruswamy.mp3 (సర్వే జనాః సుఖినో భవంతు, then the completion line)"
        + ("" if g == "ayyappa" else f", with {d['name']['te']} wherever Ayyappa's names Swamy"),
        "Closing slot after the Archana.")
    if g != "ayyappa":
        nitya = next(p for p in d["poojas"] if p["id"] == "nitya5")
        deep = next(x for x in nitya["steps"] if x["upachara"] == "deepam")["mantra"]["te"]
        namah = deep.replace(" దీపం దర్శయామి", "")
        dhy = d.get("dhyana", {}).get("te") if isinstance(d.get("dhyana"), dict) else None
        dhy = dhy or next((x for p in d["poojas"] for x in p["steps"] if x["upachara"] == "dhyanam"), {}).get("mantra", {}).get("te", "")
        steps = {
            "step_23": (f"{TO[g]} నమస్కారం చేద్దాం. {dhy}",
                        "Namaskaram. Ayyappa's is his dhyana verse (ఓం రత్నాభం సుప్రసన్నం … నమామి). The verse shown is the pack's, often only its first half: give Guruswamy the full verse."),
            "step_27": (f"{TO[g]} నైవేద్యం సమర్పిద్దాం. [Ayyappa's step-27 verses, unchanged] {namah} నైవేద్యం సమర్పయామి. [Ayyappa's prana-ahuti and achamaniyam lines, unchanged]",
                        "Naivedyam: Ayyappa's step 27 word for word, with «ఓం శ్రీ హరిహరపుత్రాయ నమః» → «" + namah + "»" + (" and స్వామికి → అమ్మవారికి" if TO[g] != "స్వామికి" else "") + "."),
            "step_29": (f"కర్పూరం వెలిగించి {TO[g]} హారతి ఇద్దాం. ఘృతవర్తి సహస్రైశ్చ కర్పూర శకలైః స్థితం నీరాజనం మయా దత్తం గృహాణ వరదో భవ. {namah} ఆనంద కర్పూర నీరాజనం సమర్పయామి. శుద్ధ ఆచమనీయం సమర్పయామి.",
                        "Aarti: Ayyappa's step 29 with «ఓం శ్రీ హరిహరపుత్రాయ నమః» → «" + namah + "»."),
            "step_31": (f"మంత్రపుష్పం సమర్పిద్దాం. {GAYATRI[g]}. {GAYATRI[g]}. {' '.join(x['te'] for x in m['lines']) if m else ''}",
                        "Pushpam: Ayyappa's is the Shasta gayatri twice, then స్వామియే శరణం అయ్యప్ప. Here the god's gayatri (PROPOSED, check first) and moola mantram."),
            "step_36": (f"పూజ ముగిసింది. సర్వం {NAMED[g]} పాదార్పణమస్తు. ఓం శాంతిః శాంతిః శాంతిః",
                        "Closing: Ayyappa's step 36 with శ్రీ అయ్యప్ప స్వామి → " + NAMED[g] + "."),
        }
        for slot, (text, note) in steps.items():
            row(slot, text, f"5-minute Archana. {note}")
    if not rows:
        continue
    out += [f"## {d['name']['en']} ({d['name']['te']}), {DAY[g]}", "", "| File | Slot | Text (Telugu) | Notes |", "|---|---|---|---|", *rows, ""]

# Other everyday-flow lines that are still silent text (not in the Ayyappa
# template's slots; listed so nothing displayed goes unvoiced unnoticed).
extra = []
for g in GODS:
    d = pack("deities", g)
    r = d["rituals"]
    for k in ("suprabhatam", "morningChant", "eveningChant"):
        sid = r.get(k)
        if not sid:
            continue
        s = pack("stotras", sid)
        if not s["audio"]["sung"].startswith("placeholder://"):
            continue
        extra.append(f"| {d['name']['en']} | {k} | `{sid}` | {s['title']['en']} ({len(s['lines'])} lines{'' if s['complete'] else ', SAMPLE text'}) |")
out += ["## Also silent in the everyday flow (chant steps with no recording)", "",
        "These show their text and have no recording. The exact lines are in each stotra pack (`assets/packs/stotras/<id>.json`)",
        "and in `captures/guruswamy/text-requests.md`.", "", "| God | Step | Stotra | What |", "|---|---|---|---|", *extra, ""]
(ROOT / "project-docs/GURUSWAMY-RENDER-LIST.md").write_text("\n".join(out), encoding="utf-8")
print(f"render list: {count} files")
