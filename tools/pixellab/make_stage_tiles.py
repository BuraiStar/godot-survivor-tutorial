"""Stage art from PixelLab: top-down tilesets (Wang corner tiles, so borders
also join up on the diagonal) and obstacles drawn from 8 directions.

    python3 tools/pixellab/make_stage_tiles.py gloom_path pillar_broken ...
    python3 tools/pixellab/make_stage_tiles.py --all-tilesets / --all-objects

Writes the raw responses to tools/pixellab/stage/ and the images to
assets/environment/stage/<tilesets|objects>/<name>/. The style image is a
strip of this game's own art (heroes, a torch), so the tiles match it.
The mood comes from the user's references, described in words: an overgrown
gothic garden at night, a candlelit temple stair, a stone town square at
night, a torch-lit dungeon courtyard.

The API key is added by the cloud network proxy (see pixellab_api.py).
"""
import base64
import io
import json
import os
import sys
import threading
import time
import urllib.request

from PIL import Image

API = "https://api.pixellab.ai/v2"
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
RAW = os.path.join(os.path.dirname(__file__), "stage")
OUT = os.path.join(ROOT, "assets", "environment", "stage")
STYLE_REF = os.path.join(RAW, "style_ref.png")


def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body else None,
                                 headers={"Content-Type": "application/json", "Authorization": "Bearer proxy-injected"})
    with urllib.request.urlopen(req, timeout=180) as r:
        return json.load(r)


def fetch(url):
    req = urllib.request.Request(url, headers={"Authorization": "Bearer proxy-injected"} if "pixellab" in url else {})
    with urllib.request.urlopen(req, timeout=180) as r:
        return r.read()


def b64file(path):
    return {"type": "base64", "base64": base64.b64encode(open(path, "rb").read()).decode(), "format": "png"}


def to_image(x):
    if isinstance(x, dict):
        if x.get("base64"):
            return Image.open(io.BytesIO(base64.b64decode(x["base64"].split(",")[-1]))).convert("RGBA")
        if x.get("url"):
            return Image.open(io.BytesIO(fetch(x["url"]))).convert("RGBA")
    if isinstance(x, str) and x.startswith("http"):
        return Image.open(io.BytesIO(fetch(x))).convert("RGBA")
    return Image.open(io.BytesIO(base64.b64decode(str(x).split(",")[-1]))).convert("RGBA")


def balance():
    try:
        return call("GET", "/balance")["subscription"]["generations"]
    except Exception:
        return None


# --- What to make ---------------------------------------------------------------

DARK = ("Dark gothic fantasy at night, moody and desaturated with cool blue-violet shadows, "
        "seen from high above for a top-down action game. ")

# name -> request body (mode pro, 32px tiles drawn at 2 screen px per art px).
TILESETS = {
    "gloom_path": dict(
        lower_description=DARK + "overgrown dark garden ground: tangled dark green-violet grass, dead leaves, small weeds and roots",
        upper_description=DARK + "old cracked grey flagstone path, worn stones with moss in the gaps",
        transition_description="moss and creeping ivy spilling over the stone edge",
        transition_size=0.0, lower_walkable=True, upper_walkable=True),
    "ruin_wall": dict(
        lower_description=DARK + "overgrown dark garden ground with weeds and fallen leaves",
        upper_description=DARK + "top of a crumbling ruined castle wall of dark grey bricks, overgrown with ivy",
        transition_description="the front face of the ruined brick wall, cracked bricks, hanging ivy",
        transition_size=1.0, lower_walkable=True, upper_walkable=False),
    "temple_court": dict(
        lower_description=DARK + "large square weathered sandstone floor slabs of an old temple courtyard, warm candlelight tones",
        upper_description=DARK + "ornate temple floor of carved stone with a faded circular rune pattern",
        transition_description="a carved stone border with melted wax drips",
        transition_size=0.0, lower_walkable=True, upper_walkable=True),
    "temple_stairs": dict(
        lower_description=DARK + "large weathered temple floor slabs",
        upper_description=DARK + "raised temple terrace paved with dark purple-grey carved stone tiles, worn cracks, candle wax drips, fully textured, not flat",
        transition_description="broad stone stairs and carved stone retaining wall",
        transition_size=0.5, lower_walkable=True, upper_walkable=False),
    "town_square": dict(
        lower_description=DARK + "irregular dark slate flagstones of a medieval town square, crazy paving",
        upper_description=DARK + "rounded grey cobblestone street",
        transition_description="a kerb of long dressed stones",
        transition_size=0.0, lower_walkable=True, upper_walkable=True),
    "dungeon_floor": dict(
        lower_description=DARK + "worn dungeon cobblestone floor, damp, scattered pebbles, lit by warm torchlight",
        upper_description=DARK + "raised dungeon wall top of heavy dark stone blocks",
        transition_description="the front face of a thick dungeon wall of large stone blocks, damp and mossy at the bottom",
        transition_size=1.0, lower_walkable=True, upper_walkable=False),
    "abyss_edge": dict(
        lower_description="pure black empty void, a bottomless chasm, almost no detail",
        upper_description=DARK + "warm grey-brown square flagstones lit by torchlight, clearly visible stone joints, cracks and moss, much brighter than the void",
        transition_description="a jagged crumbling stone ledge falling away into darkness",
        transition_size=0.5, lower_walkable=False, upper_walkable=True),
}

OBJ = ("Pixel art obstacle for a dark gothic top-down action game, crisp pixels, dark outline, "
       "moody night colours, transparent background. ")
# name -> (description, size). 8 directions each (Pro, 10-25 generations).
OBJECTS = {
    "pillar_broken": (OBJ + "a broken grey stone column, the top snapped off jaggedly, ivy climbing it, a square plinth", 64),
    "pillar_leaning": (OBJ + "a tall weathered stone column leaning over at an angle, cracked, with ivy", 64),
    "ruin_wall_piece": (OBJ + "a short crumbling section of ruined dark brick wall overgrown with ivy, jagged broken top", 64),
    "iron_fence": (OBJ + "a section of black wrought iron gothic fence with spear-point tops between two small stone posts", 64),
    "dead_tree": (OBJ + "a twisted dead tree with gnarled black branches and exposed roots", 80),
    "gravestone": (OBJ + "an old tilted gravestone with a rounded top and moss, a little grave mound", 48),
    "praying_statue": (OBJ + "a hooded stone statue of a praying robed figure on a square pedestal, weathered", 80),
    "lion_statue": (OBJ + "a seated stone lion statue on a pedestal, weathered, with ivy", 64),
    "candle_cluster": (OBJ + "a cluster of melting white candles of different heights on the ground, lit, warm glow", 40),
    "stone_well": (OBJ + "a round medieval stone well with a wooden roof frame, a rope and bucket", 64),
    "barrels": (OBJ + "two old wooden barrels with iron bands and a small crate beside them", 48),
    "brazier": (OBJ + "a heavy iron fire brazier on three legs with burning coals", 48),
    "sarcophagus": (OBJ + "a stone sarcophagus with a carved lid, cracked and mossy", 64),
    "rubble": (OBJ + "a pile of broken stone blocks and rubble", 48),
    "urn_planter": (OBJ + "a large stone urn on a short pedestal overflowing with dark ivy", 48),
    "iron_gate": (OBJ + "a tall wrought iron cemetery gate between two stone gate posts topped with stone urns, spiked bars", 80),
    "broken_arch": (OBJ + "a ruined gothic stone archway, one side crumbled, ivy hanging from it", 80),
    "obelisk": (OBJ + "a tall dark stone obelisk carved with faint glowing purple runes on a stepped base", 64),
    "stone_fountain": (OBJ + "a round dry stone fountain basin with a small broken statue in the middle, moss", 80),
    "street_lamp": (OBJ + "a black iron street lamp post with a glowing warm lantern, medieval", 48),
    "bone_pile": (OBJ + "a heap of old skulls and bones", 40),
    "wooden_cart": (OBJ + "an abandoned broken wooden hand cart with a missing wheel and sacks", 64),
    "crate_stack": (OBJ + "a stack of three old wooden crates, one broken open", 48),
    "stone_bench": (OBJ + "a weathered carved stone bench with ivy", 48),
    "cauldron": (OBJ + "a black iron witch cauldron on a small fire, green bubbling liquid", 48),
    # Boss rooms: the Reaper's round hall and the Zombie Lord's graveyard.
    "reaper_pillar": (OBJ + "a tall round gothic stone column carved with skulls and a scythe relief, cracked square base", 80),
    "hourglass_statue": (OBJ + "a stone pedestal holding a large cracked hourglass with faintly glowing green sand", 64),
    "soul_brazier": (OBJ + "a black iron brazier burning with ghostly pale green flames", 48),
    "open_coffin": (OBJ + "an open wooden coffin lying on the ground, lid pushed aside, bones inside", 64),
    "skull_candles": (OBJ + "a small pile of skulls with melted white candles on top", 40),
    "open_grave": (OBJ + "a freshly dug open grave with a mound of dirt and a shovel stuck in it", 64),
    "gibbet_cage": (OBJ + "a rusted iron gibbet cage with bones inside hanging from a wooden post", 64),
    "corpse_cart": (OBJ + "a rickety wooden cart piled with shrouded bodies", 64),
    "crypt_ruin": (OBJ + "a small ruined stone crypt with a broken door and a cracked roof, moss", 80),
    "tilted_tombs": (OBJ + "three tilted cracked tombstones close together in a clump of dead grass", 48),
}


# --- Runners --------------------------------------------------------------------

def wait_job(jid):
    while True:
        time.sleep(8)
        j = call("GET", f"/background-jobs/{jid}")
        if j.get("status") not in ("processing", "queued", "pending"):
            return j


def make_tileset(name):
    body = dict(TILESETS[name])
    body.update(mode="pro", view="high top-down", tile_size={"width": 32, "height": 32}, roundness=2.0,
                style_image=b64file(STYLE_REF))
    before = balance()
    r = call("POST", "/create-tileset", body)
    jid = r.get("background_job_id")
    tid = r.get("tileset_id") or (r.get("tileset") or {}).get("id")
    print(name, "queued", jid, tid, flush=True)
    data = r
    if jid:
        j = wait_job(jid)
        json.dump(j, open(os.path.join(RAW, f"tileset_{name}_job.json"), "w"))
        print(name, "job", j.get("status"), flush=True)
        data = j.get("last_response") or j
    if not (data.get("tileset") or {}).get("tiles") and tid:
        data = call("GET", f"/tilesets/{tid}")
    json.dump(data, open(os.path.join(RAW, f"tileset_{name}.json"), "w"))
    tileset = data.get("tileset") or data
    tiles = tileset.get("tiles") or []
    folder = os.path.join(OUT, "tilesets", name)
    os.makedirs(folder, exist_ok=True)
    meta = []
    for i, t in enumerate(tiles):
        im = to_image(t["image"])
        im.save(os.path.join(folder, f"tile_{i:02d}.png"))
        meta.append({"file": f"tile_{i:02d}.png", "corners": t.get("corners"), "pattern_4x4": t.get("pattern_4x4"),
                     "name": t.get("name")})
    json.dump({"name": name, "tile_size": tileset.get("tile_size"), "tiles": meta,
               "walkable": {"lower": body.get("lower_walkable"), "upper": body.get("upper_walkable")}},
              open(os.path.join(folder, "tileset.json"), "w"), indent=1)
    print(name, "saved", len(tiles), "tiles; generations used", (before - balance()) if before else "?", flush=True)


def make_object(name):
    desc, size = OBJECTS[name]
    before = balance()
    r = call("POST", "/create-8-direction-object", {"description": desc, "size": size, "view": "high top-down"})
    oid = r["object_id"]
    print(name, "queued", oid, flush=True)
    while True:
        time.sleep(10)
        o = call("GET", f"/objects/{oid}")
        if o.get("status") not in ("pending", "processing", "queued", "expanding"):
            break
    json.dump(o, open(os.path.join(RAW, f"object_{name}.json"), "w"))
    print(name, "generations used", (before - balance()) if before else "?", flush=True)
    save_object(name, o)


def save_object(name, o):
    """Saves the 8 rotations. The image links point at a storage host this
    session can't reach, so they come from the spritesheet export on the API
    host instead (a zip: a PNG grid, row 0 = the rotations, and a layout JSON)."""
    import zipfile
    folder = os.path.join(OUT, "objects", name)
    os.makedirs(folder, exist_ok=True)
    data = fetch(f"{API}/objects/{o['id']}/spritesheet")
    zf = zipfile.ZipFile(io.BytesIO(data))
    png = [n for n in zf.namelist() if n.endswith(".png")][0]
    layout = json.loads(zf.read([n for n in zf.namelist() if n.endswith(".json")][0]))
    json.dump(layout, open(os.path.join(RAW, f"object_{name}_layout.json"), "w"), indent=1)
    sheet = Image.open(io.BytesIO(zf.read(png))).convert("RGBA")
    ss = layout["spritesheet"]
    cw, ch = ss["cell_size"]["width"], ss["cell_size"]["height"]
    order = ss["rows"][0]["directions"]
    for i, direction in enumerate(order):
        sheet.crop((i * cw, 0, (i + 1) * cw, ch)).save(os.path.join(folder, f"{direction}.png"))
    print(name, o.get("status"), "saved", len(order), "directions",
          flush=True)


def run(name):
    for attempt in range(60):
        try:
            (make_tileset if name in TILESETS else make_object)(name)
            return
        except urllib.error.HTTPError as e:
            if e.code == 429:  # the account runs at most 8 jobs at once: wait for a slot
                time.sleep(20 + attempt % 5)
                continue
            print(name, "HTTP", e.code, e.read()[:400], flush=True)
            return
        except Exception as e:  # keep the other jobs going
            print(name, "ERROR", repr(e), flush=True)
            return


if __name__ == "__main__":
    os.makedirs(RAW, exist_ok=True)
    args = sys.argv[1:]
    names = [n for n in args if not n.startswith("--")]
    if "--all-tilesets" in args:
        names += list(TILESETS)
    if "--all-objects" in args:
        names += list(OBJECTS)
    print("balance before:", balance(), flush=True)
    threads = [threading.Thread(target=run, args=(n,)) for n in names]
    for t in threads:
        t.start()
        time.sleep(2)
    for t in threads:
        t.join()
    print("balance after:", balance(), flush=True)
