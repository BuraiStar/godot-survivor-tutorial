"""Draws the torch sprites (assets/environment/torches/<id>.png + .json).

Each sheet is one row of cells: [back, front, flame 0..7].
  back  - the torch itself, behind the flame (lit by the room)
  front - parts in front of the flame (bowl rims, lantern bars); may be empty
  flame - 8 looping frames of the fire (drawn unshaded: it glows)
The .json gives the cell size, the origin (the pixel that sits on the node:
the wall mount or the feet) and the flame's tip (light, embers, smoke).

Art faces right for side-wall torches (wall on the left); the game mirrors
them for walls on the other side.

    python3 tools/make_torch_sprites.py
"""
import json
import math
import os
import random

from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "environment", "torches")
FRAMES = 8

OUT = (24, 19, 27, 255)
IRON_D = (44, 42, 52, 255)
IRON = (72, 70, 82, 255)
IRON_L = (108, 106, 120, 255)
IRON_HI = (150, 148, 162, 255)
WOOD_D = (66, 40, 24, 255)
WOOD = (102, 64, 36, 255)
WOOD_L = (138, 92, 52, 255)
CLOTH_D = (104, 84, 62, 255)
CLOTH = (146, 122, 92, 255)
CLOTH_L = (178, 156, 120, 255)
STONE_D = (66, 62, 74, 255)
STONE = (98, 94, 106, 255)
STONE_L = (132, 128, 140, 255)
STONE_HI = (160, 156, 168, 255)
COAL = (38, 24, 22, 255)
COAL_HOT = (150, 52, 28, 255)
COAL_GLOW = (236, 120, 48, 255)
GLASS = (255, 176, 90, 70)
# Flame, outside in.
F_RED = (186, 48, 24, 255)
F_ORANGE = (238, 112, 34, 255)
F_YELLOW = (252, 182, 60, 255)
F_LIGHT = (255, 230, 140, 255)
F_CORE = (255, 250, 222, 255)


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def px(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((int(x), int(y)), c)


def rect(img, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px(img, x, y, c)


def outline(img):
    """A dark 1px outline round everything drawn (not inside it)."""
    src = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if src.getpixel((x, y))[3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < img.width and 0 <= ny < img.height and src.getpixel((nx, ny))[3] > 100:
                    img.putpixel((x, y), OUT)
                    break


def line(img, x0, y0, x1, y1, c, width=1):
    steps = max(abs(x1 - x0), abs(y1 - y0), 1) * 2
    for i in range(steps + 1):
        t = i / steps
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t
        for w in range(width):
            px(img, round(x) + w, round(y), c)


def flame(img, cx, base, width, height, frame, seed, lean=0.0):
    """A looping pixel flame standing on (cx, base), width x height."""
    rnd = random.Random(seed * 100 + frame)
    phase = frame / FRAMES * math.tau
    # Height breathes a little; the tip sways.
    h = height * (1.0 + 0.08 * math.sin(phase + seed))
    for row in range(int(h) + 1):
        t = row / h  # 0 at the base, 1 at the tip
        y = base - row
        profile = math.sin(math.pi * min(0.18 + t * 0.92, 1.0)) ** 0.9 * (1.0 - t * 0.35)
        half = width / 2.0 * profile
        sway = (math.sin(phase * 1.0 + t * 3.2 + seed) * 1.3 + math.sin(phase * 2.0 + t * 5.0) * 0.5) * t ** 1.3 + lean * t * 3
        centre = cx + sway
        x0 = int(math.floor(centre - half))
        x1 = int(math.ceil(centre + half))
        for x in range(x0, x1 + 1):
            d = abs(x + 0.5 - centre) / max(half, 0.5)
            if d > 1.05:
                continue
            heat = (1.0 - d) * (1.0 - t * 0.9)
            if heat > 0.62 and t < 0.45:
                c = F_CORE
            elif heat > 0.45:
                c = F_LIGHT
            elif heat > 0.26:
                c = F_YELLOW
            elif heat > 0.1 or t < 0.5:
                c = F_ORANGE
            else:
                c = F_RED
            if d > 0.82:
                c = F_RED if t > 0.25 else F_ORANGE
            px(img, x, y, c)
    # A loose tongue or two flicking off the tip.
    for _ in range(rnd.randint(0, 2)):
        tx = cx + math.sin(phase + seed) * 1.5 + rnd.uniform(-width / 3, width / 3)
        ty = base - h - rnd.randint(1, 3)
        px(img, round(tx), round(ty), F_ORANGE if rnd.random() < 0.6 else F_RED)


def coals(img, x0, x1, y, frame, seed):
    rnd = random.Random(seed)
    for x in range(x0, x1 + 1):
        c = COAL
        glow = math.sin(frame / FRAMES * math.tau * 2 + x * 1.7 + seed)
        if rnd.random() < 0.5:
            c = COAL_GLOW if glow > 0.4 else COAL_HOT
        px(img, x, y, c)


def rivet(img, x, y):
    px(img, x, y, IRON_HI)


def ellipse(img, cx, cy, rx, ry, c, top_only=False, bottom_only=False):
    for y in range(int(cy - ry), int(cy + ry) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                if top_only and y > cy:
                    continue
                if bottom_only and y < cy:
                    continue
                px(img, x, y, c)


# --- The torches -----------------------------------------------------------

def wall_sconce():
    """Front wall: an iron plate with a ring holding a cloth-wrapped torch."""
    w, h = 16, 30
    back = new(w, h)
    rect(back, 5, 17, 10, 27, IRON)
    rect(back, 5, 17, 10, 17, IRON_L)
    rect(back, 5, 17, 5, 27, IRON_L)
    rect(back, 10, 18, 10, 27, IRON_D)
    rect(back, 5, 27, 10, 27, IRON_D)
    for r in ((6, 19), (9, 19), (6, 25), (9, 25)):
        rivet(back, *r)
    # The handle, narrowing to the bottom.
    rect(back, 7, 10, 8, 23, WOOD)
    rect(back, 7, 10, 7, 23, WOOD_L)
    rect(back, 7, 24, 8, 25, WOOD_D)
    # Cloth wrap at the top.
    rect(back, 6, 8, 9, 11, CLOTH)
    rect(back, 6, 8, 9, 8, CLOTH_L)
    px(back, 9, 10, CLOTH_D)
    px(back, 6, 11, CLOTH_D)
    outline(back)
    front = new(w, h)
    # The ring round the handle, in front of it.
    rect(front, 6, 16, 9, 17, IRON_L)
    px(front, 9, 17, IRON_D)
    outline(front)
    flames = [None] * FRAMES
    for f in range(FRAMES):
        img = new(w, h)
        flame(img, 7.5, 8, 7, 9, f, 1)
        flames[f] = img
    return dict(id="wall_sconce", kind="front", back=back, front=front, flames=flames,
                origin=(8, 27), tip=(8, 4), ember_box=(2, 1))


def wall_lantern():
    """Front wall: a caged iron lantern hanging from an arm."""
    w, h = 16, 30
    back = new(w, h)
    # Wall plate and arm.
    rect(back, 6, 22, 9, 27, IRON)
    rect(back, 6, 22, 9, 22, IRON_L)
    rivet(back, 7, 24)
    rivet(back, 8, 26)
    rect(back, 7, 17, 8, 21, IRON_D)
    # Hanging ring.
    for x, y in ((7, 3), (8, 3), (6, 4), (9, 4), (7, 5), (8, 5)):
        px(back, x, y, IRON_L)
    # The lantern's glass (glowing) behind the bars.
    rect(back, 4, 9, 11, 17, (255, 170, 80, 255))
    rect(back, 5, 10, 10, 16, (255, 196, 110, 255))
    outline(back)
    # Lantern drawn over the ring: cap and base (outlined), then thin bars
    # (not outlined, so the glass and the flame show between them).
    front = new(w, h)
    rect(front, 5, 6, 10, 6, IRON_L)
    rect(front, 4, 7, 11, 8, IRON)
    rect(front, 4, 7, 11, 7, IRON_HI)
    rect(front, 3, 18, 12, 19, IRON)
    rect(front, 3, 18, 12, 18, IRON_L)
    rect(front, 6, 20, 9, 20, IRON_D)
    outline(front)
    for x in (4, 11):
        rect(front, x, 9, x, 17, IRON)
    rect(front, 3, 9, 3, 17, OUT)
    rect(front, 12, 9, 12, 17, OUT)
    rect(front, 7, 9, 7, 17, IRON_D)
    rect(front, 5, 13, 10, 13, IRON_D)
    flames = [None] * FRAMES
    for f in range(FRAMES):
        img = new(w, h)
        flame(img, 7.5, 16, 5, 6, f, 2)
        flames[f] = img
    return dict(id="wall_lantern", kind="front", back=back, front=front, flames=flames,
                origin=(8, 27), tip=(8, 6), ember_box=(2, 1), embers=False)


def side_torch():
    """Side wall: a torch held out from the wall, leaning away from it."""
    w, h = 20, 28
    back = new(w, h)
    rect(back, 0, 13, 2, 23, IRON)
    rect(back, 0, 13, 2, 13, IRON_L)
    rect(back, 2, 14, 2, 23, IRON_D)
    rivet(back, 1, 15)
    rivet(back, 1, 21)
    # Arm out to the ring.
    line(back, 3, 18, 8, 16, IRON_D, 1)
    line(back, 3, 17, 8, 15, IRON_L, 1)
    # The handle, leaning out.
    for i in range(13):
        x = 6.5 + i * 0.42
        y = 22 - i
        px(back, round(x), y, WOOD)
        px(back, round(x) + 1, y, WOOD_L if i % 3 else WOOD)
    px(back, 6, 23, WOOD_D)
    # Cloth.
    rect(back, 10, 7, 13, 10, CLOTH)
    rect(back, 10, 7, 13, 7, CLOTH_L)
    px(back, 13, 9, CLOTH_D)
    px(back, 10, 10, CLOTH_D)
    outline(back)
    front = new(w, h)
    rect(front, 8, 14, 10, 15, IRON_L)
    px(front, 10, 15, IRON_D)
    outline(front)
    flames = [None] * FRAMES
    for f in range(FRAMES):
        img = new(w, h)
        flame(img, 11.5, 7, 7, 9, f, 3, lean=0.15)
        flames[f] = img
    return dict(id="side_torch", kind="side", back=back, front=front, flames=flames,
                origin=(1, 19), tip=(12, 3), ember_box=(2, 1))


def side_bowl():
    """Side wall: a fire bowl on a scrolled iron bracket."""
    w, h = 20, 28
    back = new(w, h)
    rect(back, 0, 11, 2, 22, IRON)
    rect(back, 0, 11, 2, 11, IRON_L)
    rect(back, 2, 12, 2, 22, IRON_D)
    rivet(back, 1, 13)
    rivet(back, 1, 20)
    # Bracket: an arm under the bowl and a scroll below it.
    line(back, 3, 18, 10, 18, IRON, 1)
    line(back, 3, 19, 9, 19, IRON_D, 1)
    for x, y in ((4, 20), (4, 21), (5, 22), (6, 22), (7, 21), (6, 20)):
        px(back, x, y, IRON_L)
    # Inside of the bowl and its coals.
    ellipse(back, 11, 13.5, 6, 1.6, IRON_D)
    coals(back, 7, 15, 13, 0, 4)
    outline(back)
    front = new(w, h)
    # The bowl's outside, in front of the flame's foot.
    ellipse(front, 11, 14, 6.5, 4, IRON, bottom_only=True)
    rect(front, 5, 14, 17, 14, IRON_L)
    ellipse(front, 11, 15.5, 4, 1.5, IRON_L, bottom_only=True)
    rect(front, 10, 18, 12, 18, IRON_D)
    outline(front)
    flames = [None] * FRAMES
    for f in range(FRAMES):
        img = new(w, h)
        flame(img, 10.5, 13, 9, 10, f, 4)
        coals(img, 7, 15, 13, f, 4)
        flames[f] = img
    return dict(id="side_bowl", kind="side", back=back, front=front, flames=flames,
                origin=(1, 17), tip=(11, 6), ember_box=(3, 1))


def tripod_brazier():
    """Standing: a wide iron bowl on three splayed legs."""
    w, h = 24, 40
    back = new(w, h)
    # Legs.
    line(back, 8, 24, 4, 37, IRON_D, 1)
    line(back, 16, 24, 20, 37, IRON_D, 1)
    line(back, 12, 25, 12, 38, IRON, 1)
    line(back, 13, 25, 13, 38, IRON_D, 1)
    rect(back, 7, 31, 17, 31, IRON_L)
    for fx in (3, 4, 19, 20, 11, 12, 13):
        px(back, fx, 38 if fx in (11, 12, 13) else 37, IRON_L)
    # Inside of the bowl.
    ellipse(back, 12, 19.5, 8, 2, IRON_D)
    outline(back)
    front = new(w, h)
    ellipse(front, 12, 20, 8.5, 5, IRON, bottom_only=True)
    rect(front, 4, 20, 20, 20, IRON_HI)
    rect(front, 3, 19, 21, 19, IRON_L)
    ellipse(front, 12, 22, 5, 1.8, IRON_L, bottom_only=True)
    for x in (6, 12, 18):
        px(front, x, 22, IRON_HI)
    outline(front)
    flames = [None] * FRAMES
    for f in range(FRAMES):
        img = new(w, h)
        flame(img, 11.5, 19, 12, 14, f, 5)
        coals(img, 5, 19, 19, f, 5)
        flames[f] = img
    return dict(id="tripod_brazier", kind="standing", back=back, front=front, flames=flames,
                origin=(12, 37), tip=(12, 9), ember_box=(5, 1))


def stone_pillar():
    """Standing: a carved stone pedestal with a fire bowl on top."""
    w, h = 24, 40
    back = new(w, h)
    rect(back, 6, 35, 17, 38, STONE)
    rect(back, 6, 35, 17, 35, STONE_L)
    rect(back, 6, 38, 17, 38, STONE_D)
    rect(back, 8, 24, 15, 34, STONE)
    rect(back, 8, 24, 9, 34, STONE_L)
    rect(back, 14, 24, 15, 34, STONE_D)
    for y in (27, 31):
        rect(back, 10, y, 13, y, STONE_D)
    rect(back, 6, 22, 17, 24, STONE_L)
    rect(back, 6, 22, 17, 22, STONE_HI)
    rect(back, 6, 24, 17, 24, STONE_D)
    # A chip out of the corner.
    px(back, 17, 35, (0, 0, 0, 0))
    px(back, 6, 23, STONE)
    ellipse(back, 12, 17.5, 7, 1.8, STONE_D)
    outline(back)
    front = new(w, h)
    ellipse(front, 12, 18, 7.5, 4, STONE, bottom_only=True)
    rect(front, 4, 18, 20, 18, STONE_HI)
    rect(front, 5, 17, 19, 17, STONE_L)
    ellipse(front, 12, 20, 4.5, 1.5, STONE_L, bottom_only=True)
    px(front, 8, 20, STONE_D)
    px(front, 16, 19, STONE_D)
    outline(front)
    flames = [None] * FRAMES
    for f in range(FRAMES):
        img = new(w, h)
        flame(img, 11.5, 17, 11, 13, f, 6)
        coals(img, 6, 18, 17, f, 6)
        flames[f] = img
    return dict(id="stone_pillar", kind="standing", back=back, front=front, flames=flames,
                origin=(12, 37), tip=(12, 8), ember_box=(4, 1))


def pole_torch():
    """Standing: a tall iron pole with a fire basket on top."""
    w, h = 16, 44
    back = new(w, h)
    rect(back, 7, 15, 8, 40, IRON)
    rect(back, 7, 15, 7, 40, IRON_L)
    # Feet.
    line(back, 7, 38, 3, 41, IRON_D)
    line(back, 8, 38, 12, 41, IRON_D)
    rect(back, 6, 39, 9, 39, IRON_L)
    # A band halfway up.
    rect(back, 6, 27, 9, 28, IRON_L)
    # Inside of the basket.
    rect(back, 4, 9, 11, 10, IRON_D)
    outline(back)
    front = new(w, h)
    # Basket: bands and bars.
    rect(front, 3, 10, 12, 10, IRON_L)
    rect(front, 4, 14, 11, 14, IRON)
    for x in (3, 6, 9, 12):
        line(front, x, 11, x + (1 if x < 7 else -1), 14, IRON if x in (3, 12) else IRON_D)
    rect(front, 6, 15, 9, 15, IRON_D)
    outline(front)
    flames = [None] * FRAMES
    for f in range(FRAMES):
        img = new(w, h)
        flame(img, 7.5, 10, 9, 10, f, 7)
        coals(img, 4, 11, 10, f, 7)
        flames[f] = img
    return pad_top(dict(id="pole_torch", kind="standing", back=back, front=front, flames=flames,
                origin=(8, 41), tip=(8, 2), ember_box=(3, 1)), 5)


def pad_top(t, n):
    """Adds n empty rows above every layer (room for the flame's tip)."""
    def grow(img):
        out = new(img.width, img.height + n)
        out.alpha_composite(img, (0, n))
        return out
    t["back"] = grow(t["back"])
    t["front"] = grow(t["front"])
    t["flames"] = [grow(f) for f in t["flames"]]
    t["origin"] = (t["origin"][0], t["origin"][1] + n)
    t["tip"] = (t["tip"][0], t["tip"][1] + n)
    return t


def save(t):
    w, h = t["back"].size
    sheet = new(w * (2 + FRAMES), h)
    sheet.alpha_composite(t["back"], (0, 0))
    sheet.alpha_composite(t["front"], (w, 0))
    for i, f in enumerate(t["flames"]):
        sheet.alpha_composite(f, (w * (2 + i), 0))
    sheet.save(os.path.join(OUT_DIR, t["id"] + ".png"))
    meta = {"kind": t["kind"], "cell": [w, h], "origin": list(t["origin"]), "tip": list(t["tip"]),
            "frames": FRAMES, "ember_box": list(t["ember_box"]), "embers": t.get("embers", True)}
    with open(os.path.join(OUT_DIR, t["id"] + ".json"), "w") as f:
        json.dump(meta, f, indent=1)


def preview(torches, path):
    scale = 6
    cells = []
    for t in torches:
        w, h = t["back"].size
        for f in (0, 3, 6):
            img = Image.new("RGBA", (w, h), (48, 42, 56, 255))
            img.alpha_composite(t["back"])
            img.alpha_composite(t["flames"][f])
            img.alpha_composite(t["front"])
            cells.append(img.resize((w * scale, h * scale), Image.NEAREST))
    width = sum(c.width for c in cells) + 4 * len(cells)
    out = Image.new("RGBA", (width, max(c.height for c in cells)), (30, 26, 36, 255))
    x = 0
    for c in cells:
        out.alpha_composite(c, (x, out.height - c.height))
        x += c.width + 4
    out.save(path)


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    torches = [wall_sconce(), wall_lantern(), side_torch(), side_bowl(),
               tripod_brazier(), stone_pillar(), pole_torch()]
    for t in torches:
        save(t)
    import sys
    if len(sys.argv) > 1:
        preview(torches, sys.argv[1])
