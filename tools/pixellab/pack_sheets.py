"""Packs PixelLab animation frames into sprite sheets the game reads.

Run from the project root:  python3 tools/pixellab/pack_sheets.py

Frames live in tools/pixellab/raw/<sheet>/<animation>_NN.png (made with
PixelLab: generate-with-style-v2 using the witch's frames as the style
reference, then animate-with-text-v3; see pixellab_api.py).
Each sheet becomes assets/characters/enemies/<sheet>.png + .json: one row
per animation, in the same Aseprite JSON layout as the witch's sheet, so
HeroAnimator plays it. Edit the JSON to change frames, priority or
interruptible, exactly like the witch.
"""
import glob
import json
import os
import re

from PIL import Image

RAW = "tools/pixellab/raw"
OUT = "assets/characters/enemies"

# sheet -> animations in row order, and which way the art faces.
SHEETS = {
    "skeleton_minion": {"anims": ["idle", "walk", "attack"], "faces_left": True},
    "skeleton": {"anims": ["idle", "walk", "attack"], "faces_left": False},
    "zombie": {"anims": ["move", "attack"], "faces_left": False},
    "bone": {"anims": ["spin"], "faces_left": False},
}
FRAME_MS = {"attack": 80, "spin": 60}  # default 100 ms
PRIORITY = {"attack": 10}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, spec in SHEETS.items():
        rows = []
        for anim in spec["anims"]:
            files = sorted(glob.glob(f"{RAW}/{name}/{anim}_*.png"),
                           key=lambda f: int(re.findall(r"_(\d+)\.png$", f)[0]))
            rows.append((anim, [Image.open(f).convert("RGBA") for f in files]))
        w, h = rows[0][1][0].size
        cols = max(len(frames) for _, frames in rows)
        sheet = Image.new("RGBA", (cols * w, len(rows) * h), (0, 0, 0, 0))
        frames_json, tags, index = [], [], 0
        for r, (anim, frames) in enumerate(rows):
            start = index
            for c, im in enumerate(frames):
                sheet.paste(im, (c * w, r * h))
                frames_json.append({
                    "filename": f"{anim} {c}",
                    "frame": {"x": c * w, "y": r * h, "w": w, "h": h},
                    "duration": FRAME_MS.get(anim, 100),
                })
                index += 1
            tag = {"name": anim, "from": start, "to": index - 1, "direction": "forward"}
            if anim in PRIORITY:
                tag["priority"] = PRIORITY[anim]
                tag["interruptible"] = True
            tags.append(tag)
        sheet.save(f"{OUT}/{name}.png")
        data = {
            "frames": frames_json,
            "meta": {"app": "tools/pixellab/pack_sheets.py", "image": f"{name}.png",
                     "size": {"w": sheet.width, "h": sheet.height},
                     "frameTags": tags, "facesLeft": spec["faces_left"]},
        }
        with open(f"{OUT}/{name}.json", "w") as f:
            json.dump(data, f, indent=1)
        print(name, sheet.size, [t["name"] for t in tags])


if __name__ == "__main__":
    main()
