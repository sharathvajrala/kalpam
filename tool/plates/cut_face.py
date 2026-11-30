"""Display pic (avatar) for a god, cut from the god's sanctum plate preview.

Founder report, 29 Nov 2026: Ayyappa showed a display pic and the other gods
did not. Every god's avatar is now `assets/plates/<god>_face.jpg`, a 256 px
square from `assets/plates/<god>.jpg` around the plate's `idolFace` anchor
(Unity layout.json). DeityAvatar picks the file up by name, so a new god's
avatar (Subrahmanya, once Puppy's plate lands) needs no code change.

Usage: python3 -I tool/plates/cut_face.py <god> [<centre v> <side as a fraction of the width>]
"""
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
# Per-god framing where the face anchor alone is not the best crop.
FRAMING = {"shiva": (0.445, 0.5)}  # the whole Lingam with the hood


def main():
    g = sys.argv[1]
    a = json.loads((ROOT / f"unity/kalpam-unity/Assets/Kalpam/Resources/Plates/{g}/layout.json").read_text())["anchors"]
    fx, fy = a["idolFace"]
    pl = Image.open(ROOT / f"assets/plates/{g}.jpg").convert("RGB")
    w, h = pl.size
    cv, frac = (float(sys.argv[2]), float(sys.argv[3])) if len(sys.argv) > 3 else FRAMING.get(g, (fy + 0.01, 0.36))
    side, cx, cy = int(frac * w), int(fx * w), int(cv * h)
    face = pl.crop((cx - side // 2, cy - side // 2, cx + side // 2, cy + side // 2)).resize((256, 256), Image.LANCZOS)
    out = ROOT / f"assets/plates/{g}_face.jpg"
    face.save(out, quality=88)
    print(out)


if __name__ == "__main__":
    main()
