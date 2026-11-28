#!/usr/bin/env python3
"""Bakes the frozen brand icon (3D Purnakumbham, docs/assets/kalpam-icon.png,
1024x1024) into the iOS asset catalog and the Android launcher icons.

iOS: every size in AppIcon.appiconset/Contents.json, RGB (no alpha, as App
Store Connect requires). Android: legacy mipmaps, an adaptive icon (API 26+)
whose layer keeps the whole artwork inside the 72dp safe zone, round icons,
and the 512x512 Play Store listing icon.
Run: python3 tool/make_icons.py
"""
import json, pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / 'docs/assets/kalpam-icon.png'

src = Image.open(SRC).convert('RGB')
assert src.size == (1024, 1024), src.size

def resized(px):
    return src.resize((px, px), Image.LANCZOS)

# ---------------------------------------------------------------- iOS
ios = ROOT / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
meta = json.loads((ios / 'Contents.json').read_text())
# iOS 26 draws the home-screen icon from the single-size 1024 "universal"
# entry; without it the simulator shows the blank icon template.
if not any(i.get('idiom') == 'universal' for i in meta['images']):
    meta['images'].insert(0, {'filename': 'Icon-App-1024x1024@1x.png', 'idiom': 'universal', 'platform': 'ios', 'size': '1024x1024'})
    (ios / 'Contents.json').write_text(json.dumps(meta, indent=2) + '\n')
for img in meta['images']:
    pt = float(img['size'].split('x')[0])
    scale = int(img.get('scale', '1x').rstrip('x'))
    px = round(pt * scale)
    resized(px).save(ios / img['filename'], optimize=True)

# ---------------------------------------------------------------- Android
res = ROOT / 'android/app/src/main/res'
densities = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}

# Border colour of the artwork, used to extend it to the adaptive canvas.
edge = [src.getpixel((x, y)) for x in range(0, 1024, 32) for y in (0, 1023)] + \
       [src.getpixel((x, y)) for y in range(0, 1024, 32) for x in (0, 1023)]
fill = tuple(sum(c[i] for c in edge) // len(edge) for i in range(3))

def adaptive_layer(px):
    """108dp canvas, artwork in the centre 72dp (the visible area)."""
    canvas = Image.new('RGB', (px, px), fill)
    inner = round(px * 72 / 108)
    off = (px - inner) // 2
    canvas.paste(resized(inner), (off, off))
    return canvas

def round_icon(px):
    im = resized(px).convert('RGBA')
    mask = Image.new('L', (px, px), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, px - 1, px - 1), fill=255)
    im.putalpha(mask)
    return im

for name, d in densities.items():
    folder = res / f'mipmap-{name}'
    folder.mkdir(parents=True, exist_ok=True)
    resized(round(48 * d)).save(folder / 'ic_launcher.png', optimize=True)
    round_icon(round(48 * d)).save(folder / 'ic_launcher_round.png', optimize=True)
    adaptive_layer(round(108 * d)).save(folder / 'ic_launcher_background.png', optimize=True)

anydpi = res / 'mipmap-anydpi-v26'
anydpi.mkdir(exist_ok=True)
xml = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@android:color/transparent"/>
</adaptive-icon>
'''
(anydpi / 'ic_launcher.xml').write_text(xml)
(anydpi / 'ic_launcher_round.xml').write_text(xml)

# Play Console listing icon (512x512, 32-bit PNG).
resized(512).convert('RGBA').save(ROOT / 'android/app/src/main/ic_launcher-playstore.png', optimize=True)
print('icons written; adaptive fill', fill)

# Notification small icon: Android draws it as a white silhouette, so a
# full-colour launcher icon would show as a white square. The silhouette
# is the kalasham (everything that is not the maroon background).
def silhouette(px):
    im = src.resize((px, px), Image.LANCZOS)
    out = Image.new('RGBA', (px, px), (255, 255, 255, 0))
    for y in range(px):
        for x in range(px):
            r, g, b = im.getpixel((x, y))
            if g > 70 or (r > 150 and g > 60):  # gold pot, green leaves, coconut, lamp
                out.putpixel((x, y), (255, 255, 255, 255))
    return out

for name, d in densities.items():
    folder = res / f'drawable-{name}'
    folder.mkdir(parents=True, exist_ok=True)
    silhouette(round(24 * d)).save(folder / 'ic_stat_kalpam.png', optimize=True)
print('notification icon written')
