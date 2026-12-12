"""Makes the ice skill, Leap Slam and Cyclone effects with PixelLab /vfx
(pro artist). Submissions are staggered to avoid HTTP 429. The sheets were
saved to assets/vfx/ with a frameTags entry added. The API key is added by
the cloud network proxy."""
import json, sys, time, threading, urllib.request, urllib.error
API="https://api.pixellab.ai/v2"
def call(method, path, body=None):
    req=urllib.request.Request(API+path, method=method, data=json.dumps(body).encode() if body else None,
        headers={"Content-Type":"application/json","Authorization":"Bearer proxy-injected"})
    with urllib.request.urlopen(req, timeout=120) as r: return json.load(r)
ICE=("Pixel art for a GBA-style top-down action game, crisp pixels, no anti-aliasing, transparent background, "
     "icy palette: white highlights, pale cyan, light blue, deep blue outlines. Exactly 8 frames. ")
EARTH=("Pixel art for a GBA-style top-down action game, crisp pixels, no anti-aliasing, transparent background, "
       "dark 1px outline on solid parts. Exactly 8 frames. ")
jobs={
 "ice_trap":ICE+"An ICE TRAP lying flat on the ground seen from a top-down 3/4 view: a round frosty rune circle with small jagged ice crystals around its rim, the rune glows and pulses softly. Seamless loop, about 32x24 pixels.",
 "frost_explosion":ICE+"A FROST EXPLOSION: an icy blast bursting outward from the centre, sharp ice shards and snowflake frost particles flying out in all directions, a white-blue flash then a cold mist cloud that fades. Plays once, about 64x64 pixels.",
 "ice_pillar":ICE+"An ICE PILLAR forming: a tall jagged crystal of ice erupts up from the ground, growing from a small frosty patch into a tall faceted ice column with sparkling highlights; the last frame is the finished pillar standing still. Plays once, about 32x48 pixels.",
 "ice_spike":ICE+"An ICE SPIKE projectile flying to the RIGHT: a sharp pointed icicle shard with a white tip and a short trail of frost sparkles trailing left. Seamless loop, about 24x12 pixels.",
 "frost_nova":ICE+"A FROST NOVA: a flat ring of frost expanding outward on the ground from the centre, a jagged circle of ice crystals and cold mist that grows to the edge of the canvas and fades, seen from a top-down 3/4 view (ellipse). Plays once, about 96x64 pixels.",
 "slam_impact":EARTH+"A GROUND SLAM IMPACT seen from a top-down 3/4 view: a heavy hit cracks the ground, a shockwave ring of dust expands outward in an ellipse, chunks of rock and dirt fly up and out, then the dust settles. Brown, tan and grey dust with white impact flash. Plays once, about 96x64 pixels.",
 "cyclone":EARTH+"A spinning CYCLONE whirlwind of a warrior's blade attack seen from a top-down 3/4 view: a tight swirling vortex of white-grey wind streaks and steel slash arcs spinning around the centre, with dust kicked up at its base. Seamless loop, about 64x64 pixels.",
}
def run(name):
    for attempt in range(6):
        try:
            r=call("POST","/vfx",{"description":jobs[name],"artist":"pro","name":name}); break
        except urllib.error.HTTPError as e:
            if e.code!=429: print(name,"ERROR",e,flush=True); return
            time.sleep(20*(attempt+1))
    else:
        print(name,"ERROR gave up",flush=True); return
    try:
        jid=r["background_job_id"]; print(name,"quote",r.get("quoted_generations"),flush=True)
        while True:
            time.sleep(8); j=call("GET",f"/background-jobs/{jid}")
            if j["status"]!="processing": break
        json.dump(j,open(f"job_{name}.json","w"))
        lr=j.get("last_response") or {}
        print(name,j["status"],lr.get("frames"),lr.get("fps"),lr.get("canvas"),lr.get("billing_usage"),flush=True)
        for k,u in (lr.get("files") or {}).items():
            if k.endswith(".png") or k.endswith(".json"):
                urllib.request.urlretrieve(u, f"dl/{name}{k[k.rfind('.'):]}")
    except Exception as e:
        print(name,"ERROR",e,flush=True)
names=sys.argv[1:] or list(jobs)
ts=[]
for k in names:
    t=threading.Thread(target=run,args=(k,)); t.start(); ts.append(t); time.sleep(4)
[t.join() for t in ts]
