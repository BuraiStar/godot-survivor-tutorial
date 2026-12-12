"""How the Zombie Lord boss art was made with PixelLab (v2 API), step by step.
Each step ran as its own script in a scratch folder (with pixellab_api.py
from tools/pixellab next to it); candidates were picked by eye. A record,
not one runnable file. The API key is added by the cloud network proxy."""


# ======================================================================
# STEP 1. Base sprite, styled after the Reaper (reaper_base.png) so they match; base0_c2 (skull pauldron) was picked
# ======================================================================
import threading, time
from PIL import Image
from pixellab_api import *
ref=Image.open('reaper_base.png').convert('RGBA')
desc=("An original ZOMBIE LORD boss for a top-down action game, 3/4 view, facing RIGHT, whole body in frame, standing. "
      "HUGE and HULKING: massive hunched shoulders, enormous long arms with giant clawed hands hanging near the ground, thick torso, short heavy legs. "
      "Rotting grey-green skin with darker bruises, exposed ribs and bone spikes on the back and shoulders, a tattered dark purple royal cape, "
      "a rusted iron crown jammed on its head, glowing yellow eyes, open jaw. Much bigger and bulkier than the reference character, filling most of the canvas.")
sdesc="Detailed pixel art sprite in the same style, palette depth and outline as the reference, crisp pixels, dark 1px outline, no anti-aliasing."
def go(k):
    for a in range(5):
        try: style([ref], desc, sdesc, f'base{k}'); return
        except Exception as e: print('retry',e,flush=True); time.sleep(20*(a+1))
ts=[threading.Thread(target=go,args=(k,)) for k in range(2)]
for t in ts: t.start(); time.sleep(5)
for t in ts: t.join()


# ======================================================================
# STEP 2. Effects with /vfx (ceiling_rock was replaced by step 4; roar_shockwave and tackle_impact are used)
# ======================================================================
import json, sys, time, threading, urllib.request, urllib.error
from pixellab_api import call
R=("Pixel art for a GBA-style top-down action game, crisp pixels, no anti-aliasing, transparent background, dark 1px outline on solid parts. Exactly 8 frames. ")
jobs={
 "ceiling_rock":R+"A chunk of CEILING ROCK falling straight down from the top and SMASHING into the ground at the bottom centre: a jagged grey stone block drops, hits, breaks into rubble pieces and a puff of brown-grey dust bursts out sideways, then settles. Seen from a top-down 3/4 view. Plays once, about 48x64 pixels, the impact point near the bottom.",
 "roar_shockwave":R+"A ROAR SHOCKWAVE seen from a top-down 3/4 view: a powerful ring of pale yellow-white air distortion and dust expanding outward from the centre on the ground (an ellipse), with streaks of force lines, growing to the edge of the canvas and fading. Plays once, about 96x64 pixels.",
 "tackle_impact":R+"A heavy BODY-SLAM IMPACT hit spark: a big white and yellow star-shaped impact flash with chunky force streaks and a few flying debris bits bursting outward, then vanishing. Plays once, about 48x48 pixels.",
}
def run(name):
    for attempt in range(6):
        try:
            r=call("POST","/vfx",{"description":jobs[name],"artist":"pro","name":name}); break
        except urllib.error.HTTPError as e:
            if e.code!=429: print(name,"ERROR",e,flush=True); return
            time.sleep(20*(attempt+1))
    else: return
    jid=r["background_job_id"]
    while True:
        time.sleep(8); j=call("GET",f"/background-jobs/{jid}")
        if j["status"]!="processing": break
    lr=j.get("last_response") or {}
    print(name,j["status"],lr.get("canvas"),flush=True)
    for k,u in (lr.get("files") or {}).items():
        if k.endswith(".png") or k.endswith(".json"): urllib.request.urlretrieve(u, f"dl/{name}{k[k.rfind('.'):]}")
ts=[]
for k in jobs:
    t=threading.Thread(target=run,args=(k,)); t.start(); ts.append(t); time.sleep(5)
[t.join() for t in ts]


# ======================================================================
# STEP 3. Animations from the base (zlord_base.png = base0_c2.png); smash was redone in step 4
# ======================================================================
import sys, threading, time
from PIL import Image
from pixellab_api import *
base=Image.open('zlord_base.png').convert('RGBA')
jobs={
 "idle":("standing hunched, breathing heavily, huge shoulders rising and falling, arms swaying slightly",8),
 "walk":("lumbering heavy walk forward, stomping, huge arms swinging",8),
 "tackle":("crouches low and pulls a huge arm back, then charges forward leading with the shoulder and outstretched arm in a powerful body tackle",12),
 "swipe":("winds up and swipes one huge clawed arm in a wide horizontal arc in front of it",10),
 "smash":("raises both huge fists high above its head, then smashes them down hard onto the ground in front of it",14),
 "roar":("throws its head back and roars loudly with its jaw wide open, arms spread wide, chest puffed out",12),
 "death":("staggers, falls to its knees and collapses face down onto the ground, the crown falls off",14),
}
def run(k):
    for a in range(6):
        try: animate(base, jobs[k][0], jobs[k][1], k); return
        except Exception as e: print(k,"retry",e,flush=True); time.sleep(20*(a+1))
ts=[]
for k in jobs:
    t=threading.Thread(target=run,args=(k,)); t.start(); ts.append(t); time.sleep(5)
[t.join() for t in ts]


# ======================================================================
# STEP 4. Stronger smash (smash_c picked; its last 6 frames loop in game) and still ceiling rocks (50 candidates; 6, 14, 24, 25 and 34 picked, trimmed to assets/vfx/ceiling_rock_1..5.png)
# ======================================================================
import threading, time
from PIL import Image
from pixellab_api import *
base=Image.open('zlord_base.png').convert('RGBA')
SMASH=("rears up tall and lifts BOTH huge fists high ABOVE ITS HEAD, arms fully raised, holds for a moment, then brings both fists "
       "crashing DOWN with enormous force onto the ground in front of it, body bent forward low, the ground cracks and dust bursts up at the impact")
# style reference for rocks: a 48x48 patch of the boss (bone/stone shading)
ref=base.crop((30,20,78,68))
ROCK=["a single JAGGED CHUNK OF BROKEN STONE CEILING falling, angular cracked grey-brown cave rock with sharp broken edges, darker cracks, a few small pebbles stuck to it, lit from above, no background, no character",
      "a single heavy BROKEN SLAB OF DUNGEON CEILING, a cracked block of dark grey masonry stone with a rough broken edge and crumbling corners, a bit of moss, lit from above, no background, no character"]
def anim(k):
    for a in range(6):
        try: animate(base, SMASH, 16, k); return
        except Exception as e: print(k,'retry',e,flush=True); time.sleep(20*(a+1))
def rock(k):
    for a in range(6):
        try: style([ref], ROCK[k], "pixel art, crisp pixels, dark 1px outline, chunky readable shape filling the canvas, no anti-aliasing", f'rock{k}'); return
        except Exception as e: print('rock retry',e,flush=True); time.sleep(20*(a+1))
ts=[threading.Thread(target=anim,args=(k,)) for k in ['smash_b','smash_c']]+[threading.Thread(target=rock,args=(k,)) for k in range(2)]
for t in ts: t.start(); time.sleep(5)
[t.join() for t in ts]


# ======================================================================
# STEP 5. Packing: tags [name, source animation, first frame, last frame, fps, extra] into assets/characters/enemies/zombie_lord.png/.json
# ======================================================================
TAGS=[["idle","idle",1,8,8,{}],["walk","walk",1,8,9,{}],
 ["tackle_windup","tackle",5,11,10,{"hold":True}],["tackle_charge","tackle",12,12,10,{"hold":True}],
 ["swipe_windup","swipe",2,6,12,{"hold":True}],["swipe_hit","swipe",7,10,14,{}],
 ["smash_raise","smash_c",0,10,12,{"hold":True}],["smash_loop","smash_c",11,16,10,{}],
 ["roar","roar",0,8,12,{"hold":True}],["roar_end","roar",9,12,10,{}],
 ["death","death",0,14,10,{}]]
# 128x128 cells, 12 per row, same JSON layout as make_reaper.py step 8.


# ======================================================================
# STEP 6. A real walk cycle: the step 3 walk barely moved his legs. The first
# idle cell was the start frame; candidate C was picked and all 9 frames
# (start frame included, so the loop joins smoothly) were added as cells
# 85-93, and the "walk" tag now points at them (the old walk cells stay).
# ======================================================================
import threading, time
from PIL import Image
from pixellab_api import *
base=Image.open('base.png').convert('RGBA')  # cell 0 of zombie_lord.png
WALK_C=("menacing slow walk toward the right, big alternating steps with visible knee bends and feet lifting off the ground, "
        "torso leaning forward, arms swinging, a looping walk cycle")
animate(base, WALK_C, 8, 'walk_c')
