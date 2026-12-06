"""One witch design rendered in six pixel-art styles, to pick a direction.

Run from the project root:  python3 tools/make_witch_styles.py
Writes tools/witch_styles/<style>.png (64x64, game-ready) and a comparison
sheet tools/witch_styles/sheet.png.

The design is built like a GBA tactics battle sprite: drawn at a native
32x32 (head about a quarter of the height), a cape sweeping out to both
sides into a wide triangle, long hair down the back, wand raised in the
front hand and a blue flame over the back hand.

Every style starts from the same material map (which part each pixel
belongs to), so they differ only in how it is rendered.
"""
import os

import numpy as np
from PIL import Image, ImageDraw

OUT = "tools/witch_styles"
N = 32  # native size

# ------------------------------------------------------------- materials
# name: (light, mid, dark) ; order of the list = z order (later is in front)
MATERIALS = {
    "hair": ((86, 80, 122), (54, 48, 82), (30, 26, 50)),
    "cape": ((108, 140, 236), (62, 88, 196), (36, 48, 128)),
    "lining": ((206, 222, 255), (160, 186, 244), (110, 134, 210)),
    "dress": ((255, 255, 255), (222, 224, 240), (170, 172, 210)),
    "trim": ((150, 196, 255), (90, 140, 230), (54, 90, 180)),
    "gold": ((255, 232, 140), (232, 188, 76), (170, 120, 40)),
    "boot": ((120, 110, 150), (80, 72, 108), (50, 44, 72)),
    "skin": ((255, 236, 226), (250, 214, 196), (222, 164, 150)),
    "wand": ((250, 248, 255), (214, 210, 230), (150, 146, 176)),
    "flame": ((220, 240, 255), (110, 180, 255), (50, 110, 240)),
}
IDS = {name: i + 1 for i, name in enumerate(MATERIALS)}
NAMES = {v: k for k, v in IDS.items()}
GLOWS = {"flame", "wand"}  # never get black inner lines
ACCENTS = {"trim", "gold"}  # small accents: they don't cut black lines into what's behind


def design(scale=1):
    """Paint the material map. Coordinates are native; scale=2 redraws the
    same shapes at 64x64 for the hi-res style."""
    size = N * scale
    img = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(img)

    def S(pts):
        return [(x * scale, y * scale) for x, y in pts]

    def poly(mat, pts):
        d.polygon(S(pts), fill=IDS[mat])

    def rect(mat, x0, y0, x1, y1):
        d.rectangle([x0 * scale, y0 * scale, x1 * scale + scale - 1, y1 * scale + scale - 1], fill=IDS[mat])

    def line(mat, pts, w):
        d.line(S(pts), fill=IDS[mat], width=w * scale)

    # Long hair falling down her back.
    poly("hair", [(10, 3), (15, 1), (19, 2), (16, 9), (15, 15), (13, 21), (9, 22), (7, 17), (8, 8)])
    # Cape, sweeping out to both sides; lining shows on the inner edges.
    poly("cape", [(14, 10), (10, 12), (7, 17), (4, 23), (1, 29), (5, 31), (9, 27), (12, 19), (15, 13)])
    poly("cape", [(20, 10), (25, 12), (27, 17), (29, 23), (31, 29), (27, 31), (24, 26), (22, 17), (20, 13)])
    poly("lining", [(12, 16), (13, 15), (11, 24), (9, 28), (7, 30), (6, 29), (9, 25)])
    poly("lining", [(23, 16), (24, 21), (26, 27), (28, 30), (26, 30), (24, 26)])
    # Dress: fitted bodice, skirt to the ankles, boots peeking out.
    rect("boot", 14, 29, 16, 31)
    rect("boot", 19, 29, 21, 31)
    poly("dress", [(15, 16), (21, 16), (24, 29), (12, 29)])
    poly("dress", [(15, 10), (21, 10), (21, 16), (15, 16)])
    rect("trim", 12, 29, 24, 29)
    rect("trim", 15, 16, 21, 16)
    rect("gold", 17, 16, 18, 16)
    # Mantle collar over the shoulders with a gold clasp.
    poly("cape", [(11, 12), (15, 10), (21, 10), (25, 12), (21, 13), (18, 12), (14, 13)])
    rect("gold", 17, 11, 18, 11)
    # Back hand out at the cape's edge, the flame floating above it.
    line("dress", [(10, 15), (7, 19)], 2)
    rect("skin", 5, 19, 6, 20)
    poly("flame", [(3, 18), (3, 15), (5, 16), (5, 12), (7, 15), (8, 14), (8, 18)])
    # Neck and face, turned three-quarters to the right.
    rect("skin", 17, 9, 18, 10)
    poly("skin", [(15, 4), (21, 4), (22, 6), (23, 8), (22, 9), (20, 10), (17, 10), (15, 8)])
    # Hair over the top with a parted fringe.
    poly("hair", [(12, 3), (14, 1), (19, 1), (22, 3), (22, 5), (21, 4), (20, 5), (19, 4), (17, 6), (16, 9), (14, 10),
                  (12, 7)])
    # Front arm raised with the wand.
    line("dress", [(21, 12), (24, 15)], 2)
    rect("skin", 24, 13, 25, 14)
    line("wand", [(25, 13), (29, 7)], 1)
    return np.array(img)


# Hand-placed details on top of the material map (native coords):
# eyes, mouth, fold lines, sparkles.
HAIR_SHEEN = (110, 104, 150)
HAIR_STRAND = (30, 26, 50)
DETAILS = [
    # Eyes: near eye two pixels tall with a catch-light, far eye by the nose.
    ((19, 6), (60, 100, 230)), ((19, 7), (24, 40, 140)), ((20, 6), (250, 250, 255)),
    ((22, 6), (40, 70, 200)),
    ((19, 5), (30, 26, 50)), ((20, 5), (30, 26, 50)), ((22, 5), (30, 26, 50)),
    ((18, 7), (240, 180, 170)),                       # blush
    ((21, 9), (200, 120, 120)),                       # mouth
    ((23, 7), (236, 190, 176)),                       # nose
    # Hair: a sheen band across the crown, strands down the back.
    ((14, 2), HAIR_SHEEN), ((15, 2), HAIR_SHEEN), ((16, 2), HAIR_SHEEN), ((18, 2), HAIR_SHEEN),
    ((12, 4), HAIR_SHEEN), ((11, 6), HAIR_SHEEN),
    ((11, 9), HAIR_STRAND), ((11, 10), HAIR_STRAND), ((10, 11), HAIR_STRAND), ((10, 12), HAIR_STRAND),
    ((13, 12), HAIR_STRAND), ((13, 13), HAIR_STRAND), ((12, 14), HAIR_STRAND), ((12, 15), HAIR_STRAND),
    ((10, 16), HAIR_STRAND), ((10, 17), HAIR_STRAND),
    # Flame core.
    ((5, 15), (255, 255, 255)), ((5, 16), (200, 235, 255)), ((6, 16), (200, 235, 255)), ((4, 17), (200, 235, 255)),
]
FOLDS = [((16, 19), (14, 28)), ((19, 18), (19, 28)), ((21, 19), (23, 28))]
SPARKLES = [(30, 6), (27, 4), (31, 10)]


# ---------------------------------------------------------------- helpers

def neighbours(m, x, y):
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        nx, ny = x + dx, y + dy
        yield dx, dy, (m[ny, nx] if 0 <= nx < m.shape[1] and 0 <= ny < m.shape[0] else 0)


def tone_of(m, x, y, ramp=3):
    """Pixel tone from its position in its part: top-left edge lit,
    bottom-right edge in shadow."""
    me = m[y, x]
    lit = any(v != me for dx, dy, v in neighbours(m, x, y) if dx < 0 or dy < 0)
    dark = any(v != me for dx, dy, v in neighbours(m, x, y) if dx > 0 or dy > 0)
    # Second band of shadow a pixel further in for 4-tone styles.
    if ramp >= 4 and not dark:
        x2, y2 = min(x + 2, m.shape[1] - 1), min(y + 2, m.shape[0] - 1)
        if m[y2, x] != me or m[y, x2] != me:
            return "dark2"
    if dark and not lit:
        return "dark"
    if lit and not dark:
        return "light"
    return "mid"


def colour(mat, tone, palette=None):
    lt, md, dk = (palette or MATERIALS)[mat]
    return {"light": lt, "mid": md, "dark": dk,
            "dark2": tuple((a + b) // 2 for a, b in zip(md, dk))}[tone]


def inner_line(m, x, y, z_order=True):
    """True where this pixel is behind a neighbouring different part."""
    me = m[y, x]
    if NAMES[me] in GLOWS:
        return False
    for _, _, v in neighbours(m, x, y):
        if v and v != me and NAMES[v] not in GLOWS and NAMES[v] not in ACCENTS:
            if _in_front(v, me, m):
                return True
    return False


_FRONT = None


def _in_front(a, b, m):
    # Paint order decides depth: compare first-seen order in the design.
    return _FRONT[a] > _FRONT[b]


def outer_edge(m, x, y):
    return any(v == 0 for _, _, v in neighbours(m, x, y))


def finish(img, scale, m_native, sparkle_colour=(170, 210, 255)):
    px = img.load()
    for (x, y), c in DETAILS:
        for i in range(scale):
            for j in range(scale):
                px[x * scale + i, y * scale + j] = c + (255,)
    for x, y in SPARKLES:
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            X, Y = (x + dx) * scale, (y + dy) * scale
            if 0 <= X < img.width and 0 <= Y < img.height:
                c = (255, 255, 255) if (dx, dy) == (0, 0) else sparkle_colour
                for i in range(scale):
                    for j in range(scale):
                        if 0 <= X + i < img.width and 0 <= Y + j < img.height:
                            px[X + i, Y + j] = c + (255,)
    return img


def draw_folds(img, scale, colour_, width=1):
    d = ImageDraw.Draw(img)
    for a, b in FOLDS:
        d.line([(a[0] * scale, a[1] * scale), (b[0] * scale, b[1] * scale)], fill=colour_ + (255,), width=width)


def up2(img):
    return img.resize((img.width * 2, img.height * 2), Image.NEAREST)


def scale2x(img):
    """EPX / Scale2x: doubles the size while rounding off staircase edges."""
    a = np.array(img)
    h, w = a.shape[:2]
    out = np.zeros((h * 2, w * 2, 4), np.uint8)
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode="edge")
    for y in range(h):
        for x in range(w):
            P = p[y + 1, x + 1]
            A, B, C, D = p[y, x + 1], p[y + 1, x + 2], p[y + 1, x], p[y + 2, x + 1]
            eq = lambda u, v: (u == v).all()
            e = [P.copy() for _ in range(4)]
            if eq(C, A) and not eq(C, D) and not eq(A, B):
                e[0] = A
            if eq(A, B) and not eq(A, C) and not eq(B, D):
                e[1] = B
            if eq(D, C) and not eq(D, B) and not eq(C, A):
                e[2] = C
            if eq(B, D) and not eq(B, A) and not eq(D, C):
                e[3] = D
            out[y * 2, x * 2], out[y * 2, x * 2 + 1] = e[0], e[1]
            out[y * 2 + 1, x * 2], out[y * 2 + 1, x * 2 + 1] = e[2], e[3]
    return Image.fromarray(out, "RGBA")


# ----------------------------------------------------------------- styles

BLACK = (16, 12, 24)


def render(m, ramp=3, outer=BLACK, inner=BLACK, palette=None, selout=False):
    h, w = m.shape
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            v = m[y, x]
            if not v:
                continue
            mat = NAMES[v]
            if outer_edge(m, x, y) and mat not in GLOWS:
                if selout:
                    c = colour(mat, "dark", palette)
                    c = tuple(int(k * 0.55) for k in c)
                else:
                    c = outer
            elif inner and inner_line(m, x, y):
                c = inner if not selout else tuple(int(k * 0.7) for k in colour(mat, "dark", palette))
            else:
                c = colour(mat, tone_of(m, x, y, ramp), palette)
            px[x, y] = c + (255,)
    return img


def style_gba_classic(m):
    """Native 32px, pure black outlines inside and out, 3 tones, doubled."""
    img = render(m)
    draw_folds(img, 1, MATERIALS["dress"][2])
    return up2(finish(img, 1, m))


def style_gba_selout(m):
    """Same pixels, but outlines tinted by the part they surround."""
    img = render(m, selout=True)
    draw_folds(img, 1, MATERIALS["dress"][2])
    return up2(finish(img, 1, m))


def style_smooth(m):
    """Classic, upscaled with Scale2x so diagonals come out smooth."""
    img = render(m)
    draw_folds(img, 1, MATERIALS["dress"][2])
    return scale2x(finish(img, 1, m))


def style_hires(m2):
    """The same shapes redrawn at 64px: 1px black outline, 4 tones."""
    img = render(m2, ramp=4)
    draw_folds(img, 2, MATERIALS["dress"][2])
    return finish(img, 2, m2)


RETRO = {k: (v[0], v[1], v[1]) for k, v in MATERIALS.items()}
RETRO.update({
    "hair": ((60, 56, 92), (36, 32, 60), (36, 32, 60)),
    "cape": ((80, 112, 224), (40, 60, 168), (40, 60, 168)),
    "dress": ((255, 255, 255), (188, 190, 220), (188, 190, 220)),
    "skin": ((255, 220, 200), (232, 170, 150), (232, 170, 150)),
})


def style_retro(m):
    """8-bit: two tones per part, no inner lines, chunky."""
    h, w = m.shape
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            v = m[y, x]
            if not v:
                continue
            mat = NAMES[v]
            if outer_edge(m, x, y) and mat not in GLOWS:
                c = BLACK
            else:
                t = tone_of(m, x, y)
                c = RETRO[mat][0] if t == "light" else RETRO[mat][1]
            px[x, y] = c + (255,)
    return up2(finish(img, 1, m, sparkle_colour=(255, 255, 255)))


MOODY = {
    "hair": ((70, 72, 120), (34, 30, 58), (16, 14, 30)),
    "cape": ((90, 150, 255), (40, 52, 140), (18, 22, 70)),
    "lining": ((170, 210, 255), (96, 120, 200), (50, 62, 130)),
    "dress": ((230, 240, 255), (150, 156, 200), (82, 84, 132)),
    "trim": ((140, 200, 255), (60, 110, 210), (30, 56, 130)),
    "gold": ((255, 226, 140), (190, 140, 60), (110, 70, 30)),
    "boot": ((90, 86, 130), (50, 46, 80), (26, 24, 44)),
    "skin": ((240, 226, 240), (200, 170, 190), (130, 104, 140)),
    "wand": ((240, 248, 255), (170, 176, 210), (90, 90, 130)),
    "flame": ((230, 250, 255), (120, 200, 255), (50, 120, 255)),
}


def style_moody(m):
    """Dark fantasy: deep shadows, everything lit by the blue flame from the
    left as a cold rim light, black outlines."""
    img = render(m, ramp=3, palette=MOODY)
    px = img.load()
    h, w = m.shape
    for y in range(h):
        for x in range(w):
            v = m[y, x]
            if not v or NAMES[v] in GLOWS:
                continue
            # Rim light on left-facing edges near the flame.
            if x > 0 and m[y, x - 1] == 0 and x < 16 and 8 < y < 28:
                px[x, y] = (150, 210, 255, 255)
    draw_folds(img, 1, MOODY["dress"][2])
    img = finish(img, 1, m)
    return up2(img)


STYLES = [
    ("1_gba_classic", "GBA classic", style_gba_classic),
    ("2_gba_coloured_lines", "GBA, coloured lines", style_gba_selout),
    ("3_smooth_2x", "Smoothed 2x", style_smooth),
    ("4_hi_res", "Hi-res 64px", None),
    ("5_retro_8bit", "Retro 8-bit", style_retro),
    ("6_dark_fantasy", "Dark fantasy", style_moody),
]


def main():
    global _FRONT
    os.makedirs(OUT, exist_ok=True)
    m = design(1)
    m2 = design(2)
    # Depth = the order parts were painted in the design (approximated by
    # material order of first appearance going front to back).
    _FRONT = {IDS[n]: i for i, n in enumerate(
        ["hair", "cape", "lining", "boot", "dress", "trim", "gold", "skin", "wand", "flame"])}
    shots = []
    for key, label, fn in STYLES:
        img = style_hires(m2) if fn is None else fn(m)
        img.save(f"{OUT}/{key}.png")
        shots.append((label, img))
    sc, pad = 4, 12
    cell = 64 * sc + pad
    sheet = Image.new("RGBA", (cell * 3 + pad, (cell + 20) * 2 + pad), (110, 128, 140, 255))
    d = ImageDraw.Draw(sheet)
    for i, (label, img) in enumerate(shots):
        x, y = pad + (i % 3) * cell, pad + (i // 3) * (cell + 20)
        big = img.resize((64 * sc, 64 * sc), Image.NEAREST)
        sheet.paste(big, (x, y + 16), big)
        d.text((x, y), f"{i + 1}. {label}", fill=(255, 255, 255, 255))
        small_x = x + 64 * sc - 66
        sheet.paste(img, (small_x, y + 16 + 64 * sc - 66), img)
    sheet.save(f"{OUT}/sheet.png")
    print("wrote", len(shots), "styles")


if __name__ == "__main__":
    main()
