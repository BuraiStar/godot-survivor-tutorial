"""Non-pixel concept drawing of the witch, built the way figure-drawing
tutorials do it, before any pixel work.

Run from the project root:  python3 tools/witch_sketch/make_sketch.py
Writes tools/witch_sketch/sketch.svg and sketch.png (rendered with the
pre-installed Chromium through Playwright).

Panels (three-quarter side view, facing right):
  1. construction - head-unit grid (7 heads), head circle + jaw, ribcage
     egg tilted back, pelvis bowl tilted forward, spine S-curve, joint
     circles, limb centre lines. Crotch at half height, knees halfway
     down the legs.
  2. body - clean contours over the construction, flat skin with one
     shadow tone, simple base clothes.
  3. witch - outfit, hair, wand and flame on the same body.
"""
import os
import subprocess
import textwrap

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 420, 1000
TOP, SOLE = 50, 950
HU = (SOLE - TOP) / 7          # head unit

INK = "#2a2233"
SKIN = "#f6d9cb"
SKIN_SH = "#e3b2a6"


def smooth(points, closed=True, tension=0.5):
    """Catmull-Rom through the points, as an SVG cubic path."""
    pts = list(points)
    n = len(pts)
    if n < 3:
        return "M" + " L".join(f"{x},{y}" for x, y in pts)
    d = f"M{pts[0][0]:.1f},{pts[0][1]:.1f}"
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        p0 = pts[(i - 1) % n] if closed or i > 0 else pts[0]
        p1 = pts[i]
        p2 = pts[(i + 1) % n]
        p3 = pts[(i + 2) % n] if closed or i + 2 < n else pts[-1]
        c1 = (p1[0] + (p2[0] - p0[0]) * tension / 3, p1[1] + (p2[1] - p0[1]) * tension / 3)
        c2 = (p2[0] - (p3[0] - p1[0]) * tension / 3, p2[1] - (p3[1] - p1[1]) * tension / 3)
        d += f" C{c1[0]:.1f},{c1[1]:.1f} {c2[0]:.1f},{c2[1]:.1f} {p2[0]:.1f},{p2[1]:.1f}"
    return d + (" Z" if closed else "")


# --------------------------------------------------------------- the body
# Figure space = one panel, 420 x 1000, soles at 950, 7 heads of ~128px.

SKULL = (200, 112, 54)          # cx, cy, r
FACE = [(150, 118), (154, 146), (172, 168), (198, 180), (220, 183), (238, 175), (252, 158), (258, 146),
        (255, 134), (258, 118), (250, 92)]
NECK = [(190, 160), (226, 168), (234, 212), (186, 212)]
# Back line: shoulder blade, waist, lumbar arch, bottom projecting back.
# Front line: bust, ribcage, belly, hip bone, crotch.
TORSO = [(190, 196), (162, 212), (142, 232), (144, 262), (150, 300), (160, 340), (170, 378), (162, 416),
         (142, 448), (130, 484), (136, 516), (160, 536), (196, 542), (224, 530), (248, 502), (264, 476),
         (264, 440), (256, 404), (256, 372), (266, 346), (290, 318), (288, 284), (272, 262), (280, 244),
         (262, 226), (236, 212), (232, 200)]
# Weight leg (far): thick thigh, knee, calf bulging at the back, slim ankle.
BACK_LEG = [(140, 500), (146, 580), (162, 660), (176, 724), (168, 790), (178, 862), (194, 910), (188, 936),
            (186, 952), (240, 952), (238, 938), (220, 920), (210, 904), (212, 840), (214, 760), (216, 722),
            (222, 650), (230, 580), (236, 520)]
# Free leg (near): knee forward, heel up, toes down.
FRONT_LEG = [(220, 500), (268, 480), (290, 560), (298, 640), (296, 712), (284, 790), (268, 870), (258, 904),
             (262, 930), (270, 952), (254, 956), (238, 930), (234, 904), (236, 830), (246, 760), (252, 716),
             (244, 646), (230, 580), (214, 540)]
# Arms taper shoulder -> elbow -> wrist; hands about as long as the face.
BACK_ARM = [(158, 232), (130, 262), (112, 300), (100, 326), (84, 340), (66, 346), (44, 340), (24, 346),
            (22, 356), (48, 366), (72, 364), (96, 354), (118, 336), (140, 302), (162, 280)]
FRONT_ARM = [(262, 226), (292, 244), (310, 280), (326, 322), (336, 320), (346, 282), (352, 250), (336, 250),
             (324, 290), (310, 306), (294, 282), (274, 278)]
FRONT_HAND = (344, 228, 14, 24)  # cx, cy, rx, ry - fist round the wand


_ids = [0]


def darker(hex_, k=0.2):
    """Shadow tone: darker and nudged towards blue-violet."""
    r, g, b = (int(hex_[i:i + 2], 16) for i in (1, 3, 5))
    r, g, b = int(r * (1 - k * 1.1)), int(g * (1 - k * 1.15)), int(b * (1 - k * 0.6) + 10 * k)
    return f"#{max(0, r):02x}{max(0, g):02x}{min(255, b):02x}"


def group(shapes, fill=SKIN, ink=INK, width=3.2, shade=True):
    """Shapes merged into one silhouette: strokes underneath, fills on top,
    so only the outside edge gets a line. With shade, the fill is drawn in
    the shadow tone and a copy nudged towards the light (top-left) is laid
    over it inside the silhouette, leaving a form shadow on the far side."""
    _ids[0] += 1
    cid = f"c{_ids[0]}"
    strokes = "".join(f'<path d="{d}" fill="{ink}" stroke="{ink}" stroke-width="{width * 2}" '
                      f'stroke-linejoin="round"/>' for d in shapes)
    if not shade:
        return strokes + "".join(f'<path d="{d}" fill="{fill}"/>' for d in shapes)
    clip = f'<clipPath id="{cid}">' + "".join(f'<path d="{d}"/>' for d in shapes) + "</clipPath>"
    dark = "".join(f'<path d="{d}" fill="{darker(fill)}"/>' for d in shapes)
    lit = (f'<g clip-path="url(#{cid})"><g transform="translate(-9,-6)">'
           + "".join(f'<path d="{d}" fill="{fill}"/>' for d in shapes) + "</g></g>")
    return clip + strokes + dark + lit


def ellipse_path(cx, cy, rx, ry):
    return (f"M{cx - rx},{cy} A{rx},{ry} 0 1,0 {cx + rx},{cy} A{rx},{ry} 0 1,0 {cx - rx},{cy} Z")


def head_shapes():
    cx, cy, r = SKULL
    return [ellipse_path(cx, cy, r, r), smooth(FACE)]


def body_silhouette(fill=SKIN):
    """Back limbs, torso + head, front limbs, each its own outlined group."""
    out = []
    out.append(group([smooth(BACK_ARM)], fill))
    out.append(group([smooth(BACK_LEG)], fill))
    out.append(group([smooth(TORSO), smooth(NECK)] + head_shapes(), fill))
    out.append(group([smooth(FRONT_LEG)], fill))
    out.append(group([smooth(FRONT_ARM), ellipse_path(*FRONT_HAND)], fill))
    return "".join(out)


def body_details(shade=True):
    """Anatomy lines inside the silhouette (the form shadow is automatic)."""
    s = []
    lines = [
        [(270, 330), (284, 334), (272, 346)],             # under-bust
        [(244, 424), (245, 432)],                         # navel
        [(208, 222), (232, 226), (252, 222)],             # collarbone
        [(214, 716), (204, 728)],                         # knees
        [(286, 708), (276, 722)],
        [(150, 296), (160, 316)],                         # shoulder blade
    ]
    for p in lines:
        s.append(f'<path d="{smooth(p, closed=False)}" fill="none" stroke="{INK}" stroke-width="2" '
                 f'stroke-linecap="round" opacity="0.6"/>')
    return "".join(s)


def face(eye="#3156c8"):
    """Big anime eyes set low on a short face, small nose and mouth."""
    return textwrap.dedent(f"""
      <path d="M204,118 Q216,110 230,116" stroke="{INK}" stroke-width="4" fill="none" stroke-linecap="round"/>
      <ellipse cx="218" cy="130" rx="9" ry="12" fill="#fff" stroke="{INK}" stroke-width="1.5"/>
      <ellipse cx="220" cy="131" rx="6.5" ry="10" fill="{eye}"/>
      <ellipse cx="221" cy="134" rx="3" ry="5" fill="#141a40"/>
      <circle cx="217" cy="125" r="2.6" fill="#fff"/>
      <path d="M241,119 Q248,115 253,120" stroke="{INK}" stroke-width="3.4" fill="none" stroke-linecap="round"/>
      <ellipse cx="248" cy="131" rx="4.5" ry="10" fill="{eye}"/>
      <circle cx="247" cy="126" r="1.8" fill="#fff"/>
      <path d="M206,104 Q218,99 230,103" stroke="#4a3a52" stroke-width="2.4" fill="none" stroke-linecap="round"/>
      <path d="M241,104 Q248,101 254,104" stroke="#4a3a52" stroke-width="2" fill="none" stroke-linecap="round"/>
      <path d="M257,142 L260,148 L255,150" stroke="{INK}" stroke-width="1.8" fill="none" stroke-linejoin="round"/>
      <path d="M236,162 Q242,165 248,161" stroke="{INK}" stroke-width="2.2" fill="none" stroke-linecap="round"/>
      <ellipse cx="210" cy="150" rx="9" ry="4" fill="#f2a0a0" opacity="0.5"/>
    """)


def hair(colour="#3b3358", shade="#262040", light="#6a5f92", length="long"):
    """Wavy hair with volume above the skull; the fringe stops above the
    eyes and the side lock sits behind the cheek so the face stays clear."""
    back = [(196, 54), (150, 66), (132, 110), (132, 170), (122, 240), (100, 300), (112, 296), (118, 330),
            (140, 300), (150, 340), (162, 296), (166, 230), (176, 170), (188, 120)]
    crown = [(140, 120), (138, 82), (160, 56), (198, 46), (238, 54), (262, 78), (270, 104), (262, 112),
             (252, 96), (244, 108), (232, 94), (222, 106), (206, 92), (194, 108), (182, 96), (170, 118),
             (162, 150), (156, 176), (146, 168)]
    out = group([smooth(back)], colour, width=3)
    out += group([smooth(crown)], colour, width=3)
    for p in ([(160, 70), (190, 58), (226, 60)], [(146, 120), (142, 180), (132, 240)],
              [(176, 76), (168, 110), (160, 150)]):
        out += f'<path d="{smooth(p, closed=False)}" stroke="{shade}" stroke-width="3" fill="none" ' \
               f'stroke-linecap="round"/>'
    out += f'<path d="{smooth([(168, 66), (196, 56), (228, 62)], closed=False)}" stroke="{light}" ' \
           f'stroke-width="6" fill="none" stroke-linecap="round" opacity="0.8"/>'
    return out


def construction():
    """Panel 1: the proportion scaffold."""
    g = []
    for i in range(8):
        y = TOP + i * HU
        g.append(f'<line x1="20" y1="{y:.0f}" x2="400" y2="{y:.0f}" stroke="#e07070" stroke-width="1.2" '
                 f'stroke-dasharray="6 4"/>')
        if i < 7:
            g.append(f'<text x="22" y="{y + HU / 2 + 5:.0f}" font-size="18" fill="#c04040" '
                     f'font-family="sans-serif">{i + 1}</text>')
    half = TOP + (SOLE - TOP) / 2
    knee = half + (SOLE - half) / 2
    for y, label in ((half, "crotch = half height"), (knee - 25, "knees = half the legs")):
        g.append(f'<line x1="40" y1="{y:.0f}" x2="400" y2="{y:.0f}" stroke="#4a7ad8" stroke-width="1.6"/>')
        g.append(f'<text x="290" y="{y - 6:.0f}" font-size="13" fill="#2a5ab8" font-family="sans-serif">'
                 f'{label}</text>')
    ink = 'stroke="#5a4a6a" stroke-width="2.2" fill="none"'
    cx, cy, r = SKULL
    g.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" {ink}/>')
    g.append(f'<path d="M154,140 Q180,180 222,183 Q250,170 258,140" {ink}/>')
    g.append(f'<path d="M150,118 Q205,132 256,118" {ink} stroke-dasharray="4 3"/>')   # eye line
    g.append(f'<line x1="206" y1="166" x2="210" y2="214" {ink}/>')                   # neck
    g.append(f'<ellipse cx="216" cy="292" rx="66" ry="84" transform="rotate(-12 216 292)" {ink}/>')  # ribcage
    g.append(f'<path d="M136,440 Q134,540 206,540 Q266,520 264,440 Z" transform="rotate(10 200 480)" {ink}/>')
    g.append(f'<path d="M200,214 Q178,300 192,380 Q200,430 190,470" {ink} stroke-dasharray="5 4"/>')  # spine
    for x, y, rr in ((156, 240, 14), (270, 240, 14), (108, 322, 11), (322, 314, 11), (78, 352, 8),
                     (344, 252, 8), (186, 500, 16), (246, 500, 16), (196, 724, 14), (276, 712, 14),
                     (200, 910, 9), (248, 906, 9)):
        g.append(f'<circle cx="{x}" cy="{y}" r="{rr}" {ink}/>')
    for pts in ([(156, 240), (108, 322), (78, 352), (30, 354)], [(270, 240), (322, 314), (344, 252), (344, 210)],
                [(186, 500), (196, 724), (200, 910), (226, 946)], [(246, 500), (276, 712), (248, 906),
                                                                     (262, 950)]):
        g.append(f'<path d="{smooth(pts, closed=False)}" {ink}/>')
    return "".join(g)


def witch_outfit():
    """Panel 3 extras: dress, sleeves, capelet, boots, wand, flame."""
    dress = "#f4f4fb"
    dress_sh = "#c9cbe6"
    blue = "#3e62d4"
    blue_d = "#25368a"
    gold = "#e8bc4e"
    out = []
    # Boots, knee-high.
    out.append(group([smooth([(168, 760), (216, 756), (212, 840), (210, 904), (220, 920), (238, 938), (240, 952),
                              (186, 952), (188, 936), (194, 910), (178, 862), (168, 790)])], "#3c3660"))
    out.append(group([smooth([(250, 752), (292, 752), (284, 790), (268, 870), (258, 904), (262, 930), (270, 952),
                              (254, 956), (238, 930), (234, 904), (236, 830), (246, 760)])], "#3c3660"))
    # Skirt: fitted over the hips, flaring and swept back.
    skirt = [(168, 404), (258, 402), (270, 450), (292, 540), (316, 640), (326, 700), (282, 716), (232, 708),
             (184, 720), (126, 724), (96, 700), (118, 600), (138, 470)]
    out.append(group([smooth(skirt)], dress))
    for p in ([(212, 440), (196, 580), (176, 716)], [(240, 440), (258, 580), (276, 712)],
              [(178, 450), (148, 580), (128, 716)]):
        out.append(f'<path d="{smooth(p, closed=False)}" stroke="{dress_sh}" stroke-width="7" fill="none" '
                   f'stroke-linecap="round"/>')
    out.append(f'<path d="{smooth([(96, 702), (184, 720), (232, 708), (282, 716), (326, 700)], closed=False)}" '
               f'stroke="{blue}" stroke-width="8" fill="none" stroke-linecap="round"/>')
    # Bodice over the torso.
    bodice = [(146, 236), (276, 240), (292, 300), (286, 330), (262, 346), (256, 372), (258, 404), (170, 404),
              (170, 378), (160, 340), (150, 300), (144, 262)]
    out.append(group([smooth(bodice)], dress))
    out.append(f'<path d="M270,326 Q286,334 272,348" stroke="{dress_sh}" stroke-width="5" fill="none"/>')
    # Sash and buckle.
    out.append(group([smooth([(166, 390), (258, 388), (260, 414), (166, 416)])], blue))
    out.append(group([ellipse_path(214, 402, 12, 13)], gold))
    # Capelet with clasp.
    out.append(group([smooth([(136, 242), (180, 204), (236, 204), (282, 232), (298, 268), (262, 278),
                              (220, 264), (176, 278), (128, 274)])], blue))
    out.append(group([ellipse_path(214, 214, 8, 8)], gold))
    # Bell sleeves at the wrists.
    out.append(group([smooth([(108, 322), (90, 336), (72, 356), (100, 362), (120, 340)])], dress))
    out.append(group([smooth([(322, 304), (348, 290), (358, 262), (334, 256), (326, 284)])], dress))
    return "".join(out)


def wand_and_flame():
    return textwrap.dedent("""
      <defs>
        <radialGradient id="glow"><stop offset="0" stop-color="#bfe0ff" stop-opacity="0.9"/>
          <stop offset="1" stop-color="#5aa0ff" stop-opacity="0"/></radialGradient>
      </defs>
      <circle cx="42" cy="300" r="56" fill="url(#glow)"/>
      <g transform="translate(-28,0)">
      <path d="M70,342 C40,330 42,300 56,286 C56,300 62,304 66,296 C62,276 70,258 84,246 C80,266 92,276 96,292
               C100,282 104,276 104,268 C114,292 106,330 70,342 Z" fill="#4e8cff" stroke="#2c4fb0" stroke-width="2.5"/>
      <path d="M72,336 C58,326 60,308 68,298 C70,310 76,312 80,300 C84,312 92,318 88,330 C84,336 78,338 72,336 Z"
            fill="#cfe6ff"/>
      </g>
      <line x1="340" y1="260" x2="394" y2="120" stroke="#2a2233" stroke-width="8" stroke-linecap="round"/>
      <line x1="340" y1="260" x2="394" y2="120" stroke="#ecebf4" stroke-width="4" stroke-linecap="round"/>
      <circle cx="396" cy="110" r="28" fill="url(#glow)"/>
      <path d="M396,94 L406,110 L396,126 L386,110 Z" fill="#5aa0ff" stroke="#2a2233" stroke-width="2.5"/>
      <path d="M404,70 l3,8 l8,3 l-8,3 l-3,8 l-3,-8 l-8,-3 l8,-3 Z" fill="#d8ecff"/>
      <path d="M368,84 l3,7 l7,3 l-7,3 l-3,7 l-3,-7 l-7,-3 l7,-3 Z" fill="#d8ecff"/>
    """)


def panel(x, content, title):
    return (f'<g transform="translate({x},0)"><rect width="{W}" height="{H}" fill="#fbf8f1"/>'
            f'<text x="20" y="32" font-size="22" font-family="sans-serif" fill="#444">{title}</text>'
            f'{content}</g>')


def main():
    p1 = construction()
    base_clothes = (group([smooth([(148, 252), (276, 252), (292, 300), (286, 330), (262, 346), (162, 344),
                                   (152, 300)])], "#8f8fa6")
                    + group([smooth([(142, 452), (262, 446), (266, 478), (248, 502), (224, 530), (196, 542),
                                     (160, 536), (136, 516), (130, 484)])], "#8f8fa6"))
    p2 = (body_silhouette() + body_details() + base_clothes + face() + hair(length="short"))
    p3 = (hair() + body_silhouette() + body_details() + witch_outfit()
          + group([smooth(FRONT_ARM), ellipse_path(*FRONT_HAND)]) + face() + hair_front_only() + wand_and_flame())
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W * 3 + 40}" height="{H}" '
           f'viewBox="0 0 {W * 3 + 40} {H}">'
           + panel(0, p1 + f'<g opacity="0.35">{body_silhouette()}</g>', "1. Construction (7 heads)")
           + panel(W + 20, p2, "2. Female body")
           + panel(2 * W + 40, p3, "3. Witch")
           + "</svg>")
    with open(os.path.join(HERE, "sketch.svg"), "w") as f:
        f.write(svg)
    js = textwrap.dedent(f"""
      const {{ chromium }} = require('playwright');
      (async () => {{
        const b = await chromium.launch();
        const p = await b.newPage({{ viewport: {{ width: {W * 3 + 40}, height: {H} }}, deviceScaleFactor: 1 }});
        await p.goto('file://{os.path.join(HERE, "sketch.svg")}');
        await p.screenshot({{ path: '{os.path.join(HERE, "sketch.png")}' }});
        await b.close();
      }})();
    """)
    subprocess.run(["node", "-e", js], check=True)
    print("wrote sketch.svg / sketch.png")


def hair_front_only(colour="#3b3358", shade="#262040", light="#6a5f92"):
    crown = [(140, 120), (138, 82), (160, 56), (198, 46), (238, 54), (262, 78), (270, 104), (262, 112),
             (252, 96), (244, 108), (232, 94), (222, 106), (206, 92), (194, 108), (182, 96), (170, 118),
             (162, 150), (156, 176), (146, 168)]
    out = group([smooth(crown)], colour, width=3)
    out += f'<path d="{smooth([(168, 66), (196, 56), (228, 62)], closed=False)}" stroke="{light}" ' \
           f'stroke-width="6" fill="none" stroke-linecap="round" opacity="0.8"/>'
    out += f'<path d="{smooth([(176, 76), (168, 110), (160, 150)], closed=False)}" stroke="{shade}" ' \
           f'stroke-width="3" fill="none" stroke-linecap="round"/>'
    return out


if __name__ == "__main__":
    main()
