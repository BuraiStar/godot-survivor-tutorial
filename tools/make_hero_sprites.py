"""Draws the 64x64 hero sprites: 3 classes + 18 ascendancies.

Run from the project root:  python3 tools/make_hero_sprites.py
Writes assets/characters/heroes/<id>.png and a preview sheet
(tools/hero_sprites_preview.png).

Style: chunky "chibi" heroes (big head, big eyes), each shape shaded with
four tones (light from the top-left; shadows shift towards purple, lights
towards warm yellow) and outlined in a darker shade of its own colour.

  Witch     - pale woman, deep blue eyes, long black hair, white dress,
              sparkling wand in one hand, a blue flame in the other.
  Ranger    - auburn-haired woman in a light green tunic and green shoes,
              bow in one arm, quiver on her back.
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
    return (int(r * (1 - k * 0.85)), int(g * (1 - k)), min(255, int(b * (1 - k * 0.65) + 28 * k)))


def light(c, k):
    """Lighter, shifted towards warm yellow."""
    r, g, b = c[:3]
    return (int(r + (255 - r) * k), int(g + (255 - g) * k * 0.92), int(b + (255 - b) * k * 0.7))


class Sprite:
    def __init__(self):
        self.img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        self.px = self.img.load()

    def part(self, shapes, colour, border=True, depth=3, glossy=0.22):
        """A shaded shape. shapes: ("ellipse"|"rectangle"|"polygon", coords)
        or ("line", points, width)."""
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
                    c = shade(colour, 0.62 if not (inside(x + 1, y) and inside(x, y + 1)) else 0.48)
                elif not inside(x + depth, y + depth) or not inside(x + depth, y):
                    c = shade(colour, 0.26)
                elif glossy and (not inside(x - 2, y - 2) or not inside(x, y - 2)):
                    c = light(colour, glossy)
                self.px[x, y] = c + (255,)

    def dot(self, points, colour, alpha=255):
        for x, y in points:
            if 0 <= x < SIZE and 0 <= y < SIZE:
                self.px[x, y] = colour + (alpha,)

    def line(self, a, b, colour, width=1):
        ImageDraw.Draw(self.img).line([a, b], fill=colour + (255,), width=width)

    def glow(self, centre, radius, colour, strength=170):
        """See-through glow behind/around things (only on empty pixels)."""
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


# ----------------------------------------------------------------- body bits

SKIN = (240, 188, 150)
PALE = (248, 226, 218)
TAN = (214, 150, 104)


def face(s, skin, iris, female=True, lash=(40, 24, 36), eye_glow=None):
    """Big 3/4 eyes, a hint of nose and mouth (and blush for women)."""
    for x in (27, 35):
        s.dot([(x, 17), (x + 1, 17), (x + 2, 17)], lash)            # lash / brow line
        s.dot([(x, 18), (x + 1, 18), (x, 19), (x + 1, 19)], iris)
        s.dot([(x + 2, 18), (x + 2, 19)], light(iris, 0.35))
        s.dot([(x, 18)], (255, 255, 255))                          # shine
        s.dot([(x, 20), (x + 1, 20)], shade(iris, 0.5))
        if female:
            s.dot([(x + 3, 17)], lash)
    s.dot([(33, 21)], shade(skin, 0.25))                           # nose
    s.dot([(32, 23), (33, 23)], shade(skin, 0.45) if female else shade(skin, 0.55))
    if female:
        s.dot([(26, 21), (27, 21), (37, 21), (38, 21)], (240, 140, 140), 150)
    if eye_glow:
        for x in (27, 35):
            s.dot([(x, 18), (x + 1, 18), (x, 19), (x + 1, 19)], eye_glow)


def head(s, skin):
    s.part([("ellipse", [22, 6, 42, 27])], skin, glossy=0.12)


def neck(s, skin):
    s.part([("rectangle", [29, 25, 35, 30])], shade(skin, 0.15), border=False)


def arm(s, start, end, colour, width, hand_colour=None):
    s.part([("line", [start, end], width)], colour, glossy=0.15)
    hx, hy = end
    s.part([("ellipse", [hx - 3, hy - 1, hx + 3, hy + 5])], hand_colour or colour, glossy=0.1)


def hair_long(s, colour, length=46, front=True):
    """Long hair falling down the back (drawn before the body)."""
    s.part([("polygon", [(21, 12), (43, 12), (45, length - 4), (40, length), (24, length), (19, length - 4)])],
           colour, glossy=0)
    for x in (24, 29, 36, 40):
        s.line((x, 30), (x + 1, length - 2), shade(colour, 0.35))


def hair_cap(s, colour, style="bangs"):
    """Top of the hair with bangs over the forehead (drawn after the face)."""
    shapes = [("ellipse", [20, 3, 44, 17]), ("rectangle", [21, 9, 43, 13])]
    if style == "bangs":
        shapes += [("polygon", [(20, 10), (25, 12), (24, 18), (21, 26)]),
                   ("polygon", [(24, 12), (29, 12), (27, 16)]),
                   ("polygon", [(29, 12), (34, 12), (32, 15)]),
                   ("polygon", [(33, 12), (38, 12), (37, 16)]),
                   ("polygon", [(38, 11), (44, 10), (43, 26), (40, 18)])]
    elif style == "spiky":
        shapes += [("polygon", [(21, 12), (17, 7), (24, 8)]), ("polygon", [(25, 6), (24, -1), (30, 4)]),
                   ("polygon", [(31, 4), (35, -2), (37, 4)]), ("polygon", [(38, 6), (45, 1), (43, 9)]),
                   ("polygon", [(42, 10), (48, 9), (43, 16)]),
                   ("polygon", [(22, 12), (27, 12), (24, 16)]), ("polygon", [(30, 12), (35, 12), (33, 15)]),
                   ("polygon", [(37, 12), (42, 12), (41, 16)])]
    s.part(shapes, colour, glossy=0)
    # Shine across the top.
    s.line((25, 7), (31, 5), light(colour, 0.45))
    s.line((31, 5), (36, 6), light(colour, 0.3))


def ponytail(s, colour):
    s.part([("polygon", [(20, 10), (14, 14), (11, 26), (13, 38), (18, 30), (20, 20)])], colour, glossy=0)
    s.line((15, 18), (13, 32), shade(colour, 0.35))
    s.part([("ellipse", [17, 9, 22, 14])], shade(colour, 0.2), glossy=0)  # tie


# ------------------------------------------------------------------- props

def great_axe(s, blade=(196, 204, 216), haft=(112, 74, 44), x=50):
    """A double-bladed great axe held upright in the front hand."""
    s.part([("rectangle", [x - 1, 4, x + 1, 60])], haft, glossy=0.25)
    for y in (24, 40, 52):
        s.line((x - 1, y), (x + 1, y + 1), shade(haft, 0.5))
    # Two crescent blades.
    s.part([("polygon", [(x + 1, 6), (x + 9, 1), (x + 12, 9), (x + 9, 17), (x + 1, 13)])], blade, glossy=0.35)
    s.part([("polygon", [(x - 1, 6), (x - 9, 1), (x - 12, 9), (x - 9, 17), (x - 1, 13)])], blade, glossy=0.35)
    s.line((x + 11, 4), (x + 12, 12), light(blade, 0.6))
    s.line((x - 11, 5), (x - 12, 12), light(blade, 0.6))
    s.part([("rectangle", [x - 2, 5, x + 2, 14])], shade(blade, 0.35), glossy=0.2)
    s.dot([(x, 9)], (230, 190, 80))


def hammer(s, head_colour=(140, 140, 152), haft=(110, 74, 44), x=50, top=8):
    s.part([("rectangle", [x - 1, top, x + 1, 60])], haft)
    s.part([("rectangle", [x - 7, top - 5, x + 7, top + 6])], head_colour, glossy=0.3)
    s.line((x - 7, top), (x + 7, top), (230, 190, 80))


def bow(s, wood=(140, 92, 52), x=47):
    """Bow held upright in the front arm."""
    s.line((x + 1, 16), (x + 1, 56), (236, 232, 220))  # string
    s.part([("line", [(x + 1, 15), (x + 6, 22), (x + 8, 36), (x + 6, 50), (x + 1, 57)], 3)], wood, glossy=0.3)
    s.part([("rectangle", [x + 6, 33, x + 9, 39])], (90, 60, 36), border=True, glossy=0)  # grip


def quiver(s, colour=(130, 84, 46), fletch=(230, 80, 60)):
    s.part([("polygon", [(18, 22), (24, 19), (30, 38), (25, 41)])], colour, glossy=0.2)
    s.line((20, 24), (26, 38), (220, 190, 90))
    for x, y in ((17, 14), (20, 12), (23, 13)):
        s.line((x + 3, y + 8), (x, y), (210, 200, 180))
        s.dot([(x, y), (x - 1, y + 1), (x + 1, y - 1), (x - 1, y)], fletch)


def wand(s, colour=(236, 232, 240), tip=(150, 200, 255), hand=(44, 44)):
    hx, hy = hand
    s.line((hx, hy), (hx + 8, hy - 10), shade(colour, 0.3), 2)
    s.line((hx, hy - 1), (hx + 8, hy - 11), colour)
    s.glow((hx + 9, hy - 12), 7, tip)
    s.dot([(hx + 9, hy - 12), (hx + 8, hy - 12), (hx + 9, hy - 11)], (255, 255, 255))
    for dx, dy in ((14, -18), (4, -16), (15, -8)):
        s.sparkle(hx + dx, hy + dy, tip)


def flame(s, at=(17, 40), colour=(80, 150, 255)):
    x, y = at
    s.glow((x, y - 3), 9, colour, 190)
    s.part([("polygon", [(x - 4, y), (x - 3, y - 6), (x - 1, y - 4), (x, y - 11), (x + 2, y - 5),
                         (x + 4, y - 7), (x + 4, y)])], colour, border=False, glossy=0)
    s.part([("polygon", [(x - 2, y), (x - 1, y - 4), (x + 1, y - 7), (x + 2, y - 2), (x + 2, y)])],
           light(colour, 0.55), border=False, glossy=0)
    s.dot([(x, y - 1), (x + 1, y - 1)], (255, 255, 255))


def staff(s, wood=(110, 76, 44), orb=(150, 200, 255), x=47, top=8):
    s.part([("rectangle", [x - 1, top, x + 1, 60])], wood)
    s.glow((x, top - 3), 8, orb)
    s.part([("ellipse", [x - 4, top - 7, x + 4, top + 1])], orb, glossy=0.4)
    s.dot([(x - 2, top - 5)], (255, 255, 255))


def scythe(s, x=48):
    s.part([("rectangle", [x - 1, 4, x + 1, 60])], (70, 56, 60))
    s.part([("polygon", [(x, 3), (x + 12, 0), (x + 15, 8), (x + 9, 4), (x, 7)])], (210, 210, 222), glossy=0.4)


def feather(s, base, tip, colour, width=2):
    s.part([("line", [base, tip], width)], colour, border=False, glossy=0.25)


# ----------------------------------------------------------------- heroes

def witch(v):
    s = Sprite()
    dress = v.get("dress", (244, 242, 248))
    hair = v.get("hair", (40, 34, 58))
    if v.get("cloak"):
        s.part([("polygon", [(22, 28), (42, 28), (48, 60), (16, 60)])], v["cloak"], glossy=0)
    hair_long(s, hair)
    # back arm raised a little holding the flame
    arm(s, (26, 31), (19, 41), dress, 4, PALE if not v.get("gloves") else v["gloves"])
    neck(s, v.get("skin", PALE))
    # Dress: fitted top, flared skirt, trims.
    s.part([("polygon", [(26, 29), (38, 29), (37, 41), (27, 41)])], dress, glossy=0.25)
    s.part([("polygon", [(27, 39), (37, 39), (45, 59), (19, 59)])], dress, glossy=0.25)
    trim = v.get("trim", (150, 180, 230))
    s.line((27, 40), (37, 40), trim)
    s.line((20, 58), (44, 58), trim)
    s.line((32, 30), (32, 39), shade(dress, 0.2))
    for x in (26, 32, 38):
        s.line((x, 44), (x + (x - 32) // 3, 57), shade(dress, 0.18))
    if v.get("armor"):
        s.part([("polygon", [(25, 29), (39, 29), (38, 40), (26, 40)])], v["armor"], glossy=0.3)
    if v.get("pauldrons"):
        for x in (20, 36):
            s.part([("ellipse", [x, 27, x + 8, 34])], v["pauldrons"], glossy=0.3)
            s.dot([(x + 2, 30), (x + 5, 30), (x + 3, 32), (x + 4, 32)], (50, 36, 40))
    s.part([("ellipse", [30, 36, 34, 40])], v.get("gem", (90, 140, 230)), glossy=0.5)   # brooch
    # Staffs go under the hand (so she grips them); the wand is drawn from it later.
    weapon = v.get("weapon", "wand")
    if weapon == "staff":
        staff(s, v.get("staff_wood", (110, 76, 44)), v.get("magic", (150, 200, 255)), x=45)
    elif weapon == "scythe":
        scythe(s, x=45)
    arm(s, (38, 31), (44, 41), dress, 4, PALE if not v.get("gloves") else v["gloves"])
    head(s, v.get("skin", PALE))
    face(s, v.get("skin", PALE), v.get("eyes", (40, 70, 190)), eye_glow=v.get("eye_glow"))
    hair_cap(s, hair)
    # side locks framing the face
    s.part([("polygon", [(20, 14), (24, 14), (25, 34), (20, 32)])], hair, glossy=0)
    s.part([("polygon", [(40, 14), (44, 14), (44, 32), (39, 34)])], hair, glossy=0)
    hat = v.get("hat")
    if hat:
        s.part([("ellipse", [14, 8, 50, 15])], hat, glossy=0.2)
        s.part([("polygon", [(23, 11), (41, 11), (35, -1), (26, -3), (20, -1), (28, 3)])], hat, glossy=0.2)
        s.part([("rectangle", [23, 8, 41, 11])], v.get("band", (220, 190, 80)), glossy=0.3)
        if v.get("hat_star"):
            s.sparkle(32, 4, v["hat_star"], big=True)
    if v.get("crown"):
        s.part([("rectangle", [23, 4, 41, 7])], v["crown"], glossy=0.3)
        for x in (23, 28, 33, 38):
            s.part([("polygon", [(x, 5), (x + 1, -1), (x + 3, 5)])], v["crown"], glossy=0.3)
        s.dot([(32, 5)], (220, 30, 50))
    if v.get("helm"):
        s.part([("ellipse", [21, 2, 43, 18]), ("rectangle", [21, 10, 43, 14])], v["helm"], glossy=0.35)
        s.line((32, 3), (32, 13), light(v["helm"], 0.4))
        s.part([("polygon", [(31, 3), (24, -2), (18, 1), (26, 6)])], v.get("plume", (190, 40, 40)), glossy=0.3)
    if v.get("hood"):
        s.part([("polygon", [(20, 16), (22, 4), (32, 0), (42, 4), (44, 16), (40, 10), (24, 10)])], v["hood"], glossy=0.2)
    # Hands: wand (front) and flame (back), or the variant's own weapon.
    if weapon == "wand":
        wand(s, tip=v.get("magic", (150, 200, 255)))
    flame(s, colour=v.get("flame", (80, 150, 255)))
    return s


def ranger(v):
    s = Sprite()
    tunic = v.get("tunic", (120, 196, 104))
    hair = v.get("hair", (168, 74, 40))
    skin = v.get("skin", SKIN)
    if v.get("cloak"):
        s.part([("polygon", [(22, 27), (40, 27), (44, 50), (16, 52)])], v["cloak"], glossy=0)
    ponytail(s, hair)
    quiver(s, v.get("quiver", (130, 84, 46)), v.get("fletch", (230, 80, 60)))
    arm(s, (26, 31), (21, 42), skin, 4)
    s.part([("rectangle", [21, 36, 24, 40])], v.get("bracer", (120, 80, 48)), glossy=0.2)  # bracer
    # Legs in light tights, green shoes.
    legs = v.get("legs", (226, 206, 170))
    s.part([("rectangle", [27, 43, 31, 56])], legs)
    s.part([("rectangle", [33, 43, 37, 56])], legs)
    shoes = v.get("shoes", (70, 150, 70))
    s.part([("polygon", [(26, 54), (31, 54), (32, 60), (25, 60)])], shoes, glossy=0.3)
    s.part([("polygon", [(33, 54), (38, 54), (40, 60), (33, 60)])], shoes, glossy=0.3)
    neck(s, skin)
    # Light tunic: short sleeves, a short skirt, belt.
    s.part([("polygon", [(25, 29), (39, 29), (38, 42), (40, 47), (24, 47), (26, 42)])], tunic, glossy=0.25)
    s.part([("polygon", [(24, 29), (28, 29), (27, 34), (23, 34)]), ("polygon", [(36, 29), (40, 29), (41, 34), (37, 34)])],
           tunic, glossy=0.2)
    s.line((26, 45), (38, 45), shade(tunic, 0.3))
    for x in (28, 32, 36):
        s.line((x, 43), (x, 46), shade(tunic, 0.22))
    s.part([("rectangle", [25, 40, 39, 42])], v.get("belt", (110, 70, 40)), glossy=0.2)
    s.dot([(32, 41)], (230, 200, 100))
    s.line((26, 31), (37, 39), v.get("strap", (110, 70, 40)), 2)  # quiver strap
    if v.get("bombs"):
        for x in (24, 38):
            s.part([("ellipse", [x, 41, x + 4, 45])], (54, 54, 60), glossy=0.3)
            s.dot([(x + 2, 40)], (255, 170, 60))
    if v.get("trim"):
        s.line((25, 47), (39, 47), v["trim"])
        s.line((32, 30), (32, 39), v["trim"])
    bow(s, v.get("bow", (140, 92, 52)), x=40)
    arm(s, (38, 31), (47, 37), skin, 4)
    s.part([("rectangle", [42, 33, 45, 36])], v.get("bracer", (120, 80, 48)), glossy=0.2)
    head(s, skin)
    face(s, skin, v.get("eyes", (60, 130, 70)), eye_glow=v.get("eye_glow"))
    hair_cap(s, hair)
    s.part([("polygon", [(40, 13), (43, 13), (43, 26), (40, 24)])], hair, glossy=0)
    if v.get("hood"):
        s.part([("polygon", [(19, 22), (20, 6), (32, 0), (44, 6), (45, 22), (41, 12), (23, 12)])], v["hood"], glossy=0.2)
    if v.get("mask"):
        s.part([("rectangle", [24, 20, 41, 27])], v["mask"], glossy=0.15)
    if v.get("lens"):
        s.glow((36, 18), 6, v["lens"])
        s.part([("ellipse", [33, 15, 39, 21])], v["lens"], glossy=0.5)
        s.dot([(35, 17)], (255, 255, 255))
    if v.get("goggles"):
        s.part([("rectangle", [21, 9, 43, 12])], (100, 66, 34), glossy=0.2)
        for x in (25, 34):
            s.part([("ellipse", [x, 6, x + 6, 13])], v["goggles"], glossy=0.5)
    if v.get("cap"):
        s.part([("ellipse", [19, 2, 45, 13]), ("polygon", [(40, 8), (50, 10), (42, 12)])], v["cap"], glossy=0.25)
        feather(s, (24, 6), (13, -2), v.get("cap_feather", (230, 80, 60)), 3)
    if v.get("scarf"):
        s.part([("rectangle", [26, 26, 39, 30])], v["scarf"], glossy=0.3)
        s.part([("polygon", [(27, 27), (8, 22), (3, 28), (9, 27), (5, 34), (26, 31)])], v["scarf"], glossy=0.3)
    if v.get("circlet"):
        s.line((22, 11), (42, 11), v["circlet"])
        s.dot([(32, 11), (31, 10), (33, 10)], v["circlet"])
    return s


def barbarian(v):
    s = Sprite()
    skin = v.get("skin", TAN)
    hair = v.get("hair", (84, 50, 34))
    if v.get("cape"):
        s.part([("polygon", [(20, 27), (44, 27), (48, 58), (14, 58)])], v["cape"], glossy=0)
    # Back arm (thick, bare).
    arm(s, (23, 31), (18, 43), skin, 6)
    if v.get("bracer"):
        s.part([("rectangle", [16, 37, 21, 41])], v["bracer"], glossy=0.25)
    # Pants and wrapped leather shoes.
    pants = v.get("pants", (92, 70, 56))
    s.part([("polygon", [(24, 43), (31, 43), (31, 55), (23, 55)])], pants, glossy=0.15)
    s.part([("polygon", [(33, 43), (40, 43), (41, 55), (33, 55)])], pants, glossy=0.15)
    shoes = v.get("shoes", (150, 104, 66))
    for x0 in (22, 33):
        s.part([("polygon", [(x0, 53), (x0 + 9, 53), (x0 + 10, 60), (x0 - 1, 60)])], shoes, glossy=0.25)
        for y in (54, 56, 58):
            s.line((x0, y), (x0 + 9, y + 1), shade(shoes, 0.35))
    neck(s, skin)
    # Bare, broad chest with muscle shading.
    s.part([("polygon", [(21, 28), (43, 28), (40, 44), (24, 44)])], skin, glossy=0.2)
    s.line((32, 31), (32, 42), shade(skin, 0.28))
    s.line((25, 34), (30, 35), shade(skin, 0.3))
    s.line((34, 35), (39, 34), shade(skin, 0.3))
    for y in (38, 41):
        s.dot([(29, y), (30, y), (34, y), (35, y)], shade(skin, 0.22))
    if v.get("paint"):
        for x in (26, 37):
            s.line((x, 30), (x + 1, 36), v["paint"], 2)
    if v.get("necklace"):
        for x in range(26, 39, 3):
            s.part([("ellipse", [x, 29 + (2 if 28 < x < 37 else 0), x + 2, 32 + (2 if 28 < x < 37 else 0)])],
                   v["necklace"], border=False, glossy=0.3)
    # Belt.
    s.part([("rectangle", [23, 42, 41, 45])], v.get("belt", (96, 58, 34)), glossy=0.2)
    s.part([("rectangle", [30, 41, 34, 46])], v.get("buckle", (220, 186, 80)), glossy=0.4)
    # Strap across the chest to the pauldron on the back shoulder.
    strap = v.get("strap", (110, 66, 38))
    s.part([("line", [(23, 30), (39, 43)], 3)], strap, glossy=0.15)
    s.dot([(28, 34), (33, 38)], (210, 180, 90))
    pauldron = v.get("pauldron", (150, 150, 162))
    s.part([("ellipse", [16, 25, 29, 34])], pauldron, glossy=0.4)
    s.line((18, 29), (27, 28), shade(pauldron, 0.35))
    if v.get("spikes"):
        for x in (18, 22, 26):
            s.part([("polygon", [(x, 27), (x + 1, 21), (x + 3, 27)])], v["spikes"], glossy=0.3)
    if v.get("mantle"):
        s.part([("ellipse", [17, 24, 31, 33]), ("ellipse", [33, 24, 46, 32])], v["mantle"], glossy=0.1)
    # Weapon first, then the front arm, so the hand grips the haft.
    weapon = v.get("weapon", "axe")
    if weapon == "axe":
        great_axe(s)
    elif weapon == "red_axe":
        great_axe(s, blade=(214, 70, 56))
    elif weapon == "totem":
        totem_staff(s)
    elif weapon == "gold_totem":
        totem_staff(s, gold=True)
    elif weapon == "hammer":
        hammer(s, head_colour=(176, 176, 186))
    elif weapon == "war_hammer":
        hammer(s, head_colour=(128, 128, 140), top=10)
    arm(s, (41, 31), (50, 39), skin, 6)
    if v.get("bracer"):
        s.part([("rectangle", [45, 33, 50, 37])], v["bracer"], glossy=0.25)
    head(s, skin)
    face(s, skin, v.get("eyes", (70, 50, 40)), female=False, eye_glow=v.get("eye_glow"))
    # Brows and stubble/beard.
    s.line((27, 16), (29, 15), shade(hair, 0.2))
    s.line((35, 15), (37, 16), shade(hair, 0.2))
    beard = v.get("beard", hair)
    s.part([("polygon", [(24, 21), (26, 25), (31, 28), (34, 28), (39, 25), (41, 21), (38, 24), (26, 24)])],
           beard, glossy=0.1)
    s.dot([(32, 24), (33, 24)], shade(skin, 0.5))
    hair_cap(s, hair, "spiky")
    if v.get("scar"):
        s.line((37, 14), (39, 21), (190, 70, 60))
    if v.get("face_paint"):
        s.line((26, 19), (26, 22), v["face_paint"])
        s.line((38, 19), (38, 22), v["face_paint"])
    return s


# --------------------------------------------------------------- variants

def headband(s, colour, y=10):
    s.part([("rectangle", [21, y, 43, y + 2])], colour, glossy=0.2)


def horns(s, colour, big=False):
    if big:
        s.part([("polygon", [(23, 9), (12, 6), (8, -2), (16, 4), (25, 5)])], colour, glossy=0.35)
        s.part([("polygon", [(41, 9), (52, 6), (56, -2), (48, 4), (39, 5)])], colour, glossy=0.35)
    else:
        s.part([("polygon", [(23, 9), (15, 6), (14, 0), (19, 5), (25, 5)])], colour, glossy=0.35)
        s.part([("polygon", [(41, 9), (49, 6), (50, 0), (45, 5), (39, 5)])], colour, glossy=0.35)


def helmet(s, colour, rim):
    s.part([("ellipse", [20, 1, 44, 18]), ("rectangle", [20, 9, 44, 14])], colour, glossy=0.35)
    s.part([("rectangle", [20, 12, 44, 15])], rim, glossy=0.3)
    s.line((32, 2), (32, 12), light(colour, 0.45))


def totem_staff(s, gold=False):
    wood = (200, 160, 64) if gold else (136, 92, 52)
    s.part([("rectangle", [49, 12, 51, 60])], wood, glossy=0.25)
    s.part([("rectangle", [45, 2, 55, 16])], shade(wood, 0.1) if not gold else (226, 186, 74), glossy=0.3)
    s.dot([(47, 7), (48, 7), (52, 7), (53, 7)], (255, 220, 90))
    s.line((47, 12), (53, 12), (60, 30, 20))
    feather(s, (46, 3), (41, -2), (220, 70, 50))
    feather(s, (54, 3), (59, -2), (60, 180, 170))


VARIANTS = {
    # ------------------------------------------------------------- Barbarian
    "barbarian": (barbarian, {}),
    "totem_maker": (barbarian, {"hair": (44, 32, 28), "paint": (60, 190, 180), "face_paint": (60, 190, 180),
                                "necklace": (240, 234, 214), "pauldron": (130, 96, 60), "weapon": "totem",
                                "extra": "totem_maker"}),
    "totem_emperor": (barbarian, {"hair": (44, 32, 28), "paint": (60, 190, 180), "face_paint": (60, 190, 180),
                                  "cape": (180, 46, 46), "pauldron": (226, 186, 74), "belt": (200, 160, 60),
                                  "bracer": (226, 186, 74), "pants": (150, 48, 48), "weapon": "gold_totem",
                                  "extra": "totem_emperor"}),
    "divinity_sculptor": (barbarian, {"hair": (226, 222, 214), "beard": (236, 232, 224), "pants": (232, 228, 218),
                                      "pauldron": (236, 232, 222), "strap": (220, 190, 90), "belt": (220, 190, 90),
                                      "shoes": (200, 170, 90), "weapon": "hammer", "extra": "divinity_sculptor"}),
    "feralist": (barbarian, {"hair": (96, 64, 44), "mantle": (136, 130, 124), "extra": "feralist"}),
    "berserker": (barbarian, {"hair": (150, 40, 26), "beard": (150, 40, 26), "eye_glow": (255, 60, 50),
                              "paint": (210, 36, 36), "face_paint": (210, 36, 36), "scar": True,
                              "pauldron": (96, 96, 108), "spikes": (230, 224, 210), "weapon": "red_axe", "extra": "berserker"}),
    "war_chieftain": (barbarian, {"hair": (70, 44, 28), "cape": (100, 74, 52), "necklace": (240, 234, 214),
                                  "pauldron": (130, 130, 142), "bracer": (220, 180, 64), "belt": (200, 160, 60),
                                  "weapon": "war_hammer", "extra": "war_chieftain"}),
    # ---------------------------------------------------------------- Ranger
    "ranger": (ranger, {}),
    "bowmaster": (ranger, {"tunic": (70, 120, 180), "cap": (50, 90, 150), "bow": (210, 170, 70),
                           "trim": (236, 206, 100), "shoes": (60, 90, 140)}),
    "sniper": (ranger, {"tunic": (66, 70, 80), "hood": (40, 42, 50), "mask": (36, 36, 42), "lens": (255, 60, 60),
                        "legs": (60, 60, 68), "shoes": (40, 40, 46), "bow": (80, 80, 92), "fletch": (40, 40, 46),
                        "cloak": (44, 46, 54)}),
    "artillerist": (ranger, {"tunic": (168, 128, 76), "goggles": (140, 216, 255), "bombs": True,
                             "trim": (226, 186, 80), "shoes": (110, 80, 50), "bow": (160, 116, 64)}),
    "wind_dancer": (ranger, {"hair": (236, 240, 240), "tunic": (150, 226, 214), "scarf": (110, 226, 214),
                             "shoes": (90, 180, 170), "legs": (236, 240, 236), "circlet": (230, 240, 255)}),
    "torrent_raider": (ranger, {"hair": (60, 110, 200), "tunic": (70, 160, 220), "trim": (190, 236, 255),
                                "shoes": (40, 100, 170), "bow": (70, 170, 230), "fletch": (160, 226, 255),
                                "quiver": (40, 100, 170), "cloak": (40, 110, 190)}),
    "typhoon_lord": (ranger, {"hair": (200, 206, 226), "tunic": (96, 104, 146), "trim": (250, 230, 90),
                              "scarf": (176, 186, 216), "shoes": (70, 76, 106), "bow": (240, 220, 90),
                              "fletch": (250, 230, 90), "circlet": (250, 230, 90)}),
    # ----------------------------------------------------------------- Witch
    "witch": (witch, {}),
    "ethereal_summoner": (witch, {"dress": (170, 226, 220), "trim": (90, 220, 210), "hair": (226, 236, 236),
                                  "magic": (120, 255, 240), "flame": (100, 240, 220), "eye_glow": (120, 255, 240),
                                  "gem": (90, 230, 210), "hood": (60, 120, 130)}),
    "queen_of_death": (witch, {"dress": (48, 36, 48), "trim": (200, 36, 50), "hair": (30, 26, 34),
                               "crown": (240, 234, 214), "weapon": "scythe", "flame": (220, 40, 60),
                               "eyes": (220, 40, 50), "gem": (200, 36, 50)}),
    "undying_commander": (witch, {"dress": (84, 90, 104), "armor": (130, 136, 150), "helm": (130, 136, 150),
                                  "pauldrons": (236, 230, 214), "trim": (120, 210, 150), "weapon": "staff",
                                  "magic": (120, 255, 160), "flame": (110, 230, 140), "eye_glow": (120, 255, 160),
                                  "gem": (100, 220, 140)}),
    "grand_magi": (witch, {"dress": (70, 110, 210), "trim": (240, 206, 80), "hat": (50, 80, 176),
                           "band": (240, 206, 80), "hat_star": (255, 232, 130), "weapon": "staff",
                           "magic": (140, 190, 255), "gem": (240, 206, 80)}),
    "ultimate_wizard": (witch, {"dress": (250, 248, 240), "trim": (236, 186, 60), "hat": (246, 242, 232),
                                "band": (236, 186, 60), "hat_star": (255, 220, 100), "weapon": "staff",
                                "staff_wood": (226, 186, 74), "magic": (255, 236, 140), "flame": (255, 210, 90),
                                "hair": (246, 246, 250), "gem": (236, 186, 60)}),
    "invoker": (witch, {"dress": (226, 150, 64), "trim": (250, 220, 130), "hair": (110, 60, 36), "hood": (190, 116, 46),
                        "magic": (255, 160, 70), "flame": (255, 140, 50), "gem": (250, 220, 130)}),
}


def finish(variant_id, s, options):
    extra = options.get("extra", "")
    if extra == "totem_maker":
        headband(s, (190, 64, 44), 9)
        feather(s, (24, 9), (19, -1), (244, 230, 210), 3)
        feather(s, (28, 8), (27, -2), (60, 190, 180), 3)
    elif extra == "totem_emperor":
        s.part([("rectangle", [21, 5, 43, 10])], (230, 192, 74), glossy=0.4)
        for bx, tx, c in [(22, 13, (214, 64, 54)), (27, 22, (60, 190, 180)), (32, 32, (252, 232, 130)),
                          (37, 42, (60, 190, 180)), (42, 51, (214, 64, 54))]:
            feather(s, (bx, 5), (tx, -3), c, 3)
        s.dot([(32, 7), (31, 7), (33, 7)], (80, 210, 130))
    elif extra == "divinity_sculptor":
        for x in range(22, 43, 3):
            s.part([("ellipse", [x, 6, x + 3, 9])], (120, 180, 80), border=False, glossy=0.3)
        s.part([("polygon", [(4, 46), (13, 44), (15, 60), (5, 60)])], (210, 206, 200), glossy=0.3)
    elif extra == "feralist":
        # Wolf pelt over the head: ears, snout, eyes.
        s.part([("ellipse", [19, 0, 45, 14]), ("polygon", [(40, 5), (52, 9), (43, 13)])], (140, 134, 128), glossy=0.2)
        s.part([("polygon", [(22, 4), (22, -3), (28, 2)]), ("polygon", [(34, 2), (38, -3), (39, 4)])], (116, 110, 104))
        s.dot([(51, 9), (50, 9)], (30, 30, 34))
        s.dot([(41, 6)], (250, 210, 60))
        for x in (45, 47, 49):
            s.line((x, 45), (x + 2, 49), (244, 240, 226))
    elif extra == "berserker":
        helmet(s, (110, 110, 122), (72, 72, 84))
        horns(s, (236, 228, 204))
    elif extra == "war_chieftain":
        helmet(s, (130, 130, 142), (226, 186, 70))
        horns(s, (236, 228, 204), big=True)
        s.dot([(32, 8), (31, 9), (33, 9), (32, 10)], (226, 186, 70))
    # Invoker: Quas, Wex and Exort orbs float around the head.
    if variant_id == "invoker":
        for (x, y), c in zip([(11, 12), (32, -1), (53, 12)], [(110, 200, 255), (210, 110, 255), (255, 150, 50)]):
            s.glow((x, y + 3), 7, c)
            s.part([("ellipse", [x - 3, y, x + 3, y + 6])], c, glossy=0.5)
    if variant_id == "ethereal_summoner":
        for x, y in [(7, 26), (9, 50), (57, 46)]:
            s.glow((x, y), 6, (120, 255, 240))
    if variant_id == "ultimate_wizard":
        for x, y in [(8, 14), (56, 30), (10, 52), (55, 54)]:
            s.sparkle(x, y, (255, 220, 100), big=True)
    if variant_id == "typhoon_lord":
        for (a, b) in [((7, 4), (11, 11)), ((11, 11), (7, 12)), ((7, 12), (12, 20))]:
            s.line(a, b, (250, 232, 100))
    if variant_id == "wind_dancer":
        for y in (36, 42, 48):
            s.line((2, y), (11, y - 2), (210, 248, 244))
    if variant_id == "torrent_raider":
        for x, y in [(6, 36), (11, 48), (4, 52)]:
            s.part([("ellipse", [x, y, x + 3, y + 4])], (130, 206, 255), glossy=0.6)
    return s


def main():
    os.makedirs(OUT, exist_ok=True)
    ids = list(VARIANTS)
    columns = 7
    scale = 3
    cell = SIZE * scale + 8
    rows = math.ceil(len(ids) / columns)
    sheet = Image.new("RGBA", (columns * cell, rows * cell), (120, 124, 120, 255))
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
