"""Female pose study: gesture -> simple forms -> refined line art.

Run from the project root:  python3 tools/pose_study/make_poses.py
Writes tools/pose_study/poses.png.

Method (as in "how to draw model poses" sheets):
  1. Gesture: a line of action through head, spine and weight leg, then a
     stick skeleton with joints.
  2. Simple forms: head oval, ribcage egg, pelvis oval, breasts as spheres,
     limbs as tapered cylinders, joints as spheres.
  3. Refine: the forms are merged with smooth unions of signed distance
     fields, so waist, hips and shoulders flow into one contour. The line
     art is traced from that, heavier on the side away from the light.

Proportions: 7.5 heads. Crotch at half height (3.75), knees halfway down
the legs, elbows at the waist, wrists at the crotch, shoulders ~1.7 heads
wide, waist ~1.1, hips ~1.7.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
HU = 80                       # pixels per head unit
FW, FH = 3.4, 8.6             # figure cell in head units
Y0 = -0.9                     # top of the cell in head units
SS = 2                        # supersampling for the line art
INK = (40, 32, 52)
PAPER = (251, 248, 241)


# ------------------------------------------------------------------ SDFs

def grid(scale):
    w, h = int(FW * HU * scale), int(FH * HU * scale)
    xs = (np.arange(w) + 0.5) / (HU * scale) - FW / 2
    ys = (np.arange(h) + 0.5) / (HU * scale) + Y0
    return np.meshgrid(xs, ys)


def sd_circle(X, Y, c, r):
    return np.hypot(X - c[0], Y - c[1]) - r


def sd_ellipse(X, Y, c, rx, ry, ang=0.0):
    ca, sa = math.cos(ang), math.sin(ang)
    x, y = X - c[0], Y - c[1]
    lx, ly = x * ca + y * sa, -x * sa + y * ca
    k = np.hypot(lx / rx, ly / ry)
    return (k - 1) * min(rx, ry)


def sd_round_cone(X, Y, a, b, r1, r2):
    """Capsule whose radius goes from r1 at a to r2 at b (exact)."""
    bax, bay = b[0] - a[0], b[1] - a[1]
    l2 = bax * bax + bay * bay
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    pax, pay = X - a[0], Y - a[1]
    y = pax * bax + pay * bay
    z = y - l2
    qx, qy = pax * l2 - bax * y, pay * l2 - bay * y
    x2 = qx * qx + qy * qy
    y2 = y * y * l2
    z2 = z * z * l2
    k = math.copysign(1, rr) * rr * rr * x2 if rr != 0 else np.zeros_like(x2)
    d_mid = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - r1
    d_b = np.sqrt(x2 + z2) * il2 - r2
    d_a = np.sqrt(x2 + y2) * il2 - r1
    return np.where(np.sign(z) * a2 * z2 > k, d_b, np.where(np.sign(y) * a2 * y2 < k, d_a, d_mid))


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


# ----------------------------------------------------------------- poses
# Joints in head units, x right, y down (0 = top of the head).

def P(**kw):
    return kw


POSES = {
    "Standing": P(
        head=(0.04, 0.5), chin=(0.08, 0.98), neck=(0.05, 1.25),
        shL=(-0.8, 1.5), shR=(0.84, 1.38), chest=(0.02, 1.95), waist=(-0.03, 2.75), pelvis=(-0.06, 3.3),
        hipL=(-0.5, 3.36), hipR=(0.4, 3.56),
        kneeL=(-0.28, 5.55), ankleL=(0.0, 7.2), toeL=(0.12, 7.5),
        kneeR=(0.5, 5.62), ankleR=(0.72, 7.16), toeR=(0.92, 7.46),
        elL=(-1.0, 2.75), wrL=(-1.04, 3.72), hdL=(-1.06, 4.4),
        elR=(1.04, 2.6), wrR=(1.16, 3.52), hdR=(1.22, 4.18),
        behind=["armL"], hair="long"),
    "Hand on hip": P(
        head=(-0.02, 0.5), chin=(-0.06, 0.98), neck=(0.0, 1.25),
        shL=(-0.84, 1.38), shR=(0.8, 1.5), chest=(0.0, 1.95), waist=(0.04, 2.75), pelvis=(0.1, 3.3),
        hipL=(-0.36, 3.54), hipR=(0.56, 3.36),
        kneeL=(-0.38, 5.62), ankleL=(-0.28, 7.18), toeL=(-0.42, 7.48),
        kneeR=(0.36, 5.55), ankleR=(0.06, 7.2), toeR=(0.14, 7.5),
        elL=(-1.0, 2.66), wrL=(-1.02, 3.62), hdL=(-1.02, 4.3),
        elR=(1.42, 2.5), wrR=(0.92, 3.02), hdR=(0.6, 3.22),
        behind=[], hair="long"),
    "Walking": P(
        head=(0.14, 0.5), chin=(0.22, 0.98), neck=(0.1, 1.25),
        shL=(-0.62, 1.44), shR=(0.7, 1.42), chest=(0.08, 1.95), waist=(0.02, 2.75), pelvis=(0.0, 3.3),
        hipL=(-0.42, 3.42), hipR=(0.4, 3.48),
        kneeL=(-0.42, 5.55), ankleL=(-0.76, 7.06), toeL=(-0.6, 7.5),
        kneeR=(0.62, 5.42), ankleR=(0.82, 7.18), toeR=(1.16, 7.32),
        elL=(-0.6, 2.72), wrL=(-0.18, 3.5), hdL=(0.02, 4.1),
        elR=(0.96, 2.66), wrR=(1.28, 3.5), hdR=(1.36, 4.12),
        behind=["legL", "armR"], hair="long"),
    "Arms up": P(
        head=(0.0, 0.5), chin=(0.02, 0.98), neck=(0.0, 1.25),
        shL=(-0.8, 1.42), shR=(0.8, 1.46), chest=(0.0, 1.95), waist=(0.05, 2.75), pelvis=(0.06, 3.3),
        hipL=(-0.38, 3.5), hipR=(0.5, 3.4),
        kneeL=(0.12, 5.56), ankleL=(0.46, 7.2), toeL=(0.62, 7.5),
        kneeR=(0.32, 5.55), ankleR=(0.04, 7.2), toeR=(0.12, 7.5),
        elL=(-1.12, 0.68), wrL=(-0.5, -0.02), hdL=(-0.2, -0.34),
        elR=(1.12, 0.7), wrR=(0.5, 0.0), hdR=(0.2, -0.32),
        behind=["legL"], hair="long"),
}


def add(a, b, k=1.0):
    return (a[0] + b[0] * k, a[1] + b[1] * k)


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def norm(v):
    l = math.hypot(*v) or 1
    return (v[0] / l, v[1] / l)


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def forms(j):
    """The simple forms of a pose. Each group is a list of primitives;
    a primitive is (kind, args) for both drawing and SDF evaluation."""
    up = norm(sub(j["neck"], j["waist"]))
    ang_chest = math.atan2(up[0], -up[1])
    hip_v = sub(j["hipR"], j["hipL"])
    ang_hip = math.atan2(hip_v[1], hip_v[0])
    perp = (-up[1], up[0])           # across the chest, towards screen right
    chest = j["chest"]
    g = {}
    g["head"] = [("ellipse", (j["head"], 0.4, 0.48, 0.0)),
                 ("cone", (j["head"], j["chin"], 0.34, 0.1))]
    g["torso"] = [
        ("cone", (add(j["neck"], (0, -0.2)), j["neck"], 0.15, 0.17)),
        ("ellipse", (add(chest, up, -0.05), 0.6, 0.72, ang_chest)),
        ("circle", (add(add(chest, up, -0.22), perp, -0.3), 0.25)),
        ("circle", (add(add(chest, up, -0.22), perp, 0.3), 0.25)),
        ("cone", (chest, j["waist"], 0.5, 0.42)),
        ("cone", (j["waist"], j["pelvis"], 0.42, 0.62)),
        ("ellipse", (j["pelvis"], 0.8, 0.52, ang_hip)),
        ("circle", (j["shL"], 0.18)), ("circle", (j["shR"], 0.18)),
        # Trapezius: the slope from the neck down to each shoulder.
        ("cone", (add(j["neck"], (0, 0.1)), add(j["shL"], (0.05, 0.06)), 0.14, 0.13)),
        ("cone", (add(j["neck"], (0, 0.1)), add(j["shR"], (-0.05, 0.06)), 0.14, 0.13)),
    ]
    for s in "LR":
        hip, knee, ank, toe = j["hip" + s], j["knee" + s], j["ankle" + s], j["toe" + s]
        mid = lerp(hip, knee, 0.42)
        calf = lerp(knee, ank, 0.3)
        g["leg" + s] = [
            ("cone", (hip, mid, 0.37, 0.3)),
            ("cone", (mid, knee, 0.3, 0.17)),
            ("cone", (knee, calf, 0.17, 0.2)),
            ("cone", (calf, ank, 0.2, 0.09)),
            ("cone", (add(ank, (0, 0.04)), toe, 0.1, 0.055)),
        ]
        sh, el, wr, hd = j["sh" + s], j["el" + s], j["wr" + s], j["hd" + s]
        g["arm" + s] = [
            ("cone", (sh, el, 0.16, 0.11)),
            ("cone", (el, wr, 0.115, 0.075)),
            ("cone", (wr, lerp(wr, hd, 0.55), 0.085, 0.1)),
            ("cone", (lerp(wr, hd, 0.55), hd, 0.1, 0.055)),
        ]
    return g


def eval_prim(X, Y, prim):
    kind, a = prim
    if kind == "circle":
        return sd_circle(X, Y, a[0], a[1])
    if kind == "ellipse":
        return sd_ellipse(X, Y, *a)
    return sd_round_cone(X, Y, *a)


def group_sdf(X, Y, prims, k):
    d = None
    for p in prims:
        e = eval_prim(X, Y, p)
        d = e if d is None else smin(d, e, k)
    return d


def hair_sdf(X, Y, j, style):
    head = j["head"]
    d = sd_ellipse(X, Y, add(head, (0.0, -0.06)), 0.47, 0.5)
    if style == "long":
        back = smin(sd_round_cone(X, Y, add(head, (-0.2, 0.1)), add(j["shL"], (0.05, 0.9)), 0.42, 0.22),
                    sd_round_cone(X, Y, add(head, (0.2, 0.1)), add(j["shR"], (-0.05, 0.9)), 0.42, 0.22), 0.2)
        d = smin(d, back, 0.25)
    return d


# ---------------------------------------------------------------- drawing

def to_px(p, scale=1):
    return ((p[0] + FW / 2) * HU * scale, (p[1] - Y0) * HU * scale)


def gesture_panel(j):
    img = Image.new("RGB", (int(FW * HU), int(FH * HU)), PAPER)
    d = ImageDraw.Draw(img)
    # Line of action: head -> spine -> weight leg (whichever ankle is
    # nearer under the neck).
    weight = "L" if abs(j["ankleL"][0] - j["neck"][0]) < abs(j["ankleR"][0] - j["neck"][0]) else "R"
    curve = [j["head"], j["neck"], j["chest"], j["waist"], j["pelvis"], j["hip" + weight], j["knee" + weight],
             j["ankle" + weight]]
    d.line([to_px(p) for p in curve], fill=(214, 80, 80), width=4, joint="curve")
    bones = [("neck", "chest"), ("chest", "waist"), ("waist", "pelvis"), ("shL", "shR"), ("hipL", "hipR"),
             ("head", "neck")]
    for s in "LR":
        bones += [("sh" + s, "el" + s), ("el" + s, "wr" + s), ("wr" + s, "hd" + s), ("hip" + s, "knee" + s),
                  ("knee" + s, "ankle" + s), ("ankle" + s, "toe" + s)]
    for a, b in bones:
        d.line([to_px(j[a]), to_px(j[b])], fill=(90, 110, 170), width=2)
    for k in ("shL", "shR", "elL", "elR", "wrL", "wrR", "hipL", "hipR", "kneeL", "kneeR", "ankleL", "ankleR"):
        x, y = to_px(j[k])
        d.ellipse([x - 5, y - 5, x + 5, y + 5], outline=(90, 110, 170), width=2)
    x, y = to_px(j["head"])
    d.ellipse([x - 0.4 * HU, y - 0.48 * HU, x + 0.4 * HU, y + 0.48 * HU], outline=(90, 110, 170), width=2)
    guides(d)
    return img


def guides(d):
    for i in range(9):
        y = (i - Y0) * HU
        d.line([(4, y), (14, y)], fill=(200, 150, 150), width=1)
    for y, c in ((3.75, (90, 130, 220)), (5.6, (90, 130, 220))):
        py = (y - Y0) * HU
        d.line([(0, py), (FW * HU, py)], fill=c + (), width=1)


def forms_panel(j, g):
    img = Image.new("RGB", (int(FW * HU), int(FH * HU)), PAPER)
    d = ImageDraw.Draw(img)
    col = (110, 120, 170)
    for name, prims in g.items():
        for kind, a in prims:
            if kind == "circle":
                (cx, cy), r = to_px(a[0]), a[1] * HU
                d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=col, width=2)
            elif kind == "ellipse":
                c, rx, ry, ang = a
                pts = []
                for i in range(48):
                    t = i / 48 * math.tau
                    x, y = rx * math.cos(t), ry * math.sin(t)
                    pts.append(to_px((c[0] + x * math.cos(ang) - y * math.sin(ang),
                                      c[1] + x * math.sin(ang) + y * math.cos(ang))))
                d.polygon(pts, outline=col)
            else:
                pa, pb, r1, r2 = a
                v = norm(sub(pb, pa))
                n = (-v[1], v[0])
                quad = [add(pa, n, r1), add(pb, n, r2), add(pb, n, -r2), add(pa, n, -r1)]
                d.polygon([to_px(p) for p in quad], outline=col)
                for c, r in ((pa, r1), (pb, r2)):
                    cx, cy = to_px(c)
                    d.ellipse([cx - r * HU, cy - r * HU, cx + r * HU, cy + r * HU], outline=col)
    guides(d)
    return img


def line_panel(j, g):
    """Trace the smooth-union silhouettes. A group's edge is drawn where no
    group in front of it covers it; lines thicken on the shadow side."""
    X, Y = grid(SS)
    px_per_unit = HU * SS
    ppu = px_per_unit
    torso = group_sdf(X, Y, g["torso"], 0.14)
    limbs = {n: group_sdf(X, Y, g[n], 0.08) for n in ("armL", "armR", "legL", "legR")}
    head = group_sdf(X, Y, g["head"], 0.1)
    hairback = hair_sdf(X, Y, j, j["hair"])
    crown = smin(sd_ellipse(X, Y, add(j["head"], (0, -0.12)), 0.46, 0.42),
                 sd_ellipse(X, Y, add(j["head"], (-0.3, 0.12)), 0.16, 0.3), 0.1)
    face_cut = sd_ellipse(X, Y, add(j["head"], (0.04, 0.26)), 0.36, 0.34)
    crown = np.maximum(crown, -face_cut)
    # One body silhouette: legs blend into the pelvis, arms into the
    # shoulders, so joins flow instead of showing tube ends.
    body = torso
    for n in ("legL", "legR"):
        body = smin(body, limbs[n], 0.12)
    for n in ("armL", "armR"):
        body = smin(body, limbs[n], 0.05)
    front = [n for n in ("legL", "legR", "armL", "armR") if n not in j["behind"]]
    behind = [n for n in ("armL", "armR", "legL", "legR") if n in j["behind"]]
    # Draw order for coverage: hair back, body, head, crown, front limbs.
    layers = [("hairback", hairback), ("body", body), ("head", head), ("crown", crown)]
    cover_torso = torso
    light = np.array([-0.6, -0.8])
    ink = np.zeros(X.shape)

    def stroke(dist, covered, keep=None):
        nonlocal ink
        d = dist * ppu
        gy, gx = np.gradient(d)
        gl = np.hypot(gx, gy) + 1e-6
        shade = np.clip(-(gx / gl * light[0] + gy / gl * light[1]), 0, 1)
        width = (1.4 + 2.2 * shade) * SS
        a = np.clip(width / 2 - np.abs(d) + 0.5, 0, 1) * ~covered
        if keep is not None:
            a = a * keep
        ink = np.maximum(ink, a)

    def in_front_of(idx_layer, extra=()):
        m = np.zeros(X.shape, bool)
        for _, d in layers[idx_layer + 1:]:
            m |= d < 0
        for d in extra:
            m |= d < 0
        return m

    front_cover = [limbs[n] for n in front]
    for i, (name, d) in enumerate(layers):
        stroke(d, in_front_of(i, front_cover if name != "crown" else front_cover))
    # A limb's own line, away from where it joins the body: shows where an
    # arm crosses the body or a leg crosses the other leg.
    for n in behind + front:
        root = j["sh" + n[-1]] if n.startswith("arm") else j["hip" + n[-1]]
        reach = 0.32 if n.startswith("arm") else 0.75
        far = np.hypot(X - root[0], Y - root[1]) > reach
        covers = [limbs[m] for m in front if front.index(m) > (front.index(n) if n in front else -1)]
        if n in behind:
            covers = covers + [cover_torso, head]
        cov = np.zeros(X.shape, bool)
        for c in covers:
            cov |= c < 0
        stroke(limbs[n], cov, keep=far)
    # Face: eyes, brows, nose, mouth as small strokes.
    img = Image.new("RGB", X.shape[::-1], PAPER)
    arr = np.array(img).astype(float)
    for c in range(3):
        arr[..., c] = arr[..., c] * (1 - ink) + INK[c] * ink
    img = Image.fromarray(arr.astype(np.uint8))
    d = ImageDraw.Draw(img)
    hx, hy = j["head"]
    look = 1 if j["chin"][0] >= hx else -1
    for ex in (-0.17, 0.17):
        cx, cy = to_px((hx + ex + 0.05 * look, hy + 0.14), SS)
        d.ellipse([cx - 0.07 * HU * SS, cy - 0.06 * HU * SS, cx + 0.07 * HU * SS, cy + 0.09 * HU * SS],
                  outline=INK, width=2 * SS)
        d.arc([cx - 0.09 * HU * SS, cy - 0.16 * HU * SS, cx + 0.09 * HU * SS, cy - 0.02 * HU * SS], 200, 340,
              fill=INK, width=2 * SS)
    mx, my = to_px((hx + 0.06 * look, hy + 0.4), SS)
    d.line([(mx - 0.06 * HU * SS, my), (mx + 0.06 * HU * SS, my)], fill=INK, width=2 * SS)
    # Light form hints, as in the refine step: collarbones, bust, navel,
    # hip lines, knees.
    hint = (150, 138, 160)
    w = max(1, int(1.6 * SS))
    def L(a, b):
        d.line([to_px(a, SS), to_px(b, SS)], fill=hint, width=w)
    nk = j["neck"]
    for s_ in "LR":
        sh = j["sh" + s_]
        L(add(nk, (0.06 if s_ == "R" else -0.06, 0.14)), lerp(nk, sh, 0.7))
    for kind, a in g["torso"][2:4]:
        (cx, cy), r = to_px(a[0], SS), a[1] * HU * SS
        d.arc([cx - r, cy - r, cx + r, cy + r], 25, 155, fill=hint, width=w)
    nav = lerp(j["waist"], j["pelvis"], 0.35)
    L(nav, add(nav, (0, 0.07)))
    crotch = add(j["pelvis"], (0, 0.45))
    for s_ in "LR":
        hip = j["hip" + s_]
        L(lerp(hip, crotch, 0.25), lerp(hip, crotch, 0.8))
        kn = j["knee" + s_]
        (cx, cy) = to_px(kn, SS)
        r = 0.12 * HU * SS
        d.arc([cx - r, cy - r, cx + r, cy + r], 200, 340, fill=hint, width=w)
    img = img.resize((int(FW * HU), int(FH * HU)), Image.LANCZOS)
    guides(ImageDraw.Draw(img))
    return img


def main():
    cells = []
    for name, j in POSES.items():
        g = forms(j)
        cells.append((name, [gesture_panel(j), forms_panel(j, g), line_panel(j, g)]))
    cw, ch = int(FW * HU), int(FH * HU)
    cols = 2
    rows = math.ceil(len(cells) / cols)
    sheet = Image.new("RGB", (cols * (3 * cw + 40) + 20, rows * (ch + 50) + 20), (236, 230, 220))
    d = ImageDraw.Draw(sheet)
    for i, (name, panels) in enumerate(cells):
        ox = 20 + (i % cols) * (3 * cw + 40)
        oy = 20 + (i // cols) * (ch + 50)
        d.text((ox, oy), f"{i + 1}. {name}   1 gesture / 2 simple forms / 3 refine", fill=(60, 50, 70))
        for k, p in enumerate(panels):
            sheet.paste(p, (ox + k * cw, oy + 20))
    sheet.save(os.path.join(HERE, "poses.png"))
    print("ok", sheet.size)


if __name__ == "__main__":
    main()
