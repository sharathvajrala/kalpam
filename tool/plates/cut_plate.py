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
       python3 tool/plates/cut_plate.py shiva "" path/to/day-god-plates/   (uses CONFIG src)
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

# Day God plates v2 (Puppy, 29 Nov 2026): painted in the hero plate's
# composition (same arch, peetham, steps, deepam stands, curtains), so each
# god inherits the Ayyappa cut and overrides only the idol polygons and the
# anchors the 3D items use. Coordinates read off each plate at 1120 x 2240.
# "rig" holds per-god placement for the real-3D items (PlateSanctum.cs):
# lap = the collider flowers settle on in front of the idol (Shiva: the
# yoni), bell = where the ghanta hangs (Shiva: left, clear of the trishul).
BASE_ANCHORS = CONFIG["ayyappa"]["anchors"]


# The prabhavali's dragon brackets and the pillars under them (same place on
# every v2 plate): background unless a god's hand passes in front.
PRABHAVALI_BGD = [[(140, 620), (300, 620), (300, 850), (140, 850)], [(820, 620), (980, 620), (980, 850), (820, 850)],
                  [(140, 850), (235, 850), (235, 1170), (140, 1170)], [(885, 850), (980, 850), (980, 1170), (885, 1170)]]


def god(src, probable, sure, crown, anchors, rig=None, extra_sure=(), extra_probable=(), bgd=None, **kw):
    c = dict(CONFIG["ayyappa"])
    c.update(src=src, idol_probable=probable, idol_sure=sure, crown_tip=crown, extra_sure=list(extra_sure),
             extra_probable=list(extra_probable), bgd=PRABHAVALI_BGD if bgd is None else bgd,
             anchors={**BASE_ANCHORS, **anchors}, rig=rig or {}, **kw)
    return c


CONFIG.update({
    "ganapathy": god(
        "plate-ganesha.webp",
        [(500, 480), (630, 480), (700, 600), (760, 700), (780, 1000), (820, 1100), (890, 1180), (910, 1450),
         (960, 1800), (960, 1890), (180, 1890), (170, 1600), (220, 1450), (240, 1180), (330, 1100), (340, 1000),
         (360, 700), (420, 600)],
        [(540, 540), (600, 540), (650, 700), (740, 780), (770, 900), (860, 1200), (880, 1450), (900, 1800),
         (220, 1800), (240, 1450), (260, 1200), (370, 900), (400, 780), (490, 700)],
        [(536, 492), (592, 492), (600, 560), (528, 560)],
        {"idolFace": (564, 790), "idolChest": (564, 1000), "idolFeet": (564, 1566)},
        rig={"lap": (560, 1320), "lapWidth": 0.62},
        bgd=[[(140, 620), (340, 620), (340, 755), (215, 755), (200, 1010), (140, 1010)],
             [(780, 620), (980, 620), (980, 1010), (950, 1010), (950, 755), (780, 755)],
             [(140, 1010), (240, 1010), (240, 1180), (140, 1180)], [(890, 1010), (980, 1010), (980, 1180), (890, 1180)]],
        extra_probable=[[(212, 758), (348, 758), (348, 1012), (206, 1012)], [(782, 758), (948, 758), (948, 1012), (782, 1012)]],
        extra_sure=[[(255, 785), (315, 785), (315, 825), (255, 825)], [(262, 885), (325, 885), (325, 975), (262, 975)],
                    [(852, 885), (902, 885), (902, 975), (852, 975)]]),
    "shiva": god(
        "plate-shiva.webp",
        [(470, 725), (650, 725), (680, 840), (700, 940), (790, 1060), (800, 1290), (990, 1320), (990, 1640),
         (980, 1890), (150, 1890), (140, 1640), (150, 1320), (400, 1290), (410, 1060), (440, 940), (450, 840)],
        # the Lingam's shaft, the yoni and peetham (hood and neck below as extras)
        [(470, 1010), (650, 1010), (660, 1300), (940, 1390), (940, 1600), (900, 1800), (220, 1800), (190, 1600),
         (190, 1390), (460, 1300)],
        [(536, 745), (604, 745), (612, 800), (528, 800)],
        {"idolFace": (560, 900), "idolChest": (560, 1110), "idolFeet": (560, 1345)},
        rig={"lap": (560, 1390), "lapWidth": 0.78, "torsoWidth": 0.12, "bell": (0.14, 0.44), "aartiRadius": (0.3, 0.4)},
        # the halo seen between the hood and the neck, and between the shaft
        # and the cobra's body, stays on the wall
        bgd=PRABHAVALI_BGD + [[(486, 915), (528, 915), (528, 982), (486, 982)], [(600, 915), (648, 915), (648, 982), (600, 982)],
                              [(652, 1170), (684, 1170), (684, 1280), (652, 1280)],
                              [(140, 1430), (250, 1430), (250, 1590), (140, 1590)], [(880, 1430), (990, 1430), (990, 1590), (880, 1590)]],
        extra_sure=[[(515, 790), (605, 790), (612, 880), (508, 880)], [(540, 880), (585, 880), (585, 1000), (540, 1000)],
                    [(700, 1080), (740, 1080), (740, 1260), (700, 1260)]]),
    "hanuman": god(
        "plate-hanuman.webp",
        [(500, 465), (620, 465), (700, 530), (820, 540), (840, 800), (860, 1100), (900, 1400), (940, 1600),
         (960, 1890), (180, 1890), (180, 1600), (240, 1400), (260, 1100), (290, 800), (300, 495), (460, 495)],
        [(530, 520), (600, 520), (640, 760), (760, 860), (780, 1300), (700, 1560), (900, 1800), (220, 1800),
         (440, 1560), (360, 1300), (380, 860), (480, 760)],
        [(534, 472), (590, 472), (600, 540), (524, 540)],
        {"idolFace": (561, 680), "idolChest": (564, 880), "idolFeet": (564, 1610)},
        rig={"lap": (560, 1250), "lapWidth": 0.4},
        extra_sure=[[(360, 540), (420, 540), (420, 900), (380, 900)]],
        extra_probable=[[(300, 495), (470, 495), (470, 1000), (300, 1000)], [(660, 540), (830, 540), (830, 1190), (660, 1190)]]),
    "surya": god(
        "plate-surya.webp",
        [(520, 455), (600, 455), (680, 560), (700, 700), (860, 700), (870, 980), (820, 1000), (800, 1300),
         (790, 1520), (990, 1530), (990, 1890), (140, 1890), (140, 1530), (330, 1520), (320, 1300), (290, 1000),
         (270, 980), (280, 700), (440, 700), (460, 560)],
        [(530, 520), (590, 520), (640, 740), (760, 800), (760, 1500), (940, 1600), (940, 1800), (190, 1800),
         (190, 1600), (370, 1500), (370, 800), (480, 740)],
        [(530, 466), (584, 466), (592, 530), (522, 530)],
        {"idolFace": (556, 694), "idolChest": (556, 880), "idolFeet": (564, 1550), "peethamTop": (560, 1590)},
        rig={"lap": (560, 1250), "lapWidth": 0.4}),
    "sai_baba": god(
        "plate-saibaba.webp",
        [(500, 555), (620, 555), (700, 640), (760, 800), (820, 1000), (860, 1200), (900, 1400), (960, 1600),
         (960, 1890), (160, 1890), (160, 1440), (220, 1300), (260, 1000), (300, 800), (420, 640)],
        [(520, 600), (600, 600), (660, 760), (800, 1150), (840, 1300), (800, 1600), (900, 1800), (220, 1800),
         (240, 1600), (330, 1300), (300, 1100), (420, 760)],
        [(520, 566), (596, 566), (604, 620), (512, 620)],
        {"idolFace": (556, 700), "idolChest": (556, 930), "idolFeet": (600, 1566)},
        rig={"lap": (600, 1200), "lapWidth": 0.6}),
    "lakshmi": god(
        "plate-lakshmi.webp",
        [(510, 500), (610, 500), (700, 600), (720, 780), (860, 800), (870, 1000), (940, 1270), (1000, 1500),
         (990, 1890), (150, 1890), (150, 1500), (190, 1270), (260, 1000), (270, 800), (410, 780), (420, 600)],
        [(530, 540), (590, 540), (640, 700), (760, 860), (800, 1100), (900, 1350), (940, 1560), (900, 1800),
         (220, 1800), (220, 1560), (300, 1350), (360, 1100), (400, 860), (480, 700)],
        [(530, 512), (586, 512), (596, 570), (522, 570)],
        {"idolFace": (556, 720), "idolChest": (556, 910), "idolFeet": (564, 1534)},
        rig={"lap": (560, 1320), "lapWidth": 0.75}),
    "durga": god(
        "plate-durga.webp",
        [(500, 470), (620, 470), (690, 600), (710, 760), (790, 790), (905, 800), (935, 920), (920, 1090),
         (895, 1260), (965, 1500), (965, 1645), (140, 1645), (135, 1560), (190, 1260), (195, 1205), (185, 1010),
         (225, 905), (275, 765), (330, 675), (430, 640)],
        [(485, 545), (635, 545), (650, 820), (570, 1000), (690, 1180), (600, 1300), (740, 1500),
         (340, 1500), (320, 1380), (350, 1180), (430, 960), (460, 820)],
        [(505, 462), (615, 462), (625, 580), (495, 580)],
        {"idolFace": (560, 720), "idolChest": (560, 985), "idolFeet": (560, 1560), "peethamTop": (560, 1625)},
        rig={"lap": (560, 1500), "lapWidth": 0.7},
        idol_rect=(150, 460, 980, 1900),
        # her weapons pass in front of the prabhavali brackets: the trishul,
        # sword and chakra cluster on the left, the conch and bow on the right
        extra_probable=[[(170, 620), (430, 620), (430, 1010), (170, 1010)],
                        [(770, 740), (950, 740), (950, 1360), (770, 1360)],
                        [(185, 850), (250, 850), (250, 1215), (185, 1215)]],
        extra_sure=[[(185, 640), (238, 640), (238, 765), (185, 765)], [(798, 768), (882, 768), (882, 862), (798, 862)],
                    [(300, 742), (408, 742), (408, 792), (300, 792)]]),
    "subrahmanya": god(
        "plate-subrahmanya.webp",
        [(520, 470), (610, 470), (662, 620), (682, 800), (795, 865), (805, 1100), (880, 1250), (950, 1400),
         (945, 1565), (205, 1565), (210, 1380), (270, 1205), (330, 1050), (352, 905), (432, 700), (462, 580)],
        [(500, 545), (632, 545), (642, 760), (605, 950), (685, 1150), (705, 1450), (425, 1450), (405, 1150),
         (475, 950), (465, 760), (525, 850), (610, 850)],
        [(518, 460), (602, 460), (612, 560), (508, 560)],
        {"idolFace": (565, 730), "idolChest": (565, 955), "idolFeet": (560, 1545), "peethamTop": (560, 1595)},
        rig={"lap": (560, 1330), "lapWidth": 0.55},
        idol_rect=(170, 450, 1000, 1900),
        # his peacock stands on the peetham in front of him, tail flowing to
        # the right lamp: part of the idol group, like Durga's lion
        extra_probable=[[(590, 1290), (1120, 1290), (1120, 1805), (755, 1805), (640, 1560)]],
        extra_sure=[[(700, 1480), (905, 1480), (905, 1700), (700, 1700)],
                    [(598, 1325), (700, 1325), (700, 1560), (618, 1560)]]),
    "venkateswara": god(
        "plate-venkateswara.webp",
        [(510, 450), (610, 450), (680, 600), (830, 640), (840, 900), (820, 1100), (820, 1400), (940, 1580),
         (960, 1890), (170, 1890), (170, 1580), (300, 1400), (300, 1100), (290, 900), (300, 640), (440, 600)],
        [(530, 500), (590, 500), (630, 700), (720, 800), (740, 1100), (700, 1560), (900, 1800), (220, 1800),
         (420, 1560), (380, 1100), (400, 800), (490, 700)],
        [(536, 460), (588, 460), (598, 530), (526, 530)],
        {"idolFace": (561, 694), "idolChest": (564, 880), "idolFeet": (560, 1580)},
        rig={"lap": (560, 1250), "lapWidth": 0.4},
        # the raised upper hands with chakra and shankha stay with the idol
        extra_probable=[[(300, 640), (440, 640), (440, 905), (300, 905)], [(690, 640), (830, 640), (830, 905), (690, 905)]],
        extra_sure=[[(315, 805), (360, 805), (360, 880), (315, 880)], [(770, 805), (815, 805), (815, 880), (770, 880)]]),
})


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
    # the prabhavali's dragons and pillars stay on the wall layer, except
    # where the god's own hands and attributes pass in front of them
    for poly in c.get("bgd", []):
        cv2.fillPoly(mask, [np.array(poly)], cv2.GC_BGD)
    for poly in c.get("extra_probable", []):
        cv2.fillPoly(mask, [np.array(poly)], cv2.GC_PR_FGD)
    for poly in c.get("extra_sure", []):
        cv2.fillPoly(mask, [np.array(poly)], cv2.GC_FGD)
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
    god = sys.argv[1]
    c = CONFIG[god]
    path = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] else os.path.join(sys.argv[3] if len(sys.argv) > 3 else ".", c["src"])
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
    rig = {}
    for k, v in c.get("rig", {}).items():
        if isinstance(v, tuple) and len(v) == 2 and max(v) > 1.5:  # plate pixels
            rig[k] = [round(v[0] / W, 4), round(v[1] / H, 4)]
        elif isinstance(v, tuple):
            rig[k] = [round(x, 4) for x in v]
        else:
            rig[k] = v
    layout = {
        "god": god, "plateAspect": W / H, "camera": c["camera"], "layers": layers, "rig": rig,
        "flames": flames(im, layer_of), "anchors": anchors,
        "source": "Kalpam plate (project-generated art, cleared for in-app use)",
    }
    with open(os.path.join(out, "layout.json"), "w") as f:
        json.dump(layout, f, indent=1)
    print("wrote", out, [l["name"] for l in layers], len(layout["flames"]), "flames")


if __name__ == "__main__":
    main()
