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


class Sprite:
    def __init__(self, main):
        self.img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        self.px = self.img.load()
        self.line = line_colour(main)
        self.outer = shade(self.line, 0.55)

    def part(self, shapes, colour, border=True, depth=2, gloss=0.28, flat=False):
        """A cel-shaded shape, outlined in the hero's line colour.
        shapes: ("ellipse"|"rectangle"|"polygon", coords) or ("line", points, width)."""
        mask = Image.new("L", (SIZE, SIZE), 0)
        draw = ImageDraw.Draw(mask)
        for shape in shapes:
            if shape[0] == "line":
                draw.line(shape[1], fill=255, width=shape[2], joint="curve")
            else:
                getattr(draw, shape[0])(shape[1], fill=255)
        m = mask.load()

        def inside(x, y):
            return 0 <= x < SIZE and 0 <= y < SIZE and m[x, y] > 0

        for y in range(SIZE):
            for x in range(SIZE):
                if not m[x, y]:
                    continue
                c = colour
                if border and not (inside(x + 1, y) and inside(x, y + 1) and inside(x - 1, y) and inside(x, y - 1)):
                    c = self.line
                elif not flat and (not inside(x + depth, y + depth) or not inside(x + depth + 1, y)):
                    c = shade(colour, 0.3)
                elif not flat and gloss and (not inside(x - 2, y - 1) or not inside(x - 1, y - 2)):
                    c = light(colour, gloss)
                self.px[x, y] = c + (255,)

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

HEAD = [28, 5, 38, 16]  # face box: about a sixth of the height


def limb(s, points, colour, width):
    s.part([("line", points, width)], colour, gloss=0.22)


def hand(s, at, colour):
    x, y = at
    s.part([("ellipse", [x - 2, y - 2, x + 2, y + 2])], colour, gloss=0.15)


def head(s, skin, iris, brow, female=True):
    s.part([("ellipse", HEAD), ("polygon", [(31, 13), (38, 12), (36, 17), (32, 17)])], skin, gloss=0.18)
    # Small face, looking right: one clear eye, a hint of the far one.
    s.dot([(34, 10), (35, 10)], brow)
    s.dot([(34, 11), (35, 11)], iris)
    s.dot([(34, 12)], shade(iris, 0.4))
    s.dot([(35, 11)], light(iris, 0.6))
    s.dot([(38, 11)], iris)
    s.dot([(37, 10)], brow)
    s.dot([(37, 15)], shade(skin, 0.45))           # mouth
    s.dot([(38, 13)], shade(skin, 0.3))            # nose shadow
    if female:
        s.dot([(33, 13)], (240, 150, 140), 160)    # blush


def neck(s, skin):
    s.part([("rectangle", [31, 15, 35, 19])], shade(skin, 0.12), gloss=0)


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


def quiver(s, colour=(140, 88, 48), fletch=(230, 80, 60)):
    s.part([("polygon", [(23, 17), (28, 15), (32, 32), (28, 34)])], colour, gloss=0.25)
    s.stroke((25, 19), (30, 31), (226, 194, 96))
    for x, y in ((21, 10), (24, 9), (26, 11)):
        s.stroke((x + 2, y + 7), (x, y), (214, 204, 184))
        s.dot([(x, y), (x - 1, y + 1), (x + 1, y - 1), (x - 1, y)], fletch)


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

def witch(v):
    dress = v.get("dress", (244, 244, 250))
    s = Sprite(v.get("main", dress))
    hair = v.get("hair", (44, 38, 64))
    skin = v.get("skin", PALE)
    if v.get("cloak"):
        s.part([("polygon", [(27, 18), (39, 18), (45, 61), (19, 61)])], v["cloak"], gloss=0)
    # Long hair down her back.
    s.part([("polygon", [(28, 7), (34, 6), (31, 20), (29, 34), (23, 37), (25, 22), (26, 10)])], hair, gloss=0.15)
    # Back arm raised, holding the blue flame.
    limb(s, [(29, 20), (25, 26), (22, 30)], dress, 4)
    hand(s, (21, 31), skin)
    neck(s, skin)
    # Dress: fitted bodice, long flowing skirt to the ground.
    s.part([("polygon", [(28, 29), (38, 29), (45, 61), (21, 61)])], dress, gloss=0.3)
    s.part([("polygon", [(28, 18), (38, 18), (37, 30), (29, 30)])], dress, gloss=0.3)
    for x0, x1 in ((30, 26), (34, 34), (37, 41)):
        s.stroke((x0, 33), (x1, 59), shade(dress, 0.2))
    trim = v.get("trim", (130, 170, 230))
    s.stroke((29, 30), (37, 30), trim)
    s.stroke((22, 60), (44, 60), trim)
    s.stroke((33, 19), (33, 29), shade(dress, 0.18))
    if v.get("armor"):
        s.part([("polygon", [(27, 18), (39, 18), (38, 30), (28, 30)])], v["armor"], gloss=0.35)
    if v.get("pauldrons"):
        for x in (25, 36):
            s.part([("ellipse", [x, 16, x + 6, 22])], v["pauldrons"], gloss=0.35)
            s.dot([(x + 2, 19), (x + 4, 19)], s.line)
    s.part([("ellipse", [31, 27, 35, 31])], v.get("gem", (80, 130, 230)), gloss=0.5)   # brooch
    # Front arm: wand raised (or gripping a staff).
    weapon = v.get("weapon", "wand")
    if weapon == "staff":
        staff(s, v.get("staff_wood", (110, 76, 44)), v.get("magic", (150, 200, 255)))
    elif weapon == "scythe":
        scythe(s)
    limb(s, [(37, 20), (41, 25), (45, 25 if weapon == "wand" else 28)], dress, 4)
    hand(s, (45, 24 if weapon == "wand" else 28), skin)
    head(s, skin, v.get("eyes", (36, 64, 190)), shade(hair, 0.2))
    # Hair on top, bangs, and a lock in front of the shoulder.
    s.part([("ellipse", [27, 3, 39, 9]), ("polygon", [(27, 6), (30, 6), (30, 17), (27, 19)]),
            ("polygon", [(34, 6), (39, 6), (39, 10), (37, 8)])], hair, gloss=0.18)
    s.stroke((30, 5), (34, 4), light(hair, 0.45))
    hat = v.get("hat")
    if hat:
        s.part([("ellipse", [23, 6, 45, 11])], hat, gloss=0.25)
        s.part([("polygon", [(28, 8), (39, 8), (36, 0), (31, -3), (25, -1), (31, 2)])], hat, gloss=0.25)
        s.part([("rectangle", [28, 5, 39, 8])], v.get("band", (220, 190, 80)), gloss=0.3)
        if v.get("hat_star"):
            s.sparkle(33, 1, v["hat_star"], big=True)
    if v.get("crown"):
        s.part([("rectangle", [28, 3, 38, 5])], v["crown"], gloss=0.3)
        for x in (28, 31, 34, 37):
            s.part([("polygon", [(x, 4), (x + 1, -1), (x + 2, 4)])], v["crown"], gloss=0.3)
        s.dot([(33, 4)], (220, 30, 50))
    if v.get("helm"):
        s.part([("ellipse", [27, 2, 39, 12]), ("rectangle", [27, 7, 39, 10])], v["helm"], gloss=0.4)
        s.stroke((33, 3), (33, 9), light(v["helm"], 0.4))
        s.part([("polygon", [(32, 3), (26, -1), (21, 1), (28, 5)])], v.get("plume", (190, 40, 40)), gloss=0.3)
    if v.get("hood"):
        s.part([("polygon", [(26, 12), (27, 3), (33, 0), (39, 3), (40, 12), (38, 7), (28, 7)])], v["hood"], gloss=0.25)
    if v.get("eye_glow"):
        s.glow((35, 11), 3, v["eye_glow"], 230)
        s.dot([(34, 11), (35, 11)], v["eye_glow"])
    if weapon == "wand":
        wand(s, tip=v.get("magic", (150, 200, 255)))
    flame(s, colour=v.get("flame", (80, 150, 255)))
    return s


def ranger(v):
    tunic = v.get("tunic", (116, 200, 96))
    s = Sprite(v.get("main", tunic))
    hair = v.get("hair", (176, 76, 38))
    skin = v.get("skin", SKIN)
    if v.get("cloak"):
        s.part([("polygon", [(27, 17), (37, 17), (38, 42), (19, 44)])], v["cloak"], gloss=0)
    # Ponytail swinging behind.
    s.part([("polygon", [(28, 6), (23, 9), (20, 18), (21, 26), (25, 19), (28, 12)])], hair, gloss=0.2)
    quiver(s, v.get("quiver", (140, 88, 48)), v.get("fletch", (230, 80, 60)))
    # Back arm (hand by her hip).
    limb(s, [(29, 20), (27, 27), (28, 33)], skin, 3)
    s.part([("rectangle", [26, 28, 29, 31])], v.get("bracer", (126, 82, 48)), gloss=0.2)
    hand(s, (28, 34), skin)
    # Legs in a ready stance: leggings, green shoes.
    legs = v.get("legs", (222, 196, 150))
    s.part([("polygon", [(29, 38), (33, 38), (30, 56), (26, 56)])], legs, gloss=0.2)
    s.part([("polygon", [(34, 38), (38, 38), (40, 56), (36, 56)])], legs, gloss=0.2)
    shoes = v.get("shoes", (64, 150, 66))
    s.part([("polygon", [(25, 53), (30, 53), (31, 61), (23, 61)])], shoes, gloss=0.3)
    s.part([("polygon", [(36, 53), (41, 53), (43, 61), (35, 61)])], shoes, gloss=0.3)
    neck(s, skin)
    # Light tunic, short skirt, belt.
    s.part([("polygon", [(28, 18), (38, 18), (38, 30), (40, 41), (27, 41), (28, 30)])], tunic, gloss=0.3)
    s.part([("polygon", [(27, 18), (30, 18), (29, 23), (26, 23)]), ("polygon", [(36, 18), (39, 18), (40, 23), (37, 23)])],
           tunic, gloss=0.25)
    for x in (30, 33, 36, 39):
        s.stroke((x, 34), (x + (x - 34) // 4, 40), shade(tunic, 0.25))
    s.part([("rectangle", [28, 30, 38, 32])], v.get("belt", (116, 72, 40)), gloss=0.2)
    s.dot([(33, 31)], (230, 200, 100))
    s.stroke((29, 19), (37, 30), v.get("strap", (116, 72, 40)))   # quiver strap
    if v.get("trim"):
        s.stroke((27, 40), (40, 40), v["trim"])
        s.stroke((33, 19), (33, 29), v["trim"])
    if v.get("bombs"):
        for x in (26, 37):
            s.part([("ellipse", [x, 31, x + 4, 35])], (56, 56, 62), gloss=0.35)
            s.dot([(x + 2, 30)], (255, 170, 60))
    # Front arm held out with the bow.
    bow(s, v.get("bow", (150, 96, 52)))
    limb(s, [(37, 20), (42, 25), (46, 27)], skin, 3)
    s.part([("rectangle", [41, 23, 44, 27])], v.get("bracer", (126, 82, 48)), gloss=0.2)
    hand(s, (46, 27), skin)
    head(s, skin, v.get("eyes", (56, 130, 64)), shade(hair, 0.25))
    s.part([("ellipse", [27, 3, 39, 9]), ("polygon", [(27, 6), (30, 6), (30, 15), (27, 15)]),
            ("polygon", [(34, 6), (39, 6), (39, 10), (37, 8)])], hair, gloss=0.2)
    s.stroke((30, 5), (34, 4), light(hair, 0.45))
    if v.get("hood"):
        s.part([("polygon", [(25, 15), (26, 3), (33, 0), (40, 3), (41, 12), (38, 7), (28, 7), (28, 16)])],
               v["hood"], gloss=0.25)
    if v.get("mask"):
        s.part([("rectangle", [31, 12, 40, 16])], v["mask"], gloss=0.15)
    if v.get("lens"):
        s.glow((36, 10), 4, v["lens"])
        s.part([("ellipse", [34, 8, 38, 12])], v["lens"], gloss=0.5)
    if v.get("goggles"):
        s.part([("rectangle", [27, 5, 39, 7])], (104, 68, 36), gloss=0.2)
        for x in (30, 35):
            s.part([("ellipse", [x, 3, x + 4, 7])], v["goggles"], gloss=0.5)
    if v.get("cap"):
        s.part([("ellipse", [26, 1, 40, 8]), ("polygon", [(37, 5), (45, 7), (38, 8)])], v["cap"], gloss=0.3)
        feather(s, (29, 3), (21, -2), v.get("cap_feather", (230, 80, 60)), 2)
    if v.get("scarf"):
        s.part([("rectangle", [30, 16, 37, 19])], v["scarf"], gloss=0.3)
        s.part([("polygon", [(30, 17), (17, 14), (12, 19), (18, 19), (14, 24), (30, 20)])], v["scarf"], gloss=0.3)
    if v.get("circlet"):
        s.stroke((28, 6), (38, 6), v["circlet"])
        s.dot([(34, 5)], v["circlet"])
    return s


def barbarian(v):
    skin = v.get("skin", TAN)
    s = Sprite(v.get("main", skin))
    hair = v.get("hair", (90, 52, 32))
    if v.get("cape"):
        s.part([("polygon", [(23, 18), (41, 18), (44, 56), (17, 58)])], v["cape"], gloss=0)
    # Back arm, heavy and bare.
    limb(s, [(25, 21), (21, 28), (22, 36)], skin, 5)
    if v.get("bracer"):
        s.part([("rectangle", [19, 29, 24, 33])], v["bracer"], gloss=0.3)
    hand(s, (22, 37), skin)
    # Wide stance: pants, wrapped leather shoes.
    pants = v.get("pants", (96, 72, 58))
    s.part([("polygon", [(25, 35), (32, 35), (29, 47), (28, 55), (23, 55), (23, 46)])], pants, gloss=0.2)
    s.part([("polygon", [(33, 35), (41, 35), (42, 46), (43, 55), (37, 55), (35, 46)])], pants, gloss=0.2)
    shoes = v.get("shoes", (156, 108, 68))
    for x0 in (22, 36):
        s.part([("polygon", [(x0, 53), (x0 + 7, 53), (x0 + 9, 61), (x0 - 1, 61)])], shoes, gloss=0.3)
        for y in (55, 57, 59):
            s.stroke((x0, y), (x0 + 7, y + 1), s.line)
    neck(s, skin)
    # Broad bare chest.
    s.part([("polygon", [(23, 18), (43, 18), (45, 24), (41, 34), (26, 34), (22, 24)])], skin, gloss=0.25)
    s.stroke((33, 22), (33, 32), shade(skin, 0.3))
    s.stroke((27, 25), (32, 26), s.line)
    s.stroke((34, 26), (40, 25), s.line)
    for y in (29, 32):
        s.dot([(31, y), (32, y), (34, y), (35, y)], shade(skin, 0.28))
    if v.get("paint"):
        for x in (27, 38):
            s.stroke((x, 20), (x + 1, 25), v["paint"], 2)
    if v.get("necklace"):
        for x in range(28, 39, 2):
            s.part([("ellipse", [x, 19 + (1 if 29 < x < 37 else 0), x + 1, 21 + (1 if 29 < x < 37 else 0)])],
                   v["necklace"], border=False, gloss=0.3)
    # Belt and a cloth flap.
    s.part([("rectangle", [25, 33, 42, 36])], v.get("belt", (100, 60, 34)), gloss=0.2)
    s.part([("rectangle", [31, 32, 35, 37])], v.get("buckle", (224, 188, 80)), gloss=0.4)
    s.part([("polygon", [(30, 36), (36, 36), (35, 44), (31, 44)])], v.get("flap", shade(pants, 0.1)), gloss=0.15)
    # Strap across the chest to the pauldron on the back shoulder.
    strap = v.get("strap", (112, 68, 38))
    s.part([("line", [(25, 20), (41, 33)], 3)], strap, gloss=0.2)
    s.dot([(30, 24), (35, 28)], (214, 182, 92))
    pauldron = v.get("pauldron", (156, 156, 170))
    s.part([("ellipse", [19, 16, 31, 25])], pauldron, gloss=0.45)
    s.stroke((21, 20), (29, 19), s.line)
    if v.get("spikes"):
        for x in (20, 24, 28):
            s.part([("polygon", [(x, 18), (x + 1, 12), (x + 3, 18)])], v["spikes"], gloss=0.3)
    if v.get("mantle"):
        s.part([("ellipse", [20, 15, 33, 24]), ("ellipse", [33, 15, 45, 23])], v["mantle"], gloss=0.15)
    # Weapon first, then the front arm so the hand grips the haft.
    weapon = v.get("weapon", "axe")
    if weapon == "axe":
        great_axe(s)
    elif weapon == "red_axe":
        great_axe(s, blade=(218, 74, 58))
    elif weapon == "totem":
        totem_staff(s)
    elif weapon == "gold_totem":
        totem_staff(s, gold=True)
    elif weapon == "hammer":
        hammer(s, head_colour=(186, 186, 196))
    elif weapon == "war_hammer":
        hammer(s, head_colour=(130, 130, 142))
    limb(s, [(42, 21), (46, 27), (48, 31)], skin, 5)
    if v.get("bracer"):
        s.part([("rectangle", [44, 25, 49, 29])], v["bracer"], gloss=0.3)
    hand(s, (48, 32), skin)
    head(s, skin, v.get("eyes", (70, 52, 40)), shade(hair, 0.3), female=False)
    beard = v.get("beard", hair)
    s.part([("polygon", [(31, 13), (33, 16), (36, 18), (39, 15), (39, 13), (36, 15)])], beard, gloss=0.1)
    # Messy spiked hair.
    s.part([("ellipse", [27, 3, 39, 9]), ("polygon", [(27, 6), (22, 3), (28, 3)]),
            ("polygon", [(30, 4), (30, -1), (33, 3)]), ("polygon", [(34, 3), (38, 0), (37, 5)]),
            ("polygon", [(37, 5), (42, 5), (39, 8)]), ("polygon", [(27, 7), (30, 7), (30, 13), (27, 12)])],
           hair, gloss=0.22)
    if v.get("scar"):
        s.stroke((36, 8), (37, 13), (196, 70, 60))
    if v.get("face_paint"):
        s.stroke((33, 12), (33, 14), v["face_paint"])
        s.stroke((37, 12), (37, 14), v["face_paint"])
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
