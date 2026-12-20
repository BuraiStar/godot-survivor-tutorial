"""Previews the stage tilesets: paints a test map (a blob, a diagonal band
and a ring) on a vertex grid and places each cell's Wang tile by its four
corners, so you can see the borders join, straight and diagonal.

    python3 tools/pixellab/preview_stage.py [names...]  -> tools/pixellab/stage/preview_<name>.png
"""
import json
import math
import os
import sys

from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
TILES = os.path.join(ROOT, "assets", "environment", "stage", "tilesets")
RAW = os.path.join(os.path.dirname(__file__), "stage")


def load(name):
    meta = json.load(open(os.path.join(TILES, name, "tileset.json")))
    by_pattern = {}
    for t in meta["tiles"]:
        p = t["pattern_4x4"]
        key = tuple(p["row_1"][1:3] + p["row_2"][1:3])
        context = (tuple(p["row_0"][1:3]), tuple(p["row_3"][1:3]))
        by_pattern.setdefault(key, []).append((context, Image.open(os.path.join(TILES, name, t["file"])).convert("RGBA")))
    return meta, by_pattern


def test_vertices(w, h):
    """1 = upper terrain at this vertex."""
    v = [[0] * (w + 1) for _ in range(h + 1)]
    for y in range(h + 1):
        for x in range(w + 1):
            blob = math.hypot((x - w * 0.25) / 1.2, y - h * 0.35) < h * 0.22
            band = abs((x - y) - w * 0.25) <= 1.5 and x > w * 0.45
            ring = 2.5 < math.hypot(x - w * 0.78, y - h * 0.7) < 4.0
            v[y][x] = 1 if (blob or band or ring) else 0
    return v


def render(name, w=24, h=14, scale=2):
    meta, tiles = load(name)
    size = meta["tile_size"]["width"]
    v = test_vertices(w, h)
    img = Image.new("RGBA", (w * size, h * size), (0, 0, 0, 255))
    missing = 0
    # Wall / cliff sets (transition_size 1.0) mark the wall face as a third
    # corner value, 2: a lower corner straight below an upper one.
    cliff = any(2 in k for k in tiles)
    if cliff:
        v = [[2 if (cliff and v[y][x] == 0 and y > 0 and v[y - 1][x] == 1) else v[y][x]
              for x in range(w + 1)] for y in range(h + 1)]

    def at(x, y):
        return v[y][x] if 0 <= y <= h else 255

    for y in range(h):
        for x in range(w):
            key = (v[y][x], v[y][x + 1], v[y + 1][x], v[y + 1][x + 1])
            options = tiles.get(key)
            if not options and 2 in key:
                # A diagonal wall face has no tile (wall faces only drop
                # straight down): step it, treating face corners as floor
                # or wall top, whichever exists.
                import itertools
                spots = [i for i, c in enumerate(key) if c == 2]
                for fill in itertools.product((0, 1), repeat=len(spots)):
                    alt = list(key)
                    for i, f in zip(spots, fill):
                        alt[i] = f
                    if tuple(alt) in tiles:
                        options = tiles[tuple(alt)]
                        break
            if not options:
                missing += 1
                continue

            def score(opt):
                (above, below), _ = opt
                want = [(above, y - 1), (below, y + 2)]
                return sum(1 for row, yy in want for i in range(2)
                           if row[i] != 255 and row[i] != at(x + i, yy))

            best = min(score(o) for o in options)
            pool = [o for o in options if score(o) == best]
            img.alpha_composite(pool[(x * 7 + y * 3) % len(pool)][1], (x * size, y * size))
    img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    path = os.path.join(RAW, f"preview_{name}.png")
    img.save(path)
    print(name, "->", path, "missing cells:", missing)
    return path


def sheet(name, scale=3):
    meta, _ = load(name)
    files = [t["file"] for t in meta["tiles"]]
    size = meta["tile_size"]["width"]
    cols = 8 if len(files) > 16 else 4
    rows = math.ceil(len(files) / cols)
    img = Image.new("RGBA", (cols * (size + 2), rows * (size + 2)), (40, 40, 40, 255))
    for i, f in enumerate(files):
        img.alpha_composite(Image.open(os.path.join(TILES, name, f)).convert("RGBA"), ((i % cols) * (size + 2), (i // cols) * (size + 2)))
    img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    path = os.path.join(RAW, f"sheet_{name}.png")
    img.save(path)
    return path


if __name__ == "__main__":
    names = sys.argv[1:] or sorted(os.listdir(TILES))
    for n in names:
        sheet(n)
        render(n)
