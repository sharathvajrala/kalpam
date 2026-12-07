#!/usr/bin/env python3
"""The Satyanarayana vratam plate, from the founder's approved artwork.

The everyday gods' plates are painted in layers and cut with
cut_plate.py (walls / idol / curtains / front + inpainting). A vratam
plate is different by the founder's own design (5 Dec 2026): his framed
print IS the sanctum — a single-layer backdrop plate — and the app's
action animations are fitted to it through the anchors in
Resources/Plates/satyanarayana/layout.json (flowers at the Swamy's feet,
aarathi before his face, naivedyam at the kalasha). This script is the
cut_plate.py + cut_face.py equivalent for that plate:

  assets/plates/satyanarayana.jpg                     the plate image
  unity/.../Resources/Plates/satyanarayana/idol.png   the Unity texture
                                                      (ASTC 8x8, 2048 cap,
                                                      via its committed .meta)
  assets/plates/satyanarayana_face.jpg                the avatar, cut with
                                                      cut_face.py's exact
                                                      convention (a square of
                                                      0.36 x width around
                                                      the idolFace anchor,
                                                      256 px, q88)

Usage: python3 tool/plates/make_satyanarayana_plate.py <artwork.jpg> <repo-root>
Needs: Pillow.
"""
import json
import sys
from pathlib import Path

from PIL import Image


def main() -> None:
    artwork = Path(sys.argv[1])
    root = Path(sys.argv[2])
    img = Image.open(artwork).convert("RGB")
    w, h = img.size
    print(f"artwork: {artwork} {w}x{h}")

    plate_jpg = root / "assets/plates/satyanarayana.jpg"
    plate_jpg.parent.mkdir(parents=True, exist_ok=True)
    img.save(plate_jpg, quality=90)
    print(plate_jpg)

    idol_png = root / "unity/kalpam-unity/Assets/Kalpam/Resources/Plates/satyanarayana/idol.png"
    idol_png.parent.mkdir(parents=True, exist_ok=True)
    img.save(idol_png)
    print(idol_png)

    # cut_face.py's convention, verbatim: square of 0.36 * width around
    # (idolFace.u, idolFace.v + 0.01), resized to 256 px, quality 88.
    layout = json.loads((idol_png.parent / "layout.json").read_text())
    fx, fy = layout["anchors"]["idolFace"]
    side, cx, cy = int(0.36 * w), int(fx * w), int((fy + 0.01) * h)
    face = img.crop((cx - side // 2, cy - side // 2, cx + side // 2, cy + side // 2)).resize((256, 256), Image.LANCZOS)
    face_jpg = root / "assets/plates/satyanarayana_face.jpg"
    face.save(face_jpg, quality=88)
    print(face_jpg)


if __name__ == "__main__":
    main()
