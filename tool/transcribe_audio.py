"""Transcribe recordings (Telugu) so their words can be checked against the
god they are wired to. Usage: transcribe_audio.py OUTDIR FILE..."""
import sys, json, subprocess
import numpy as np
from pathlib import Path
from faster_whisper import WhisperModel

out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
model = WhisperModel("large-v3", device="cpu", compute_type="int8")
md, js = ["# Transcripts (faster-whisper large-v3, te)\n"], {}
for f in sys.argv[2:]:
    pcm = subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-i", f, "-ac", "1", "-ar", "16000", "-f", "f32le", "-"], check=True, capture_output=True).stdout
    audio = np.frombuffer(pcm, np.float32)
    segs, info = model.transcribe(audio, language="te", beam_size=5, vad_filter=True, chunk_length=8,
                                  condition_on_previous_text=False, vad_parameters={"min_silence_duration_ms": 300})
    lines = [(round(s.start, 1), round(s.end, 1), s.text.strip()) for s in segs]
    js[f] = lines
    md.append(f"\n## {f} ({info.duration:.1f} s)\n")
    md += [f"- {a}–{b} s: {t}" for a, b, t in lines]
    print(f, "done", flush=True)
(out / "transcripts.md").write_text("\n".join(md) + "\n", encoding="utf-8")
(out / "transcripts.json").write_text(json.dumps(js, ensure_ascii=False, indent=1), encoding="utf-8")
