#!/usr/bin/env python3
"""Joins the chained Android screenrecord segments with the separately
recorded emulator audio into one MP4 (captures/android/archana-locked.mp4).

segments.txt holds "<index> <host start time>"; audio_t0.txt the host time
the audio recording started. Each segment gets the audio slice that played
while it was recorded; the short restart gaps between segments are dropped
from both, so picture and sound stay in sync."""
import pathlib, subprocess, sys

out = pathlib.Path(sys.argv[1])
t0 = float((out / "audio_t0.txt").read_text().split()[0])
parts = []
for row in (out / "segments.txt").read_text().split("\n"):
    if not row.strip():
        continue
    i, start = row.split()
    seg = out / f"audio-{i}.mp4"
    if not seg.exists() or seg.stat().st_size < 1000:
        continue
    offset = max(0.0, float(start) - t0 + 0.35)  # screenrecord starts ~0.35 s after the call
    part = out / f"part-{i}.mp4"
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(seg), "-ss", f"{offset:.2f}", "-i", str(out / "audio.wav"),
                        "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "160k", "-shortest", str(part)])
    if r.returncode == 0:
        parts.append(part)
    else:
        print(f"skipped unreadable segment {seg.name}")
if parts:
    lst = out / "parts.txt"
    lst.write_text("".join(f"file '{p.name}'\n" for p in parts))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy",
                    str(out / "archana-locked.mp4")], check=True)
    for p in parts:
        p.unlink()
    lst.unlink()
    print("wrote", out / "archana-locked.mp4")

# Loudness per second, so the log says how much of the run had sound.
import math, struct, wave
try:
    w = wave.open(str(out / "audio.wav"))
    ch, rate = w.getnchannels(), w.getframerate()
    loud = total = 0
    while True:
        b = w.readframes(rate)
        if not b:
            break
        total += 1
        v = struct.unpack("<%dh" % (len(b) // 2), b)[:: ch * 8]
        if v and math.sqrt(sum(x * x for x in v) / len(v)) > 150:
            loud += 1
    print(f"audio check: {total} s recorded, {loud} s with sound above the noise floor")
except Exception as e:  # noqa: BLE001
    print("audio check failed:", e)
