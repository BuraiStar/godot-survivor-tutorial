"""Draws the 64x64 hero sprites: 3 classes + 18 ascendancies.

Run from the project root:  python3 tools/make_hero_sprites.py
Writes assets/characters/heroes/<id>.png and a preview sheet
(tools/hero_sprites_preview.png).

Every hero is built from shapes (body parts, clothes, hats, weapons...).
Each shape is shaded automatically: light comes from the top-left, so the
bottom-right edge of a shape gets darker and the top-left edge lighter.
At the end a dark outline is drawn around the whole figure. Heroes face
right; the game flips them when they walk left.
"""
import math
import os
import random

from PIL import Image, ImageDraw

OUT = "assets/characters/heroes"
SIZE = 64


def darker(c, amount=0.3):
    return tuple(max(0, int(v * (1 - amount))) for v in c[:3])


def lighter(c, amount=0.2):
    return tuple(min(255, int(v + (255 - v) * amount)) for v in c[:3])


class Sprite:
    def __init__(self):
        self.img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        self.px = self.img.load()

    # A solid shape with automatic shading. shapes: list of
    # ("ellipse"|"rectangle"|"polygon"|"line", coords[, width]).
    def part(self, shapes, colour, shade=0.32, light=0.18, rim=2):
        mask = Image.new("L", (SIZE, SIZE), 0)
        draw = ImageDraw.Draw(mask)
        for shape in shapes:
            kind, coords = shape[0], shape[1]
            if kind == "line":
                draw.line(coords, fill=255, width=shape[2] if len(shape) > 2 else 1)
            else:
                getattr(draw, kind)(coords, fill=255)
        m = mask.load()

        def inside(x, y):
            return 0 <= x < SIZE and 0 <= y < SIZE and m[x, y] > 0

        for y in range(SIZE):
            for x in range(SIZE):
                if not m[x, y]:
                    continue
                c = colour
                if not inside(x + rim, y + rim) or not inside(x + 1, y + rim + 1):
                    c = darker(colour, shade)
                elif not inside(x - rim + 1, y - rim) or not inside(x - 1, y - 1):
                    c = lighter(colour, light)
                self.px[x, y] = c + (255,)

    # Flat details (no shading).
    def dot(self, points, colour):
        for x, y in points:
            if 0 <= x < SIZE and 0 <= y < SIZE:
                self.px[x, y] = colour + (255,)

    def line(self, a, b, colour, width=1):
        ImageDraw.Draw(self.img).line([a, b], fill=colour + (255,), width=width)

    def rect(self, box, colour):
        ImageDraw.Draw(self.img).rectangle(box, fill=colour + (255,))

    def glow(self, centre, radius, colour):
        """A soft see-through glow (drawn under the outline)."""
        cx, cy = centre
        for y in range(SIZE):
            for x in range(SIZE):
                d = math.hypot(x - cx, y - cy)
                if d <= radius:
                    a = int(150 * (1 - d / radius) ** 1.5)
                    r, g, b, old = self.px[x, y]
                    if old == 0:
                        self.px[x, y] = colour + (a,)

    def outline(self, colour):
        solid = [[self.px[x, y][3] >= 200 for x in range(SIZE)] for y in range(SIZE)]
        for y in range(SIZE):
            for x in range(SIZE):
                if solid[y][x]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < SIZE and 0 <= ny < SIZE and solid[ny][nx]:
                        self.px[x, y] = colour + (255,)
                        break


# ---------------------------------------------------------------- body parts

def legs(s, pants, boots, wide=False):
    gap = 1 if not wide else 0
    s.part([("rectangle", [24, 44, 30 - gap, 56])], pants)
    s.part([("rectangle", [33 + gap, 44, 39, 56])], pants)
    s.part([("rectangle", [22, 54, 30, 60]), ("rectangle", [22, 58, 32, 60])], boots)
    s.part([("rectangle", [33, 54, 41, 60]), ("rectangle", [33, 58, 43, 60])], boots)


def arm(s, front, skin, sleeve=None, bulk=0):
    """front: the arm on our side (right of the body)."""
    if front:
        x0, x1, colour = 41, 47 + bulk, skin
    else:
        x0, x1, colour = 16 - bulk, 22, darker(skin, 0.15)
    if sleeve:
        s.part([("rectangle", [x0, 26, x1, 37])], sleeve if front else darker(sleeve, 0.15))
        s.part([("rectangle", [x0 + 1, 37, x1 - 1, 44])], colour)
    else:
        s.part([("rectangle", [x0, 26, x1, 44])], colour)
    s.part([("ellipse", [x0, 42, x1, 48])], colour)  # hand


def head(s, skin, hair, eye=(30, 24, 30), hair_style="short", beard=None):
    if hair_style == "long":
        s.part([("rectangle", [21, 12, 33, 32])], darker(hair, 0.1))
    s.part([("ellipse", [23, 8, 42, 27])], skin)
    # ear
    s.part([("ellipse", [26, 15, 30, 21])], darker(skin, 0.12), rim=1)
    if hair_style in ("short", "long", "wild"):
        top = [("ellipse", [22, 6, 42, 17]), ("rectangle", [22, 11, 28, 20])]
        if hair_style == "wild":
            top += [("polygon", [(22, 8), (18, 4), (26, 7)]), ("polygon", [(30, 6), (30, 1), (34, 6)]),
                    ("polygon", [(36, 7), (41, 2), (40, 9)]), ("rectangle", [20, 12, 26, 25])]
        s.part(top, hair)
    face(s, skin, eye, beard)


def face(s, skin, eye, beard=None):
    # Eyes look right (3/4 view): a near eye and a far eye.
    s.dot([(35, 16), (35, 17), (39, 16), (39, 17)], eye)
    s.dot([(36, 16), (40, 16)], (250, 250, 250))
    s.line((34, 14), (37, 14), darker(skin, 0.45))
    s.line((39, 14), (41, 14), darker(skin, 0.45))
    s.dot([(41, 19), (41, 20)], darker(skin, 0.3))  # nose
    s.line((37, 23), (40, 23), darker(skin, 0.5))  # mouth
    if beard:
        s.part([("polygon", [(30, 21), (42, 21), (40, 29), (33, 30)])], beard, rim=1)
        s.line((37, 23), (40, 23), darker(beard, 0.5))


def torso(s, colour, shape="tunic", trim=None):
    if shape == "chest":  # bare, broad chest
        s.part([("polygon", [(19, 26), (44, 26), (42, 46), (22, 46)])], colour)
        s.line((31, 30), (31, 38), darker(colour, 0.3))
        s.line((26, 33), (30, 33), darker(colour, 0.25))
        s.line((33, 33), (38, 33), darker(colour, 0.25))
        s.line((27, 40), (36, 40), darker(colour, 0.18))
    elif shape == "robe":
        s.part([("polygon", [(23, 25), (40, 25), (47, 59), (17, 59)])], colour)
    else:
        s.part([("polygon", [(21, 26), (42, 26), (41, 47), (22, 47)])], colour)
    if trim:
        if shape == "robe":
            s.line((31, 27), (31, 58), trim, 2)
            s.line((18, 58), (46, 58), trim, 1)
        else:
            s.line((31, 27), (31, 46), trim, 1)


def belt(s, colour, buckle=(220, 190, 80), y=44):
    s.part([("rectangle", [21, y, 42, y + 3])], colour, rim=1)
    s.part([("rectangle", [29, y - 1, 34, y + 4])], buckle, rim=1)


def kilt(s, colour):
    s.part([("polygon", [(21, 46), (42, 46), (44, 53), (19, 53)])], colour)
    for x in (24, 29, 34, 39):
        s.line((x, 47), (x - 1, 53), darker(colour, 0.35))


def cape(s, colour, length=56, wide=6):
    s.part([("polygon", [(21, 24), (34, 24), (16 - wide // 2, length), (6 + wide, length - 2)])], colour)


def fur_mantle(s, colour):
    s.part([("ellipse", [16, 21, 31, 31]), ("ellipse", [27, 21, 47, 31])], colour, rim=1)
    rnd = random.Random(7)
    for _ in range(18):
        x, y = rnd.randint(17, 45), rnd.randint(23, 30)
        if s.px[x, y][3]:
            s.dot([(x, y)], darker(colour, 0.25))


# ------------------------------------------------------------------ props

def axe(s, handle=(110, 74, 40), blade=(190, 196, 206), x=48, top=20):
    s.part([("rectangle", [x, top, x + 2, 52])], handle, rim=1)
    s.part([("polygon", [(x + 2, top + 1), (x + 12, top - 4), (x + 13, top + 12), (x + 2, top + 8)])], blade)
    s.line((x + 11, top - 2), (x + 12, top + 10), lighter(blade, 0.5))


def hammer(s, handle=(100, 70, 40), head_colour=(130, 130, 140), x=48, top=14):
    s.part([("rectangle", [x, top, x + 2, 54])], handle, rim=1)
    s.part([("rectangle", [x - 5, top - 4, x + 8, top + 6])], head_colour)
    s.rect((x - 5, top, x + 8, top + 1), (230, 190, 70))


def staff(s, wood=(110, 76, 44), orb=None, x=49, top=10, length=60):
    s.part([("rectangle", [x, top, x + 2, length])], wood, rim=1)
    if orb:
        s.glow((x + 1, top - 3), 9, orb)
        s.part([("ellipse", [x - 3, top - 7, x + 5, top + 1])], orb, rim=1)
        s.dot([(x - 1, top - 5)], (255, 255, 255))


def bow(s, wood=(130, 90, 50), string=(230, 230, 220), x=47):
    s.line((x + 6, 18), (x + 6, 56), string)
    s.part([("line", [(x + 6, 17), (x + 11, 24), (x + 12, 37), (x + 11, 50), (x + 6, 57)], 3)], wood, rim=1)


def quiver(s, colour=(120, 80, 44), feather=(220, 60, 50)):
    s.part([("polygon", [(14, 24), (19, 22), (25, 42), (20, 44)])], colour)
    for i, (x, y) in enumerate([(14, 20), (16, 19), (18, 18)]):
        s.line((x + 2, y + 4), (x, y), (200, 190, 170))
        s.dot([(x, y), (x - 1, y - 1), (x + 1, y - 1)], feather)


def feather(s, base, tip, colour, width=2):
    s.part([("line", [base, tip], width)], colour, rim=1)


def horns(s, colour, big=False):
    if big:
        s.part([("polygon", [(23, 9), (13, 6), (10, -1), (16, 5), (25, 6)])], colour, rim=1)
        s.part([("polygon", [(40, 9), (50, 6), (54, -1), (48, 5), (38, 6)])], colour, rim=1)
    else:
        s.part([("polygon", [(23, 9), (16, 7), (15, 1), (19, 6), (25, 6)])], colour, rim=1)
        s.part([("polygon", [(40, 9), (47, 7), (49, 1), (45, 6), (38, 6)])], colour, rim=1)


def helmet(s, colour, rim_colour=None):
    s.part([("ellipse", [21, 4, 43, 20]), ("rectangle", [21, 12, 43, 15])], colour)
    if rim_colour:
        s.rect((21, 14, 43, 15), rim_colour)
    s.line((32, 5), (32, 14), lighter(colour, 0.3))


def witch_hat(s, colour, band, tip=(14, -4), brim=(13, 8, 51, 14)):
    s.part([("ellipse", list(brim))], colour)
    s.part([("polygon", [(22, 10), (42, 10), (34, 0), tip])], colour)
    s.part([("rectangle", [22, 7, 42, 10])], band, rim=1)


def hood(s, colour):
    s.part([("ellipse", [20, 4, 44, 26]), ("polygon", [(20, 14), (24, 32), (40, 32), (44, 14)])], colour)
    # face opening
    s.part([("ellipse", [27, 9, 43, 27])], (0, 0, 0), shade=0, light=0, rim=1)


def sparkles(s, points, colour):
    for x, y in points:
        s.dot([(x, y), (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)], colour)
        s.dot([(x, y)], (255, 255, 255))


# ------------------------------------------------------------------ heroes

SKIN = (232, 176, 128)
PALE = (238, 214, 200)


def barbarian(v):
    s = Sprite()
    if v.get("cape"):
        cape(s, v["cape"], wide=10)
    arm(s, False, v.get("skin", SKIN), bulk=1)
    legs(s, v.get("pants", (110, 72, 44)), v.get("boots", (90, 64, 44)), wide=True)
    kilt(s, v.get("kilt", (124, 82, 48)))
    if v.get("toga"):
        torso(s, v["toga"], "tunic")
        s.line((22, 27), (40, 45), darker(v["toga"], 0.25), 2)
    else:
        torso(s, v.get("skin", SKIN), "chest")
    belt(s, v.get("belt", (80, 50, 30)), v.get("buckle", (220, 190, 80)))
    if v.get("paint"):
        for x in (25, 36):
            s.line((x, 29), (x + 2, 36), v["paint"], 2)
        s.line((42, 30), (47, 30), v["paint"], 1)
    if v.get("mantle"):
        fur_mantle(s, v["mantle"])
    if v.get("necklace"):
        for i, x in enumerate(range(26, 39, 3)):
            s.dot([(x, 29 + (1 if 28 < x < 37 else 0)), (x, 30 + (1 if 28 < x < 37 else 0))], v["necklace"])
    arm(s, True, v.get("skin", SKIN), bulk=1)
    if v.get("bands"):
        s.rect((41, 30, 48, 32), v["bands"])
    head(s, v.get("skin", SKIN), v.get("hair", (150, 60, 30)), v.get("eye", (40, 30, 30)),
         "wild", v.get("beard", (150, 60, 30)))
    if v.get("scar"):
        s.line((36, 12), (39, 20), (170, 60, 50))
    if v.get("face_paint"):
        s.line((34, 18), (35, 22), v["face_paint"])
        s.line((38, 18), (39, 22), v["face_paint"])
    return s


def ranger(v):
    s = Sprite()
    cloak = v.get("cloak", (58, 116, 62))
    if v.get("long_cloak", True):
        s.part([("polygon", [(20, 24), (34, 24), (30, 56), (12, 54)])], darker(cloak, 0.1))
    if v.get("quiver", True):
        quiver(s, v.get("quiver_colour", (120, 80, 44)), v.get("fletch", (220, 60, 50)))
    arm(s, False, v.get("skin", SKIN), sleeve=v.get("tunic", (120, 88, 56)))
    legs(s, v.get("pants", (80, 96, 62)), v.get("boots", (80, 56, 36)))
    torso(s, v.get("tunic", (120, 88, 56)), "tunic", trim=v.get("trim"))
    belt(s, v.get("belt", (80, 56, 34)), v.get("buckle", (200, 170, 90)))
    if v.get("bombs"):
        for x in (23, 37):
            s.part([("ellipse", [x, 45, x + 4, 49])], (50, 50, 56), rim=1)
            s.dot([(x + 2, 44)], (255, 160, 60))
    arm(s, True, v.get("skin", SKIN), sleeve=v.get("tunic", (120, 88, 56)))
    bow(s, v.get("bow", (130, 90, 50)))
    if v.get("hood", True):
        s.part([("ellipse", [21, 5, 43, 27])], cloak)
        s.part([("polygon", [(21, 14), (18, 30), (30, 30)])], cloak)
        s.part([("ellipse", [28, 10, 43, 27])], v.get("skin", SKIN))
        face(s, v.get("skin", SKIN), v.get("eye", (40, 70, 40)))
    else:
        head(s, v.get("skin", SKIN), v.get("hair", (110, 70, 40)), v.get("eye", (40, 70, 40)), "short")
    if v.get("mask"):
        s.part([("rectangle", [29, 19, 43, 26])], v["mask"], rim=1)
    if v.get("lens"):
        s.glow((40, 16), 5, v["lens"])
        s.part([("ellipse", [37, 13, 42, 19])], v["lens"], rim=1)
    if v.get("goggles"):
        s.part([("rectangle", [27, 12, 43, 15])], (90, 60, 30), rim=1)
        for x in (33, 38):
            s.part([("ellipse", [x, 10, x + 5, 16])], v["goggles"], rim=1)
            s.dot([(x + 1, 11)], (255, 255, 255))
    if v.get("cap"):
        s.part([("ellipse", [21, 5, 43, 15]), ("polygon", [(21, 11), (16, 14), (26, 13)])], v["cap"])
        feather(s, (25, 8), (15, -1), v.get("cap_feather", (220, 60, 50)))
    if v.get("scarf"):
        s.part([("rectangle", [25, 24, 41, 28])], v["scarf"], rim=1)
        s.part([("polygon", [(25, 25), (6, 20), (2, 26), (8, 25), (4, 32), (24, 29)])], v["scarf"])
    return s


def witch(v):
    s = Sprite()
    robe = v.get("robe", (110, 64, 160))
    if v.get("hair"):
        s.part([("rectangle", [21, 14, 32, 36])], v["hair"])
    arm(s, False, v.get("skin", PALE), sleeve=robe)
    torso(s, robe, "robe", trim=v.get("trim", (200, 170, 60)))
    belt(s, v.get("belt", (60, 36, 80)), v.get("buckle", (220, 190, 80)), y=38)
    if v.get("armor"):
        s.part([("polygon", [(21, 25), (42, 25), (41, 40), (22, 40)])], v["armor"])
        s.line((31, 26), (31, 39), lighter(v["armor"], 0.3))
    if v.get("pauldrons"):
        s.part([("ellipse", [15, 22, 25, 30]), ("ellipse", [38, 22, 48, 30])], v["pauldrons"], rim=1)
        for x in (18, 41):
            s.dot([(x + 1, 25), (x + 4, 25), (x + 2, 27), (x + 3, 27)], (40, 30, 30))
    arm(s, True, v.get("skin", PALE), sleeve=robe)
    if v.get("scythe"):
        staff(s, (60, 50, 50), None, top=4)
        s.part([("polygon", [(50, 4), (60, 2), (63, 8), (56, 6), (50, 8)])], (200, 200, 210))
    else:
        staff(s, v.get("staff", (110, 76, 44)), v.get("orb", (120, 200, 255)))
    bare = v.get("crown") is not None and v.get("hair") is not None
    head(s, v.get("skin", PALE), v.get("hair") or (60, 30, 70), v.get("eye", (90, 40, 120)), "long" if bare else "none")
    if v.get("crown"):
        s.part([("rectangle", [23, 6, 41, 9])], v["crown"], rim=1)
        for x in (24, 29, 34, 39):
            s.part([("polygon", [(x, 7), (x + 1, 1), (x + 2, 7)])], v["crown"], rim=1)
        s.dot([(32, 7)], (200, 30, 40))
    elif v.get("helm"):
        helmet(s, v["helm"], (60, 60, 70))
        s.part([("polygon", [(30, 4), (24, -1), (18, 2), (27, 6)])], v.get("plume", (170, 40, 40)), rim=1)
    else:
        hat = v.get("hat", (88, 50, 130))
        witch_hat(s, hat, v.get("band", (200, 170, 60)))
        if v.get("hat_star"):
            sparkles(s, [(31, 4)], v["hat_star"])
        if v.get("hat_skull"):
            s.part([("ellipse", [28, 0, 35, 6])], (230, 226, 210), rim=1)
            s.dot([(30, 3), (33, 3)], (30, 30, 30))
    if v.get("eye_glow"):
        s.glow((37, 16), 6, v["eye_glow"])
    return s


# ---------------------------------------------------------------- variants

VARIANTS = {
    "barbarian": (barbarian, {"mantle": (150, 120, 84)}),
    "totem_maker": (barbarian, {"mantle": (110, 150, 140), "paint": (60, 180, 170), "face_paint": (60, 180, 170),
                                "hair": (50, 34, 28), "beard": (50, 34, 28), "necklace": (236, 230, 210)}),
    "totem_emperor": (barbarian, {"mantle": (210, 170, 60), "paint": (60, 180, 170), "face_paint": (60, 180, 170),
                                  "hair": (50, 34, 28), "beard": (50, 34, 28), "cape": (170, 40, 40),
                                  "kilt": (150, 40, 40), "bands": (230, 190, 70), "belt": (200, 160, 60)}),
    "divinity_sculptor": (barbarian, {"toga": (236, 232, 222), "kilt": (220, 216, 206), "pants": (200, 196, 186),
                                      "boots": (180, 150, 80), "hair": (210, 206, 196), "beard": (220, 216, 206),
                                      "belt": (200, 170, 70)}),
    "feralist": (barbarian, {"mantle": (130, 126, 120), "hair": (90, 60, 40), "beard": (90, 60, 40)}),
    "berserker": (barbarian, {"mantle": (90, 40, 30), "hair": (120, 30, 20), "beard": (120, 30, 20),
                              "eye": (240, 40, 40), "face_paint": (200, 30, 30), "paint": (200, 30, 30), "scar": True}),
    "war_chieftain": (barbarian, {"mantle": (100, 76, 52), "hair": (70, 44, 28), "beard": (70, 44, 28),
                                  "cape": (90, 66, 46), "necklace": (236, 230, 210), "bands": (220, 180, 60),
                                  "belt": (200, 160, 60)}),
    "ranger": (ranger, {}),
    "bowmaster": (ranger, {"hood": False, "cap": (40, 90, 140), "tunic": (60, 110, 160), "cloak": (40, 80, 120),
                           "bow": (200, 160, 70), "trim": (230, 200, 90)}),
    "sniper": (ranger, {"cloak": (40, 42, 50), "tunic": (60, 62, 70), "pants": (46, 48, 54), "boots": (34, 34, 40),
                        "mask": (30, 30, 34), "lens": (255, 60, 60), "bow": (70, 70, 80), "fletch": (40, 40, 44)}),
    "artillerist": (ranger, {"hood": False, "hair": (130, 80, 40), "tunic": (150, 116, 70), "trim": (210, 170, 70),
                             "goggles": (130, 210, 255), "bombs": True, "cloak": (120, 90, 50), "bow": (150, 110, 60),
                             "long_cloak": False}),
    "wind_dancer": (ranger, {"hood": False, "hair": (230, 236, 236), "tunic": (120, 200, 190), "cloak": (200, 236, 230),
                             "pants": (90, 150, 140), "scarf": (110, 220, 210), "long_cloak": False}),
    "torrent_raider": (ranger, {"cloak": (40, 110, 190), "tunic": (50, 140, 200), "pants": (30, 90, 150),
                                "trim": (180, 230, 255), "quiver_colour": (40, 110, 190), "fletch": (150, 220, 255),
                                "bow": (60, 160, 220)}),
    "typhoon_lord": (ranger, {"cloak": (70, 80, 110), "tunic": (90, 100, 140), "pants": (60, 66, 90),
                              "trim": (250, 230, 90), "scarf": (170, 180, 210), "bow": (240, 220, 90),
                              "fletch": (250, 230, 90)}),
    "witch": (witch, {"hair": (60, 30, 70)}),
    "ethereal_summoner": (witch, {"robe": (60, 120, 130), "hat": (40, 70, 80), "band": (150, 240, 230),
                                  "trim": (150, 240, 230), "hat_skull": True, "orb": (120, 255, 240),
                                  "eye_glow": (120, 255, 240), "hair": (200, 220, 220)}),
    "queen_of_death": (witch, {"robe": (40, 30, 40), "trim": (180, 30, 40), "crown": (236, 230, 210),
                               "hair": (30, 24, 30), "scythe": True, "eye_glow": (255, 50, 50),
                               "eye": (220, 40, 40)}),
    "undying_commander": (witch, {"robe": (70, 74, 84), "armor": (110, 116, 128), "helm": (110, 116, 128),
                                  "pauldrons": (230, 226, 210), "trim": (120, 200, 140), "orb": (120, 255, 160),
                                  "eye_glow": (120, 255, 160), "hair": None}),
    "grand_magi": (witch, {"robe": (50, 90, 190), "hat": (40, 70, 160), "band": (240, 200, 70),
                           "trim": (240, 200, 70), "hat_star": (255, 230, 120), "orb": (120, 180, 255),
                           "hair": (230, 230, 240)}),
    "ultimate_wizard": (witch, {"robe": (240, 236, 226), "hat": (236, 232, 220), "band": (230, 180, 50),
                                "trim": (230, 180, 50), "hat_star": (255, 220, 90), "orb": (255, 240, 150),
                                "staff": (220, 180, 70), "hair": (250, 250, 250), "eye": (80, 160, 255)}),
    "invoker": (witch, {"robe": (200, 130, 50), "hat": (180, 110, 40), "band": (240, 210, 120),
                        "trim": (240, 210, 120), "orb": (255, 150, 50), "hair": (90, 50, 30)}),
}

OUTLINE = (26, 18, 24)


def finish(variant_id, s):
    # Invoker: Quas, Wex and Exort orbs float around the head.
    if variant_id == "invoker":
        for (x, y), c in zip([(14, 6), (22, 1), (46, 3)], [(110, 200, 255), (210, 110, 255), (255, 150, 50)]):
            s.glow((x, y + 2), 6, c)
            s.part([("ellipse", [x - 2, y, x + 3, y + 5])], c, rim=1)
    if variant_id == "ethereal_summoner":
        for x, y in [(8, 30), (10, 44), (56, 40)]:
            s.glow((x, y), 5, (120, 255, 240))
    if variant_id == "ultimate_wizard":
        sparkles(s, [(10, 14), (55, 30), (8, 40)], (255, 220, 90))
    if variant_id == "typhoon_lord":
        s.line((8, 6), (12, 12), (250, 230, 90))
        s.line((12, 12), (9, 13), (250, 230, 90))
        s.line((9, 13), (14, 20), (250, 230, 90))
    if variant_id == "wind_dancer":
        for y in (34, 40, 46):
            s.line((2, y), (10, y - 2), (200, 245, 240))
    if variant_id == "torrent_raider":
        for x, y in [(8, 36), (12, 46), (5, 50)]:
            s.part([("ellipse", [x, y, x + 3, y + 4])], (120, 200, 255), rim=1)
    s.outline(OUTLINE)
    # Weapons in the front hand drawn last so they sit over the outline of the arm.
    if variant_id in ("barbarian", "feralist", "berserker"):
        axe(s, blade=(200, 60, 50) if variant_id == "berserker" else (190, 196, 206))
    elif variant_id in ("totem_maker", "totem_emperor"):
        gold = variant_id == "totem_emperor"
        s.part([("rectangle", [48, 10, 52, 56])], (130, 90, 50) if not gold else (200, 160, 60))
        s.part([("rectangle", [46, 4, 54, 16])], (110, 74, 40) if not gold else (220, 180, 70))
        s.dot([(48, 8), (52, 8)], (255, 220, 90))
        s.rect((48, 12, 52, 12), (60, 30, 20))
        feather(s, (47, 4), (43, -1), (220, 60, 50))
        feather(s, (53, 4), (57, -1), (60, 180, 170))
    elif variant_id == "divinity_sculptor":
        hammer(s, head_colour=(160, 160, 170))
        s.part([("polygon", [(8, 44), (16, 44), (15, 59), (9, 59)])], (200, 196, 190))
    elif variant_id == "war_chieftain":
        hammer(s, head_colour=(120, 120, 130), top=12)
    if variant_id == "feralist":
        # wolf pelt over the head
        s.part([("ellipse", [20, 2, 44, 16]), ("polygon", [(40, 8), (50, 12), (42, 15)])], (130, 126, 120))
        s.part([("polygon", [(23, 5), (24, -1), (28, 4)]), ("polygon", [(33, 4), (36, -1), (37, 5)])], (110, 106, 100))
        s.dot([(44, 10)], (30, 30, 30))
        s.dot([(40, 8)], (240, 200, 60))
        for x in (46, 48, 50):
            s.line((x, 46), (x + 2, 50), (240, 236, 220))
    elif variant_id == "berserker":
        helmet(s, (110, 110, 120), (70, 70, 80))
        horns(s, (232, 222, 196))
    elif variant_id == "war_chieftain":
        helmet(s, (120, 120, 130), (220, 180, 60))
        horns(s, (232, 222, 196), big=True)
        s.dot([(32, 9), (31, 10), (33, 10)], (220, 180, 60))
    elif variant_id == "totem_maker":
        s.rect((22, 9, 42, 11), (180, 60, 40))
        feather(s, (25, 9), (21, -1), (240, 220, 200))
        feather(s, (29, 8), (28, -2), (60, 180, 170))
    elif variant_id == "totem_emperor":
        s.part([("rectangle", [22, 6, 42, 11])], (230, 190, 70), rim=1)
        for i, (bx, tx, c) in enumerate([(23, 16, (210, 60, 50)), (27, 24, (60, 180, 170)), (32, 32, (250, 230, 120)),
                                         (37, 40, (60, 180, 170)), (41, 48, (210, 60, 50))]):
            feather(s, (bx, 6), (tx, -2), c)
        s.dot([(32, 8)], (80, 200, 120))
    elif variant_id == "divinity_sculptor":
        for x in range(23, 42, 3):
            s.dot([(x, 8), (x + 1, 7)], (110, 170, 70))
    return s


def main():
    os.makedirs(OUT, exist_ok=True)
    ids = list(VARIANTS)
    columns = 7
    scale = 3
    cell = SIZE * scale + 8
    rows = math.ceil(len(ids) / columns)
    sheet = Image.new("RGBA", (columns * cell, rows * cell), (54, 50, 64, 255))
    for i, variant_id in enumerate(ids):
        draw_fn, options = VARIANTS[variant_id]
        sprite = finish(variant_id, draw_fn(options))
        sprite.img.save(f"{OUT}/{variant_id}.png")
        big = sprite.img.resize((SIZE * scale, SIZE * scale), Image.NEAREST)
        sheet.paste(big, ((i % columns) * cell + 4, (i // columns) * cell + 4), big)
    sheet.save("tools/hero_sprites_preview.png")
    print("wrote", len(ids), "sprites")


if __name__ == "__main__":
    main()
