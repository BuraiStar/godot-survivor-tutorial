"""How the Reaper boss art was made with PixelLab (v2 API), step by step.
Each step was run as its own script in a scratch folder (with pixellab_api.py
from tools/pixellab next to it); candidates were picked by eye. Kept here as
a record: the steps are separated by the STEP comments and aren't meant to
run as one file. The API key is added by the cloud network proxy."""


# ======================================================================
# STEP 1. Base sprite (style from a reference picture of a hooded reaper, downscaled into a 128x128 canvas; base0_c0 was picked)
# ======================================================================
import sys, threading
from PIL import Image
from pixellab_api import *
ref=Image.open('reference.png').convert('RGBA')
small=ref.resize((73,102),Image.NEAREST)
canvas=Image.new('RGBA',(128,128),(0,0,0,0)); canvas.paste(small,((128-73)//2,128-102-8),small)
canvas.save('style_ref.png')
desc=("An original GRIM REAPER boss for a top-down action game, seen in 3/4 view, facing RIGHT, whole body in frame. "
      "It FLOATS: no legs, a tattered hooded robe of black and deep teal whose ragged hem frays into wisps of dark smoke. "
      "Inside the deep hood: a bone-white skull face with two glowing GREEN eyes. Skeletal bony hands grip a large scythe "
      "with a long dark gnarled wooden haft and a big curved pale bone-coloured blade raised behind him. "
      "A few small green soul-flame embers float around the robe. Menacing, elegant silhouette.")
sdesc="Detailed pixel art sprite, crisp pixels, dark 1px outline, rich shading, limited palette, no anti-aliasing."
def go(k): style([canvas], desc, sdesc, f'base{k}')
ts=[threading.Thread(target=go,args=(k,)) for k in range(2)]
for t in ts: t.start(); time.sleep(5)
for t in ts: t.join()


# ======================================================================
# STEP 2. Animations from the base (reaper_base.png = base0_c0.png)
# ======================================================================
"""Reaper boss animations (PixelLab /animate-with-text-v3) from reaper_base.png."""
import sys, threading, time
from PIL import Image
from pixellab_api import *
base=Image.open('reaper_base.png').convert('RGBA')
jobs={
 "idle":("floating in place, hovering and bobbing gently up and down, robe and smoky hem swaying",8),
 "move":("gliding forward through the air, robe and smoke trailing behind",8),
 "dash_swing":("lunges forward and swings the scythe in a wide fast horizontal sweeping arc in front of it",12),
 "heavy_swing":("slowly raises the scythe high above its head and holds it there, then slashes it down hard in a huge arc in front of it",14),
 "cast":("raises one skeletal hand high to summon, green flames swirl up around the raised hand and the eyes glow brighter",12),
 "throw":("hurls the scythe forward with a spinning throw and ends with empty hands",10),
 "death":("collapses, the robe crumples and dissolves into green smoke as the scythe falls to the ground",14),
}
def run(k):
    for attempt in range(6):
        try:
            animate(base, jobs[k][0], jobs[k][1], k); return
        except Exception as e:
            print(k,"retry",e,flush=True); time.sleep(20*(attempt+1))
names=sys.argv[1:] or list(jobs)
ts=[]
for k in names:
    t=threading.Thread(target=run,args=(k,)); t.start(); ts.append(t); time.sleep(5)
[t.join() for t in ts]


# ======================================================================
# STEP 3. A scythe-less Reaper (empty_c0 picked) for while the scythe is thrown
# ======================================================================
from PIL import Image
from pixellab_api import *
base=Image.open('reaper_base.png').convert('RGBA')
style([base],"the same grim reaper floating, black and deep-teal tattered hooded robe fraying into smoke wisps, bone-white skull with glowing green eyes, skeletal hands reaching forward EMPTY-HANDED, holding NOTHING, no scythe, no weapon, facing right, 3/4 view",
 "dark gothic pixel art, same palette and size as the reference","empty")


# ======================================================================
# STEP 4. Its animations
# ======================================================================
import threading,time
from PIL import Image
from pixellab_api import *
base=Image.open('empty_c0.png').convert('RGBA')
jobs={"idle_empty":("floating in place empty-handed, hovering and bobbing gently, robe and smoky hem swaying, hand stays reaching forward",8),
 "recall":("pulls its outstretched skeletal hand back sharply toward itself as if yanking something back, a green glow flares in its palm",8)}
def run(k):
    for a in range(6):
        try: animate(base,jobs[k][0],jobs[k][1],k); return
        except Exception as e: print(k,'retry',e,flush=True); time.sleep(20*(a+1))
ts=[threading.Thread(target=run,args=(k,)) for k in jobs]
for t in ts: t.start(); time.sleep(5)
[t.join() for t in ts]


# ======================================================================
# STEP 5. Dash swing again: the first one turned the scythe into a double blade (dash_swing_c picked)
# ======================================================================
import threading,time
from PIL import Image
from pixellab_api import *
base=Image.open('reaper_base.png').convert('RGBA')
A=("lunges forward and swings the scythe in a fast horizontal sweep in front of it. The scythe keeps exactly the same shape as in the first frame: "
   "ONE single curved bone blade on ONE side of the top of the haft only, a normal farming scythe, never a double blade, never two blades")
def run(k):
    for a in range(6):
        try: animate(base,A,12,k); return
        except Exception as e: print(k,'retry',e,flush=True); time.sleep(20*(a+1))
ts=[threading.Thread(target=run,args=(k,)) for k in ["dash_swing_b","dash_swing_c"]]
for t in ts: t.start(); time.sleep(5)
[t.join() for t in ts]


# ======================================================================
# STEP 6. One still scythe picture (scythe_c0 picked, trimmed to assets/vfx/reaper_scythe.png); the game spins it in code
# ======================================================================
from PIL import Image
from pixellab_api import *
raw=Image.open('scythe_crop_raw.png')
ref=Image.new('RGBA',(96,96)); ref.alpha_composite(raw,(3,0))
ref.save('scythe_ref.png')
style([ref],"a single grim reaper's SCYTHE weapon on its own, no character, no hands: a long dark gnarled wooden haft held diagonally, with ONE large curved pale bone-white blade at the top end, the blade curves to ONE side only, a faint green glow on the blade edge, the whole scythe fits inside the canvas, centered",
 "dark gothic pixel art, crisp 1px dark outline, same palette as the reference","scythe")


# ======================================================================
# STEP 7. Effects with /vfx: death flame pillar, necrotic blast, scythe slash (the two scythe-spin effects made here were replaced by step 6)
# ======================================================================
import json, sys, time, threading, urllib.request, urllib.error
API="https://api.pixellab.ai/v2"
def call(method, path, body=None):
    req=urllib.request.Request(API+path, method=method, data=json.dumps(body).encode() if body else None,
        headers={"Content-Type":"application/json","Authorization":"Bearer proxy-injected"})
    with urllib.request.urlopen(req, timeout=120) as r: return json.load(r)
D=("Pixel art for a GBA-style top-down action game, crisp pixels, no anti-aliasing, transparent background, "
   "dark 1px outline on solid parts, eerie palette: bone white, dark grey, black, toxic soul-green glow. Exactly 8 frames. ")
jobs={
 "reaper_scythe_spin":D+"A large SPINNING SCYTHE thrown through the air, seen from above: a dark gnarled wooden haft and a curved pale bone blade spinning in a full circle like a pinwheel, faint green motion-blur arcs trailing the blade. Seamless loop, one full rotation, about 64x64 pixels.",
 "reaper_small_scythe":D+"A small flying SPECTRAL SCYTHE projectile flying to the RIGHT, spinning fast, a ghostly bone-white curved blade glowing green with a short green wispy trail behind it to the left. Seamless loop, about 32x32 pixels.",
 "death_flame_pillar":D+"A PILLAR OF DEATH FLAME erupting from the ground: green soul fire bursts up out of a cracked glowing circle on the floor into a tall column of roaring green and black flames with skull-shaped wisps, then it shrinks back down and fades into green smoke. Plays once, about 32x64 pixels.",
 "death_skull_blast":D+"A NECROTIC EXPLOSION seen from a top-down 3/4 view: a burst of green soul fire and bone shards blasting outward from the centre, a bright white-green flash, a ring of green flame expanding, then dark smoke that fades. Plays once, about 64x64 pixels.",
 "reaper_slash":D+"A wide SCYTHE SLASH arc: a huge curved crescent sweep of pale white and green spectral energy slicing from top to bottom in front of the centre, facing RIGHT, the crescent trail fading out. Plays once, about 64x64 pixels.",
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
        jid=r["background_job_id"]
        while True:
            time.sleep(8); j=call("GET",f"/background-jobs/{jid}")
            if j["status"]!="processing": break
        json.dump(j,open(f"job_{name}.json","w"))
        lr=j.get("last_response") or {}
        print(name,j["status"],lr.get("frames"),lr.get("canvas"),lr.get("billing_usage"),flush=True)
        for k,u in (lr.get("files") or {}).items():
            if k.endswith(".png") or k.endswith(".json"):
                urllib.request.urlretrieve(u, f"dl/{name}{k[k.rfind('.'):]}")
    except Exception as e:
        print(name,"ERROR",e,flush=True)
names=sys.argv[1:] or list(jobs)
ts=[]
for k in names:
    t=threading.Thread(target=run,args=(k,)); t.start(); ts.append(t); time.sleep(5)
[t.join() for t in ts]


# ======================================================================
# STEP 8. Pack into assets/characters/enemies/reaper.png/.json
# ======================================================================
"""Packs the Reaper animations into one sheet with Aseprite-style JSON."""
import json
from PIL import Image
from pixellab_api import img
def frames(k): return [img(x) for x in json.load(open(f'anim_{k}.json'))['last_response']['images']]
A={k:frames(k) for k in ["idle","move","dash_swing_c","heavy_swing","cast","throw","death","idle_empty","recall"]}
# [tag, source animation, first, last, fps, extra]
TAGS=[["idle","idle",1,8,8,{}],["move","move",1,8,10,{}],
 ["dash","dash_swing_c",0,4,12,{"hold":True}],["swing","dash_swing_c",5,12,20,{}],
 ["heavy_raise","heavy_swing",4,10,10,{"hold":True}],["heavy_strike","heavy_swing",11,14,14,{}],
 ["dash_slash","heavy_swing",11,12,14,{"hold":True}],["dash_slash_end","heavy_swing",13,14,12,{}],
 ["cast","cast",0,7,12,{"hold":True}],["cast_end","cast",8,12,12,{}],
 ["throw","throw",0,6,14,{}],
 ["idle_empty","idle_empty",1,8,8,{}],["recall","recall",0,8,12,{"hold":True}],
 ["death","death",0,14,10,{}]]
cells=[]; meta=[]
for name,src,a,b,fps,extra in TAGS:
    start=len(cells); cells+=A[src][a:b+1]
    t={"name":name,"from":start,"to":len(cells)-1,"direction":"forward","fps":fps,"priority":10,"interruptible":True}; t.update(extra); meta.append(t)
S=128; cols=12; rows=(len(cells)+cols-1)//cols
sheet=Image.new('RGBA',(cols*S,rows*S))
fr=[]
for i,c in enumerate(cells):
    x,y=i%cols*S,i//cols*S; sheet.alpha_composite(c,(x,y))
    fr.append({"filename":f"reaper {i}","frame":{"x":x,"y":y,"w":S,"h":S},"duration":125})
out='/home/user/godot-survivor-tutorial/assets/characters/enemies/'
sheet.save(out+'reaper.png')
json.dump({"frames":fr,"meta":{"app":"tools/pixellab/make_reaper.py","image":"reaper.png","size":{"w":sheet.width,"h":sheet.height},"frameTags":meta,"facesLeft":False}},open(out+'reaper.json','w'),indent=1)
print(len(cells), sheet.size)
