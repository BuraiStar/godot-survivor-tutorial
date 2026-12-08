"""Makes the fireball (and first fire_burst) and explosion effects with PixelLab /vfx (lite artist,
1 generation each). Writes job_<name>.json with download links; the
sheets were saved to assets/vfx/ with a frameTags entry added.
The API key is added by the cloud network proxy (see pixellab_api.py)."""
import json, time, threading, urllib.request
API="https://api.pixellab.ai/v2"
def call(method, path, body=None):
    req=urllib.request.Request(API+path, method=method, data=json.dumps(body).encode() if body else None,
        headers={"Content-Type":"application/json","Authorization":"Bearer proxy-injected"})
    with urllib.request.urlopen(req, timeout=120) as r: return json.load(r)
STYLE=("Pixel art for a GBA-style top-down action game, crisp pixels, dark 1px outline on the solid parts, "
       "no anti-aliasing, transparent background. ")
jobs={
 "fireball_a":"A small fireball projectile flying to the RIGHT: round orange-yellow core with a white-hot centre and a flickering flame tail trailing to the left. Exactly 8 frames, seamless loop, about 24x16 pixels.",
 "fireball_b":"A small comet-like fireball projectile flying to the RIGHT: bright red-orange teardrop with a long wispy tail of embers and sparks trailing to the left. Exactly 8 frames, seamless loop, about 28x14 pixels.",
 "fireball_c":"A small spinning fire orb projectile flying to the RIGHT: a swirling ball of orange and deep red flame with little licking flames rotating around it and a short smoky tail. Exactly 8 frames, seamless loop, about 20x20 pixels.",
 "explosion_a":"A small fiery hit explosion: a white flash, then an orange-yellow fireball burst that expands and breaks into dark grey smoke puffs that fade out. Exactly 8 frames, plays once, about 40x40 pixels.",
 "explosion_b":"A small fire impact burst: a ring of flame that bursts outward with flying orange sparks and embers scattering in all directions, then fades. Exactly 8 frames, plays once, about 40x40 pixels.",
 "explosion_c":"A small upward fire blast on hit: a column of flame bursts up from the ground like a flame pillar with a crackling top, then collapses into embers and a wisp of smoke. Exactly 8 frames, plays once, about 32x40 pixels.",
}
def run(name):
    try:
        r=call("POST","/vfx",{"description":STYLE+jobs[name],"artist":"lite","name":name})
        jid=r["background_job_id"]
        print(name,"submitted quote",r.get("quoted_generations"),flush=True)
        while True:
            time.sleep(8); j=call("GET",f"/background-jobs/{jid}")
            if j["status"]!="processing": break
        json.dump(j,open(f"job_{name}.json","w"))
        lr=j.get("last_response") or {}
        print(name,j["status"],"frames",lr.get("frames"),"fps",lr.get("fps"),"canvas",lr.get("canvas"),"files",list((lr.get("files") or {}) if isinstance(lr.get("files"),dict) else [f.get("name") if isinstance(f,dict) else f for f in (lr.get("files") or [])]),flush=True)
    except Exception as e:
        print(name,"ERROR",e,flush=True)
ts=[threading.Thread(target=run,args=(k,)) for k in jobs]; [t.start() for t in ts]; [t.join() for t in ts]

# The current explosion_a/b/c were made the same way with artist "pro"
# (8 generations each) and these descriptions, after this STYLE prefix:
# "A classic cartoon EXPLOSION seen from above, centred, about 48x48, 8 frames, plays once."
#  a: white-hot flash, round fireball swells, breaks into orange-grey puffs, smoke fades
#  b: yellow star flash with rays, chunky orange cloud with debris, black-grey smoke
#  c: white flash, mushrooming orange-red fireball, pale shockwave ring, embers, smoke
