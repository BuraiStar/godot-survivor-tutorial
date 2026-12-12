"""Draws the 64x64 hero sprites: 3 classes + 18 ascendancies.

Run from the project root:  python3 tools/make_hero_sprites.py
Writes assets/characters/heroes/<id>.png and a preview sheet
(tools/hero_sprites_preview.png).

Style: GBA tactics-RPG battle sprites - natural proportions (the head is
about a sixth of the height), small faces, hard cel shading lit from the
top-left. Every hero has one LINE colour, a dark shade of their most
prominent colour, used for all inner outlines; the outer silhouette gets a
near-black outline of the same hue.

  Witch     - pale woman, deep blue eyes, long black hair, white dress,
              sparkling wand in one hand, a blue flame in the other.
  Ranger    - auburn-haired woman in a light green tunic and green shoes,
              bow held out in front, quiver on her back.
  Barbarian - topless man, strap across the chest with a pauldron on one
              shoulder, double-bladed great axe, pants, wrapped leather shoes.

Each ascendancy starts from its class and changes colours / adds gear.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

OUT = "assets/characters/heroes"
SIZE = 64


# ------------------------------------------------------------------ colours

def shade(c, k):
    """Darker, shifted towards purple-blue (k 0..1)."""
    r, g, b = c[:3]
    return (int(r * (1 - k * 0.88)), int(g * (1 - k)), min(255, int(b * (1 - k * 0.7) + 26 * k)))


def light(c, k):
    """Lighter, shifted towards warm yellow."""
    r, g, b = c[:3]
    return (int(r + (255 - r) * k), int(g + (255 - g) * k * 0.94), int(b + (255 - b) * k * 0.75))


def line_colour(main):
    """Inner outline: a dark shade of the hero's main colour. Very light
    colours (a white dress) get a dark slate of their tint instead."""
    r, g, b = main
    if (r + g + b) / 3 > 200:
        return (max(0, int(r * 0.4)), max(0, int(g * 0.42)), min(255, int(b * 0.55)))
    return shade(main, 0.62)


def _mix(a, b, k):
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


LIGHT = np.array([-0.5, -0.62, 0.6])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def _distance(m):
    """Chamfer distance (pixels) from each inside pixel to the outside."""
    d = np.zeros(m.shape, float)
    cur = m.copy()
    step = 0
    while cur.any() and step < 40:
        step += 1
        d[cur] += 1
        p = np.pad(cur, 1)
        er = cur & p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2]
        if step % 2 == 0:
            er &= p[2:, 2:] & p[:-2, :-2] & p[2:, :-2] & p[:-2, 2:]
        cur = er
    return d


def _tones(m, round_, spec):
    """0..3 tone index per pixel (4 = specular glint) from a lit height map."""
    d = _distance(m)
    r = round_ if round_ else max(1.5, d.max())
    t = np.clip(d / r, 0, 1)
    h = np.sqrt(1 - (1 - t) ** 2) * r
    # Soften so the bands curve smoothly.
    p = np.pad(h, 1, mode="edge")
    h = (p[1:-1, 1:-1] * 4 + p[2:, 1:-1] + p[:-2, 1:-1] + p[1:-1, 2:] + p[1:-1, :-2]) / 8
    p = np.pad(h, 1)
    gx = (p[1:-1, 2:] - p[1:-1, :-2]) / 2
    gy = (p[2:, 1:-1] - p[:-2, 1:-1]) / 2
    n = np.stack([-gx, -gy, np.ones_like(h) * 0.9], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    lam = n @ LIGHT
    tone = np.full(m.shape, 2)
    tone[lam > 0.86] = 3
    tone[lam < 0.42] = 1
    tone[lam < 0.08] = 0
    if spec:
        # Reflection of the light towards the viewer: a small hard glint.
        refl = 2 * lam * n[..., 2] - LIGHT[2]
        tone[(refl > 1 - spec * 0.25) & (lam > 0.8)] = 4
    return tone


class Sprite:
    def __init__(self, main):
        self.img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        self.px = self.img.load()
        self.line = line_colour(main)
        self.outer = shade(self.line, 0.55)
        self.solid = np.zeros((SIZE, SIZE), bool)

    def part(self, shapes, colour, border=True, depth=2, gloss=0.28, flat=False, round_=None, cast=True,
             spec=0.0):
        """A volume-shaded shape outlined in the hero's line colour.

        The shape's mask is turned into a height map (a rounded pillow whose
        edges fall off over `round_` pixels), lit from the top-left-front and
        quantised into four tones: highlight, base, shadow, deep shadow.
        Lit edges get a softer line ("selout"), shadowed edges the full line
        colour, and the part casts a short shadow down-right onto whatever
        was drawn before it.
        shapes: ("ellipse"|"rectangle"|"polygon", coords) or ("line", points, width)."""
        mask = Image.new("L", (SIZE, SIZE), 0)
        draw = ImageDraw.Draw(mask)
        for shape in shapes:
            if shape[0] == "line":
                draw.line(shape[1], fill=255, width=shape[2], joint="curve")
            else:
                getattr(draw, shape[0])(shape[1], fill=255)
        m = np.array(mask) > 0
        if not m.any():
            return
        if cast:
            self._cast_shadow(m)
        tone = None if flat else _tones(m, round_, spec)
        inside = np.pad(m, 1)
        edge = m & ~(inside[2:, 1:-1] & inside[:-2, 1:-1] & inside[1:-1, 2:] & inside[1:-1, :-2])
        # Which side of the shape an edge pixel is on: lit (top-left) or not.
        lit_side = m & ~(inside[:-2, 1:-1] & inside[1:-1, :-2])
        tones = [shade(colour, 0.5), shade(colour, 0.26), colour, light(colour, gloss + 0.06)]
        soft_line = _mix(self.line, colour, 0.4)
        for y, x in zip(*np.nonzero(m)):
            if border and edge[y, x]:
                c = soft_line if lit_side[y, x] else self.line
            elif flat:
                c = colour
            else:
                t = tone[y, x]
                if t == 3 and not gloss:
                    t = 2
                c = light(colour, min(0.85, gloss + 0.5)) if t == 4 else tones[t]
            self.px[x, y] = c + (255,)
            self.solid[y, x] = True

    def _cast_shadow(self, m):
        shifted = np.zeros_like(m)
        shifted[1:, 1:] |= m[:-1, :-1]
        shifted[2:, 1:] |= m[:-2, :-1]
        target = shifted & ~m & self.solid
        for y, x in zip(*np.nonzero(target)):
            r, g, b, a = self.px[x, y]
            self.px[x, y] = shade((r, g, b), 0.22) + (a,)

    def dot(self, points, colour, alpha=255):
        for x, y in points:
            if 0 <= x < SIZE and 0 <= y < SIZE:
                self.px[x, y] = colour + (alpha,)

    def stroke(self, a, b, colour, width=1):
        ImageDraw.Draw(self.img).line([a, b], fill=colour + (255,), width=width)

    def glow(self, centre, radius, colour, strength=170):
        cx, cy = centre
        for y in range(SIZE):
            for x in range(SIZE):
                d = math.hypot(x - cx, y - cy)
                if d <= radius and self.px[x, y][3] == 0:
                    self.px[x, y] = colour + (int(strength * (1 - d / radius) ** 1.6),)

    def sparkle(self, x, y, colour, big=False):
        self.dot([(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)], colour)
        if big:
            self.dot([(x - 2, y), (x + 2, y), (x, y - 2), (x, y + 2)], light(colour, 0.3))
        self.dot([(x, y)], (255, 255, 255))

    def outline(self):
        """Silhouette edge pixels become the near-black outer outline."""
        solid = [[self.px[x, y][3] >= 220 for x in range(SIZE)] for y in range(SIZE)]
        for y in range(SIZE):
            for x in range(SIZE):
                if not solid[y][x]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if not (0 <= nx < SIZE and 0 <= ny < SIZE) or not solid[ny][nx]:
                        self.px[x, y] = self.outer + (255,)
                        break


# ---------------------------------------------------------------- body bits

SKIN = (246, 196, 158)
PALE = (250, 228, 218)
TAN = (214, 148, 100)

HEAD = [28, 4, 39, 15]  # face box

# ------------------------------------------------------------------- props

def great_axe(s, blade=(206, 214, 226), haft=(120, 80, 46)):
    """Double-bladed great axe held upright, blades high above the hand."""
    s.part([("rectangle", [47, 2, 49, 61])], haft, gloss=0.3)
    for y in (22, 46, 54):
        s.stroke((47, y), (49, y + 1), s.line)
    s.part([("polygon", [(49, 5), (55, 1), (59, 4), (60, 10), (58, 16), (55, 18), (49, 14)])], blade, gloss=0.4)
    s.part([("polygon", [(47, 5), (41, 1), (37, 4), (36, 10), (38, 16), (41, 18), (47, 14)])], blade, gloss=0.4)
    s.stroke((59, 5), (59, 15), light(blade, 0.7))
    s.stroke((37, 5), (37, 15), light(blade, 0.7))
    s.part([("rectangle", [46, 4, 50, 15])], shade(blade, 0.35), gloss=0.2)
    s.dot([(48, 9)], (230, 190, 80))


def hammer(s, head_colour=(150, 150, 162), haft=(110, 74, 44)):
    s.part([("rectangle", [47, 6, 49, 61])], haft, gloss=0.3)
    s.part([("rectangle", [41, 0, 55, 9])], head_colour, gloss=0.35)
    s.stroke((41, 4), (55, 4), (230, 190, 80))


def totem_staff(s, gold=False):
    wood = (206, 164, 66) if gold else (140, 94, 54)
    s.part([("rectangle", [47, 10, 49, 61])], wood, gloss=0.3)
    s.part([("rectangle", [44, 0, 52, 12])], (230, 190, 76) if gold else shade(wood, 0.05), gloss=0.3)
    s.dot([(46, 4), (47, 4), (49, 4), (50, 4)], (255, 220, 90))
    s.stroke((46, 8), (50, 8), s.line)
    s.part([("line", [(44, 2), (40, -2)], 2)], (220, 70, 50), border=False)
    s.part([("line", [(52, 2), (56, -2)], 2)], (60, 180, 170), border=False)


def bow(s, wood=(150, 96, 52), grip=(46, 27)):
    """Bow held out in front: upright arc, string on the near side."""
    gx, gy = grip
    s.stroke((gx - 1, gy - 20), (gx - 1, gy + 20), (238, 234, 222))
    s.part([("line", [(gx - 1, gy - 21), (gx + 3, gy - 15), (gx + 5, gy - 5), (gx + 5, gy + 5),
                      (gx + 3, gy + 15), (gx - 1, gy + 21)], 3)], wood, gloss=0.35)
    s.part([("rectangle", [gx + 3, gy - 3, gx + 6, gy + 3])], (96, 62, 38), gloss=0)


def wand(s, tip=(150, 200, 255), hand_at=(45, 24)):
    hx, hy = hand_at
    s.stroke((hx, hy), (hx + 6, hy - 9), shade((236, 232, 240), 0.3), 2)
    s.stroke((hx, hy - 1), (hx + 6, hy - 10), (236, 232, 240))
    s.glow((hx + 7, hy - 11), 6, tip)
    s.dot([(hx + 7, hy - 11), (hx + 6, hy - 11), (hx + 7, hy - 10)], (255, 255, 255))
    for dx, dy in ((12, -16), (3, -16), (13, -6)):
        s.sparkle(hx + dx, hy + dy, tip)


def flame(s, at=(21, 29), colour=(80, 150, 255)):
    x, y = at
    s.glow((x, y - 3), 8, colour, 190)
    s.part([("polygon", [(x - 4, y), (x - 3, y - 5), (x - 1, y - 3), (x, y - 10), (x + 2, y - 4),
                         (x + 4, y - 6), (x + 4, y)])], colour, border=False, flat=True)
    s.part([("polygon", [(x - 2, y), (x - 1, y - 3), (x + 1, y - 6), (x + 2, y - 2), (x + 2, y)])],
           light(colour, 0.55), border=False, flat=True)
    s.dot([(x, y - 1), (x + 1, y - 1)], (255, 255, 255))


def staff(s, wood=(110, 76, 44), orb=(150, 200, 255)):
    s.part([("rectangle", [45, 7, 47, 61])], wood, gloss=0.3)
    s.glow((46, 4), 7, orb)
    s.part([("ellipse", [43, 1, 49, 7])], orb, gloss=0.45)
    s.dot([(44, 2)], (255, 255, 255))


def scythe(s):
    s.part([("rectangle", [45, 2, 47, 61])], (76, 60, 64), gloss=0.3)
    s.part([("polygon", [(46, 2), (57, 0), (62, 7), (55, 4), (46, 6)])], (214, 214, 226), gloss=0.4)


def feather(s, base, tip, colour, width=2):
    s.part([("line", [base, tip], width)], colour, border=False, gloss=0.3)


# ----------------------------------------------------------------- heroes



def vol(s, shapes, colour, **kw):
    """A volume with no outline: a muscle, a fold, a lock of hair."""
    kw.setdefault("border", False)
    s.part(shapes, colour, **kw)


def limb(s, points, colour, width, gloss=0.22):
    s.part([("line", points, width)], colour, gloss=gloss, round_=width / 2 + 0.5)


def hand(s, at, colour, r=2):
    x, y = at
    s.part([("ellipse", [x - r, y - r, x + r, y + r])], colour, gloss=0.15)


def head(s, skin, iris, brow, female=True):
    """3/4 view facing right: near eye, far eye by the nose, small mouth."""
    if female:
        jaw = [(29, 11), (39, 10), (39, 13), (36, 16), (32, 16), (29, 14)]
    else:
        jaw = [(29, 11), (40, 10), (40, 14), (37, 17), (31, 17), (29, 14)]
    s.part([("ellipse", HEAD), ("polygon", jaw), ("polygon", [(39, 10), (41, 12), (39, 13)])],
           skin, gloss=0.16, round_=4)
    lash = shade(brow, 0.3)
    # Near eye: lash line, white, two-tone iris with a catch-light.
    s.dot([(33, 9), (34, 9), (35, 9), (36, 9)], lash)
    s.dot([(33, 10), (33, 11)], (250, 248, 246))
    s.dot([(34, 10), (35, 10), (34, 11), (35, 11)], iris)
    s.dot([(35, 11), (34, 12)], shade(iris, 0.45))
    s.dot([(34, 10)], light(iris, 0.75))
    s.dot([(33, 12)], shade(skin, 0.18))
    # Far eye, squeezed by perspective.
    s.dot([(38, 9), (39, 9)], lash)
    s.dot([(38, 10), (38, 11)], iris)
    s.dot([(38, 10)], light(iris, 0.5))
    s.dot([(33, 7), (34, 7), (35, 7)] if female else [(32, 7), (33, 7), (34, 7), (35, 8)], brow)
    s.dot([(38, 7), (39, 7)], brow)
    s.dot([(40, 12)], shade(skin, 0.35))                 # nose tip shadow
    s.dot([(37, 14), (38, 14)] if female else [(36, 15), (37, 15), (38, 15)], shade(skin, 0.5))
    if female:
        s.dot([(32, 13), (33, 13)], (236, 140, 132), 150)
    else:
        s.dot([(30, 10), (30, 11)], shade(skin, 0.3))     # ear
        s.dot([(31, 10)], shade(skin, 0.15))


def hair_sheen(s, hair, points):
    s.dot(points, light(hair, 0.55))


def neck(s, skin, wide=False):
    s.part([("rectangle", [31, 14, 37 if wide else 35, 19])], shade(skin, 0.1), gloss=0, round_=2)


# ------------------------------------------------------------------ witch

def witch(v):
    dress = v.get("dress", (244, 244, 250))
    s = Sprite(v.get("main", dress))
    hair = v.get("hair", (44, 38, 64))
    skin = v.get("skin", PALE)
    trim = v.get("trim", (130, 170, 230))
    if v.get("cloak"):
        s.part([("polygon", [(28, 17), (38, 17), (46, 61), (14, 61)])], v["cloak"], gloss=0, round_=4)
    # Long hair streaming behind her in three locks.
    s.part([("ellipse", [23, 0, 38, 17]),
            ("polygon", [(28, 5), (34, 5), (32, 18), (29, 30), (24, 40), (18, 42), (21, 30), (24, 14)])],
           hair, gloss=0.18, round_=3)
    vol(s, [("line", [(29, 8), (26, 20), (23, 32), (19, 41)], 3)], hair, gloss=0.25)
    vol(s, [("line", [(31, 10), (29, 22), (26, 34)], 3)], hair, gloss=0.25)
    s.stroke((27, 12), (22, 36), shade(hair, 0.5))
    # Back arm held out to the side, palm up, the blue flame floating above it.
    limb(s, [(29, 19), (24, 23), (17, 28)], dress, 4)
    s.part([("polygon", [(20, 24), (15, 25), (12, 31), (18, 30)])], dress, gloss=0.25, round_=2)  # bell sleeve
    hand(s, (14, 30), skin)
    neck(s, skin)
    # Skirt sweeping back: base, then fold ridges with valleys between.
    s.part([("polygon", [(29, 28), (37, 28), (42, 40), (48, 56), (46, 61), (15, 61), (11, 58), (18, 49), (23, 40)])],
           dress, gloss=0.3, round_=5)
    for pts in ([(31, 31), (25, 45), (17, 59)], [(34, 31), (32, 46), (29, 60)], [(36, 31), (40, 46), (43, 60)]):
        vol(s, [("line", pts, 4)], dress, gloss=0.32)
    for a, b in (((32, 33), (24, 60)), ((35, 33), (36, 60)), ((30, 35), (14, 58))):
        s.stroke(a, b, shade(dress, 0.32))
    s.stroke((15, 60), (46, 60), trim)
    s.stroke((12, 58), (15, 60), trim)
    # Fitted bodice, turned three-quarters.
    s.part([("polygon", [(27, 17), (39, 17), (39, 22), (37, 29), (29, 29), (27, 22)])], dress, gloss=0.3, round_=3)
    vol(s, [("ellipse", [32, 19, 38, 25])], dress, gloss=0.35)
    if v.get("armor"):
        s.part([("polygon", [(28, 17), (38, 17), (38, 29), (28, 29)])], v["armor"], gloss=0.35, round_=3, spec=1)
    s.part([("rectangle", [28, 27, 38, 29])], trim, gloss=0.3, round_=1)
    if v.get("pauldrons"):
        for x in (25, 35):
            s.part([("ellipse", [x, 15, x + 6, 21])], v["pauldrons"], gloss=0.35, spec=1)
    s.part([("ellipse", [31, 26, 35, 30])], v.get("gem", (80, 130, 230)), gloss=0.5, spec=1)
    # Front arm raised with the wand (or gripping a staff).
    weapon = v.get("weapon", "wand")
    if weapon == "staff":
        staff(s, v.get("staff_wood", (110, 76, 44)), v.get("magic", (150, 200, 255)))
    elif weapon == "scythe":
        scythe(s)
    tip = (45, 22) if weapon == "wand" else (46, 28)
    limb(s, [(36, 19), (40, 25), tip], dress, 4)
    s.part([("polygon", [(41, 23), (45, 25 if weapon == "wand" else 30), (42, 27)])], dress, gloss=0.25, round_=2)
    hand(s, tip, skin)
    head(s, skin, v.get("eyes", (36, 64, 190)), shade(hair, 0.15))
    # Crown of the hair: parted fringe that leaves the eyes clear.
    s.part([("ellipse", [26, -1, 41, 7]), ("polygon", [(27, 4), (31, 5), (31, 16), (27, 18)]),
            ("polygon", [(31, 4), (34, 5), (32, 8)]), ("polygon", [(37, 4), (41, 5), (41, 9)])],
           hair, gloss=0.25, round_=3)
    hair_sheen(s, hair, [(30, 3), (31, 3), (32, 2), (33, 2), (35, 3), (36, 3)])
    _witch_headgear(s, v, hair)
    if weapon == "wand":
        wand(s, tip=v.get("magic", (150, 200, 255)), hand_at=(45, 22))
    flame(s, at=(14, 27), colour=v.get("flame", (80, 150, 255)))
    return s


def _witch_headgear(s, v, hair):
    hat = v.get("hat")
    if hat:
        s.part([("ellipse", [22, 5, 46, 11])], hat, gloss=0.25, round_=2)
        s.part([("polygon", [(28, 8), (40, 8), (36, 0), (31, -3), (24, -1), (31, 2)])], hat, gloss=0.25, round_=3)
        s.part([("rectangle", [28, 5, 40, 8])], v.get("band", (220, 190, 80)), gloss=0.3, round_=1)
        if v.get("hat_star"):
            s.sparkle(33, 1, v["hat_star"], big=True)
    if v.get("crown"):
        s.part([("rectangle", [28, 2, 39, 4])], v["crown"], gloss=0.3, round_=1)
        for x in (28, 31, 34, 37):
            s.part([("polygon", [(x, 3), (x + 1, -2), (x + 2, 3)])], v["crown"], gloss=0.3)
        s.dot([(33, 3)], (220, 30, 50))
    if v.get("helm"):
        s.part([("ellipse", [27, 1, 40, 12]), ("rectangle", [27, 6, 40, 8])], v["helm"], gloss=0.4, spec=1)
        s.part([("polygon", [(32, 2), (26, -2), (21, 0), (28, 4)])], v.get("plume", (190, 40, 40)), gloss=0.3)
    if v.get("hood"):
        s.part([("polygon", [(26, 14), (27, 2), (33, -1), (40, 2), (41, 11), (39, 6), (29, 6), (29, 16)])],
               v["hood"], gloss=0.25, round_=3)
    if v.get("eye_glow"):
        s.glow((34, 10), 3, v["eye_glow"], 230)
        s.dot([(34, 10), (35, 10), (34, 11), (35, 11)], v["eye_glow"])


# ----------------------------------------------------------------- ranger

def ranger(v):
    tunic = v.get("tunic", (116, 200, 96))
    s = Sprite(v.get("main", tunic))
    hair = v.get("hair", (176, 76, 38))
    skin = v.get("skin", SKIN)
    bracer = v.get("bracer", (126, 82, 48))
    if v.get("cloak"):
        s.part([("polygon", [(27, 16), (34, 16), (30, 40), (14, 44)])], v["cloak"], gloss=0, round_=3)
    # Ponytail whipping back.
    s.part([("ellipse", [24, 0, 38, 14]),
            ("polygon", [(28, 4), (22, 5), (15, 10), (11, 17), (16, 15), (14, 21), (21, 13), (28, 11)])],
           hair, gloss=0.25, round_=3)
    s.stroke((26, 7), (16, 13), shade(hair, 0.45))
    quiver(s, v.get("quiver", (140, 88, 48)), v.get("fletch", (230, 80, 60)))
    # Legs in a long archer's stance; leggings, then green boots.
    legs = v.get("legs", (222, 196, 150))
    shoes = v.get("shoes", (64, 150, 66))
    limb(s, [(31, 37), (27, 47), (24, 55)], legs, 5)
    limb(s, [(36, 37), (41, 46), (42, 55)], legs, 5)
    s.part([("polygon", [(24, 48), (29, 50), (26, 58), (28, 61), (18, 61), (19, 57), (22, 54)])], shoes,
           gloss=0.3, round_=2)
    s.part([("polygon", [(39, 48), (44, 47), (44, 57), (49, 59), (49, 61), (39, 61), (40, 56)])], shoes,
           gloss=0.3, round_=2)
    s.stroke((22, 52), (27, 54), light(shoes, 0.3))
    s.stroke((40, 51), (44, 51), light(shoes, 0.3))
    neck(s, skin)
    # Light tunic with a flared skirt that kicks out with the stance.
    s.part([("polygon", [(27, 17), (39, 17), (38, 29), (42, 39), (36, 37), (33, 41), (29, 37), (24, 39), (28, 29)])],
           tunic, gloss=0.3, round_=3)
    vol(s, [("ellipse", [32, 19, 38, 25])], tunic, gloss=0.32)
    for a, b in (((30, 31), (27, 37)), ((33, 31), (33, 39)), ((36, 31), (39, 37))):
        s.stroke(a, b, shade(tunic, 0.32))
    s.part([("rectangle", [28, 28, 38, 30])], v.get("belt", (116, 72, 40)), gloss=0.2, round_=1)
    s.dot([(33, 29)], (230, 200, 100))
    s.stroke((29, 18), (37, 28), v.get("strap", (116, 72, 40)))
    if v.get("trim"):
        s.stroke((25, 38), (41, 38), v["trim"])
        s.stroke((33, 18), (33, 27), v["trim"])
    if v.get("bombs"):
        for x in (25, 37):
            s.part([("ellipse", [x, 30, x + 4, 34])], (56, 56, 62), gloss=0.35, spec=1)
            s.dot([(x + 2, 29)], (255, 170, 60))
    # Bow arm held straight out, string drawn back to the cheek.
    bow_wood = v.get("bow", (150, 96, 52))
    gx, gy = 51, 19
    s.stroke((gx - 1, gy - 17), (32, 17), (238, 234, 222))
    s.stroke((gx - 1, gy + 17), (32, 17), (238, 234, 222))
    s.part([("line", [(gx - 1, gy - 18), (gx + 2, gy - 13), (gx + 4, gy - 5), (gx + 4, gy + 5),
                      (gx + 2, gy + 13), (gx - 1, gy + 18)], 3)], bow_wood, gloss=0.35)
    limb(s, [(36, 19), (43, 19), (gx - 1, gy)], skin, 3)
    s.part([("rectangle", [42, 17, 46, 21])], bracer, gloss=0.25, round_=1)
    s.part([("rectangle", [gx + 2, gy - 3, gx + 5, gy + 3])], (96, 62, 38), gloss=0, round_=1)
    hand(s, (gx, gy), skin)
    # Arrow on the string.
    s.stroke((32, 17), (gx + 6, gy), (226, 210, 180))
    s.dot([(gx + 7, gy), (gx + 6, gy - 1), (gx + 6, gy + 1), (gx + 8, gy)], (200, 206, 220))
    s.dot([(33, 16), (34, 16), (33, 18), (34, 18)], v.get("fletch", (230, 80, 60)))
    # Draw arm: elbow raised behind, hand at the jaw.
    limb(s, [(29, 19), (23, 16), (31, 17)], skin, 3)
    s.part([("rectangle", [25, 15, 28, 18])], bracer, gloss=0.25, round_=1)
    head(s, skin, v.get("eyes", (56, 130, 64)), shade(hair, 0.25))
    hand(s, (31, 17), skin)
    s.part([("ellipse", [26, -1, 41, 7]), ("polygon", [(27, 4), (31, 5), (31, 14), (27, 14)]),
            ("polygon", [(31, 4), (34, 5), (32, 8)]), ("polygon", [(37, 4), (41, 5), (41, 9)])],
           hair, gloss=0.28, round_=3)
    hair_sheen(s, hair, [(30, 3), (31, 2), (32, 2), (34, 2), (35, 3)])
    s.part([("rectangle", [26, 4, 29, 6])], v.get("tie", (64, 150, 66)), gloss=0.2, round_=1)
    if v.get("hood"):
        s.part([("polygon", [(25, 15), (26, 2), (33, -1), (41, 2), (42, 11), (39, 6), (29, 6), (29, 16)])],
               v["hood"], gloss=0.25, round_=3)
    if v.get("mask"):
        s.part([("rectangle", [31, 12, 41, 16])], v["mask"], gloss=0.15, round_=2)
    if v.get("lens"):
        s.glow((35, 10), 4, v["lens"])
        s.part([("ellipse", [33, 8, 37, 12])], v["lens"], gloss=0.5, spec=1)
    if v.get("goggles"):
        s.part([("rectangle", [27, 4, 40, 6])], (104, 68, 36), gloss=0.2, round_=1)
        for x in (30, 35):
            s.part([("ellipse", [x, 2, x + 4, 6])], v["goggles"], gloss=0.5, spec=1)
    if v.get("cap"):
        s.part([("ellipse", [26, 0, 41, 7]), ("polygon", [(38, 4), (46, 6), (39, 7)])], v["cap"], gloss=0.3, round_=3)
        feather(s, (29, 2), (21, -3), v.get("cap_feather", (230, 80, 60)), 2)
    if v.get("scarf"):
        s.part([("rectangle", [30, 15, 37, 18])], v["scarf"], gloss=0.3, round_=2)
        s.part([("polygon", [(30, 16), (17, 21), (12, 27), (18, 26), (15, 31), (30, 19)])], v["scarf"], gloss=0.3,
               round_=2)
    if v.get("circlet"):
        s.stroke((28, 5), (39, 5), v["circlet"])
        s.dot([(34, 4)], v["circlet"])
    return s


def quiver(s, colour=(140, 88, 48), fletch=(230, 80, 60)):
    s.part([("polygon", [(22, 18), (27, 15), (33, 33), (29, 35)])], colour, gloss=0.25, round_=2)
    s.stroke((25, 19), (30, 32), (226, 194, 96))
    for x, y in ((19, 11), (22, 9), (25, 11)):
        s.stroke((x + 3, y + 7), (x, y), (214, 204, 184))
        s.dot([(x, y), (x - 1, y + 1), (x + 1, y - 1), (x - 1, y)], fletch)


# -------------------------------------------------------------- barbarian

class Shift:
    """Draws through a sprite with every coordinate offset by (ox, oy)."""

    def __init__(self, s, ox, oy):
        self.s, self.ox, self.oy = s, ox, oy
        self.line = s.line

    def _pt(self, p):
        return (p[0] + self.ox, p[1] + self.oy)

    def _shape(self, shape):
        if shape[0] == "line":
            return ("line", [self._pt(p) for p in shape[1]], shape[2])
        c = shape[1]
        if isinstance(c[0], tuple):
            return (shape[0], [self._pt(p) for p in c])
        return (shape[0], [c[0] + self.ox, c[1] + self.oy, c[2] + self.ox, c[3] + self.oy])

    def part(self, shapes, colour, **kw):
        self.s.part([self._shape(sh) for sh in shapes], colour, **kw)

    def dot(self, points, colour, alpha=255):
        self.s.dot([self._pt(p) for p in points], colour, alpha)

    def stroke(self, a, b, colour, width=1):
        self.s.stroke(self._pt(a), self._pt(b), colour, width)


class Axis:
    """A weapon's own frame: u runs along the haft from the butt, w across it."""

    def __init__(self, butt, tip):
        self.b = butt
        dx, dy = tip[0] - butt[0], tip[1] - butt[1]
        self.length = math.hypot(dx, dy)
        self.d = (dx / self.length, dy / self.length)
        self.p = (-self.d[1], self.d[0])

    def at(self, u, w=0.0):
        return (round(self.b[0] + u * self.d[0] + w * self.p[0]), round(self.b[1] + u * self.d[1] + w * self.p[1]))

    def poly(self, pts):
        return ("polygon", [self.at(u, w) for u, w in pts])


def axe_on(s, ax, blade=(206, 214, 226), haft=(120, 80, 46)):
    L = ax.length
    s.part([("line", [ax.at(0), ax.at(L - 3)], 3)], haft, gloss=0.3, round_=2)
    for u in (8, 14, 30):
        s.stroke(ax.at(u, -1), ax.at(u + 1, 1), s.line)
    u0 = L - 10
    for sgn in (1, -1):
        crescent = [(u0 - 3, 1.5), (u0 - 5, 4), (u0 - 9, 7.5), (u0 - 10, 9.5), (u0 - 6, 10.5), (u0, 11),
                    (u0 + 6, 10.5), (u0 + 10, 9.5), (u0 + 9, 7.5), (u0 + 5, 4), (u0 + 3, 1.5)]
        s.part([ax.poly([(u, w * sgn) for u, w in crescent])], blade, gloss=0.4, round_=3, spec=1)
        s.stroke(ax.at(u0 - 6, 9.5 * sgn), ax.at(u0 + 6, 9.5 * sgn), light(blade, 0.7))
    s.part([ax.poly([(u0 - 5, -2.5), (u0 + 5, -2.5), (u0 + 5, 2.5), (u0 - 5, 2.5)])], shade(blade, 0.35), gloss=0.25,
           round_=2, spec=1)
    s.dot([ax.at(u0, 0)], (230, 190, 80))
    s.part([ax.poly([(L - 4, -1.5), (L, 0), (L - 4, 1.5)])], shade(blade, 0.2), gloss=0.3)


def hammer_on(s, ax, head_colour=(150, 150, 162), haft=(110, 74, 44)):
    L = ax.length
    s.part([("line", [ax.at(0), ax.at(L - 4)], 3)], haft, gloss=0.3, round_=2)
    s.part([ax.poly([(L - 13, -8), (L - 1, -8), (L - 1, 8), (L - 13, 8)])], head_colour, gloss=0.35, round_=3, spec=1)
    s.stroke(ax.at(L - 7, -8), ax.at(L - 7, 8), (230, 190, 80))


def totem_on(s, ax, gold=False):
    L = ax.length
    wood = (206, 164, 66) if gold else (140, 94, 54)
    s.part([("line", [ax.at(0), ax.at(L - 8)], 3)], wood, gloss=0.3, round_=2)
    s.part([ax.poly([(L - 14, -5), (L, -5), (L, 5), (L - 14, 5)])], (230, 190, 76) if gold else shade(wood, 0.05),
           gloss=0.3, round_=3)
    s.dot([ax.at(L - 5, -2), ax.at(L - 5, 2)], (255, 220, 90))
    s.stroke(ax.at(L - 10, -4), ax.at(L - 10, 4), s.line)
    s.part([("line", [ax.at(L - 3, -5), ax.at(L + 2, -10)], 2)], (220, 70, 50), border=False)
    s.part([("line", [ax.at(L - 3, 5), ax.at(L + 2, 10)], 2)], (60, 180, 170), border=False)


def barbarian(v):
    """Warrior's battle stance: knees bent wide, the great axe held out in
    the front hand with its blades up, the other fist clenched at the hip."""
    skin = v.get("skin", TAN)
    s = Sprite(v.get("main", skin))
    b = Shift(s, -3, 1)          # body sits a little left to leave room for the blades
    hair = v.get("hair", (90, 52, 32))
    grip = (47, 34)
    ax = Axis((grip[0] - 2, grip[1] + 11), (grip[0] + 7, 0))
    if v.get("cape"):
        b.part([("polygon", [(23, 18), (40, 18), (36, 40), (12, 56), (8, 52), (18, 36)])], v["cape"], gloss=0,
               round_=4)
    # Back of the mane, falling behind the shoulders.
    b.part([("polygon", [(28, 4), (20, 6), (16, 13), (18, 21), (24, 22), (28, 14)])], hair, gloss=0.2, round_=3)
    # Back arm, bent, fist clenched by the hip.
    limb(b, [(25, 21), (19, 29), (21, 37)], skin, 7, gloss=0.2)
    vol(b, [("ellipse", [16, 23, 23, 30])], skin, gloss=0.25)
    if v.get("bracer"):
        b.part([("line", [(19, 31), (21, 35)], 7)], v["bracer"], gloss=0.3, round_=2, spec=1)
    hand(b, (21, 38), skin, 3)
    b.stroke((20, 38), (23, 38), shade(skin, 0.4))
    # Legs: a wide triangle, knees bent.
    pants = v.get("pants", (96, 72, 58))
    shoes = v.get("shoes", (156, 108, 68))
    limb(b, [(29, 36), (24, 45), (21, 53)], pants, 8, gloss=0.22)
    limb(b, [(37, 36), (43, 44), (45, 53)], pants, 8, gloss=0.22)
    b.stroke((26, 40), (23, 48), shade(pants, 0.4))
    b.stroke((40, 40), (43, 47), shade(pants, 0.4))
    b.part([("polygon", [(17, 49), (25, 49), (25, 57), (27, 60), (13, 60), (15, 56)])], shoes, gloss=0.3, round_=2)
    b.part([("polygon", [(41, 49), (49, 49), (49, 56), (54, 58), (54, 60), (41, 60)])], shoes, gloss=0.3, round_=2)
    for y in (51, 54, 57):
        b.stroke((17, y), (25, y + 1), shade(shoes, 0.45))
        b.stroke((41, y), (49, y + 1), shade(shoes, 0.45))
    # Torso and muscles.
    neck(b, skin, wide=True)
    b.part([("polygon", [(23, 18), (43, 18), (46, 23), (42, 35), (27, 35), (22, 25)])], skin, gloss=0.22, round_=4)
    vol(b, [("ellipse", [26, 19, 34, 26])], skin, gloss=0.25)
    vol(b, [("ellipse", [33, 18, 43, 26])], skin, gloss=0.3)
    for y in (27, 30):
        vol(b, [("ellipse", [30, y, 33, y + 3])], skin, gloss=0.2)
        vol(b, [("ellipse", [34, y, 37, y + 3])], skin, gloss=0.2)
    vol(b, [("ellipse", [38, 26, 42, 33])], skin, gloss=0.15)
    b.stroke((27, 26), (33, 26), shade(skin, 0.42))
    b.stroke((34, 26), (42, 25), shade(skin, 0.42))
    if v.get("paint"):
        for x in (28, 39):
            b.stroke((x, 20), (x + 1, 25), v["paint"], 2)
    if v.get("necklace"):
        for x in range(28, 41, 2):
            b.part([("ellipse", [x, 18 + (1 if 29 < x < 39 else 0), x + 1, 20 + (1 if 29 < x < 39 else 0)])],
                   v["necklace"], border=False, gloss=0.3)
    b.part([("polygon", [(26, 33), (43, 33), (42, 37), (27, 37)])], v.get("belt", (100, 60, 34)), gloss=0.2, round_=1)
    b.part([("rectangle", [32, 32, 36, 37])], v.get("buckle", (224, 188, 80)), gloss=0.4, round_=1, spec=1)
    b.part([("polygon", [(31, 37), (37, 37), (39, 46), (33, 47)])], v.get("flap", shade(pants, 0.1)), gloss=0.15,
           round_=2)
    strap = v.get("strap", (112, 68, 38))
    b.part([("line", [(25, 19), (42, 33)], 3)], strap, gloss=0.2, round_=1.5)
    b.dot([(30, 23), (36, 28)], (214, 182, 92))
    pauldron = v.get("pauldron", (156, 156, 170))
    b.part([("ellipse", [17, 13, 31, 25])], pauldron, gloss=0.45, round_=4, spec=1)
    b.part([("ellipse", [18, 20, 30, 27])], shade(pauldron, 0.1), gloss=0.3, round_=2)
    if v.get("spikes"):
        for x in (18, 22, 26):
            b.part([("polygon", [(x, 16), (x + 1, 10), (x + 3, 16)])], v["spikes"], gloss=0.3)
    if v.get("mantle"):
        b.part([("ellipse", [18, 12, 33, 24]), ("ellipse", [33, 13, 47, 23])], v["mantle"], gloss=0.15, round_=3)
    # The weapon, then the front arm gripping it.
    weapon = v.get("weapon", "axe")
    if weapon in ("axe", "red_axe"):
        axe_on(s, ax, blade=(218, 74, 58) if weapon == "red_axe" else (206, 214, 226))
    elif weapon in ("totem", "gold_totem"):
        totem_on(s, ax, gold=weapon == "gold_totem")
    else:
        hammer_on(s, ax, head_colour=(186, 186, 196) if weapon == "hammer" else (130, 130, 142))
    limb(s, [(39, 21), (45, 28), grip], skin, 7, gloss=0.22)
    vol(s, [("ellipse", [35, 17, 44, 25])], skin, gloss=0.3)          # deltoid
    vol(s, [("ellipse", [40, 22, 47, 29])], skin, gloss=0.28)         # biceps
    if v.get("bracer"):
        s.part([("line", [(46, 29), (47, 32)], 7)], v["bracer"], gloss=0.3, round_=2, spec=1)
    hand(s, grip, skin, 3)
    s.stroke((grip[0] - 1, grip[1] - 1), (grip[0] - 1, grip[1] + 2), shade(skin, 0.4))
    # Head a size up, pushed forward: square jaw, short beard, big mane.
    h = Shift(s, -2, 2)
    head(h, skin, v.get("eyes", (70, 52, 40)), shade(hair, 0.3), female=False)
    beard = v.get("beard", hair)
    h.part([("polygon", [(30, 12), (32, 16), (35, 18), (39, 17), (40, 14), (37, 16), (33, 14)])], beard,
           gloss=0.15, round_=1.5)
    h.part([("ellipse", [25, -1, 41, 7]), ("ellipse", [20, 1, 30, 10]), ("ellipse", [29, -2, 37, 4]),
            ("polygon", [(38, 1), (43, 4), (41, 7), (37, 5)]), ("polygon", [(26, 4), (31, 5), (30, 11), (26, 12)])],
           hair, gloss=0.25, round_=3)
    for a_, b_ in (((24, 3), (21, 8)), ((29, 1), (26, 6)), ((34, 0), (33, 4))):
        h.stroke(a_, b_, shade(hair, 0.4))
    h.dot([(30, 0), (31, 0), (35, 1), (36, 1), (23, 3)], light(hair, 0.55))
    if v.get("scar"):
        h.stroke((36, 7), (37, 12), (196, 70, 60))
    if v.get("face_paint"):
        h.stroke((33, 12), (33, 14), v["face_paint"])
        h.stroke((38, 12), (38, 14), v["face_paint"])
    return s


# ------------------------------------------------------------ ascendancies

def headband(s, colour, y=6):
    s.part([("rectangle", [27, y, 39, y + 1])], colour, gloss=0.2)


def horns(s, colour, big=False):
    if big:
        s.part([("polygon", [(28, 6), (20, 3), (17, -3), (23, 2), (29, 3)])], colour, gloss=0.35)
        s.part([("polygon", [(38, 6), (46, 3), (49, -3), (43, 2), (37, 3)])], colour, gloss=0.35)
    else:
        s.part([("polygon", [(28, 6), (23, 3), (22, -1), (26, 2), (29, 3)])], colour, gloss=0.35)
        s.part([("polygon", [(38, 6), (43, 3), (44, -1), (40, 2), (37, 3)])], colour, gloss=0.35)


def helmet(s, colour, rim):
    s.part([("ellipse", [26, 1, 40, 12]), ("rectangle", [26, 6, 40, 9])], colour, gloss=0.4)
    s.part([("rectangle", [26, 8, 40, 10])], rim, gloss=0.3)
    s.stroke((33, 2), (33, 8), light(colour, 0.45))


VARIANTS = {
    # ------------------------------------------------------------- Barbarian
    "barbarian": (barbarian, {}),
    "totem_maker": (barbarian, {"hair": (48, 34, 28), "paint": (60, 190, 180), "face_paint": (60, 190, 180),
                                "necklace": (242, 236, 216), "pauldron": (136, 100, 62), "weapon": "totem",
                                "extra": "totem_maker"}),
    "totem_emperor": (barbarian, {"hair": (48, 34, 28), "paint": (60, 190, 180), "face_paint": (60, 190, 180),
                                  "cape": (184, 48, 48), "pauldron": (228, 188, 76), "belt": (204, 164, 62),
                                  "bracer": (228, 188, 76), "pants": (156, 50, 50), "weapon": "gold_totem",
                                  "extra": "totem_emperor"}),
    "divinity_sculptor": (barbarian, {"hair": (228, 224, 216), "beard": (238, 234, 226), "pants": (234, 230, 220),
                                      "pauldron": (238, 234, 224), "strap": (222, 192, 92), "belt": (222, 192, 92),
                                      "shoes": (204, 174, 92), "weapon": "hammer", "extra": "divinity_sculptor"}),
    "feralist": (barbarian, {"hair": (100, 66, 44), "mantle": (140, 134, 128), "extra": "feralist"}),
    "berserker": (barbarian, {"hair": (154, 42, 28), "beard": (154, 42, 28), "eyes": (255, 50, 40),
                              "paint": (212, 38, 38), "face_paint": (212, 38, 38), "scar": True,
                              "pauldron": (100, 100, 112), "spikes": (232, 226, 212), "weapon": "red_axe",
                              "extra": "berserker"}),
    "war_chieftain": (barbarian, {"hair": (72, 46, 30), "cape": (104, 78, 54), "necklace": (242, 236, 216),
                                  "pauldron": (134, 134, 146), "bracer": (222, 182, 66), "belt": (204, 164, 62),
                                  "weapon": "war_hammer", "extra": "war_chieftain"}),
    # ---------------------------------------------------------------- Ranger
    "ranger": (ranger, {}),
    "bowmaster": (ranger, {"tunic": (72, 124, 186), "cap": (52, 94, 156), "bow": (212, 172, 72),
                           "trim": (238, 208, 102), "shoes": (62, 94, 146)}),
    "sniper": (ranger, {"tunic": (68, 72, 84), "hood": (44, 46, 56), "mask": (38, 38, 46), "lens": (255, 60, 60),
                        "legs": (62, 62, 70), "shoes": (42, 42, 50), "bow": (84, 84, 96), "fletch": (44, 44, 50),
                        "cloak": (48, 50, 60)}),
    "artillerist": (ranger, {"tunic": (172, 130, 78), "goggles": (142, 218, 255), "bombs": True,
                             "trim": (228, 188, 82), "shoes": (112, 82, 52), "bow": (164, 118, 66)}),
    "wind_dancer": (ranger, {"hair": (238, 242, 242), "tunic": (152, 228, 216), "scarf": (112, 228, 216),
                             "shoes": (92, 182, 172), "legs": (238, 242, 238), "circlet": (232, 242, 255)}),
    "torrent_raider": (ranger, {"hair": (62, 112, 204), "tunic": (72, 162, 222), "trim": (192, 238, 255),
                                "shoes": (42, 102, 172), "bow": (72, 172, 232), "fletch": (162, 228, 255),
                                "quiver": (42, 102, 172), "cloak": (42, 112, 192)}),
    "typhoon_lord": (ranger, {"hair": (204, 210, 230), "tunic": (98, 106, 148), "trim": (252, 232, 92),
                              "scarf": (178, 188, 218), "shoes": (72, 78, 108), "bow": (242, 222, 92),
                              "fletch": (252, 232, 92), "circlet": (252, 232, 92)}),
    # ----------------------------------------------------------------- Witch
    "witch": (witch, {}),
    "ethereal_summoner": (witch, {"dress": (172, 228, 222), "trim": (92, 222, 212), "hair": (228, 238, 238),
                                  "magic": (120, 255, 240), "flame": (100, 240, 220), "eye_glow": (120, 255, 240),
                                  "gem": (92, 232, 212), "hood": (62, 122, 132)}),
    "queen_of_death": (witch, {"dress": (52, 40, 52), "trim": (204, 38, 52), "hair": (32, 28, 36),
                               "crown": (242, 236, 216), "weapon": "scythe", "flame": (222, 42, 62),
                               "eyes": (222, 42, 52), "gem": (204, 38, 52)}),
    "undying_commander": (witch, {"dress": (86, 92, 106), "armor": (132, 138, 152), "helm": (132, 138, 152),
                                  "pauldrons": (238, 232, 216), "trim": (122, 212, 152), "weapon": "staff",
                                  "magic": (120, 255, 160), "flame": (112, 232, 142), "eye_glow": (120, 255, 160),
                                  "gem": (102, 222, 142)}),
    "grand_magi": (witch, {"dress": (72, 112, 212), "trim": (242, 208, 82), "hat": (52, 82, 178),
                           "band": (242, 208, 82), "hat_star": (255, 234, 132), "weapon": "staff",
                           "magic": (142, 192, 255), "gem": (242, 208, 82)}),
    "ultimate_wizard": (witch, {"dress": (250, 248, 242), "trim": (238, 188, 62), "hat": (248, 244, 234),
                                "band": (238, 188, 62), "hat_star": (255, 222, 102), "weapon": "staff",
                                "staff_wood": (228, 188, 76), "magic": (255, 238, 142), "flame": (255, 212, 92),
                                "hair": (248, 248, 252), "gem": (238, 188, 62), "main": (226, 190, 100)}),
    "invoker": (witch, {"dress": (228, 152, 66), "trim": (252, 222, 132), "hair": (112, 62, 38), "hood": (192, 118, 48),
                        "magic": (255, 162, 72), "flame": (255, 142, 52), "gem": (252, 222, 132)}),
}


def finish(variant_id, s, options):
    extra = options.get("extra", "")
    if extra == "totem_maker":
        headband(s, (194, 66, 46))
        feather(s, (29, 6), (25, -2), (246, 232, 212))
        feather(s, (31, 5), (31, -3), (60, 190, 180))
    elif extra == "totem_emperor":
        s.part([("rectangle", [27, 3, 39, 6])], (232, 194, 76), gloss=0.4)
        for bx, tx, c in [(28, 21, (216, 66, 56)), (30, 26, (60, 190, 180)), (33, 33, (252, 234, 132)),
                          (36, 40, (60, 190, 180)), (38, 45, (216, 66, 56))]:
            feather(s, (bx, 3), (tx, -3), c)
        s.dot([(33, 4)], (82, 212, 132))
    elif extra == "divinity_sculptor":
        for x in range(27, 39, 2):
            s.part([("ellipse", [x, 3, x + 2, 5])], (122, 182, 82), border=False, gloss=0.3)
        s.part([("polygon", [(6, 46), (14, 44), (16, 61), (7, 61)])], (212, 208, 202), gloss=0.35)
    elif extra == "feralist":
        s.part([("ellipse", [25, -1, 41, 9]), ("polygon", [(37, 3), (47, 6), (39, 9)])], (142, 136, 130), gloss=0.25)
        s.part([("polygon", [(27, 2), (27, -3), (31, 1)]), ("polygon", [(34, 1), (37, -3), (38, 2)])], (118, 112, 106))
        s.dot([(46, 6)], (30, 30, 34))
        s.dot([(39, 4)], (252, 212, 62))
        for x in (49, 51, 53):
            s.stroke((x, 31), (x + 1, 35), (246, 242, 228))
    elif extra == "berserker":
        helmet(s, (112, 112, 124), (74, 74, 86))
        horns(s, (238, 230, 206))
    elif extra == "war_chieftain":
        helmet(s, (132, 132, 144), (228, 188, 72))
        horns(s, (238, 230, 206), big=True)
        s.dot([(33, 4), (32, 5), (34, 5)], (228, 188, 72))
    if variant_id == "invoker":
        for (x, y), c in zip([(21, 6), (33, -1), (46, 10)], [(110, 200, 255), (210, 110, 255), (255, 150, 50)]):
            s.glow((x, y + 2), 6, c)
            s.part([("ellipse", [x - 2, y, x + 2, y + 4])], c, gloss=0.5)
    if variant_id == "ethereal_summoner":
        for x, y in [(10, 24), (12, 50), (55, 44)]:
            s.glow((x, y), 6, (120, 255, 240))
    if variant_id == "ultimate_wizard":
        for x, y in [(12, 12), (56, 32), (12, 50), (56, 54)]:
            s.sparkle(x, y, (255, 222, 102), big=True)
    if variant_id == "typhoon_lord":
        for a, b in [((10, 4), (14, 11)), ((14, 11), (10, 12)), ((10, 12), (15, 20))]:
            s.stroke(a, b, (252, 234, 102))
    if variant_id == "wind_dancer":
        for y in (34, 40, 46):
            s.stroke((6, y), (15, y - 2), (212, 248, 244))
    if variant_id == "torrent_raider":
        for x, y in [(10, 36), (14, 48), (8, 52)]:
            s.part([("ellipse", [x, y, x + 3, y + 4])], (132, 208, 255), gloss=0.6)
    s.outline()
    return s


def main():
    os.makedirs(OUT, exist_ok=True)
    ids = list(VARIANTS)
    columns = 7
    scale = 3
    cell = SIZE * scale + 8
    rows = math.ceil(len(ids) / columns)
    sheet = Image.new("RGBA", (columns * cell, rows * cell), (120, 150, 170, 255))
    for i, variant_id in enumerate(ids):
        draw_fn, options = VARIANTS[variant_id]
        sprite = finish(variant_id, draw_fn(options), options)
        sprite.img.save(f"{OUT}/{variant_id}.png")
        big = sprite.img.resize((SIZE * scale, SIZE * scale), Image.NEAREST)
        sheet.paste(big, ((i % columns) * cell + 4, (i // columns) * cell + 4), big)
    sheet.save("tools/hero_sprites_preview.png")
    print("wrote", len(ids), "sprites")


if __name__ == "__main__":
    main()
