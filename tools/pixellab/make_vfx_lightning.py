"""Makes the lightning effects (spark_a-c, thunder_a-c, zap_a-c) with PixelLab /vfx
(pro artist, 6-8 generations each); the sheets were saved to assets/vfx/ with a
frameTags entry added. The API key is added by the cloud network proxy."""
import json, time, threading, urllib.request
API="https://api.pixellab.ai/v2"
def call(method, path, body=None):
    req=urllib.request.Request(API+path, method=method, data=json.dumps(body).encode() if body else None,
        headers={"Content-Type":"application/json","Authorization":"Bearer proxy-injected"})
    with urllib.request.urlopen(req, timeout=120) as r: return json.load(r)
STYLE=("Pixel art for a GBA-style top-down action game, crisp pixels, no anti-aliasing, transparent background, "
       "electric palette: white core, pale cyan, bright blue, deep violet-blue edges. Exactly 8 frames. ")
jobs={
 # sparks: small travelling electric projectiles (loop)
 "spark_a":"A small crackling SPARK projectile flying to the RIGHT: a jittering ball of white-blue electricity with tiny jagged arcs flickering around it. Seamless loop, about 20x20 pixels.",
 "spark_b":"A small zig-zag electric SPARK projectile flying to the RIGHT: a bright white-cyan bolt head with a short crackling zig-zag lightning tail trailing left that changes shape every frame. Seamless loop, about 28x14 pixels.",
 "spark_c":"A small spinning electric SPARK star projectile flying to the RIGHT: a four-pointed white star with cyan and violet sparks spinning around it. Seamless loop, about 20x20 pixels.",
 # thunder strikes: vertical bolt from the top of the canvas to the ground (play once)
 "thunder_a":"A THUNDER STRIKE: a jagged lightning bolt strikes straight down from the top edge of the canvas to the ground at the bottom centre, white-hot core with blue glow, flashes brightly, a small burst of sparks where it hits the ground, then flickers out. Plays once, about 32 wide by 64 tall.",
 "thunder_b":"A THUNDER STRIKE: a thick forked lightning bolt with two side branches crashes down from the top edge to the bottom centre, the ground impact makes a flat blue-white shock ring and flying sparks, then the bolt fades in flickers. Plays once, about 40 wide by 64 tall.",
 "thunder_c":"A THUNDER STRIKE: a thin violet-blue lightning bolt zig-zags from the top edge down to the bottom centre in two quick strikes, leaving a glowing crackling scorch spot of electricity on the ground that sputters out. Plays once, about 32 wide by 64 tall.",
 # zaps: hit effect on an enemy (play once)
 "zap_a":"A ZAP hit effect on an enemy: a quick burst of white-blue electricity, jagged little arcs crackling outward in all directions from the centre, then fading. Plays once, about 32x32 pixels.",
 "zap_b":"A ZAP hit effect: an electric shock flash, a small bright cyan ring pops out from the centre with zig-zag sparks shooting off it, then dissipates into tiny sparkles. Plays once, about 32x32 pixels.",
 "zap_c":"A ZAP hit effect: crackling electricity wraps around a point like a small static-shock cloud of violet and cyan arcs that jitters for a moment then pops into sparks. Plays once, about 32x32 pixels.",
}
def run(name):
    try:
        r=call("POST","/vfx",{"description":STYLE+jobs[name],"artist":"pro","name":name})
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
ts=[threading.Thread(target=run,args=(k,)) for k in jobs]; [t.start() for t in ts]; [t.join() for t in ts]
