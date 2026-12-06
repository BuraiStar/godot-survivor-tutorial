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

    def __init__(self, size, fs=0.86):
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
# Landmarks (128 space): top 6, chin 27, shoulders 32, bust 41, waist 52,
# hips 60, crotch 67, knees 93, ankles 117, soles 123.
LANDMARKS = [("top", 6), ("chin", 27), ("shoulder", 32), ("bust", 41), ("waist", 52), ("hips", 60),
             ("crotch", 67), ("knee", 93), ("ankle", 117), ("sole", 123)]

HEAD = [("ellipse", (52, 6, 73, 26)),
        ("poly", [(53, 15), (73, 14), (74, 19), (71, 24), (66, 28), (60, 27), (55, 23)])]
NECK = [("tube", [(61, 24, 3.6), (62, 33, 3.6)])]
TORSO = [("poly", [(50, 32), (74, 31), (77, 35), (74, 44), (70, 52), (74, 58), (76, 63), (71, 68), (63, 70),
                   (56, 69), (50, 65), (50, 58), (54, 52), (52, 44), (48, 37)])]
BUST = [("ellipse", (62, 36, 76, 47))]
BACK_ARM = [("tube", [(52, 35, 4.6), (47, 41, 3.9), (43, 46, 3.3), (37, 51, 2.6)])]       # flame hand out to the side
BACK_HAND = [("ellipse", (31, 47, 39, 54))]
FRONT_ARM = [("tube", [(72, 35, 4.8), (78, 39, 4.0), (83, 42, 3.4), (90, 33, 2.6)])]      # wand arm raised
FRONT_HAND = [("ellipse", (86, 27, 95, 35))]
BACK_LEG = [("tube", [(57, 62, 7.8), (54, 76, 6.2), (52, 91, 4.2), (51, 99, 4.9), (50, 108, 3.7), (50, 117, 2.8)])]
FRONT_LEG = [("tube", [(69, 62, 7.8), (72, 76, 6.2), (74, 91, 4.2), (75, 99, 4.9), (76, 108, 3.7), (78, 116, 2.8)])]
BACK_FOOT = [("poly", [(46, 114), (53, 114), (57, 120), (58, 123), (45, 123)])]
FRONT_FOOT = [("poly", [(74, 113), (81, 113), (86, 119), (88, 123), (74, 123)])]


def base_body(c):
    """Stage 2: the female base, in simple neutral underclothes."""
    c.draw("hair", [("ellipse", (50, 3, 74, 18)), ("poly", [(50, 10), (56, 12), (55, 30), (49, 28)])], round_=6)
    c.draw("skin", BACK_LEG, round_=6)
    c.draw("skin", BACK_FOOT, round_=3)
    c.draw("skin", BACK_ARM, round_=4)
    c.draw("skin", BACK_HAND, round_=3)
    c.draw("skin", NECK, round_=3)
    c.draw("skin", TORSO, round_=9)
    c.draw("skin", FRONT_LEG, round_=6)
    c.draw("skin", FRONT_FOOT, round_=3)
    c.draw("base_cloth", [("poly", [(51, 58), (75, 58), (76, 63), (71, 68), (63, 70), (56, 69), (50, 65)])], round_=5)
    c.draw("skin", BUST, round_=5, line=False)
    c.draw("base_cloth", [("poly", [(53, 37), (76, 37), (77, 44), (70, 47), (60, 47), (52, 44)])], round_=4)
    c.draw("skin", FRONT_ARM, round_=4)
    c.draw("skin", FRONT_HAND, round_=3)
    c.draw("skin", HEAD, round_=7)
    c.draw("hair", [("ellipse", (51, 3, 74, 13)), ("poly", [(51, 8), (57, 9), (56, 20), (51, 22)])], round_=5)
    face(c)


def face(c):
    """Eyes, brows, nose, mouth: pixel templates placed relative to the
    near eye's corner, one template per size."""
    A = (60, 14)
    def D(pts, rgb):
        c.dot(pts, rgb, anchor=A)
    if c.n == BIG:
        blue_d, blue, blue_l = (24, 40, 120), (48, 84, 200), (120, 170, 255)
        D([(x, 0) for x in range(1, 6)] + [(0, 1)], OUTLINE)                       # upper lash
        D([(1, 2), (1, 3)], (250, 248, 252))                                       # white
        D([(x, y) for x in (2, 3, 4) for y in (1, 2, 3, 4)], blue)
        D([(2, 1), (3, 1), (4, 1)], blue_d)
        D([(2, 2), (2, 3)], (255, 255, 255))                                       # catch-light
        D([(3, 4), (4, 4)], blue_l)
        D([(2, 5), (3, 5), (4, 5)], (196, 140, 148))                               # lower lid
        D([(7, 0), (8, 0), (7, 1), (8, 1), (8, 2), (8, 3), (7, 2)], blue_d)        # far eye
        D([(7, 2)], (255, 255, 255))
        D([(7, 3)], blue)
        D([(x, -3) for x in range(1, 5)] + [(7, -3), (8, -3)], (60, 50, 82))       # brows
        D([(9, 5), (9, 6)], (214, 160, 150))                                       # nose
        D([(6, 8), (7, 8)], (190, 100, 110))                                       # mouth
        D([(0, 7), (1, 7), (2, 7)], (246, 176, 176))                               # blush
    else:
        D([(0, 0), (1, 0), (2, 0)], OUTLINE)
        D([(1, 1), (2, 1)], (48, 84, 200))
        D([(1, 1)], (255, 255, 255))
        D([(1, 2), (2, 2)], (24, 40, 120))
        D([(4, 0)], OUTLINE)
        D([(4, 1), (4, 2)], (48, 84, 200))
        D([(0, -2), (1, -2), (2, -2), (4, -2)], (60, 50, 82))
        D([(5, 3)], (214, 160, 150))
        D([(4, 4)], (190, 100, 110))
        D([(0, 3)], (246, 176, 176))


def witch(c, hat=False):
    """Stages 3-6: the witch built over the base."""
    # Long hair down her back, flowing behind.
    c.draw("hair", [("poly", [(52, 6), (64, 4), (60, 20), (57, 34), (52, 50), (45, 66), (38, 72), (36, 64),
                              (40, 50), (44, 34), (47, 18)])], round_=8)
    for pts in ([(52, 12), (47, 32), (42, 52), (38, 68)], [(56, 16), (52, 36), (47, 56), (43, 66)],
                [(50, 22), (45, 40), (40, 60)]):
        c.stroke("hair", pts, 0)
    # Legs in boots below the skirt.
    c.draw("boot", [("tube", [(52, 98, 4.6), (51, 106, 4.6), (50, 117, 3.4)])] + BACK_FOOT, round_=4)
    c.draw("boot", [("tube", [(75, 98, 4.6), (76, 106, 4.6), (78, 116, 3.4)])] + FRONT_FOOT, round_=4)
    c.stroke("boot", [(47, 104), (56, 104)], 4)
    c.stroke("boot", [(71, 104), (80, 104)], 4)
    # Back arm in a bell sleeve, palm up under the flame.
    c.draw("dress", BACK_ARM, round_=4)
    c.draw("dress", [("poly", [(44, 45), (36, 46), (30, 54), (40, 55), (44, 50)])], round_=3)
    c.draw("blue", [("poly", [(30, 53), (40, 54), (40, 56), (29, 56)])], round_=2)
    c.draw("skin", [("ellipse", (31, 47, 38, 53))], round_=3)
    c.draw("skin", NECK, round_=3)
    # Skirt: long, flaring, swept back by the stance; folds as strokes.
    c.draw("dress", [("poly", [(54, 52), (71, 52), (75, 62), (80, 78), (85, 92), (86, 99), (78, 100), (70, 101),
                               (52, 102), (36, 104), (28, 102), (36, 88), (47, 66)])], round_=14)
    for pts, t in (([(58, 57), (54, 70), (47, 86), (38, 102)], 1), ([(64, 57), (63, 72), (61, 86), (57, 101)], 1),
                   ([(70, 57), (73, 70), (77, 84), (80, 99)], 1), ([(61, 59), (59, 74), (55, 88), (49, 101)], 3),
                   ([(67, 59), (68, 74), (70, 88), (70, 100)], 3)):
        c.stroke("dress", pts, t)
    c.draw("blue", [("poly", [(28, 101), (36, 103), (52, 101), (70, 100), (86, 98), (86, 101), (70, 103),
                              (52, 104), (36, 106), (27, 104)])], round_=2)
    # Bodice.
    c.draw("dress", TORSO[:1] and [("poly", [(50, 32), (74, 31), (77, 35), (74, 44), (71, 54), (53, 54),
                                             (52, 44), (48, 37)])], round_=8)
    c.draw("dress", BUST, round_=5, line=False)
    c.stroke("dress", [(62, 34), (62, 52)], 1)
    # Sash with a gold buckle.
    c.draw("blue", [("poly", [(52, 50), (72, 50), (73, 55), (53, 55)])], round_=2)
    c.draw("gold", [("ellipse", (59, 49, 65, 56))], round_=3)
    # Capelet over the shoulders, gold clasp at the throat.
    c.draw("blue", [("poly", [(47, 31), (56, 29), (68, 29), (77, 32), (80, 40), (75, 44), (68, 41), (62, 43),
                              (55, 41), (48, 44), (44, 39)])], round_=5)
    c.draw("gold", [("ellipse", (59, 29, 64, 34))], round_=2)
    # Front arm raised, sleeve, hand on the wand.
    c.draw("wand", [("tube", [(84, 44, 1.4), (104, 10, 1.4)])], round_=2)
    c.draw("dress", FRONT_ARM, round_=4)
    c.draw("dress", [("poly", [(84, 38), (92, 36), (94, 42), (86, 44)])], round_=3)
    c.draw("blue", [("poly", [(86, 42), (94, 40), (95, 43), (87, 45)])], round_=2)
    c.draw("skin", FRONT_HAND, round_=3)
    c.draw("gem", [("ellipse", (100, 5, 109, 14))], round_=4)
    c.draw("gold", [("poly", [(99, 13), (104, 11), (106, 15), (101, 17)])], round_=2)
    # Head and the hair over it: crown, parted fringe, side lock.
    c.draw("skin", HEAD, round_=7)
    c.draw("hair", [("ellipse", (50, 2, 75, 13)), ("poly", [(50, 8), (58, 9), (57, 24), (55, 34), (50, 32)]),
                    ("poly", [(58, 8), (63, 8), (60, 14)]), ("poly", [(64, 8), (70, 8), (67, 13)]),
                    ("poly", [(70, 7), (76, 9), (75, 15), (72, 11)])], round_=5)
    c.stroke("hair", [(55, 5), (60, 3), (66, 3)], 4, 1)
    c.stroke("hair", [(54, 12), (53, 28)], 0)
    if hat:
        # Wide brim above the eyes, cone bending back with a crooked tip.
        c.draw("hat", [("ellipse", (36, -1, 92, 10))], round_=4)
        c.draw("hat", [("poly", [(49, 5), (76, 5), (72, -4), (66, -12), (58, -18), (47, -21), (38, -17), (44, -15),
                                 (50, -11), (53, -3)])], round_=7)
        c.draw("gold", [("poly", [(50, 2), (75, 2), (76, 5), (49, 5)])], round_=1)
        c.draw("gem", [("ellipse", (61, 1, 64, 5))], round_=1)
    face(c)
    # Blue flame over the back hand, sparkles at the wand tip (no outline).
    flame = [(34, 46), (28, 40), (29, 33), (32, 36), (33, 26), (37, 33), (40, 29), (41, 38), (39, 46)]
    c.draw("gem", [("poly", flame)], flat=True, cast=False, line=False, tone=1)
    c.draw("gem", [("poly", [(32, 45), (31, 39), (34, 41), (35, 34), (38, 40), (37, 45)])], cast=False,
           line=False, tone=3)
    c.draw("gem", [("ellipse", (33, 40, 37, 45))], cast=False, line=False, tone=4)
    for x, y, r in ((110, 4, 3), (98, 2, 2), (112, 16, 2)):
        c.draw("gem", [("poly", [(x - r, y), (x, y - r - 1), (x + r, y), (x, y + r + 1)])], cast=False, line=False,
               tone=4)


def guide(img, c):
    """Stage 1 overlay: landmark lines and head units."""
    g = img.copy()
    d = ImageDraw.Draw(g)
    for name, y in LANDMARKS:
        yy = c.T(0, y)[1]
        d.line([(8, yy), (120, yy)], fill=(255, 90, 90, 160))
    top, sole = c.T(0, 6)[1], c.T(0, 123)[1]
    unit = (sole - top) / 5.5
    for i in range(6):
        y = top + i * unit
        d.rectangle([2, y, 6, min(sole, y + unit - 1)], outline=(255, 220, 90, 255))
    return g


def main():
    os.makedirs(OUT, exist_ok=True)
    stages = []
    b = Canvas(BIG)
    base_body(b)
    base = b.render()
    stages.append(("1 proportions", guide(base, b)))
    stages.append(("2 female base", base))
    w = Canvas(BIG)
    witch(w)
    stages.append(("3 flat colours", w.render(shaded=False, outlines=False)))
    stages.append(("4 shaded", w.render(outlines=False)))
    stages.append(("5 final", w.render()))
    h = Canvas(BIG)
    witch(h, hat=True)
    stages.append(("6 with hat", h.render()))
    for i, (name, img) in enumerate(stages):
        img.save(f"{OUT}/{i + 1}_{name.split(' ', 1)[1].replace(' ', '_')}.png")
    small = []
    for hat in (False, True):
        s = Canvas(64)
        witch(s, hat=hat)
        img = s.render()
        img.save(f"{OUT}/witch_64{'_hat' if hat else ''}.png")
        small.append(img)
    # Sheet: stages at 3x, then the 64 versions at 3x and 1x.
    sc = 3
    cell = BIG * sc + 10
    sheet = Image.new("RGBA", (cell * 4 + 10, cell * 2 + 30), (118, 112, 96, 255))
    d = ImageDraw.Draw(sheet)
    for i, (name, img) in enumerate(stages):
        x, y = 10 + (i % 4) * cell, 10 + (i // 4) * (cell + 10)
        big = img.resize((BIG * sc, BIG * sc), Image.NEAREST)
        sheet.paste(big, (x, y + 12), big)
        d.text((x, y), name, fill=(255, 255, 255, 255))
    for j, img in enumerate(small):
        x, y = 10 + (2 + j) * cell, 10 + cell + 10
        big = img.resize((64 * sc * 2, 64 * sc * 2), Image.NEAREST)
        sheet.paste(big, (x, y + 12), big)
        d.text((x, y), "64px" + (" with hat" if j else ""), fill=(255, 255, 255, 255))
        sheet.paste(img, (x + cell - 80, y + cell - 70), img)
    sheet.save(f"{OUT}/sheet.png")
    print("ok")


if __name__ == "__main__":
    main()
