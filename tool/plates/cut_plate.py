#!/usr/bin/env python3
"""Cut a painted sanctum plate into the 2.5D depth layers the Unity
sanctum renders (Assets/Kalpam/Resources/Plates/<god>/).

Layers, back to front:
  walls     ivory carved walls + prabhavali arch (holes inpainted, padded)
  idol      the idol on its peetham, with the offerings on the peetham step
  curtain_l / curtain_r   the two nada curtains (extended so they can close)
  front     steps, offering floor and the two standing deepam stands

Plus layout.json: each layer's rect in plate UV (0..1, top-left origin;
padding goes outside 0..1), its depth from the darshan camera, the
painted flames to bring alive, and the plate anchors (idol chest, feet,
peetham top, step, floor, lamps) the 3D ritual items are placed from.

Usage: python3 tool/plates/cut_plate.py ayyappa path/to/hero.png
Every god gets its own CONFIG entry (polygons and rows are per plate).
Needs: numpy, opencv-python-headless, scipy.
"""
import json
import os
import sys

import cv2
import numpy as np
from scipy.ndimage import grey_opening, median_filter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_BASE = os.path.join(ROOT, "unity/kalpam-unity/Assets/Kalpam/Resources/Plates")

# All coordinates are full-plate pixels (the Ayyappa plate is 1120 x 2240).
CONFIG = {
    "ayyappa": {
        "size": (1120, 2240),
        "idol_rect": (190, 470, 950, 1890),
        "idol_probable": [(460, 500), (660, 500), (720, 660), (700, 840), (890, 1120), (900, 1400), (940, 1600),
                          (960, 1800), (940, 1890), (180, 1890), (170, 1600), (220, 1400), (230, 1120), (420, 840), (400, 660)],
        "idol_sure": [(500, 600), (620, 600), (640, 840), (840, 1200), (860, 1400), (880, 1600), (900, 1800),
                      (220, 1800), (240, 1600), (270, 1400), (300, 1200), (480, 840)],
        "crown_tip": [(536, 484), (584, 484), (600, 592), (524, 592)],
        "peetham_band": (140, 1780, 985, 1962),   # x0, y0, x1, y1: offering step in front of the peetham
        "front_row": 1962,                         # steps + floor from here down
        "curtain_l": [(0, 0), (170, 0), (80, 300), (66, 600), (66, 1400), (50, 1600), (0, 1700)],
        "curtain_r": [(1120, 0), (940, 0), (1050, 300), (1054, 600), (1054, 1400), (1070, 1600), (1120, 1700)],
        "curtain_bottom": 2000,
        "lamp_rows": (1225, 2100),
        "lamp_profile": {  # radius cap (px) by row, symmetric about each stand's axis
            "rows": [1225, 1238, 1260, 1300, 1350, 1385, 1405, 1420, 1450, 1462, 1495, 1520, 1760, 1775, 1790,
                     1830, 1850, 1870, 1900, 1940, 1985, 1995, 2045, 2060],
            "r": [0, 4, 14, 28, 28, 16, 40, 88, 88, 58, 40, 30, 30, 40, 30, 30, 40, 34, 60, 86, 88, 72, 80, 0],
        },
        "lamp_flame_rows": (1330, 1480),
        "floor_sample_cols": (600, 800),
        "pad": {"side": 0.25, "top": 0.09, "bottom": 0.09},
        # metres from the darshan camera (along its view axis)
        "depth": {"walls": 4.3, "idol": 3.2, "curtains": 2.8, "front": 2.3},
        # anchors in plate pixels
        "anchors": {
            "idolChest": (560, 960), "idolFace": (560, 760), "idolFeet": (560, 1560),
            "peethamTop": (560, 1640), "peethamFront": (560, 1860), "stepTop": (560, 1945),
            "floor": (560, 2130), "deepam": (560, 2105),
            "kindi": (300, 1915), "shankh": (820, 2120), "coconut": (330, 2150), "bell": (930, 1180),
        },
        "camera": {"vfov": 47.5, "pitch": 2.5, "height": 1.93},
    },
}


def feather(mask, px):
    m = mask.astype(np.float32) / 255.0
    if px > 0:
        m = cv2.GaussianBlur(m, (0, 0), px)
    return np.clip(m, 0, 1)


def idol_mask(im, c):
    H, W = im.shape[:2]
    mask = np.full((H, W), cv2.GC_BGD, np.uint8)
    x0, y0, x1, y1 = c["idol_rect"]
    mask[y0:y1, x0 - 100:x1 + 50] = cv2.GC_PR_BGD
    cv2.fillPoly(mask, [np.array(c["idol_probable"])], cv2.GC_PR_FGD)
    cv2.fillPoly(mask, [np.array(c["idol_sure"])], cv2.GC_FGD)
    cv2.fillPoly(mask, [np.array(c["crown_tip"])], cv2.GC_FGD)
    bgd = np.zeros((1, 65)); fgd = np.zeros((1, 65))
    cv2.grabCut(im, mask, None, bgd, fgd, 6, cv2.GC_INIT_WITH_MASK)
    m = np.where((mask == 1) | (mask == 3), 255, 0).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    n, lbl, st, _ = cv2.connectedComponentsWithStats(m)
    big = 1 + int(np.argmax(st[1:, 4]))
    m = np.where(lbl == big, 255, 0).astype(np.uint8)
    # fill interior holes
    inv = cv2.bitwise_not(m)
    n, lbl, st, _ = cv2.connectedComponentsWithStats(inv)
    for i in range(1, n):
        x, y, w, h, a = st[i]
        if x > 0 and y > 0 and x + w < W and y + h < H and a < 20000:
            m[lbl == i] = 255
    bx0, by0, bx1, by1 = c["peetham_band"]
    m[by0:by1 + 40, bx0:bx1] = 255
    return m


def lamp_mask(im, c):
    H, W = im.shape[:2]
    hsv = cv2.cvtColor(im, cv2.COLOR_BGR2HSV).astype(int)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    lampish = ((s > 60) & (v > 85) & (h >= 6) & (h <= 34)) | (v > 215)
    y0, y1 = c["lamp_rows"]
    cnt = lampish[1500:1900].sum(0)
    axes = [int(np.argmax(cnt[:250])), W - 250 + int(np.argmax(cnt[W - 250:]))]
    rows = np.arange(y0, y1)
    cap = np.interp(rows, c["lamp_profile"]["rows"], c["lamp_profile"]["r"])
    m = np.zeros((H, W), np.uint8)
    for ax in axes:
        rs = []
        for y in rows:
            def walk(d):
                x, gap, r = ax, 0, 0
                while 0 <= x < W and abs(x - ax) < 140:
                    if lampish[y, x]:
                        r, gap = abs(x - ax), 0
                    else:
                        gap += 1
                        if gap > 4:
                            break
                    x += d
                return r
            a, b = walk(1), walk(-1)
            rs.append(min(a, b) if 140 < ax < W - 140 else max(a, b))
        r = grey_opening(median_filter(np.array(rs, float), 5), size=13)
        r = np.clip(r, 0.8 * cap, cap)
        for i, y in enumerate(rows):
            rr = int(r[i])
            if rr > 2:
                m[y, max(0, ax - rr - 1):ax + rr + 2] = 255
    br = ((v > 200) & (s < 140)).astype(np.uint8) * 255
    n, lbl, st, _ = cv2.connectedComponentsWithStats(br)
    fy0, fy1 = c["lamp_flame_rows"]
    for i in range(1, n):
        x, y, w, hh, a = st[i]
        if fy0 < y < fy1 and (x < 260 or x > W - 260) and 20 < a < 4000:
            m |= cv2.dilate((lbl == i).astype(np.uint8) * 255, np.ones((9, 9), np.uint8))
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    return m, axes


def inpaint(im, hole):
    """Fill a hole from its surroundings: a soft continuation, seen only in
    the thin band that parallax reveals at the edges of nearer layers."""
    small = cv2.resize(im, None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA)
    hs = cv2.resize(hole, None, fx=0.5, fy=0.5, interpolation=cv2.INTER_NEAREST)
    fill = cv2.inpaint(small, hs, 12, cv2.INPAINT_TELEA)
    fill = cv2.GaussianBlur(fill, (0, 0), 3)
    fill = cv2.resize(fill, (im.shape[1], im.shape[0]), interpolation=cv2.INTER_CUBIC)
    a = feather(hole, 2)[..., None]
    return (im * (1 - a) + fill * a).astype(np.uint8)


def pad_reflect(img, left, right, top, bottom, darken=True):
    out = cv2.copyMakeBorder(img, top, bottom, left, right, cv2.BORDER_REFLECT_101)
    if darken:
        H, W = out.shape[:2]
        xs = np.ones(W, np.float32)
        if left: xs[:left] = np.linspace(0.3, 1, left)
        if right: xs[W - right:] = np.linspace(1, 0.3, right)
        ys = np.ones(H, np.float32)
        if top: ys[:top] = np.linspace(0.3, 1, top)
        if bottom: ys[H - bottom:] = np.linspace(1, 0.5, bottom)
        k = (ys[:, None] * xs[None, :])[..., None]
        out[..., :3] = (out[..., :3] * k).astype(np.uint8)
    return out


def curtain(im, poly, side, c, block):
    """The plate's curtain where it shows, and beyond the frame the same
    folds repeated, long enough to draw across the door when it closes."""
    H, W = im.shape[:2]
    bottom = c["curtain_bottom"]
    src_w = 62
    strip = im[:, :src_w] if side == "l" else im[:, W - src_w:][:, ::-1]
    # full-height strip: below the painted hem, mirror the folds downwards (shadowed)
    # rows from the lamp cups down are partly hidden by the stands: repeat
    # the clean folds above them instead
    hem = 1330
    col = strip.copy()
    span = 350
    for y in range(hem, H):
        k = y - hem
        sy = hem - 1 - (k % span)
        shade = max(0.35, 1 - k / 700)
        col[y] = (strip[sy] * shade).astype(np.uint8)
    ext_w = int(W * 0.62)
    reps = []
    flip = False
    while sum(r.shape[1] for r in reps) < ext_w:
        t = col[:, ::-1] if flip else col
        # fold shading so repeated tiles read as separate folds
        g = (0.82 + 0.18 * np.sin(np.linspace(0, np.pi, t.shape[1])))[None, :, None]
        reps.append((t * g).astype(np.uint8))
        flip = not flip
    ext = np.concatenate(reps, 1)[:, :ext_w]
    # inner part: the plate as painted, the curtain region by polygon
    pm = np.zeros((H, W), np.uint8)
    cv2.fillPoly(pm, [np.array(poly)], 255)
    pm[1330:bottom] = 0  # below the lamp cups: repeated folds only (no ghost of the stands)
    inner_w = max(p[0] for p in poly) if side == "l" else W - min(p[0] for p in poly)
    inner = im[:, :inner_w] if side == "l" else im[:, W - inner_w:][:, ::-1]
    pmi = pm[:, :inner_w] if side == "l" else pm[:, W - inner_w:][:, ::-1]
    blk = block[:, :inner_w] if side == "l" else block[:, W - inner_w:][:, ::-1]
    # where the lamp stands hide the painted curtain, use the repeated folds
    pmi = np.where(blk > 0, 0, pmi)
    # columns under the painted strip fall back to the synthesized folds
    base = np.concatenate([ext, col[:, :0]], 1)
    full = np.zeros((H, ext_w + inner_w, 3), np.uint8)
    full[:, :ext_w] = ext
    syn_inner = np.zeros((H, inner_w, 3), np.uint8)
    for x in range(inner_w):
        syn_inner[:, x] = col[:, x % src_w]
    a = feather(pmi, 1.5)[..., None]
    full[:, ext_w:] = (inner * a + syn_inner * (1 - a)).astype(np.uint8)
    alpha = np.zeros((H, ext_w + inner_w), np.float32)
    alpha[:, :ext_w] = 1
    # inner alpha: the painted shape above the hem, the strip width below it
    shape = pm.copy()
    strip_rows = np.zeros_like(pm)
    xr = min(p[0] for p in poly[2:5]) if side == "l" else W - max(p[0] for p in poly[2:5])
    if side == "l":
        strip_rows[1330:bottom, :xr] = 255
    else:
        strip_rows[1330:bottom, W - xr:] = 255
    shape |= strip_rows
    sh = shape[:, :inner_w] if side == "l" else shape[:, W - inner_w:][:, ::-1]
    alpha[:, ext_w:] = feather(sh, 1.5)
    alpha[bottom:] = 0
    alpha[bottom - 12:bottom] *= np.linspace(1, 0, 12)[:, None]
    rgba = np.dstack([full, (alpha * 255).astype(np.uint8)])
    if side == "r":
        rgba = rgba[:, ::-1]
    # rect in plate UV: the inner edge sits where the painted curtain is
    total = ext_w + inner_w
    if side == "l":
        rect = [(inner_w - total) / W, 0.0, inner_w / W, 1.0]
    else:
        rect = [(W - inner_w) / W, 0.0, (W - inner_w + total) / W, 1.0]
    return rgba, rect


def flames(im, layer_of):
    hsv = cv2.cvtColor(im, cv2.COLOR_BGR2HSV).astype(int)
    br = ((hsv[..., 2] > 238) & (hsv[..., 1] < 120)).astype(np.uint8) * 255
    n, lbl, st, cen = cv2.connectedComponentsWithStats(br)
    H, W = im.shape[:2]
    out = []
    for i in range(1, n):
        x, y, w, h, a = st[i]
        if 40 <= a <= 3500 and h <= 90 and h >= w * 1.4 and layer_of(int(cen[i][0]), int(cen[i][1])) != "idol":
            cx, cy = cen[i]
            out.append({"u": round(cx / W, 4), "v": round(cy / H, 4), "r": round(max(w, h) / H, 4),
                        "layer": layer_of(int(cx), int(cy))})
    return out


def main():
    god, path = sys.argv[1], sys.argv[2]
    c = CONFIG[god]
    im = cv2.imread(path)
    if im is None:
        raise SystemExit("cannot read " + path)
    W, H = c["size"]
    im = cv2.resize(im, (W, H), interpolation=cv2.INTER_AREA) if im.shape[1] != W else im
    out = os.path.join(OUT_BASE, god)
    os.makedirs(out, exist_ok=True)

    idolM = idol_mask(im, c)
    lampM, axes = lamp_mask(im, c)
    fr = c["front_row"]
    frontM = np.zeros((H, W), np.uint8)
    frontM[fr:] = 255
    frontM |= lampM
    idolM = np.where(lampM > 0, 0, idolM).astype(np.uint8)
    curM = np.zeros((H, W), np.uint8)
    cv2.fillPoly(curM, [np.array(c["curtain_l"]), np.array(c["curtain_r"])], 255)

    layers = []
    pad = c["pad"]
    ps, pt, pb = int(W * pad["side"]), int(H * pad["top"]), int(H * pad["bottom"])

    # walls: everything, with what nearer layers cover filled in
    hole = cv2.dilate(idolM | lampM | curM, np.ones((7, 7), np.uint8))
    hole[fr + 60:] = 0
    walls = inpaint(im, hole)
    walls = pad_reflect(walls, ps, ps, pt, pb)
    cv2.imwrite(os.path.join(out, "walls.png"), walls)
    layers.append({"name": "walls", "file": "walls", "rect": [-ps / W, -pt / H, 1 + ps / W, 1 + pb / H],
                   "depth": c["depth"]["walls"]})

    # idol on its peetham (cropped to its bounds)
    a = feather(idolM, 1.2)
    ys, xs = np.where(idolM > 0)
    x0, x1, y0, y1 = max(0, xs.min() - 8), min(W, xs.max() + 9), max(0, ys.min() - 8), min(H, ys.max() + 9)
    idol = np.dstack([im, (a * 255).astype(np.uint8)])[y0:y1, x0:x1]
    cv2.imwrite(os.path.join(out, "idol.png"), idol)
    layers.append({"name": "idol", "file": "idol", "rect": [x0 / W, y0 / H, x1 / W, y1 / H], "depth": c["depth"]["idol"]})

    # curtains
    for side, poly in (("l", c["curtain_l"]), ("r", c["curtain_r"])):
        rgba, rect = curtain(im, poly, side, c, lampM)
        cv2.imwrite(os.path.join(out, "curtain_" + side + ".png"), rgba)
        layers.append({"name": "curtain_" + side, "file": "curtain_" + side, "rect": [round(x, 5) for x in rect],
                       "depth": c["depth"]["curtains"]})

    # front: steps, floor, standing lamps (rows from the lamp tops down, padded)
    top = c["lamp_rows"][0]
    fa = feather(frontM, 1.2)
    fa[fr - 3:fr + 3] = np.maximum(fa[fr - 3:fr + 3], np.linspace(0.2, 1, 6)[:, None])
    front = np.dstack([im, (fa * 255).astype(np.uint8)])[top:]
    fh = front.shape[0]
    # sides: floor tiles from a clear stretch of the floor, nothing above it
    sx0, sx1 = c["floor_sample_cols"]
    tile = front[:, sx0:sx1].copy()
    def side_pad(n, flip):
        cols = []
        while sum(t.shape[1] for t in cols) < n:
            cols.append(tile[:, ::-1] if (len(cols) % 2) ^ flip else tile)
        p = np.concatenate(cols, 1)[:, :n].copy()
        p[:fr - top, :, 3] = 0
        return p
    front = np.concatenate([side_pad(ps, True), front, side_pad(ps, False)], 1)
    bot = cv2.copyMakeBorder(front[-pb:][::-1], 0, 0, 0, 0, cv2.BORDER_CONSTANT)
    k = np.linspace(1, 0.55, pb)[:, None, None]
    bot = np.concatenate([(bot[..., :3] * k).astype(np.uint8), bot[..., 3:]], 2)
    front = np.concatenate([front, bot], 0)
    cv2.imwrite(os.path.join(out, "front.png"), front)
    layers.append({"name": "front", "file": "front", "rect": [-ps / W, top / H, 1 + ps / W, 1 + pb / H],
                   "depth": c["depth"]["front"]})

    def layer_of(x, y):
        if frontM[y, x]: return "front"
        if idolM[y, x]: return "idol"
        if curM[y, x]: return "curtains"
        return "walls"

    anchors = {k: [round(x / W, 4), round(y / H, 4)] for k, (x, y) in c["anchors"].items()}
    anchors["lampL"] = [round(axes[0] / W, 4), round(1430 / H, 4)]
    anchors["lampR"] = [round(axes[1] / W, 4), round(1430 / H, 4)]
    layout = {
        "god": god, "plateAspect": W / H, "camera": c["camera"], "layers": layers,
        "flames": flames(im, layer_of), "anchors": anchors,
        "source": "Kalpam plate (project-generated art, cleared for in-app use)",
    }
    with open(os.path.join(out, "layout.json"), "w") as f:
        json.dump(layout, f, indent=1)
    print("wrote", out, [l["name"] for l in layers], len(layout["flames"]), "flames")


if __name__ == "__main__":
    main()
