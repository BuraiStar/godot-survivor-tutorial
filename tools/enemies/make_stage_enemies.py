#!/usr/bin/env python3
"""Generates sprite sheets for the stage enemies (original designs):
Gloom Bat, Mire Lump, Lantern Wisp, Thorn Stalker, Ravager, Snapvine.

Each sheet is a row of 42x42 cells (drawn at half size in game, like the
zombie): "move" frames 0-5, "attack" frames 6-9, with an Aseprite-style
JSON next to it (the format HeroAnimator.load_from reads).

    python3 tools/enemies/make_stage_enemies.py
"""
import json
import math
import os

from PIL import Image, ImageDraw

CELL = 42
MOVE = 6
ATTACK = 4
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "characters", "enemies")
OUTLINE = (24, 16, 22, 255)


def outline(img):
    """Adds a 1px dark outline round every opaque pixel."""
    src = img.load()
    out = img.copy()
    dst = out.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 0 and src[nx, ny] != OUTLINE:
                    dst[x, y] = OUTLINE
                    break
    return out


def cell():
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def ellipse(d, cx, cy, rx, ry, fill):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=fill)


# --- Gloom Bat: a purple bat, wings flapping, red eyes ----------------------
def gloom_bat(i, attacking):
    img, d = cell()
    t = i / (ATTACK if attacking else MOVE)
    flap = math.sin(t * math.tau)
    cy = 20 + (2 if attacking and i in (1, 2) else 0) - flap * 1.5
    body = (92, 58, 120, 255)
    wing = (70, 40, 96, 255)
    membrane = (120, 78, 150, 255)
    for side in (-1, 1):
        tip_y = cy - 8 * flap
        pts = [(21 + side * 4, cy - 2), (21 + side * 18, tip_y - 4), (21 + side * 16, tip_y + 4),
               (21 + side * 11, cy + 2), (21 + side * 7, cy + 5)]
        d.polygon(pts, fill=wing)
        d.line([(21 + side * 5, cy), (21 + side * 15, tip_y)], fill=membrane)
    ellipse(d, 21, cy + 1, 5, 6, body)
    d.polygon([(17, cy - 4), (18, cy - 9), (20, cy - 5)], fill=body)  # ears
    d.polygon([(25, cy - 4), (24, cy - 9), (22, cy - 5)], fill=body)
    d.point([(19, cy - 1), (23, cy - 1)], fill=(255, 60, 60, 255))
    if attacking:
        d.rectangle([20, cy + 2, 22, cy + 3], fill=(250, 240, 240, 255))  # fangs bared
    return outline(img)


# --- Mire Lump: a squat blob of mud with glowing eyes -----------------------
def mire_lump(i, attacking):
    img, d = cell()
    t = i / (ATTACK if attacking else MOVE)
    squash = math.sin(t * math.tau)
    if attacking:
        rise = [0, 5, 7, -2][i]
        w, h = 12 - rise * 0.4, 9 + rise
    else:
        w, h = 12 + squash * 1.5, 9 - squash * 1.2
    base = 36
    mud = (96, 74, 46, 255)
    dark = (66, 50, 30, 255)
    wet = (134, 108, 70, 255)
    ellipse(d, 21, base - h, w, h, mud)
    ellipse(d, 21, base - 2, w + 2, 3, dark)  # spreading foot
    ellipse(d, 18, base - h * 1.4, w * 0.35, h * 0.3, wet)
    for k, dx in enumerate((-8, 6, 9)):
        ellipse(d, 21 + dx, base - 3 - (k % 2), 2, 2, dark)  # drips
    ey = base - h * 1.15
    d.rectangle([16, ey, 18, ey + 1], fill=(230, 200, 80, 255))
    d.rectangle([24, ey, 26, ey + 1], fill=(230, 200, 80, 255))
    return outline(img)


# --- Lantern Wisp: a pale ghost flame with a lantern-like core -------------
def lantern_wisp(i, attacking):
    img, d = cell()
    t = i / (ATTACK if attacking else MOVE)
    bob = math.sin(t * math.tau) * 2
    cy = 18 + bob
    pale = (170, 235, 225, 210)
    mid = (110, 200, 200, 230)
    core = (255, 240, 170, 255)
    reach = 3 if attacking else 0
    # Wavy tail.
    tail = []
    for k in range(7):
        y = cy + 4 + k * 2.4
        x = 21 + math.sin(t * math.tau + k * 0.9) * (1.5 + k * 0.5)
        tail.append((x, y))
    for k, (x, y) in enumerate(tail):
        ellipse(d, x, y, 6 - k * 0.75, 2.2, pale)
    ellipse(d, 21, cy, 8 + reach, 8, pale)
    ellipse(d, 21, cy + 1, 5.5, 5.5, mid)
    ellipse(d, 21, cy + 2, 3, 3, core)
    d.rectangle([17, cy - 4, 18, cy - 2], fill=(30, 50, 60, 255))  # hollow eyes
    d.rectangle([24, cy - 4, 25, cy - 2], fill=(30, 50, 60, 255))
    if attacking:
        for side in (-1, 1):
            d.line([(21 + side * 7, cy + 2), (21 + side * (12 + i), cy - 2 + i)], fill=pale, width=2)
    return outline(img)


# --- Thorn Stalker: a lean green mantis-like hunter with scythe arms -------
def thorn_stalker(i, attacking):
    img, d = cell()
    t = i / (ATTACK if attacking else MOVE)
    step = math.sin(t * math.tau)
    green = (82, 150, 64, 255)
    dark = (46, 96, 40, 255)
    light = (150, 200, 96, 255)
    # Legs (alternate).
    for k, side in enumerate((-1, 1)):
        off = step * 2 * (1 if k else -1)
        d.line([(19 + side * 2, 28), (17 + side * 6 + off, 37)], fill=dark, width=2)
        d.line([(23 + side * 2, 28), (25 + side * 6 - off, 37)], fill=dark, width=2)
    ellipse(d, 21, 27, 7, 4, green)  # abdomen
    d.line([(21, 25), (22, 15)], fill=green, width=4)  # thorax
    ellipse(d, 23, 12, 4, 3.5, green)  # head
    d.point([(25, 11)], fill=(255, 220, 60, 255))
    d.line([(22, 9), (19, 4)], fill=dark)  # antennae
    d.line([(24, 9), (27, 4)], fill=dark)
    # Scythe arms: raised, and swung down when attacking.
    swing = [0.0, -0.4, 0.9, 1.3][i] if attacking else 0.15 * step
    for side in (-1, 1):
        base = (22 + side * 1, 17)
        a = -1.9 + swing if side > 0 else -1.25 - swing
        elbow = (base[0] + math.cos(a) * 7 * side * side, base[1] + math.sin(a) * 7)
        tip_a = a + 2.3 * (1 if side > 0 else -1)
        tip = (elbow[0] + math.cos(tip_a) * 7, elbow[1] + math.sin(tip_a) * 7)
        d.line([base, elbow], fill=green, width=2)
        d.line([elbow, tip], fill=light, width=2)
    return outline(img)


# --- Ravager: a hulking hunched beast-man with big claws -------------------
def ravager(i, attacking):
    img, d = cell()
    t = i / (ATTACK if attacking else MOVE)
    step = math.sin(t * math.tau)
    fur = (110, 92, 84, 255)
    dark = (70, 56, 52, 255)
    skin = (170, 140, 120, 255)
    # Legs.
    d.line([(17, 28), (15 + step * 2, 38)], fill=dark, width=4)
    d.line([(25, 28), (27 - step * 2, 38)], fill=dark, width=4)
    # Hunched body and shoulders.
    ellipse(d, 21, 23, 10, 8, fur)
    ellipse(d, 21, 16, 12, 6, fur)
    d.polygon([(14, 12), (17, 6), (19, 12)], fill=dark)  # spine ridges
    d.polygon([(19, 11), (21, 5), (23, 11)], fill=dark)
    d.polygon([(23, 12), (25, 6), (28, 12)], fill=dark)
    # Head, low and forward.
    ellipse(d, 28, 19, 5, 4, fur)
    d.polygon([(31, 19), (36, 20), (31, 22)], fill=skin)  # snout
    d.point([(29, 17)], fill=(255, 120, 40, 255))
    # Arms with claws: one swipes when attacking.
    swipe = [0, -6, 4, 6][i] if attacking else 0
    d.line([(13, 17), (10, 28 + step)], fill=fur, width=4)
    d.line([(28, 17), (33 + swipe * 0.3, 27 + swipe)], fill=fur, width=4)
    for k in range(3):
        d.line([(33 + swipe * 0.3 + k - 1, 28 + swipe), (34 + swipe * 0.3 + k, 32 + swipe)], fill=(235, 225, 210, 255))
        d.line([(9 + k - 1, 29 + step), (9 + k - 1, 32 + step)], fill=(235, 225, 210, 255))
    return outline(img)


# --- Snapvine: a rooted carnivorous plant with a toothy pod ----------------
def snapvine(i, attacking):
    img, d = cell()
    t = i / (ATTACK if attacking else MOVE)
    sway = math.sin(t * math.tau) * 2
    stem = (60, 120, 50, 255)
    leaf = (86, 160, 64, 255)
    pod = (150, 50, 70, 255)
    inner = (230, 120, 140, 255)
    # Roots and leaves at the foot.
    d.polygon([(12, 37), (21, 33), (17, 30)], fill=leaf)
    d.polygon([(30, 37), (21, 33), (25, 30)], fill=leaf)
    ellipse(d, 21, 37, 7, 2, (70, 54, 36, 255))
    # Stem curving up.
    top = (21 + sway, 16)
    d.line([(21, 35), (20 + sway * 0.5, 26), top], fill=stem, width=3)
    # Pod: jaws open and snap shut when attacking.
    gap = [5, 7, 1, 0][i] if attacking else 3 + math.sin(t * math.tau * 2)
    cx, cy = top
    d.pieslice([cx - 8, cy - 10 - gap, cx + 8, cy + 2 - gap], 180, 360, fill=pod)
    d.pieslice([cx - 8, cy - 6 + gap, cx + 8, cy + 6 + gap], 0, 180, fill=pod)
    if gap > 1:
        d.rectangle([cx - 6, cy - 4 - gap * 0.5, cx + 6, cy - 4 + gap * 0.5 + 2], fill=inner)
    for k in range(-6, 7, 3):  # teeth
        d.polygon([(cx + k, cy - 4 - gap), (cx + k + 1, cy - 1 - gap), (cx + k + 2, cy - 4 - gap)], fill=(245, 240, 225, 255))
        d.polygon([(cx + k, cy + 0 + gap), (cx + k + 1, cy - 3 + gap), (cx + k + 2, cy + 0 + gap)], fill=(245, 240, 225, 255))
    d.point([(cx - 3, cy - 8 - gap), (cx + 2, cy - 9 - gap)], fill=(250, 200, 120, 255))  # spots
    return outline(img)


ENEMIES = {
    "gloom_bat": gloom_bat,
    "mire_lump": mire_lump,
    "lantern_wisp": lantern_wisp,
    "thorn_stalker": thorn_stalker,
    "ravager": ravager,
    "snapvine": snapvine,
}


def build(name, draw):
    frames = [draw(i, False) for i in range(MOVE)] + [draw(i, True) for i in range(ATTACK)]
    sheet = Image.new("RGBA", (CELL * len(frames), CELL), (0, 0, 0, 0))
    meta_frames = []
    for i, f in enumerate(frames):
        sheet.paste(f, (i * CELL, 0))
        tag = "move %d" % i if i < MOVE else "attack %d" % (i - MOVE)
        meta_frames.append({"filename": tag, "frame": {"x": i * CELL, "y": 0, "w": CELL, "h": CELL}, "duration": 100})
    sheet.save(os.path.join(OUT, name + ".png"))
    data = {
        "frames": meta_frames,
        "meta": {
            "image": name + ".png",
            "size": {"w": sheet.width, "h": CELL},
            "frameTags": [
                {"name": "move", "from": 0, "to": MOVE - 1, "direction": "forward"},
                {"name": "attack", "from": MOVE, "to": MOVE + ATTACK - 1, "direction": "forward",
                 "priority": 10, "interruptible": True},
            ],
        },
    }
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump(data, f, indent=1)


if __name__ == "__main__":
    for name, draw in ENEMIES.items():
        build(name, draw)
        print("wrote", name)
