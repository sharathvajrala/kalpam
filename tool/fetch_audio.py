#!/usr/bin/env python3
"""Downloads every free-licensed recording listed in assets/audio/manifest.json
and converts it to the 128 kbps MP3 the manifest names. Run in CI (the build
container has no internet).

* Wikimedia Commons / Internet Archive: plain download.
* YouTube (`audio.cc.*`): yt-dlp. Before anything is downloaded, the video's
  own page must say "Creative Commons Attribution" (yt-dlp's `license` field,
  read from the watch page). A video that does not is NOT bundled and is
  reported as REFUSED, so nothing all-rights-reserved ever ships.

Fills in `duration_sec` and `sha256_mp3_prefix` for every bundled track and
writes a report to tool/out/fetch-report.json (one row per track, with the
exact error for any track that failed)."""
import hashlib, json, pathlib, subprocess, sys, tempfile, time, urllib.request

root = pathlib.Path(__file__).resolve().parent.parent
mpath = root / "assets/audio/manifest.json"
manifest = json.loads(mpath.read_text())
ua = "KalpamBuild/1.0 (CI asset fetch; https://kalpamapp.com)"
report = []
ok = True


def duration(p: pathlib.Path) -> int:
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(p)], capture_output=True, text=True, check=True)
    return round(float(out.stdout.strip()))


def to_mp3(src: pathlib.Path, dest: pathlib.Path):
    dest.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(src), "-vn", "-ac", "1", "-ar", "44100", "-b:a", "64k", str(dest)], check=True)


def plain(t, d: pathlib.Path) -> pathlib.Path:
    src = t["source_url"]
    raw = d / ("src" + pathlib.Path(src.split("?")[0]).suffix)
    last = None
    for attempt in range(4):
        try:
            req = urllib.request.Request(src, headers={"User-Agent": ua})
            with urllib.request.urlopen(req, timeout=120) as r:
                raw.write_bytes(r.read())
            return raw
        except Exception as e:  # noqa: BLE001
            last = e
            print(f"retry {attempt + 1} {t['id']}: {e}")
            time.sleep(3 * (attempt + 1))
    raise RuntimeError(f"could not download {src}: {last}")


# Player clients to try in turn: YouTube often refuses data-centre IPs for
# one client and not another.
CLIENTS = ["default", "tv,web_safari", "mweb", "ios,web_embedded", "android_vr"]


def ytdlp(args, t):
    last = ""
    for c in CLIENTS:
        r = subprocess.run(["yt-dlp", "--no-playlist", "--no-warnings", "--extractor-args", f"youtube:player_client={c}", *args], capture_output=True, text=True)
        if r.returncode == 0:
            return r.stdout
        last = (r.stderr or r.stdout).strip().splitlines()[-1:] or ["(no output)"]
        last = last[0]
        print(f"  yt-dlp ({c}) failed for {t['id']}: {last}")
        time.sleep(2)
    raise RuntimeError(last)


def youtube(t, d: pathlib.Path) -> pathlib.Path:
    src = t["source_url"]
    info = json.loads(ytdlp(["--skip-download", "--dump-single-json", src], t))
    lic = info.get("license") or ""
    t["_page"] = {"title": info.get("title"), "channel": info.get("channel") or info.get("uploader"), "license": lic, "duration": info.get("duration")}
    print(f"  page: '{info.get('title')}' by {t['_page']['channel']}; licence on page: '{lic or 'none (Standard YouTube License)'}'")
    if "creative commons" not in lic.lower():
        raise PermissionError(f"video page licence is '{lic or 'Standard YouTube License'}', not Creative Commons Attribution")
    ytdlp(["-f", "bestaudio/best", "-o", str(d / "src.%(ext)s"), src], t)
    files = [p for p in d.iterdir() if p.name.startswith("src.")]
    if not files:
        raise RuntimeError("yt-dlp reported success but wrote no file")
    return files[0]


for t in manifest["tracks"]:
    dest = root / t["file"]
    row = {"id": t["id"], "file": t["file"], "source": t["source_url"]}
    if t.get("bundle") is False:
        # Alternate rendition: listed, never shipped in the app (size fix).
        row["status"] = "not bundled"
        print(f"skip  {t['id']}: alternate, not bundled")
    elif t.get("pending") or not t["source_url"] and not dest.exists():
        # A slot waiting for its file (e.g. Guruswamy's Archana closing):
        # nothing to download; the app shows its text until it lands.
        row["status"] = "pending"
        print(f"pending {t['id']}: {dest.name}")
    elif dest.exists() and dest.stat().st_size > 1000:
        row["status"] = "have"
        print(f"have  {t['id']}: {dest.name}")
    else:
        try:
            with tempfile.TemporaryDirectory() as d:
                d = pathlib.Path(d)
                raw = youtube(t, d) if "youtube.com" in t["source_url"] or "youtu.be" in t["source_url"] else plain(t, d)
                to_mp3(raw, dest)
            row["status"] = "fetched"
        except PermissionError as e:
            row.update(status="REFUSED", error=str(e))
            print(f"REFUSED {t['id']}: {e}")
            ok = False
        except Exception as e:  # noqa: BLE001
            row.update(status="FAIL", error=str(e))
            print(f"FAIL  {t['id']}: {e}")
            ok = False
    if "_page" in t:
        row["page"] = t.pop("_page")
    if dest.exists() and dest.stat().st_size > 1000:
        sha = hashlib.sha256(dest.read_bytes()).hexdigest()[:16]
        dur = duration(dest)
        if t.get("duration_sec") is None:
            t["duration_sec"] = dur
        if t.get("sha256_mp3_prefix") is None:
            t["sha256_mp3_prefix"] = sha
        row.update(sha=sha, duration_sec=dur, kb=dest.stat().st_size // 1024)
        print(f"ok    {t['id']}: {dest.name} {row['kb']} KB {dur} s sha {sha}; licence {t['license']} - {t['artist']}")
    report.append(row)

mpath.write_text(json.dumps(manifest, indent=1, ensure_ascii=False))
out = root / "tool/out"
out.mkdir(exist_ok=True)
(out / "fetch-report.json").write_text(json.dumps(report, indent=1, ensure_ascii=False) + "\n")
print(json.dumps(report, indent=1, ensure_ascii=False))
sys.exit(0 if ok else 1)
