"""Founder decision 1 Dec 2026: cut ONE complete 108-name cycle out of the
Sai Ashtottara Namavali track for the Grantham Sai Ashtottaram. The track
repeats with a 767.1 s period (spectral autocorrelation); this transcribes
one period plus margin with word timings so the cycle's first name
(Om Sri Sainathaya namah) and its 108th can be located.
Usage: sai_cycle_transcribe.py OUTDIR FILE START_S END_S LANG"""
import sys, json, subprocess
import numpy as np
from pathlib import Path
from faster_whisper import WhisperModel

out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
f, a, b, lang = sys.argv[2], float(sys.argv[3]), float(sys.argv[4]), sys.argv[5]
pcm = subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-ss", str(a), "-to", str(b), "-i", f,
                      "-ac", "1", "-ar", "16000", "-f", "f32le", "-"], check=True, capture_output=True).stdout
audio = np.frombuffer(pcm, np.float32)
model = WhisperModel("large-v3", device="cpu", compute_type="int8")
segs, info = model.transcribe(audio, language=lang, beam_size=5, vad_filter=False, word_timestamps=True,
                              condition_on_previous_text=False,
                              initial_prompt="Om Sri Sainathaya namah. Om Lakshmi Narayanaya namah. Om Krishna Rama Shiva Marutyadi rupaya namah.")
rows = []
for s in segs:
    row = {"start": round(a + s.start, 2), "end": round(a + s.end, 2), "text": s.text.strip(),
           "words": [[round(a + w.start, 2), round(a + w.end, 2), w.word] for w in (s.words or [])]}
    rows.append(row)
    print(f"{row['start']:8.2f}-{row['end']:8.2f} {row['text']}", flush=True)
    for w in row["words"]:
        print(f"WORD {w[0]:8.2f} {w[1]:8.2f} {w[2].strip()}", flush=True)
(out / f"sai-cycle-{lang}-{int(a)}-{int(b)}.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1), encoding="utf-8")
