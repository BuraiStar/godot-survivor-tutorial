"""Cuts a ring-eruption VFX sheet into back and front layers.
The ground ring (an ellipse band) is cut at CUT row. Everything above the
ring (fountains, rocks) is assigned by where it rises from: each vertical
run of pixels in a column goes with its lowest pixel (its root on the
ground): root at or below CUT -> front, else back."""
import json, sys
import numpy as np
from PIL import Image
src_png, src_json, out_base, cx, cy, rx, ry, cut = sys.argv[1:9]
cx, cy, rx, ry, cut = float(cx), float(cy), float(rx), float(ry), int(cut)
d = json.load(open(src_json)); sh = np.array(Image.open(src_png).convert('RGBA'))
back = sh.copy(); front = sh.copy()
fr = d['frames']; fr = fr if isinstance(fr, list) else list(fr.values())
GAP = 2
for f in fr:
    x0, y0, w, h = f['frame']['x'], f['frame']['y'], f['frame']['w'], f['frame']['h']
    a = sh[y0:y0+h, x0:x0+w, 3] > 0
    ys, xs = np.mgrid[0:h, 0:w]
    e = ((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2
    band = a & (np.abs(e - 1.0) < 0.45)
    is_front = np.zeros((h, w), bool)
    is_front |= band & (ys >= cut)
    rest = a & ~band
    for x in range(w):
        col = rest[:, x]
        y = h - 1
        while y >= 0:
            if not col[y]:
                y -= 1; continue
            bottom = y
            gap = 0
            while y >= 0 and (col[y] or gap < GAP):
                gap = 0 if col[y] else gap + 1
                y -= 1
            top = y + 1
            # the run's root: its bottom, or the ring band just under it
            root = bottom
            below = np.where(band[bottom:min(bottom + 4, h), x])[0]
            if len(below):
                root = bottom + below[0]
            if root >= cut:
                is_front[top:bottom + 1, x] |= col[top:bottom + 1]
    bm = back[y0:y0+h, x0:x0+w]; fm = front[y0:y0+h, x0:x0+w]
    bm[is_front] = 0
    fm[a & ~is_front] = 0
Image.fromarray(back).save(out_base + '_back.png'); Image.fromarray(front).save(out_base + '_front.png')
print('done', out_base)
# Used for the Super Slam looks (ellipse centre x y, radii x y, cut row; the
# raw sheets are the PixelLab downloads, jobs in tools/pixellab/vfx):
#   super_slam (C):         47.5 64 31.5 15 61
#   super_slam_spikes (A):  48 59 38 20 56
#   super_slam_pillars (B): 47 60 34 19 57
