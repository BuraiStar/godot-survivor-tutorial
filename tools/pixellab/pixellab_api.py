"""Tiny PixelLab v2 API helpers used to make the enemy sheets.

The API key is not stored here: in the cloud session the network proxy adds
it. Elsewhere, replace "proxy-injected" with your own key (keep it secret).
"""
import json, base64, io, time, urllib.request
from PIL import Image
API="https://api.pixellab.ai/v2"
def call(method, path, body=None):
    req=urllib.request.Request(API+path, method=method, data=json.dumps(body).encode() if body else None,
        headers={"Content-Type":"application/json","Authorization":"Bearer proxy-injected"})
    with urllib.request.urlopen(req, timeout=120) as r: return json.load(r)
def b64(im):
    buf=io.BytesIO(); im.save(buf,'PNG'); return base64.b64encode(buf.getvalue()).decode()
def img(x):
    s=(x['base64'] if isinstance(x,dict) else x).split(',')[-1]
    return Image.open(io.BytesIO(base64.b64decode(s))).convert('RGBA')
def wait(jid):
    while True:
        time.sleep(6); j=call("GET",f"/background-jobs/{jid}")
        if j["status"]!="processing": return j
def animate(base, action, n, out):
    r=call("POST","/animate-with-text-v3",{"first_frame":{"type":"base64","base64":b64(base),"format":"png"},"action":action,"frame_count":n,"no_background":True})
    j=wait(r["background_job_id"]); json.dump(j,open(f'anim_{out}.json','w'))
    print(out, j["status"], (j.get("last_response") or {}).get("billing_usage"), flush=True)
def style(refs, desc, sdesc, out):
    st=[{"image":{"type":"base64","base64":b64(r),"format":"png"},"width":r.size[0],"height":r.size[1]} for r in refs]
    r=call("POST","/generate-with-style-v2",{"style_images":st,"description":desc,"style_description":sdesc,"no_background":True})
    j=wait(r["background_job_id"]); json.dump(j,open(f'style_{out}.json','w'))
    ims=[img(x) for x in j['last_response']['images']]
    for k,im in enumerate(ims): im.save(f'{out}_c{k}.png')
    print(out, j["status"], j['last_response'].get("billing_usage"), len(ims), ims[0].size, flush=True)
