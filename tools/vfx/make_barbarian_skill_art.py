"""Pixel art for the Barbarian skills Punt, Hammer Drop, Earthen Roar,
Whirling Axes and Earth Wall (drawn here, no outside generator).

Writes into assets/vfx/:
  flame_spire.png/.json  8 frames 40x96 (tag "burst"): cracked ground,
                         a rock spire pushing up, a column of fire shooting
                         out of it, dying down to smoke and embers
  spin_axe.png           24x24 throwing axe (spun in game)
  war_hammer.png         40x64 giant hammer, head down (dropped in game)

Colours match Volcano (scripts/vfx/volcano.gd). Run from the repo root:
  python3 tools/vfx/make_barbarian_skill_art.py
"""
import json
import math
import random
from PIL import Image, ImageDraw

OUT = "assets/vfx/"

ROCK_DARK = (46, 30, 26, 255)
ROCK = (84, 56, 44, 255)
ROCK_LIGHT = (120, 82, 60, 255)
OUTLINE = (24, 16, 16, 255)
LAVA_DARK = (160, 34, 12, 255)
LAVA = (242, 102, 26, 255)
LAVA_HOT = (255, 214, 110, 255)
WHITE_HOT = (255, 250, 220, 255)
SMOKE = (70, 62, 64, 200)
SMOKE_LIGHT = (104, 94, 92, 160)


def outline(img, colour=OUTLINE):
    """1-pixel dark outline round every opaque shape (4-neighbour)."""
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                    dst[x, y] = colour
                    break
    return out


# --- Flame spire -------------------------------------------------------------

FW, FH = 40, 96
BASE_Y = 88  # ground line of the spire


def ground_cracks(d, rng, glow):
    """A dark scorched patch with glowing cracks running out from the middle."""
    cx = FW // 2
    d.ellipse([cx - 15, BASE_Y - 5, cx + 15, BASE_Y + 5], fill=ROCK_DARK)
    d.ellipse([cx - 11, BASE_Y - 3, cx + 11, BASE_Y + 3], fill=(60, 36, 28, 255))
    for i in range(6):
        a = i * math.tau / 6 + rng.uniform(-0.3, 0.3)
        x, y = cx, BASE_Y
        for step in range(rng.randint(4, 7)):
            nx = x + math.cos(a) * 2.2
            ny = y + math.sin(a) * 0.9
            d.line([x, y, nx, ny], fill=LAVA if glow > 0.5 else LAVA_DARK)
            x, y = nx, ny
            a += rng.uniform(-0.5, 0.5)
    if glow > 0.3:
        d.ellipse([cx - 3, BASE_Y - 1, cx + 3, BASE_Y + 1], fill=LAVA_HOT)


def spire(d, rng, height):
    """A jagged cone of rock, lit on the left, with lava seams."""
    if height <= 0:
        return
    cx = FW // 2
    half = 7 + height * 0.12
    left = [(cx - half, BASE_Y)]
    right = [(cx + half, BASE_Y)]
    steps = 5
    for i in range(1, steps):
        t = i / steps
        y = BASE_Y - height * t
        w = half * (1 - t) + 2
        left.append((cx - w + rng.uniform(-1.2, 1.2), y))
        right.append((cx + w + rng.uniform(-1.2, 1.2), y))
    tip = (cx + rng.uniform(-1, 1), BASE_Y - height)
    poly = left + [tip] + right[::-1]
    d.polygon(poly, fill=ROCK)
    # Lit left face and shaded right face.
    d.polygon(left + [tip, (cx - 1, BASE_Y)], fill=ROCK_LIGHT)
    d.polygon([(cx + 2, BASE_Y), tip] + right[1:], fill=ROCK_DARK)
    # Lava seams running down.
    for i in range(2):
        x = cx + rng.uniform(-half * 0.5, half * 0.5)
        y = BASE_Y - 2
        top = BASE_Y - height * rng.uniform(0.4, 0.8)
        while y > top:
            nx = x + rng.choice((-1, 0, 0, 1))
            d.line([x, y, nx, y - 2], fill=LAVA)
            x, y = nx, y - 2


def flame(d, rng, height, width):
    """A column of fire from the spire's tip: dark red outside, white core,
    licking tongues at the top."""
    if height <= 0:
        return
    cx = FW // 2
    bottom = BASE_Y - 10
    top = bottom - height
    layers = ((LAVA_DARK, 1.0), (LAVA, 0.72), (LAVA_HOT, 0.45), (WHITE_HOT, 0.2))
    for colour, scale in layers:
        w = width * scale
        pts_l, pts_r = [], []
        n = 10
        for i in range(n + 1):
            t = i / n
            y = bottom - height * t * (0.9 + 0.1 * scale)
            # Wider in the middle, narrowing to a point; wobbles.
            bulge = math.sin(min(t * 1.25, 1.0) * math.pi * 0.85 + 0.35)
            ww = w * bulge * (1 - t * 0.55) + rng.uniform(-0.8, 0.8)
            sway = math.sin(t * 5 + rng.uniform(0, 1)) * 1.2 * t
            pts_l.append((cx - ww + sway, y))
            pts_r.append((cx + ww + sway, y))
        d.polygon(pts_l + pts_r[::-1], fill=colour)
    # Tongues breaking off the top.
    for i in range(3):
        x = cx + rng.uniform(-width * 0.5, width * 0.5)
        y = top + rng.uniform(-6, 4)
        r = rng.uniform(1.0, 2.5)
        d.ellipse([x - r, y - r * 1.6, x + r, y + r * 1.6], fill=LAVA if i else LAVA_HOT)


def embers(d, rng, count, spread_h):
    cx = FW // 2
    for _ in range(count):
        x = cx + rng.uniform(-12, 12)
        y = BASE_Y - 12 - rng.uniform(0, spread_h)
        d.point((x, y), fill=rng.choice((LAVA, LAVA_HOT, LAVA_HOT)))


def smoke(d, rng, count, height):
    cx = FW // 2
    for i in range(count):
        x = cx + rng.uniform(-6, 6)
        y = BASE_Y - 20 - rng.uniform(0, height)
        r = rng.uniform(3, 6)
        d.ellipse([x - r, y - r, x + r, y + r], fill=SMOKE if i % 2 else SMOKE_LIGHT)


def flame_spire():
    # (spire height, flame height, flame half width, embers, smoke)
    plan = [
        (0, 0, 0, 0, 0),
        (12, 0, 0, 2, 0),
        (22, 18, 6, 4, 0),
        (24, 52, 9, 6, 0),
        (24, 64, 10, 8, 0),
        (24, 60, 9.5, 10, 0),
        (24, 36, 7, 8, 2),
        (24, 0, 0, 5, 4),
    ]
    sheet = Image.new("RGBA", (FW * len(plan), FH), (0, 0, 0, 0))
    for i, (sh, fh, fw, em, sm) in enumerate(plan):
        rng = random.Random(100 + i)
        frame = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        d = ImageDraw.Draw(frame)
        ground_cracks(d, rng, 1.0 if i < 6 else 0.4)
        if sm:
            smoke(d, rng, sm, 40)
        spire(d, random.Random(7), sh)  # the same rock every frame
        frame = outline(frame)
        d = ImageDraw.Draw(frame)
        flame(d, rng, fh, fw)
        embers(d, rng, em, fh + 10)
        sheet.paste(frame, (i * FW, 0), frame)
    sheet.save(OUT + "flame_spire.png")
    frames = [{
        "filename": "flame-spire %d.png" % i,
        "frame": {"x": i * FW, "y": 0, "w": FW, "h": FH},
        "rotated": False, "trimmed": False,
        "spriteSourceSize": {"x": 0, "y": 0, "w": FW, "h": FH},
        "sourceSize": {"w": FW, "h": FH},
        "duration": 83,
    } for i in range(len(plan))]
    meta = {
        "app": "tools/vfx/make_barbarian_skill_art.py", "image": "flame_spire.png",
        "format": "RGBA8888", "size": {"w": FW * len(plan), "h": FH}, "scale": "1",
        "frameTags": [{"name": "burst", "from": 0, "to": len(plan) - 1, "direction": "forward"}],
    }
    with open(OUT + "flame_spire.json", "w") as f:
        json.dump({"frames": frames, "meta": meta}, f)


# --- Spinning axe -------------------------------------------------------------

STEEL_DARK = (92, 100, 112, 255)
STEEL = (150, 160, 172, 255)
STEEL_LIGHT = (214, 222, 230, 255)
WOOD_DARK = (74, 46, 28, 255)
WOOD = (122, 80, 46, 255)
LEATHER = (60, 36, 30, 255)
GOLD = (220, 170, 70, 255)


def spin_axe():
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Handle, corner to corner.
    d.line([5, 19, 16, 8], fill=WOOD, width=2)
    d.line([6, 20, 17, 9], fill=WOOD_DARK)
    d.line([5, 19, 7, 17], fill=LEATHER, width=2)  # grip wrap
    # Crescent blade at the top end.
    blade = [(13, 4), (18, 2), (22, 5), (22, 11), (20, 14), (15, 11), (14, 8)]
    d.polygon(blade, fill=STEEL)
    d.line([(18, 2), (22, 5), (22, 11)], fill=STEEL_LIGHT)  # sharp edge
    d.line([(20, 4), (21, 9)], fill=STEEL_LIGHT)
    d.polygon([(14, 8), (15, 11), (17, 10), (16, 7)], fill=STEEL_DARK)
    d.point((15, 8), fill=GOLD)  # rivet
    img = outline(img)
    img.save(OUT + "spin_axe.png")


# --- War hammer ---------------------------------------------------------------

def war_hammer():
    img = Image.new("RGBA", (40, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Handle (top), with leather wraps and a pommel.
    d.rectangle([18, 2, 21, 40], fill=WOOD)
    d.line([18, 2, 18, 40], fill=(150, 102, 60, 255))
    d.line([21, 2, 21, 40], fill=WOOD_DARK)
    for y in range(6, 18, 3):
        d.line([18, y, 21, y + 1], fill=LEATHER)
    d.rectangle([17, 0, 22, 2], fill=GOLD)
    # Head (bottom): a heavy steel block with bevels and a gold band.
    d.rectangle([3, 38, 36, 60], fill=STEEL)
    d.rectangle([3, 38, 36, 40], fill=STEEL_LIGHT)
    d.rectangle([3, 58, 36, 60], fill=STEEL_DARK)
    d.rectangle([3, 38, 5, 60], fill=STEEL_LIGHT)
    d.rectangle([34, 38, 36, 60], fill=STEEL_DARK)
    d.rectangle([16, 38, 23, 60], fill=GOLD)
    d.rectangle([16, 38, 17, 60], fill=(250, 214, 120, 255))
    d.rectangle([22, 38, 23, 60], fill=(160, 110, 40, 255))
    # A glowing rune on the band.
    for x, y in ((19, 45), (20, 46), (19, 47), (20, 48), (19, 49), (20, 50), (19, 51)):
        d.point((x, y), fill=LAVA_HOT)
    # Striking faces at both ends.
    d.rectangle([1, 41, 3, 57], fill=STEEL_DARK)
    d.rectangle([36, 41, 38, 57], fill=STEEL_DARK)
    img = outline(img)
    img.save(OUT + "war_hammer.png")


if __name__ == "__main__":
    flame_spire()
    spin_axe()
    war_hammer()
    print("wrote flame_spire, spin_axe, war_hammer")
