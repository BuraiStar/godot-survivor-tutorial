"""Ice Bolt and Thundering Clouds effects with PixelLab /vfx (lite artist, 1-2
generations each). ice_bolt_b -> assets/vfx/ice_bolt, storm_cloud_a ->
assets/vfx/storm_cloud (frameTags renamed fly / loop). API key: added by the
cloud network proxy."""
import json, time, threading, urllib.request, os
API="https://api.pixellab.ai/v2"
def call(method, path, body=None):
    req=urllib.request.Request(API+path, method=method, data=json.dumps(body).encode() if body else None,
        headers={"Content-Type":"application/json","Authorization":"Bearer proxy-injected"})
    with urllib.request.urlopen(req, timeout=120) as r: return json.load(r)
STYLE=("Pixel art for a GBA-style top-down action game, crisp pixels, dark 1px outline on the solid parts, "
       "no anti-aliasing, transparent background. ")
jobs={
 "ice_bolt_a":"A small ICE BOLT projectile flying to the RIGHT: a sharp pale-blue crystal shard with a white glinting tip and a trail of tiny snowflake sparkles and frosty mist trailing to the left. Exactly 8 frames, seamless loop, about 24x14 pixels.",
 "ice_bolt_b":"A small FROST ORB projectile flying to the RIGHT: a glowing icy-blue sphere with a white core, little ice crystals orbiting it and a short cold vapour tail to the left. Exactly 8 frames, seamless loop, about 20x18 pixels.",
 "ice_bolt_c":"A small ICE SPEAR projectile flying to the RIGHT: a long thin cyan icicle with jagged facets, a bright white point and a streak of cold blue light trailing behind it to the left. Exactly 8 frames, seamless loop, about 28x12 pixels.",
 "storm_cloud_a":"A DARK THUNDERSTORM CLOUD seen from a top-down 3/4 view, floating: a wide heavy charcoal and deep blue-grey cloud mass with billowing puffs that slowly churn, faint flickers of purple-white lightning glowing inside it. Exactly 8 frames, seamless loop, about 96x48 pixels.",
 "storm_cloud_b":"A brooding STORM CLOUD floating above the battlefield, top-down 3/4 view: dark slate-grey rolling cloud puffs with lighter edges, swirling slowly, occasional white-blue electric glow flashing from within. Exactly 8 frames, seamless loop, about 96x48 pixels.",
}
def run(name):
    for attempt in range(5):
        try:
            r=call("POST","/vfx",{"description":STYLE+jobs[name],"artist":"lite","name":name}); break
        except Exception as e:
            print(name,"retry",e,flush=True); time.sleep(15*(attempt+1))
    else: return
    jid=r["background_job_id"]; print(name,"quote",r.get("quoted_generations"),flush=True)
    while True:
        time.sleep(8); j=call("GET",f"/background-jobs/{jid}")
        if j["status"]!="processing": break
    json.dump(j,open(f"job_{name}.json","w"))
    lr=j.get("last_response") or {}
    files=lr.get("files") or {}
    for k,u in (files.items() if isinstance(files,dict) else []):
        if k.endswith(".png") or k.endswith(".json"): urllib.request.urlretrieve(u, f"{name}{k[k.rfind('.'):]}")
    print(name,j["status"],lr.get("canvas"),lr.get("frames"),(lr.get("billing_usage") or lr.get("usage")),flush=True)
ts=[]
for k in jobs:
    t=threading.Thread(target=run,args=(k,)); t.start(); ts.append(t); time.sleep(3)
[t.join() for t in ts]
print("ALL DONE")
