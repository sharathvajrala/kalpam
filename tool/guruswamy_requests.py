#!/usr/bin/env python3
"""Every line the app speaks with the device TTS today, as exact text, so the
Guruswamy files can be rendered (decision of 28 Nov 2026: all male voice is
pre-rendered Guruswamy MP3s; nothing is synthesized in the app).

Writes captures/guruswamy/text-requests.md (human list) and
captures/guruswamy/text-requests.json (machine list, one entry per file,
with the manifest id the file will be wired to). Items that already have a
real recording (manifest:// bundled) are left out."""
import json, pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent
packs = [json.loads(p.read_text()) for p in sorted((root / "assets/packs").rglob("*.json")) if p.name != "index.json"]
kind = lambda j: j.get("schema", "").split("/")[0].replace("kalpam.", "")
by_id = {(kind(j), j["id"]): j for j in packs if "id" in j}
arb_te = json.loads((root / "lib/l10n/app_te.arb").read_text())
arb_en = json.loads((root / "lib/l10n/app_en.arb").read_text())

items = []  # dict(id, section, where, te, translit, en)


def add(fid, section, where, te="", translit="", en=""):
    items.append(dict(id=f"audio.gs.{fid}", file=f"assets/audio/guruswamy/{fid.replace('.', '-')}.mp3",
                      section=section, where=where, te=te.strip(), translit=translit.strip(), en=en.strip()))


def t(d, k):
    return (d or {}).get(k, "") if isinstance(d, dict) else ""


recorded = lambda ref: isinstance(ref, str) and ref.startswith("manifest://")

# 1. Pooja steps (Sannidhanam vidhanams), every deity, every pooja length.
# Many steps share the same words across gods and lengths: one file per
# distinct text, listed with every place it plays.
steps = {}
for (k, i), d in sorted(by_id.items()):
    if k != "deity":
        continue
    for p in d.get("poojas", []):
        for n, s in enumerate(p["steps"], 1):
            if recorded(s.get("voice")):
                continue
            te = " ".join(x for x in (t(s.get("instruction"), "te"), t(s.get("mantra"), "te")) if x)
            en = " ".join(x for x in (t(s.get("instruction"), "en"), t(s.get("mantra"), "en")) if x)
            steps.setdefault((s["upachara"], te, en), []).append(f"{i}/{p['id']} #{n}")
seen = {}
for (up, te, en), where in steps.items():
    seen[up] = seen.get(up, 0) + 1
    add(f"pooja.{up}.{seen[up]:02d}", "Sannidhanam pooja steps", ", ".join(where), te, "", en)

# 2. Archana names and chant-along stotras without a recording.
for (k, i), s in sorted(by_id.items()):
    if k != "stotra" or recorded(s.get("audio", {}).get("sung")):
        continue
    lines = s.get("lines", [])
    sec = ("Moola mantram (opens every everyday Archana)" if i.startswith("moola_mantram_")
           else "Archana names (ashtottaram / namavali)" if re.search("ashtottaram|saranam_108|namajapam", i) else "Chant-along stotras")
    for n, l in enumerate(lines, 1):
        add(f"stotra.{i}.{n:03d}", sec, f"{s['title']['en']} · line {n} of {len(lines)}", l.get("te", ""), l.get("translit", ""))

# 3. Bhajans that have lyrics but no recording.
for (k, i), b in sorted(by_id.items()):
    if k != "bhajan" or recorded(b.get("audio")) or not b.get("lyrics"):
        continue
    for n, l in enumerate(b["lyrics"], 1):
        add(f"bhajan.{i}.{n:03d}", "Bhajans (no recording yet)", f"{b['title']['en']} · line {n}", l.get("te", ""), l.get("translit", ""))

# 4. Vratam: sankalpam template, katha.
for (k, i), v in sorted(by_id.items()):
    if k != "vratam":
        continue
    for n, para in enumerate(v.get("katha", {}).get("paragraphs", []) if isinstance(v.get("katha"), dict) else [], 1):
        add(f"vratam.{i}.katha.{n:02d}", "Vratam katha", f"{v['name']['en']} · katha paragraph {n}", t(para, "te"), "", t(para, "en"))

# 4b. Sankalpam (Telugu). It names the day, the city, the devotee and the god,
# so one fixed file per day is impossible. Requested as fragments the app
# joins in order; the devotee's name and gotram are never rendered (the app
# pauses and shows them for the devotee to say aloud).
names = (root / "lib/core/panchangam/names.dart").read_text()
def te_list(const):
    body = names.split(f"const {const} = ", 1)[1].split("];", 1)[0]
    return re.findall(r"L\.bi\('[^']*', '([^']*)'\)", body) or re.findall(r"'([^']*)'", body)
SK = "Sankalpam fragments (joined by the app)"
fixed = ["మమ ఉపాత్త సమస్త దురితక్షయద్వారా శ్రీ పరమేశ్వర ప్రీత్యర్థం,",
         "శుభే శోభనే ముహూర్తే, శ్రీ మహావిష్ణోరాజ్ఞయా ప్రవర్తమానస్య,",
         "అద్య బ్రహ్మణః ద్వితీయ పరార్థే, శ్వేతవరాహ కల్పే, వైవస్వత మన్వంతరే, కలియుగే ప్రథమ పాదే,",
         "జంబూద్వీపే భరతవర్షే భరతఖండే, అస్మిన్ క్షేత్రే,",
         "సకుటుంబస్య క్షేమ స్థైర్య విజయ ఆయురారోగ్య ఐశ్వర్యాభివృద్ధ్యర్థం,",
         "యథాశక్తి పూజాం కరిష్యే."]
for n, x in enumerate(fixed, 1):
    add(f"sankalpam.fixed.{n:02d}", SK, f"fixed line {n}", x)
for n, x in enumerate(te_list("_samTe"), 1):
    add(f"sankalpam.samvatsara.{n:02d}", SK, f"year {n} of 60", f"శ్రీ {x} నామ సంవత్సరే,")
for n, x in enumerate(["ఉత్తరాయణే", "దక్షిణాయనే"], 1):
    add(f"sankalpam.ayana.{n}", SK, "ayana", x + ",")
for n, x in enumerate(te_list("rituNames"), 1):
    add(f"sankalpam.ritu.{n}", SK, "ritu", f"{x} ఋతౌ,")
for n, x in enumerate(te_list("masaNames"), 1):
    add(f"sankalpam.masa.{n:02d}", SK, "month", f"{x.rstrip('ం')} మాసే,")
for n, x in enumerate(["శుక్ల పక్షే", "కృష్ణ పక్షే"], 1):
    add(f"sankalpam.paksha.{n}", SK, "paksha", x + ",")
for n, x in enumerate(te_list("tithiNames") + ["పౌర్ణమి", "అమావాస్య"], 1):
    add(f"sankalpam.tithi.{n:02d}", SK, "tithi", f"{x} తిథౌ,")
for n, x in enumerate(te_list("vasaraSanskrit"), 1):
    add(f"sankalpam.vasara.{n}", SK, "weekday (Mon=1)", x + ",")
for n, x in enumerate(te_list("nakshatraNames"), 1):
    add(f"sankalpam.nakshatra.{n:02d}", SK, "nakshatra", f"{x} నక్షత్రే,")
for (k, i), d in sorted(by_id.items()):
    if k == "deity":
        add(f"sankalpam.deity.{i}", SK, f"{d['name']['en']}: god + purpose",
            f"శ్రీ {d['name']['te']} ప్రీత్యర్థం, {t((d.get('rituals') or {}).get('purpose'), 'te')},")

# 5. Spoken app phrases (ritual guidance, Elder Mode).
for key in ["ritualComplete", "poojaCompleteMsg", "micUnavailable"]:
    if key in arb_te:
        add(f"phrase.{key}", "Spoken app phrases", f"l10n key {key}", arb_te[key], "", arb_en.get(key, ""))

out = root / "captures/guruswamy"
out.mkdir(parents=True, exist_ok=True)
(out / "text-requests.json").write_text(json.dumps(items, ensure_ascii=False, indent=1))
secs = {}
for it in items:
    secs.setdefault(it["section"], []).append(it)
md = ["# Guruswamy voice: text still to be rendered", "",
      "Generated by `tool/guruswamy_requests.py` from the content packs. Each row becomes one MP3 at the path shown,",
      "wired to the manifest id shown. Lines that already have a real recording are not listed.", "",
      "| Section | Files |", "|---|---|"] + [f"| {s} | {len(v)} |" for s, v in secs.items()] + [f"| **Total** | **{len(items)}** |", ""]
for s, v in secs.items():
    md += [f"## {s}", "", "| File | Where it plays | Telugu | Transliteration / English |", "|---|---|---|---|"]
    for it in v:
        cell = lambda x: x.replace("|", "\\|").replace("\n", " ")
        md.append(f"| `{pathlib.PurePath(it['file']).name}` | {cell(it['where'])} | {cell(it['te'])} | {cell(it['translit'] or it['en'])} |")
    md.append("")
(out / "text-requests.md").write_text("\n".join(md))
print("\n".join(md[6:6 + len(secs) + 1]))
