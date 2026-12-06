"""Labelled placeholder cards for the two Padi Pooja guardians.

Founder decision (6 Dec 2026): the guardian art comes as plates from
Sharath; Claude never paints god art. Until the plates land, the scene
shows these plain labelled cards in the guardians' places. A real plate
replaces the PNG of the same name (same size class, transparent
background), and its .meta stays as committed.

usage: python3 tool/padi/make_guardian_placeholders.py <out dir>
"""
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = 512, 1024
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def card(title_lines, side, path):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # arched niche
    d.rounded_rectangle([24, 120, W - 24, H - 24], radius=40, fill=(58, 18, 22, 235), outline=(212, 175, 55, 255), width=10)
    d.ellipse([24, 24, W - 24, 360], fill=(58, 18, 22, 235), outline=(212, 175, 55, 255), width=10)
    d.rectangle([34, 190, W - 34, 300], fill=(58, 18, 22, 235))
    f_big = ImageFont.truetype(FONT, 54)
    f_mid = ImageFont.truetype(FONT, 40)
    f_small = ImageFont.truetype(FONT, 32)
    y = 330
    for line in title_lines:
        w = d.textlength(line, font=f_big)
        d.text(((W - w) / 2, y), line, font=f_big, fill=(250, 245, 236, 255))
        y += 70
    y += 30
    for line, f in (("(" + side + " of the steps)", f_small), ("", f_small), ("PLACEHOLDER", f_mid), ("plate to come", f_small), ("from founder", f_small)):
        w = d.textlength(line, font=f)
        d.text(((W - w) / 2, y), line, font=f, fill=(232, 184, 74, 255))
        y += 56
    im.save(path, optimize=True)


out = sys.argv[1]
card(["Karuppu", "Swami"], "right", out + "/guardian_karuppu.png")
card(["Valiya", "Kadutha", "Swami"], "left", out + "/guardian_valiya_kadutha.png")
