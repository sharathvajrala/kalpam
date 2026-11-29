"""Per-god Guruswamy slots on the Ayyappa template (founder, 29 Nov 2026:
"every god the same streamline, no changes across the app").

Adds to assets/audio/manifest.json, for every god, the same track ids the
Ayyappa everyday flow uses (audio.gs.<god>.*). A slot whose recording is
god-neutral points at Ayyappa's file and is live; every other slot is
`pending: true` with the file name Guruswamy's render must carry. Dropping
that MP3 into assets/audio/guruswamy/ (and clearing `pending`) is all it
takes: tool/build_packs.py wires a slot as soon as its file exists, and the
CI builds run build_packs.py. Idempotent; run after editing SLOTS.

Usage: python3 tool/gs_slots.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAN = ROOT / "assets/audio/manifest.json"
GODS = ["ayyappa", "shiva", "hanuman", "ganapathy", "sai_baba", "lakshmi", "venkateswara", "surya", "durga", "subrahmanya"]

# slot -> (Ayyappa's file name, what it is). Order = the everyday flow.
SLOTS = {
    "step_05a": ("step-05a-sankalpam-before-name.mp3", "Sankalpam, before the name"),
    "step_05_prompt": ("step-05-prompt-guruswamy.mp3", "Sankalpam: Guruswamy asks for the gotram and name"),
    "step_05b": ("step-05b-sankalpam-after-name.mp3", "Sankalpam, after the name"),
    "step_03": ("step-03-deeparadhana.mp3", "5-minute Archana: Deepam"),
    "moola_mantram": ("moola-mantram-guruswamy.mp3", "Moola mantram (opens the Archana)"),
    "archana_16": ("archana-16-names-guruswamy.mp3", "Archana, 16 names"),
    "archana_closing": ("archana-closing-guruswamy.mp3", "Archana closing: Sarve Jana Sukhino Bhavantu and completion"),
    "step_31": ("step-31-mantrapushpam.mp3", "5-minute Archana: Pushpam (Mantrapushpam)"),
    "step_27": ("step-27-naivedyam.mp3", "5-minute Archana: Naivedyam"),
    "step_29": ("step-29-neerajanam.mp3", "5-minute Archana: Aarti (Neerajanam)"),
    "step_23": ("step-23-namaskaram.mp3", "5-minute Archana: Namaskaram"),
    "step_36": ("step-36-ending.mp3", "5-minute Archana: Closing"),
}

# Recordings whose words name no god (checked against the CI transcripts,
# captures/transcripts-*): every god plays Ayyappa's file for these.
SHARED = {"step_05a", "step_05_prompt", "step_03"}


def main():
    j = json.loads(MAN.read_text(encoding="utf-8"))
    tracks = j["tracks"]
    by_id = {t["id"]: t for t in tracks}
    template = by_id["audio.gs.ayyappa.step_05a"]
    for g in GODS:
        name = json.loads((ROOT / f"assets/packs/deities/{g}.json").read_text(encoding="utf-8"))["name"]["en"]
        for slot, (fname, what) in SLOTS.items():
            tid = f"audio.gs.{g}.{slot}"
            ay = by_id.get(f"audio.gs.ayyappa.{slot}")
            if g == "ayyappa":
                if ay is not None:
                    continue  # Ayyappa's own recordings stay exactly as they are.
                file = f"assets/audio/guruswamy/{fname}"
            elif slot in SHARED and ay is not None:
                file = ay["file"]
            else:
                file = f"assets/audio/guruswamy/{g}-{fname}"
            have = (ROOT / file).exists()
            entry = {
                "id": tid,
                **({} if have else {"pending": True}),
                "title": f"{name}: {what} (Guruswamy)",
                "file": file,
                "duration_sec": (ay or {}).get("duration_sec", 0) if have and slot in SHARED else by_id.get(tid, {}).get("duration_sec", 0),
                "usage": f"{what}, {name}'s everyday flow (Ayyappa template, founder 29 Nov 2026)."
                + (" God-neutral: the same recording as Ayyappa's." if slot in SHARED else " Guruswamy render on the request list until it lands."),
                "source_url": "",
                "source_page": template["source_page"],
                "license": template["license"],
                "artist": template["artist"],
                "sha256_mp3_prefix": by_id.get(tid, {}).get("sha256_mp3_prefix", ""),
                "encoding": template["encoding"],
            }
            if tid in by_id:
                by_id[tid].clear()
                by_id[tid].update(entry)
            else:
                tracks.append(entry)
                by_id[tid] = entry
    MAN.write_text(json.dumps(j, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    pend = sum(1 for t in tracks if t["id"].startswith("audio.gs.") and t.get("pending"))
    print(f"manifest: {len(tracks)} tracks, {pend} Guruswamy slots pending")


if __name__ == "__main__":
    main()
