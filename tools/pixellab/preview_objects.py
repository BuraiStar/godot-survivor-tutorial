"""Contact sheet of the 8-direction stage obstacles: one row per object,
columns in compass order, on a dark floor colour, scaled 2x.

    python3 tools/pixellab/preview_objects.py -> tools/pixellab/stage/objects_sheet.png
"""
import os

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OBJ = os.path.join(ROOT, "assets", "environment", "stage", "objects")
OUT = os.path.join(os.path.dirname(__file__), "stage", "objects_sheet.png")
DIRS = ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]

names = sorted(n for n in os.listdir(OBJ) if os.path.isdir(os.path.join(OBJ, n)))
cell, label = 96, 110
sheet = Image.new("RGBA", (label + cell * 8, 18 + cell * len(names)), (28, 26, 40, 255))
d = ImageDraw.Draw(sheet)
for c, name in enumerate(DIRS):
    d.text((label + c * cell + 4, 4), name, fill=(200, 200, 210))
for r, name in enumerate(names):
    y = 18 + r * cell
    d.text((4, y + cell // 2 - 6), name, fill=(230, 220, 190))
    for c, direction in enumerate(DIRS):
        p = os.path.join(OBJ, name, direction + ".png")
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert("RGBA")
        s = min(1.0, (cell - 4) / max(im.size)) if max(im.size) > cell else 1.0
        im = im.resize((int(im.width * s), int(im.height * s)), Image.NEAREST)
        sheet.alpha_composite(im, (label + c * cell + (cell - im.width) // 2, y + (cell - im.height) // 2))
sheet = sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST)
sheet.save(OUT)
print(OUT, len(names), "objects")
