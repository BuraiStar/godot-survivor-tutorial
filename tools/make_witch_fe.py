"""The witch as a hand-placed GBA tactics battle sprite.

Run from the project root:  python3 tools/make_witch_fe.py
Writes tools/witch_fe/witch_fe.png (64x64, native 32x32 doubled) and a
zoomed preview with its palette.

Workflow, as in GBA battle-sprite tutorials:
  1. a base body pose (here our own, not taken from any game),
  2. parts drawn as separate layers - back hair, cape, dress, face and
     front hair, arms, weapon, effects - composed back to front,
  3. one strict palette: 15 colours plus transparent,
  4. a 1px near-black outline round the silhouette and between parts,
  5. hand-placed shading: light from the top-left, a lit edge on the
     upper-left of each mass, shadow on the lower-right and in the folds.
Variants (ascendancies) are meant to be palette swaps plus extra layers.
"""
import os

from PIL import Image

OUT = "tools/witch_fe"
N = 32

# ------------------------------------------------------------- palette (15)
PALETTE = {
    "k": (24, 18, 34),       # outline
    "S": (255, 230, 216),    # skin light
    "s": (240, 186, 164),    # skin
    "t": (196, 124, 118),    # skin shadow / mouth
    "H": (104, 98, 148),     # hair sheen
    "h": (58, 52, 94),       # hair
    "d": (34, 28, 58),       # hair shadow, boots
    "W": (255, 255, 255),    # dress light
    "w": (214, 218, 240),    # dress
    "v": (150, 154, 202),    # dress shadow
    "C": (124, 164, 248),    # cape light, lining, flame
    "c": (62, 92, 206),      # cape, iris
    "b": (34, 44, 128),      # cape shadow
    "g": (246, 206, 92),     # gold
    "G": (178, 118, 44),     # gold shadow
}
# Effect pixels use palette colours but never get outlined.
EFFECT = {"F": "W", "f": "C", "q": "c", "n": "W", "m": "w"}


def blank():
    return [["." for _ in range(N)] for _ in range(N)]


def put(layer, rows, x0=0, y0=0):
    """Stamp ASCII rows onto a layer; '.' leaves what is below."""
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != "." and 0 <= x0 + i < N and 0 <= y0 + j < N:
                layer[y0 + j][x0 + i] = ch


# ------------------------------------------------------------------ layers

def layer_back_hair():
    L = blank()
    put(L, [
        "khhhhk",
        "khHhhhk",
        "khhhhhk",
        "khhhdhk",
        "kHhhdhk",
        "khhdhhk",
        "khhdhk",
        "khhdhk",
        "kdhdhk",
        "khdhk",
        "kdhk",
        "kdk",
    ], 8, 11)
    return L


def layer_cape():
    """The cape sweeps out into a wide triangle; generated row by row with
    hand-tuned shading rules, then touched up."""
    L = blank()
    for r in range(13, 31):
        t = (r - 13) / 17
        left = round(12 - 10 * t)
        right = round(27 + 3 * t)
        d0 = round(16 - 3 * t)
        d1 = round(22 + 2 * t)
        row = L[r]
        # Left half: lit outer edge, folds, shadow by the opening.
        for x in range(left, d0 - 1):
            if x == left:
                c = "k"
            elif x == left + 1:
                c = "C"
            elif (x - left + r // 3) % 5 == 0:
                c = "b"
            elif x >= d0 - 3:
                c = "b"
            else:
                c = "c"
            row[x] = c
        row[d0 - 1] = "C"          # lining along the opening
        # Right half: lining edge light, body mid, shadow side.
        row[d1 + 1] = "C"
        for x in range(d1 + 2, right + 1):
            if x == right:
                c = "k"
            elif x == right - 1 or x == right - 2:
                c = "b"
            elif (x - d1 + r // 4) % 4 == 0:
                c = "b"
            else:
                c = "c"
            row[x] = c
    # Hem of the cape.
    for x in range(N):
        if L[30][x] != ".":
            L[30][x] = "k"
    return L


def layer_mantle():
    """Short mantle over the shoulders, open at the throat, gold clasp."""
    L = blank()
    put(L, [
        "....kkkkk.kkkkkk",
        "..kkCCCCkgkCcccbkk",
        ".kCCcccckGkcccccbbk",
        "kCccccbbbkbbbcccbbbk",
        "kkkkkkk......kkkkkkk",
    ], 9, 12)
    return L


def layer_dress():
    L = blank()
    for r in range(13, 30):
        t = (r - 13) / 17
        d0 = round(16 - 3 * t)
        d1 = round(22 + 2 * t)
        for x in range(d0, d1 + 1):
            k = x - d0
            if k == 0:
                c = "W"
            elif x == d1 or x == d1 - 1:
                c = "v"
            elif r > 18 and (k == 3 and r % 6 < 4 or k == 6 and r > 21):
                c = "v"           # fold valleys
            elif r > 18 and (k == 2 or k == 5):
                c = "W"           # fold ridges catch the light
            elif k == 1:
                c = "W"
            else:
                c = "w"
            L[r][x] = c
        if r <= 16:
            L[r][d0 + 2] = "W" if r < 15 else "w"
    # Waist sash and hem trim.
    for x in range(15, 23):
        L[17][x] = "c" if x not in (18, 19) else "g"
    L[17][22] = "b"
    for x in range(13, 25):
        if L[29][x] != ".":
            L[29][x] = "C"
    # Boots.
    put(L, ["kdhk..kdhk", "kkkkk.kkkkk"], 14, 29)
    return L


def layer_head():
    L = blank()
    put(L, [
        "......kkkkk",
        "....kkhHHHhkk",
        "...khHHHHHhhhk",
        "..khHHhhhhhhhhk",
        ".khhhhhhhhkhhhhk",
        ".khhhhhhkSSShShk",
        "khhhhhhkSSkSSSkSk",
        "khhhhhkhsWcSSScSk",
        "khhhhhkhssSSSSSSSk",
        "kdhhhhkdkssSSStkk",
        ".kdhhhhkkksssskk",
        "..........kssk",
    ], 8, 1)
    return L


def layer_front_arm():
    """Wand arm raised out of the cape on the right."""
    L = blank()
    put(L, [
        ".....kSk",
        "....kSsk",
        "...kwwk",
        "..kWwvk",
        ".kWwvk",
        "kwwvk",
    ], 23, 9)
    return L


def layer_back_arm():
    """Back hand held out from the cape's edge, palm up."""
    L = blank()
    put(L, [
        "..kkwk",
        ".kSwwk",
        "kSsskk",
        "kkkk",
    ], 4, 19)
    return L


def layer_wand():
    L = blank()
    put(L, ["...n", "..n.", "..n.", ".n..", "n..."], 27, 4)
    return L


def layer_effects():
    L = blank()
    # Blue flame over the back hand: white core, light body, deep tips.
    put(L, [
        "..q....",
        "..fq..q",
        ".qff.qf",
        ".fFff.f",
        "qfFFfff",
        "qfFFFfq",
        ".qfFfq.",
    ], 2, 12)
    # Sparkles round the wand tip.
    put(L, [".f.", "fFf", ".f."], 29, 1)
    put(L, ["f"], 26, 2)
    put(L, ["f"], 31, 6)
    return L


ORDER = [layer_back_hair, layer_cape, layer_dress, layer_mantle, layer_back_arm, layer_head, layer_front_arm, layer_wand,
         layer_effects]


def compose():
    out = blank()
    for make in ORDER:
        L = make()
        for y in range(N):
            for x in range(N):
                if L[y][x] != ".":
                    out[y][x] = L[y][x]
    # Silhouette outline: a filled edge pixel next to transparency turns k
    # (effects excluded, they glow instead).
    snap = [row[:] for row in out]
    for y in range(N):
        for x in range(N):
            ch = snap[y][x]
            if ch in (".", "k") or ch in EFFECT:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < N and 0 <= ny < N) or snap[ny][nx] == ".":
                    out[y][x] = "k"
                    break
    return out


def to_image(grid):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    for y in range(N):
        for x in range(N):
            ch = grid[y][x]
            if ch == ".":
                continue
            px[x, y] = PALETTE[EFFECT.get(ch, ch)] + (255,)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    grid = compose()
    native = to_image(grid)
    used = {native.getpixel((x, y)) for x in range(N) for y in range(N) if native.getpixel((x, y))[3]}
    assert len(used) <= 15, f"{len(used)} colours"
    game = native.resize((64, 64), Image.NEAREST)
    game.save(f"{OUT}/witch_fe.png")
    # Preview: 10x with palette strip.
    big = Image.new("RGBA", (N * 10 + 60, N * 10), (110, 128, 140, 255))
    z = native.resize((N * 10, N * 10), Image.NEAREST)
    big.paste(z, (0, 0), z)
    for i, c in enumerate(PALETTE.values()):
        for yy in range(i * 20, i * 20 + 18):
            for xx in range(N * 10 + 10, N * 10 + 50):
                big.putpixel((xx, yy), c + (255,))
    big.save(f"{OUT}/preview.png")
    print("colours used:", len(used))


if __name__ == "__main__":
    main()
