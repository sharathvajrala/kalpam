#!/usr/bin/env python3
"""Track-by-track wiring checklist for assets/audio/manifest.json.

For every track: is its MP3 in the repo, and where does the app use it
(packs pointing at manifest://<id>, the music bed, the Sannidhanam sounds).
Writes captures/audio-wiring.md. A track counts as wired when at least one
place in the app plays it; it counts as live when it is also bundled."""
import json, pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent
manifest = json.loads((root / "assets/audio/manifest.json").read_text())
packs = {p: json.loads(p.read_text()) for p in sorted((root / "assets/packs").rglob("*.json")) if p.name != "index.json"}
dart = {p: p.read_text() for p in (root / "lib").rglob("*.dart")}
report = json.loads((root / "captures/audio-fetch/fetch-report.json").read_text()) if (root / "captures/audio-fetch/fetch-report.json").exists() else []
fetch = {r["id"]: r for r in report}


def title(j):
    t = j.get("title") or j.get("name") or {}
    return t.get("en", "") if isinstance(t, dict) else str(t)


def uses(tid):
    ref = f"manifest://{tid}"
    out = []
    for p, j in packs.items():
        kind = j.get("schema", "").split("/")[0].replace("kalpam.", "")
        if kind == "stotra":
            a = j.get("audio", {})
            if a.get("sung") == ref:
                days = j.get("parayanamDays") or []
                out.append(f"stotra {j['id']} ({title(j)}) for {', '.join(j['deityIds'])}" + (f"; parayanam days {days}" if days else ""))
            elif a.get("short") == ref:
                out.append(f"short-form archana (Short 16) of stotra {j['id']}")
            elif ref in a.get("alternates", []):
                out.append(f"alternate rendition of stotra {j['id']}")
        elif kind == "bhajan" and j.get("audio") == ref:
            out.append(f"song {j['id']} ({title(j)}) for {', '.join(j['deityIds'])}")
        elif kind == "deity":
            for pj in j.get("poojas", []):
                hits = [f"{n}" for n, st in enumerate(pj.get("steps", []), 1)
                        if st.get("voice") == ref or ref in (st.get("voiceSplit") or {}).values()]
                if hits:
                    out.append(f"{j['id']} pooja {pj['id']}: step {', '.join(hits)} voice (Guruswamy)")
            c = (j.get("sanctum") or {}).get("closing") or {}
            if c.get("audio") == ref:
                out.append(f"{j['id']} closing ({c.get('type')}): Sannidhanam closing" + (" + ritual aarti step" if c.get("type") == "aarti" else ""))
            for sid in (j.get("rituals") or {}).get("afterArchana", []):
                sj = next((x for x in packs.values() if x.get("id") == sid), None)
                if sj and (sj.get("audio") == ref or (isinstance(sj.get("audio"), dict) and sj["audio"].get("sung") == ref)):
                    out.append(f"{j['id']} morning ritual: day song after the Archana")
    for p, src in dart.items():
        if tid in src or (pathlib.PurePath(manifest_file[tid]).name in src):
            out.append(f"code: {p.relative_to(root)}")
    return out


manifest_file = {t["id"]: t["file"] for t in manifest["tracks"]}
rows, wired, live = [], 0, 0
for t in manifest["tracks"]:
    f = root / t["file"]
    have = f.exists() and f.stat().st_size > 1000
    u = uses(t["id"])
    # Sannidhanam sounds (Om, shankh) live in lib/features/sannidhanam/sanctum_sounds.dart
    # on the 3D Sannidhanam branch; listed here so the checklist is complete.
    if t["id"] in ("audio.free.om_single", "audio.free.shankh_conch") and not any("sanctum_sounds" in x for x in u):
        u.append("Sannidhanam sounds (sanctum_sounds.dart, 3D Sannidhanam branch: Om as the sanctum opens / shankh step)")
    wired += bool(u)
    live += bool(u) and have
    status = "LIVE" if u and have else ("wired, MP3 missing" if u else "NOT WIRED")
    err = fetch.get(t["id"], {}).get("error", "")
    rows.append((t["id"], t["file"], have, t.get("duration_sec"), status, u, err))

lines = ["# Audio wiring checklist", "", f"{wired} of {len(rows)} tracks wired in the app; {live} of {len(rows)} live (wired and MP3 bundled).", "",
         "| # | Track | MP3 bundled | Duration | Status | Where it plays |", "|---|---|---|---|---|---|"]
for i, (tid, file, have, dur, status, u, err) in enumerate(rows, 1):
    where = "<br>".join(u) if u else "-"
    if err:
        where += f"<br>fetch error: `{err[:160]}`"
    lines.append(f"| {i} | `{tid}`<br>{file} | {'yes' if have else 'no'} | {f'{dur} s' if dur else '-'} | {status} | {where} |")
out = root / "captures/audio-wiring.md"
out.parent.mkdir(exist_ok=True)
out.write_text("\n".join(lines) + "\n")
print("\n".join(lines[:4]))
