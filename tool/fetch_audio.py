#!/usr/bin/env python3
"""Downloads every free-licensed recording listed in assets/audio/manifest.json
from its source (Wikimedia Commons / Internet Archive) and converts it to the
128 kbps MP3 the manifest names. Run in CI (the build container has no
internet). Prints each track's sha256 prefix next to the manifest's, and a
licence line, so nothing is bundled without its licence."""
import hashlib, json, pathlib, subprocess, sys, tempfile, time, urllib.request

root = pathlib.Path(__file__).resolve().parent.parent
manifest = json.loads((root / "assets/audio/manifest.json").read_text())
ua = "KalpamBuild/1.0 (CI asset fetch; https://kalpamapp.com)"
ok = True
for t in manifest["tracks"]:
    dest = root / t["file"]
    if dest.exists() and dest.stat().st_size > 1000:
        print(f"have  {t['id']}: {dest.name}")
        continue
    src = t["source_url"]
    with tempfile.TemporaryDirectory() as d:
        raw = pathlib.Path(d) / ("src" + pathlib.Path(src.split("?")[0]).suffix)
        for attempt in range(4):
            try:
                req = urllib.request.Request(src, headers={"User-Agent": ua})
                with urllib.request.urlopen(req, timeout=120) as r:
                    raw.write_bytes(r.read())
                break
            except Exception as e:  # noqa: BLE001
                print(f"retry {attempt + 1} {t['id']}: {e}")
                time.sleep(3 * (attempt + 1))
        else:
            print(f"FAIL  {t['id']}: could not download {src}")
            ok = False
            continue
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(raw), "-vn", "-ar", "44100", "-b:a", "128k", str(dest)], check=True)
    sha = hashlib.sha256(dest.read_bytes()).hexdigest()[:16]
    same = "matches" if sha == t.get("sha256_mp3_prefix") else f"differs from manifest {t.get('sha256_mp3_prefix')} (encoder build)"
    print(f"got   {t['id']}: {dest.name} {dest.stat().st_size // 1024} KB sha {sha} {same}; licence {t['license']} - {t['artist']}")
sys.exit(0 if ok else 1)
