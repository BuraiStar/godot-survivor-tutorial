"""The witch built up in stages at 128x128, then re-rendered at 64x64.

Run from the project root:  python3 tools/make_witch_128.py
Writes tools/witch_128/ : one image per stage plus a stage sheet.

Stages, as in pixel-art sprite time-lapses:
  1. proportion guide - head units and landmarks
  2. female base body in the battle pose
  3. witch in flat base colours (no outlines, no shading)
  4. shaded: cel bands lit from the top-left with hue-shifted ramps,
     plus cast shadows where a part overlaps another
  5. final: near-black outer outline, darker inner lines between parts,
     face, hair strands, folds and the magic effects
  6. the same with a witch hat
Then 5 and 6 are rendered again at 64x64 from the same construction.

Proportions: stylised 5.5-head female. Standard 7.5-head landmarks
(chin 1, bust 2, navel 3, crotch 3.9, knee 5.5, ankle 7.2) are squeezed
under the bigger head. Shoulders ~2 head widths, waist ~1.25, hips ~1.9;
elbow at the waist, wrist at the crotch. Three-quarter view facing right,
weight on the back leg.
"""
import colorsys
import math
import os

import numpy as np
from PIL import Image, ImageDraw

OUT = "tools/witch_128"
BIG = 128
LIGHT = np.array([-0.5, -0.62, 0.6])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
OUTLINE = (26, 22, 38)


# ------------------------------------------------------------- palettes

def ramp(rgb, shift_dark=0.06, shift_light=-0.04):
    """Five tones from one base colour: shadows slide towards blue/purple
    and gain saturation, lights slide towards yellow and lose it."""
    r, g, b = [c / 255 for c in rgb]
    h, s, v = colorsys.rgb_to_hsv(r, g, b)

    def make(dh, ds, dv):
        hh = h + dh
        return tuple(int(c * 255) for c in colorsys.hsv_to_rgb(hh % 1, min(1, max(0, s + ds)), min(1, max(0, v + dv))))

    def toward(target, k):
        d = (target - h + 0.5) % 1 - 0.5
        return d * k

    blue = 0.68
    yellow = 0.14
    return [
        make(toward(blue, 0.35), 0.18, -0.42),   # 0 deep shadow
        make(toward(blue, 0.2), 0.1, -0.22),     # 1 shadow
        make(0, 0, 0),                           # 2 base
        make(toward(yellow, 0.12), -0.1, 0.1),   # 3 light
        make(toward(yellow, 0.2), -0.25, 0.2),   # 4 highlight
    ]


def line_of(rgb):
    r = ramp(rgb)[0]
    return tuple(int(c * 0.6) for c in r)


MAT = {
    "skin": (246, 214, 200),
    "hair": (62, 54, 92),
    "dress": (236, 236, 246),
    "blue": (62, 98, 212),
    "gold": (232, 188, 78),
    "boot": (64, 58, 96),
    "wand": (226, 226, 238),
    "gem": (90, 160, 255),
    "base_cloth": (150, 150, 168),
    "hat": (56, 72, 170),
}
RAMPS = {k: ramp(v) for k, v in MAT.items()}
RAMPS["dress"] = [(150, 150, 196), (192, 194, 226), (232, 234, 246), (248, 248, 252), (255, 255, 255)]
LINES = {k: line_of(v) for k, v in MAT.items()}
LINES["skin"] = (150, 84, 86)
LINES["dress"] = (110, 110, 160)


# ------------------------------------------------------------- canvas

class Canvas:
    """Material, part and tone maps at a given size. All drawing uses
    128-space coordinates and is scaled to the canvas."""

    def __init__(self, size, fs=1.0):
        self.n = size
        self.k = size / BIG
        self.fs = fs
        self.mat = np.full((size, size), "", object)
        self.part = np.zeros((size, size), int)
        self.tone = np.zeros((size, size), int)
        self.no_line = set()
        self.parts = 0
        self.overlay = []   # (x, y, rgb) pixels drawn last

    def T(self, x, y):
        """Figure space (128, feet at 123) -> canvas pixels, with the figure
        scaled down to leave headroom for a hat and effects."""
        fs = self.fs
        return ((64 + (x - 64) * fs) * self.k, (123 - (123 - y) * fs) * self.k)

    def _mask(self, shapes):
        img = Image.new("L", (self.n, self.n), 0)
        d = ImageDraw.Draw(img)
        k = self.k * self.fs
        T = self.T
        for sh in shapes:
            kind = sh[0]
            if kind == "poly":
                d.polygon([T(x, y) for x, y in sh[1]], fill=255)
            elif kind == "ellipse":
                x0, y0, x1, y1 = sh[1]
                a, b = T(x0, y0), T(x1, y1)
                d.ellipse([a[0], a[1], b[0], b[1]], fill=255)
            elif kind == "lock":
                # Cubic Bezier stroke tapering from r0 to r1: hair locks,
                # curved limbs. ("lock", p0, p1, p2, p3, r0, r1)
                _, p0, p1, p2, p3, r0, r1 = sh
                steps = max(8, int(60 * k))
                for i in range(steps + 1):
                    t = i / steps
                    u = 1 - t
                    x = u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0]
                    y = u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1]
                    r = max(0.4, (r0 + (r1 - r0) * t) * k)
                    cx, cy = T(x, y)
                    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
            elif kind == "tube":
                # Tapered capsule along a path: [(x, y, radius), ...]
                pts = sh[1]
                for (ax, ay, ar), (bx, by, br) in zip(pts, pts[1:]):
                    steps = max(2, int(math.hypot(bx - ax, by - ay) * k))
                    for i in range(steps + 1):
                        t = i / steps
                        x, y, r = ax + (bx - ax) * t, ay + (by - ay) * t, ar + (br - ar) * t
                        r = max(0.5, r * k)
                        cx, cy = T(x, y)
                        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
        return np.array(img) > 0

    def draw(self, mat, shapes, round_=None, flat=False, cast=True, line=True, tone=None):
        m = self._mask(shapes)
        if not m.any():
            return m
        self.parts += 1
        if cast:
            sh = max(1, int(round(2 * self.k)))
            shifted = np.zeros_like(m)
            shifted[sh:, sh:] = m[:-sh, :-sh]
            under = shifted & ~m & (self.part > 0)
            self.tone[under] = np.maximum(self.tone[under] - 1, 0)
        if tone is not None:
            t = np.full(m.shape, tone)
        elif flat:
            t = np.full(m.shape, 2)
        else:
            t = tones(m, (round_ or 99) * self.k * self.fs)
        self.mat[m] = mat
        self.part[m] = self.parts
        self.tone[m] = t[m]
        if not line:
            self.no_line.add(self.parts)
        return m

    def stroke(self, mat, pts, tone, width=1):
        """A fold line, strand or seam: sets tone along a line, keeps parts."""
        img = Image.new("L", (self.n, self.n), 0)
        k = self.k
        ImageDraw.Draw(img).line([self.T(x, y) for x, y in pts], fill=255, width=max(1, int(width * k)))
        m = (np.array(img) > 0) & (self.mat == mat)
        self.tone[m] = tone

    def dot(self, pts, rgb, anchor=None):
        """Hand-placed pixels. With an anchor (figure space) the points are
        pixel offsets from where that anchor lands on this canvas."""
        if anchor is not None:
            ax, ay = self.T(*anchor)
            ax, ay = round(ax), round(ay)
            pts = [(ax + x, ay + y) for x, y in pts]
        for x, y in pts:
            self.overlay.append((x, y, rgb))

    def render(self, shaded=True, outlines=True):
        n = self.n
        img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        px = img.load()
        filled = self.part > 0
        pad = np.pad(self.part, 1)
        for y in range(n):
            for x in range(n):
                if not filled[y, x]:
                    continue
                mat = self.mat[y, x]
                c = RAMPS[mat][self.tone[y, x] if shaded else 2]
                if outlines:
                    p = self.part[y, x]
                    nb = [pad[y, x + 1], pad[y + 2, x + 1], pad[y + 1, x], pad[y + 1, x + 2]]
                    if 0 in nb and mat not in ("gem",) and p not in self.no_line:
                        c = OUTLINE
                    elif p not in self.no_line and any(q > p and q not in self.no_line for q in nb):
                        # A part in front borders this one: inner line.
                        c = LINES[mat]
                px[x, y] = c + (255,)
        for x, y, rgb in self.overlay:
            if 0 <= x < n and 0 <= y < n:
                px[x, y] = rgb + ((255,) if len(rgb) == 3 else ())
        return img


def distance(m):
    d = np.zeros(m.shape, float)
    cur = m.copy()
    step = 0
    while cur.any() and step < 80:
        step += 1
        d[cur] += 1
        p = np.pad(cur, 1)
        er = cur & p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2]
        if step % 2 == 0:
            er &= p[2:, 2:] & p[:-2, :-2] & p[2:, :-2] & p[:-2, 2:]
        cur = er
    return d


def tones(m, r):
    """Cel tone 0..4 per pixel from a rounded height map lit top-left."""
    d = distance(m)
    r = max(1.5, min(r, d.max()))
    t = np.clip(d / r, 0, 1)
    h = np.sqrt(1 - (1 - t) ** 2) * r
    for _ in range(2):
        p = np.pad(h, 1, mode="edge")
        h = (p[1:-1, 1:-1] * 4 + p[2:, 1:-1] + p[:-2, 1:-1] + p[1:-1, 2:] + p[1:-1, :-2]) / 8
    p = np.pad(h, 1)
    gx = (p[1:-1, 2:] - p[1:-1, :-2]) / 2
    gy = (p[2:, 1:-1] - p[:-2, 1:-1]) / 2
    nrm = np.stack([-gx, -gy, np.ones_like(h) * 0.9], -1)
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    lam = nrm @ LIGHT
    out = np.full(m.shape, 2)
    out[lam > 0.84] = 3
    out[lam < 0.45] = 1
    out[lam < 0.12] = 0
    out[lam > 0.97] = 4
    return out


# ---------------------------------------------------------------- figure
# Measured from pixel-art female references (~60px tall natives):
# head with hair ~1/5 of the height, short wide face with the eyes low,
# shoulders ~1/6 wide, waist ~1/9, hips ~1/5.5 (wider than the shoulders),
# crotch at half height, knees ~0.73, ankles ~0.93. Always an S-curve:
# weight on one leg, that hip out, shoulders tilting the other way, the
# free knee bent; arms bent, never hanging straight.
# Figure space: 128 canvas, hair top 20, soles 124 (104px tall).
TOP, SOLE = 20, 124


def F(f):
    return TOP + f * (SOLE - TOP)


LANDMARKS = [("hair top", 0.0), ("eyes", 0.125), ("chin", 0.19), ("shoulders", 0.22), ("bust", 0.285),
             ("waist", 0.37), ("hips", 0.45), ("crotch", 0.515), ("knees", 0.735), ("ankles", 0.93), ("soles", 1.0)]

SKULL = ("ellipse", (54, 21, 72, 40))
JAW = ("poly", [(55, 31), (72, 31), (72, 36), (69, 40), (65, 42), (61, 41), (57, 38)])
NECK = [("tube", [(62, 39, 2.6), (62, 45, 2.9)])]
# Torso: shoulders tilt down to the right, ribcage, narrow waist, hips
# pushed out to the left over the weight leg.
TORSO = [("poly", [(54, 44), (70, 43), (73, 46), (72, 52), (69, 57), (68, 60), (71, 65), (72, 70), (67, 76),
                   (60, 76), (52, 73), (49, 67), (52, 61), (56, 57), (55, 51), (52, 47)])]
BUST = [("ellipse", (61, 46, 73, 55))]
CHEST_FAR = [("ellipse", (53, 47, 62, 54))]
# Weight leg (back, left in the picture): straight, under the head.
BACK_LEG = [("lock", (56, 70), (54, 82), (55, 92), (55, 98), 6.4, 3.3),
            ("lock", (55, 98), (54, 103), (55, 110), (56, 117), 3.4, 2.0)]
BACK_CALF = [("ellipse", (51, 100, 56, 109))]
BACK_FOOT = [("poly", [(53, 116), (58, 116), (61, 121), (62, 124), (52, 124)])]
# Free leg (front, right): knee bent forward, heel lifted, toes down.
FRONT_LEG = [("lock", (67, 70), (72, 79), (75, 88), (76, 94), 6.1, 3.2),
             ("lock", (76, 94), (77, 101), (76, 109), (75, 116), 3.3, 1.9)]
FRONT_CALF = [("ellipse", (72, 97, 77, 106))]
FRONT_FOOT = [("poly", [(73, 114), (77, 115), (80, 120), (81, 124), (76, 124), (74, 119)])]
# Arms: soft curves. Back arm out to the side, palm up; front arm bent
# with the hand raised by the shoulder.
BACK_ARM = [("lock", (54, 46), (49, 49), (47, 56), (43, 61), 3.3, 2.0)]
BACK_HAND = [("ellipse", (37, 58, 44, 63)), ("poly", [(37, 59), (35, 58), (38, 61)])]
FRONT_ARM = [("lock", (71, 46), (78, 49), (82, 56), (84, 47), 3.3, 2.0)]
FRONT_HAND = [("ellipse", (81, 40, 87, 47))]


def body(c):
    """The female base: body, simple neutral underclothes, wavy hair."""
    hair_back(c)
    c.draw("skin", BACK_ARM, round_=3)
    c.draw("skin", BACK_HAND, round_=3)
    c.draw("skin", BACK_LEG, round_=5)
    c.draw("skin", BACK_CALF, round_=4, line=False)
    c.draw("skin", BACK_FOOT, round_=3)
    c.draw("skin", NECK, round_=3)
    c.draw("skin", TORSO, round_=9)
    c.draw("skin", CHEST_FAR, round_=4, line=False)
    c.draw("skin", FRONT_LEG, round_=5)
    c.draw("skin", FRONT_CALF, round_=4, line=False)
    c.draw("skin", FRONT_FOOT, round_=3)
    # Shorts and a crop top.
    c.draw("base_cloth", [("poly", [(50, 67), (72, 65), (72, 69), (67, 74), (63, 79), (59, 75), (50, 71)])],
           round_=4)
    c.draw("skin", BUST, round_=5, line=False)
    c.draw("base_cloth", [("poly", [(53, 47), (73, 46), (74, 52), (69, 56), (62, 56), (55, 55), (52, 51)])],
           round_=4)
    c.stroke("skin", [(62, 63), (62, 64)], 1)                    # navel
    c.draw("skin", FRONT_ARM, round_=3)
    c.draw("skin", FRONT_HAND, round_=3)
    head(c)


def hair_back(c):
    """Long hair flowing back and to the left in wavy clumps."""
    locks = [
        ((60, 24), (46, 30), (54, 52), (40, 68), 8, 1.5),
        ((56, 28), (42, 40), (50, 60), (35, 63), 6, 1.2),
        ((64, 25), (55, 42), (61, 56), (51, 74), 6, 1.2),
        ((57, 32), (45, 50), (43, 52), (31, 52), 4.5, 0.8),
        ((62, 30), (52, 48), (56, 62), (46, 78), 5, 1.0),
    ]
    c.draw("hair", [("lock",) + l for l in locks], round_=5)
    for p0, p1, p2, p3, *_ in locks:
        c.stroke("hair", [p0, p1, p2, p3][1:], 0)


def head(c):
    c.draw("skin", [SKULL, JAW], round_=7)
    face(c)
    # Crown bigger than the skull: hair has volume. Fringe in pointed
    # clumps, a side lock framing the face.
    c.draw("hair", [("ellipse", (51, 17, 75, 33)),
                    ("lock", (66, 20), (69, 24), (71, 28), (72, 32), 3.4, 0.4),
                    ("lock", (62, 21), (63, 25), (64, 28), (63, 32), 3.4, 0.4),
                    ("lock", (58, 22), (58, 26), (57, 29), (56, 33), 3.2, 0.4),
                    ("lock", (69, 21), (73, 23), (75, 27), (75, 30), 2.6, 0.4),
                    ("lock", (56, 25), (53, 33), (56, 40), (55, 48), 3.4, 0.8)], round_=5)
    for pts in ([(56, 19), (61, 18), (66, 18)], [(60, 21), (63, 20)]):
        c.stroke("hair", pts, 4)
    for pts in ([(63, 22), (63, 30)], [(67, 21), (70, 29)], [(59, 23), (57, 31)]):
        c.stroke("hair", pts, 0)


def face(c):
    """Big low-set eyes, small nose and mouth: one template per size,
    placed from the near eye's top-left corner."""
    A = (61, 31)
    def D(pts, rgb):
        c.dot(pts, rgb, anchor=A)
    blue_d, blue, blue_l = (24, 40, 120), (48, 84, 200), (120, 170, 255)
    if c.n >= BIG:
        D([(x, 0) for x in range(0, 5)] + [(-1, 1), (5, 1)], OUTLINE)             # upper lash
        D([(0, 2), (0, 3), (0, 4)], (250, 248, 252))                              # white
        D([(x, y) for x in (1, 2, 3) for y in (1, 2, 3, 4)], blue)
        D([(1, 1), (2, 1), (3, 1)], blue_d)
        D([(1, 2)], (255, 255, 255))                                              # catch-light
        D([(2, 4), (3, 4)], blue_l)
        D([(1, 5), (2, 5), (3, 5)], (214, 150, 150))                              # lower lid
        D([(7, 0), (8, 0), (9, 0)], OUTLINE)                                      # far eye
        D([(7, 1), (8, 1), (7, 2), (8, 2), (7, 3), (8, 3), (8, 4)], blue)
        D([(7, 1), (8, 1)], blue_d)
        D([(7, 2)], (255, 255, 255))
        D([(1, -3), (2, -3), (3, -3), (8, -3), (9, -3)], (80, 56, 70))            # brows
        D([(10, 6)], (214, 150, 140))                                             # nose
        D([(7, 9), (8, 9)], (196, 96, 106))                                       # mouth
        D([(0, 7), (1, 7), (2, 7), (8, 7)], (248, 180, 176))                      # blush
    else:
        D([(0, 0), (1, 0), (2, 0)], OUTLINE)
        D([(1, 1), (2, 1), (1, 2), (2, 2)], blue)
        D([(1, 1)], (255, 255, 255))
        D([(4, 0)], OUTLINE)
        D([(4, 1), (4, 2)], blue)
        D([(4, 5)], (196, 96, 106))
        D([(0, 4)], (248, 180, 176))


def guide(img, c):
    """Landmark lines and head units over the figure."""
    g = img.copy()
    d = ImageDraw.Draw(g)
    for name, f in LANDMARKS:
        yy = c.T(0, F(f))[1]
        d.line([(10, yy), (118, yy)], fill=(255, 90, 90, 150))
    unit = (SOLE - TOP) / 5 * c.k
    for i in range(5):
        y = TOP * c.k + i * unit
        d.rectangle([2, y, 6, y + unit - 1], outline=(255, 220, 90, 255))
    return g


def main():
    os.makedirs(OUT, exist_ok=True)
    stages = []
    c = Canvas(BIG)
    body(c)
    final = c.render()
    stages.append(("1 proportions", guide(final, c)))
    stages.append(("2 flat colours", c.render(shaded=False, outlines=False)))
    stages.append(("3 shaded", c.render(outlines=False)))
    stages.append(("4 final", final))
    s64 = Canvas(64)
    body(s64)
    small = s64.render()
    for i, (name, img) in enumerate(stages):
        img.save(f"{OUT}/base_{i + 1}_{name.split(' ', 1)[1].replace(' ', '_')}.png")
    small.save(f"{OUT}/base_64.png")
    sc = 3
    cell = BIG * sc + 10
    sheet = Image.new("RGBA", (cell * 5 + 10, cell + 30), (118, 112, 96, 255))
    d = ImageDraw.Draw(sheet)
    for i, (name, img) in enumerate(stages + [("5 at 64px", small)]):
        x = 10 + i * cell
        big = img.resize((BIG * sc, BIG * sc), Image.NEAREST)
        sheet.paste(big, (x, 22), big)
        d.text((x, 6), name, fill=(255, 255, 255, 255))
    sheet.paste(small, (10 + 4 * cell + cell - 80, cell - 50), small)
    sheet.save(f"{OUT}/base_sheet.png")
    print("ok")


if __name__ == "__main__":
    main()
