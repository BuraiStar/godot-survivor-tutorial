#!/usr/bin/env python3
"""Synthesizes every sound effect in the game (no recordings needed).

    python3 tools/make_sfx.py            # writes assets/audio/sfx/*.ogg
    python3 tools/make_sfx.py fireball   # only sounds whose name contains "fireball"

Each sound is built from oscillators, filtered noise, plucked strings,
bell partials and a small reverb, then normalised and saved as Ogg Vorbis.
Sounds with variants are saved as name_1.ogg, name_2.ogg, ... and the game
(scripts/audio/sfx.gd) picks one at random each time.

Names:
  cast_<skill>     a skill going off (snake_case of the skill name)
  imp_<thing>      a skill's impact (explosions, landings, shatters)
  hit_<type>       an enemy taking a hit (physical / fire / cold / lightning / chaos)
  others           player, pickups, UI and hub sounds
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy import signal as sg

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")
rng = np.random.default_rng(1234)


# --- Building blocks -----------------------------------------------------------

def n(d):
    return max(int(SR * d), 1)


def tt(d):
    return np.arange(n(d)) / SR


def osc(freq, d, kind="sine", phase=0.0):
    """freq: number or array (Hz per sample)."""
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n(d),))
    ph = phase + 2 * np.pi * np.cumsum(f) / SR
    if kind == "sine":
        return np.sin(ph)
    if kind == "square":
        return np.sign(np.sin(ph))
    if kind == "saw":
        return 2.0 * ((ph / (2 * np.pi)) % 1.0) - 1.0
    if kind == "tri":
        return 2.0 * np.abs(2.0 * ((ph / (2 * np.pi)) % 1.0) - 1.0) - 1.0
    raise ValueError(kind)


def noise(d, color="white"):
    w = rng.standard_normal(n(d))
    if color == "white":
        return w / 3.0
    if color == "pink":
        b, a = [0.049922035, -0.095993537, 0.050612699, -0.004408786], [1, -2.494956002, 2.017265875, -0.522189400]
        p = sg.lfilter(b, a, w)
        return p / (np.max(np.abs(p)) + 1e-9)
    if color == "brown":
        b = np.cumsum(w)
        b = sg.lfilter([1, -1], [1, -0.995], b)
        return b / (np.max(np.abs(b)) + 1e-9)
    raise ValueError(color)


def glide(f0, f1, d, curve="exp"):
    x = np.linspace(0, 1, n(d))
    if curve == "exp":
        return f0 * (f1 / f0) ** x
    return f0 + (f1 - f0) * x


def env(d, attack=0.005, decay=None, shape=4.0, hold=0.0):
    """Quick attack, then an exponential-ish fall to 0 by the end."""
    x = tt(d)
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    fall = np.clip((x - attack - hold) / max(d - attack - hold, 1e-4), 0, 1)
    return a * np.exp(-shape * fall) * (1 - fall)


def swell(d, peak=0.6, shape=2.0):
    """Rises to peak (0..1 of the length), then falls."""
    x = np.linspace(0, 1, n(d))
    up = np.clip(x / peak, 0, 1) ** shape
    down = np.clip((1 - x) / (1 - peak), 0, 1) ** 1.5
    return np.where(x < peak, up, down)


def butter(x, kind, fc, order=2):
    if kind == "band":
        lo, hi = fc
        sos = sg.butter(order, [max(lo, 20) / (SR / 2), min(hi, SR / 2 - 100) / (SR / 2)], "bandpass", output="sos")
    else:
        sos = sg.butter(order, min(max(fc, 20), SR / 2 - 100) / (SR / 2), kind, output="sos")
    return sg.sosfilt(sos, x)


def svf(x, fc, q=0.7, mode="lp"):
    """State-variable filter with a moving cutoff (fc: number or array)."""
    fc = np.broadcast_to(np.asarray(fc, dtype=float), x.shape)
    f = 2 * np.sin(np.pi * np.clip(fc, 20, SR / 6) / SR)
    damp = 1.0 / q
    low = band = 0.0
    out = np.empty_like(x)
    for i in range(len(x)):
        low += f[i] * band
        high = x[i] - low - damp * band
        band += f[i] * high
        out[i] = low if mode == "lp" else band if mode == "bp" else high
    return out


def pluck(freq, d, damping=0.996, bright=0.5):
    """Karplus-Strong plucked string."""
    period = max(int(SR / freq), 2)
    buf = rng.uniform(-1, 1, period)
    out = np.empty(n(d))
    idx = 0
    for i in range(len(out)):
        nxt = (idx + 1) % period
        v = buf[idx]
        out[i] = v
        buf[idx] = damping * 0.5 * (v + buf[nxt])
        idx = nxt
    return out


def bell(freq, d, ratios=(1, 2.76, 5.4, 8.93), decays=(1.0, 0.6, 0.35, 0.2), amps=(1, 0.6, 0.4, 0.25)):
    out = np.zeros(n(d))
    x = tt(d)
    for r, dc, a in zip(ratios, decays, amps):
        out += a * np.sin(2 * np.pi * freq * r * x) * np.exp(-x / (d * dc * 0.35))
    return out


def crackle(d, rate=60.0, lo=1500, hi=7000, decay=0.003, amp_env=None):
    """Random little pops (fire, debris, electricity)."""
    out = np.zeros(n(d))
    count = int(rate * d)
    click = np.exp(-np.arange(n(decay * 6)) / (SR * decay)) * rng.standard_normal(n(decay * 6))
    for _ in range(count):
        at = rng.integers(0, max(len(out) - len(click), 1))
        out[at:at + len(click)] += click * rng.uniform(0.3, 1.0)
    out = butter(out, "band", (lo, hi))
    if amp_env is not None:
        out *= amp_env
    return out


def fm(carrier, ratio, index, d):
    """FM tone; carrier/index can be arrays."""
    car = np.broadcast_to(np.asarray(carrier, dtype=float), (n(d),))
    idx = np.broadcast_to(np.asarray(index, dtype=float), (n(d),))
    mod = np.sin(2 * np.pi * np.cumsum(car * ratio) / SR)
    return np.sin(2 * np.pi * np.cumsum(car) / SR + idx * mod)


def reverb(x, mix=0.25, size=0.6, bright=3500):
    ir_len = n(size)
    ir = rng.standard_normal(ir_len) * np.exp(-np.arange(ir_len) / (ir_len / 5.0))
    ir = butter(ir, "low", bright)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    dry = np.concatenate([x, np.zeros(ir_len)])
    wet = sg.fftconvolve(x, ir)[: len(dry)]
    wet = np.pad(wet, (0, len(dry) - len(wet)))
    return (1 - mix) * dry + mix * wet * 0.6


def echo(x, delay=0.12, feedback=0.35, taps=3):
    d = n(delay)
    out = np.concatenate([x, np.zeros(d * taps)])
    for k in range(1, taps + 1):
        out[d * k: d * k + len(x)] += x * feedback ** k
    return out


def drive(x, amount=2.0):
    return np.tanh(x * amount) / np.tanh(amount)


def crush(x, bits=6, hold=3):
    y = np.repeat(x[::hold], hold)[: len(x)]
    q = 2 ** bits
    return np.round(y * q) / q


def mix(length, *parts):
    """parts: (start_seconds, signal, gain)."""
    total = max([n(length)] + [n(s) + len(sig) for s, sig, _ in parts])
    out = np.zeros(total)
    for s, sig, g in parts:
        i = n(s) if s > 0 else 0
        out[i:i + len(sig)] += sig * g
    return out


def fade_tail(x, d=0.02):
    k = min(n(d), len(x))
    x = x.copy()
    x[-k:] *= np.linspace(1, 0, k)
    return x


def trim(x, threshold=0.0015):
    idx = np.nonzero(np.abs(x) > threshold * np.max(np.abs(x) + 1e-9))[0]
    if len(idx) == 0:
        return x
    return x[: idx[-1] + 1]


# --- Families ------------------------------------------------------------------

def whoosh(d, f0=500, f1=2000, q=1.2, peak=0.5, color="white"):
    return svf(noise(d, color), glide(f0, f1, d), q, "bp") * swell(d, peak)


def thump(d=0.3, f0=120, f1=40, shape=5):
    return osc(glide(f0, f1, d), d) * env(d, 0.003, shape=shape)


def boom(d=1.0, size=1.0, bright=3000):
    body = svf(noise(d, "brown"), glide(bright, 120, d), 0.8, "lp") * env(d, 0.004, shape=4)
    hit = thump(0.45 * size, 110, 32)
    crack = butter(noise(0.04), "high", 1500) * env(0.04, 0.001)
    debris = crackle(d, 50 * size, 800, 5000, amp_env=env(d, 0.05, shape=3))
    return mix(d, (0, body, 1.0), (0, hit, 0.9 * size), (0, crack, 0.5), (0.03, debris, 0.35))


def fire_burst(d=0.6, f0=400, f1=1800, crack=1.0):
    roar = svf(noise(d, "pink"), glide(f0, f1, d), 0.9, "bp") * swell(d, 0.25)
    low = butter(noise(d, "brown"), "low", 300) * env(d, 0.02, shape=3)
    pops = crackle(d, 80 * crack, 1500, 7000, amp_env=env(d, 0.02, shape=2))
    return mix(d, (0, roar, 1.0), (0, low, 0.6), (0, pops, 0.5))


def ice_pings(d=0.5, count=10, lo=2500, hi=6500, spread=0.25):
    parts = []
    for _ in range(count):
        f = rng.uniform(lo, hi)
        parts.append((rng.uniform(0, spread), bell(f, rng.uniform(0.08, 0.25), ratios=(1, 2.3, 3.9), decays=(1, 0.5, 0.3)), rng.uniform(0.2, 0.5)))
    return mix(d, *parts)


def ice_crack(d=0.4):
    snap = butter(noise(0.03), "high", 2500) * env(0.03, 0.0005)
    return mix(d, (0, snap, 1.0), (0.005, ice_pings(d, 8, 2000, 6000, 0.08), 0.8))


def shatter(d=0.7, count=26):
    crash = butter(noise(0.25), "high", 3000) * env(0.25, 0.001, shape=6)
    return mix(d, (0, crash, 0.7), (0, ice_pings(d, count, 1800, 7500, 0.35), 1.0), (0, thump(0.15, 300, 120), 0.3))


def zap(d=0.25, lo=300, hi=2600, step=0.006):
    steps = int(d / step) + 1
    freqs = np.repeat(rng.uniform(lo, hi, steps), n(step))[: n(d)]
    buzz = osc(freqs, d, "saw") * 0.6 + osc(freqs * 1.01, d, "square") * 0.3
    buzz = butter(buzz, "high", 400)
    sizzle = crackle(d, 300, 3000, 12000)
    return (buzz + sizzle * 0.8) * env(d, 0.002, shape=3)


def thunder(d=1.6):
    crack = butter(noise(0.06), "high", 1200) * env(0.06, 0.0005)
    roll = butter(noise(d, "brown"), "low", 500) * swell(d, 0.12, 1.0)
    rumble = osc(glide(70, 35, d), d) * env(d, 0.02, shape=3)
    return mix(d, (0, zap(0.12, 800, 5000), 0.6), (0, crack, 1.0), (0.02, roll, 1.0), (0.02, rumble, 0.4))


def bow(d=0.35, string=150, whiz=1.0):
    twang = pluck(string, d, 0.994) * env(d, 0.001, shape=3)
    click = butter(noise(0.01), "high", 2000) * env(0.01, 0.0005)
    air = whoosh(0.22, 2500, 1200, 1.5, 0.3)
    return mix(d, (0, click, 0.6), (0, twang, 0.9), (0.02, air, 0.5 * whiz))


def swing(d=0.25, f0=300, f1=1400, heavy=0.0):
    air = whoosh(d, f0, f1, 1.3, 0.55, "pink")
    return mix(d, (0, air, 1.0), (d * 0.5, thump(0.15, 90, 50), heavy))


def metal(freq=420, d=0.6):
    return mix(d, (0, bell(freq, d, (1, 2.71, 5.17, 8.3), (1, 0.7, 0.4, 0.25)), 0.8),
               (0, butter(noise(0.02), "high", 3000) * env(0.02, 0.0005), 0.6))


def air(d=0.35, string=150, whiz=1.0):
    """The arrow leaving, without the string (the twang is its own sound,
    bow_twang, played with every bow shot)."""
    return mix(d, (0.02, whoosh(0.22, 2500, 1200, 1.5, 0.3), 0.5 * whiz))


def bend(x, ratio_start, ratio_end):
    """Pitch-bends a sound by resampling: playback speed glides between the ratios."""
    speed = np.linspace(ratio_start, ratio_end, len(x))
    pos = np.cumsum(speed)
    pos = pos[pos < len(x) - 1]
    return np.interp(pos, np.arange(len(x)), x)


def twang(kind):
    """8 bow strings. Each: a nock click, the string (Karplus-Strong), a
    wooden body knock and the string slapping the bracer, tuned differently."""
    click = lambda hp=2000, d=0.012: butter(noise(d), "high", hp) * env(d, 0.0005)
    knock = lambda f=180, d=0.08: thump(d, f, f * 0.6, 8)
    slap = lambda d=0.03: butter(noise(d), "band", (700, 3500)) * env(d, 0.0008)
    if kind == 1:  # longbow: low, long ring
        return mix(0.6, (0, click(), 0.5), (0, pluck(110, 0.6, 0.997) * env(0.6, 0.001, shape=2.5), 1.0), (0, knock(150), 0.4))
    if kind == 2:  # short bow: high and quick
        return mix(0.3, (0, click(3000), 0.5), (0, pluck(195, 0.3, 0.990) * env(0.3, 0.001, shape=4), 1.0), (0.004, slap(), 0.4))
    if kind == 3:  # heavy war bow: deep, a creak and a thud
        creak = svf(osc(glide(90, 60, 0.12), 0.12, "saw"), 600, 3.0, "bp") * swell(0.12, 0.7)
        return mix(0.7, (0, creak, 0.25), (0.1, click(1500), 0.6), (0.1, pluck(92, 0.55, 0.996) * env(0.55, 0.001, shape=3), 1.0), (0.1, knock(120, 0.12), 0.7))
    if kind == 4:  # recurve: bright and snappy, a hard slap
        return mix(0.4, (0, click(2500), 0.6), (0, drive(pluck(150, 0.35, 0.993), 1.8) * env(0.35, 0.001, shape=4), 0.9), (0.003, slap(0.04), 0.8))
    if kind == 5:  # composite: twangy, the pitch sags as it settles
        return mix(0.5, (0, click(), 0.5), (0, bend(pluck(170, 0.55, 0.996), 1.12, 0.94)[:n(0.45)] * env(0.45, 0.001, shape=3), 1.0), (0, knock(200), 0.3))
    if kind == 6:  # hunting bow: soft and muffled
        return mix(0.4, (0, click(1200), 0.3), (0, butter(pluck(130, 0.4, 0.993), "low", 1400) * env(0.4, 0.002, shape=3), 1.2), (0, knock(140, 0.1), 0.5))
    if kind == 7:  # tight crisp string: very short, mostly the click
        return mix(0.22, (0, click(3500, 0.02), 0.9), (0, pluck(220, 0.22, 0.985) * env(0.22, 0.0005, shape=5), 0.8), (0.002, slap(0.02), 0.5))
    # 8: deep twang with a buzzing string
    buzz = pluck(100, 0.55, 0.996)
    buzz = buzz + 0.35 * np.sign(buzz) * (np.abs(buzz) > 0.3)
    return mix(0.55, (0, click(), 0.5), (0, butter(buzz, "low", 3500) * env(0.55, 0.001, shape=3), 0.9), (0, knock(160), 0.4))


def blast(kind):
    """8 explosion bodies; elemental blasts add their own layer on top."""
    if kind == 1:  # deep boom, long rumble
        return mix(1.4, (0, boom(1.0, 1.3, 1800), 1.0), (0.05, rumble(1.3, 34), 0.6), (0, thump(0.6, 80, 26), 0.8))
    if kind == 2:  # sharp crack-bang, short
        crack = butter(noise(0.05), "high", 2500) * env(0.05, 0.0003, shape=6)
        return mix(0.7, (0, crack, 1.0), (0, boom(0.5, 0.8, 6000), 0.8), (0, thump(0.2, 180, 60), 0.6))
    if kind == 3:  # debris: rocks and grit raining down after
        return mix(1.5, (0, boom(0.7, 1.0, 3000), 0.9), (0.08, crackle(1.3, 110, 600, 5000, amp_env=env(1.3, 0.1, shape=2.5)), 0.8), (0.3, crackle(1.0, 40, 200, 1200, amp_env=env(1.0, 0.1, shape=2)), 0.5))
    if kind == 4:  # double: two booms close together
        return mix(1.1, (0, boom(0.6, 0.9, 3500), 0.8), (0.11, boom(0.9, 1.2, 2200), 1.0))
    if kind == 5:  # muffled, far away, echoing
        x = butter(boom(1.0, 1.2, 1200), "low", 700)
        return echo(x, 0.18, 0.3, 2)
    if kind == 6:  # huge, with a long tail
        return reverb(mix(1.8, (0, boom(1.4, 1.5, 3000), 1.0), (0, thump(0.9, 70, 22), 1.0), (0.05, rumble(1.7, 30), 0.7)), 0.4, 1.2)
    if kind == 7:  # punchy and compact
        snap = butter(noise(0.12), "band", (900, 6000)) * env(0.12, 0.001, shape=5)
        return mix(0.5, (0, snap, 0.9), (0, thump(0.3, 160, 55, 6), 1.0), (0, butter(noise(0.3, "brown"), "low", 900) * env(0.3, 0.002, shape=5), 0.7))
    # 8: blast that sizzles out
    hiss = butter(noise(1.2), "high", 3000) * swell(1.2, 0.15, 1.0)
    return mix(1.3, (0, boom(0.7, 1.0, 4000), 1.0), (0.08, butter(hiss, "low", 7000), 0.2), (0.1, crackle(1.0, 90, 3000, 9000, amp_env=env(1.0, 0.05, shape=2)), 0.4))


def chime(freqs, d=0.6, gap=0.05, wave="sine"):
    parts = []
    for i, f in enumerate(freqs):
        dd = d - i * gap
        tone = osc(f, dd, wave) * env(dd, 0.003, shape=5) + 0.3 * osc(f * 2.01, dd) * env(dd, 0.003, shape=8)
        parts.append((i * gap, tone, 0.6))
    return mix(d, *parts)


def shimmer(d=0.6, lo=4000, hi=9000):
    return butter(noise(d), "band", (lo, hi)) * swell(d, 0.3) * (0.6 + 0.4 * osc(17, d))


def chaos(d=0.8, base=55, peak=0.6):
    drone = sum(osc(base * k * (1 + 0.006 * j), d, "saw") for k, j in ((1, 0), (1, 1), (1.5, -1), (2, 2)))
    drone = drone * osc(base * 0.6, d)  # ring modulation
    drone = svf(drone, glide(300, 1600, d), 1.5, "lp")
    whisper = butter(noise(d), "band", (600, 2400)) * swell(d, peak) * 0.5
    return (drone * 0.3 + whisper) * swell(d, peak)


def bone_crack(d=0.25):
    parts = [(0, thump(0.12, 220, 90), 0.7)]
    for i in range(4):
        parts.append((i * 0.018 + rng.uniform(0, 0.01), butter(noise(0.015), "band", (900, 3500)) * env(0.015, 0.0005), rng.uniform(0.5, 1)))
    return mix(d, *parts)


def bubbles(d=0.6, count=14, lo=300, hi=900):
    parts = []
    for _ in range(count):
        f = rng.uniform(lo, hi)
        bd = rng.uniform(0.03, 0.07)
        parts.append((rng.uniform(0, d - bd), osc(glide(f, f * 2.2, bd), bd) * env(bd, 0.002, shape=3), rng.uniform(0.3, 0.8)))
    return mix(d, *parts)


def caw(d=0.28, f=620):
    car = glide(f * 1.15, f * 0.8, d)
    s = fm(car, 0.5, glide(6, 2, d, "lin"), d) + 0.4 * butter(noise(d), "band", (900, 2600))
    return svf(drive(s, 2.5), 1400, 2.0, "bp") * swell(d, 0.15, 1.0)


def screech(d=0.45):
    f = glide(3300, 2300, d) * (1 + 0.03 * osc(32, d))
    return (osc(f, d) * 0.7 + 0.3 * butter(noise(d), "band", (2000, 5000))) * swell(d, 0.12, 1.0)


def growl(d=0.9, f0=85, f1=60):
    f = glide(f0, f1, d) * (1 + 0.08 * noise(d, "brown"))
    s = osc(f, d, "saw") * (0.6 + 0.4 * np.abs(osc(23, d)))
    s = drive(svf(s, 700, 1.8, "bp") + 0.3 * butter(noise(d, "pink"), "band", (200, 900)), 3.0)
    return s * swell(d, 0.25, 1.0)


def rumble(d=1.2, f=45):
    return (butter(noise(d, "brown"), "low", 220) + 0.5 * osc(glide(f * 1.3, f, d), d)) * swell(d, 0.15, 1.0)


def riser(d=0.6, f0=200, f1=1200, wave="saw"):
    tone = svf(osc(glide(f0, f1, d), d, wave) + osc(glide(f0, f1, d) * 1.005, d, wave), glide(600, 4000, d), 1.2, "lp")
    return tone * swell(d, 0.85, 1.2) * 0.5


def thwip(d=0.12, f0=2600, f1=900):
    return osc(glide(f0, f1, d), d, "tri") * env(d, 0.001, shape=5)


def gust(d=0.8, lo=200, hi=1600):
    """Wind: slow moving band-passed noise."""
    lfo = 0.5 + 0.5 * osc(3.0, d)
    return svf(noise(d, "pink"), lo + (hi - lo) * lfo, 1.8, "bp") * swell(d, 0.4, 1.0)


def blade(d=0.25):
    """A metallic scrape/slice."""
    scrape = butter(noise(d), "band", (3000, 8000)) * swell(d, 0.2)
    ring = bell(2200, d, (1, 1.48, 2.6), (1, 0.6, 0.3), (0.4, 0.3, 0.2))
    return mix(d, (0, scrape, 0.6), (0, ring, 0.5), (0, whoosh(d, 600, 2200, 1.3, 0.4), 0.6))


# --- The sound list ------------------------------------------------------------
# Each entry: name -> function returning a signal. A list of functions
# makes variants (name_1, name_2, ...).

def S():
    s = {}

    # ---------------- Witch ----------------
    s["cast_magic_bolt"] = lambda: mix(0.45, (0, whoosh(0.35, 800, 2500, 2.0, 0.3), 0.6), (0, chime([880, 1320], 0.4, 0.03, "tri"), 0.5), (0, shimmer(0.3), 0.3))
    s["cast_fireball"] = lambda: mix(0.7, (0, fire_burst(0.6, 250, 1400), 1.0), (0, whoosh(0.45, 300, 1200, 1.0, 0.3, "pink"), 0.6))
    s["cast_corpse_explosion"] = lambda: mix(0.8, (0, bone_crack(0.2), 0.8), (0.05, boom(0.7, 0.8, 2200), 0.9), (0.05, bubbles(0.4, 10, 150, 400), 0.4))
    s["cast_spark"] = lambda: mix(0.5, (0, zap(0.18, 1500, 4500, 0.004), 0.7), (0.05, zap(0.12, 2000, 6000, 0.003), 0.4), (0.1, zap(0.1, 1800, 5000, 0.003), 0.3))
    s["cast_summon_skeletons"] = lambda: mix(1.0, (0, bone_crack(0.25), 0.7), (0.12, bone_crack(0.25), 0.6), (0.25, bone_crack(0.25), 0.5), (0, chaos(0.9, 45, 0.5), 0.6), (0, rumble(0.8, 40), 0.4))
    s["cast_zap"] = lambda: mix(0.5, (0, butter(noise(0.03), "high", 2000) * env(0.03, 0.0005), 0.8), (0, zap(0.3, 400, 3500), 1.0))
    s["cast_ice_trap"] = lambda: mix(0.5, (0, whoosh(0.2, 1500, 600, 1.2, 0.4), 0.4), (0.15, metal(900, 0.3), 0.4), (0.15, ice_pings(0.3, 5, 3000, 6000, 0.05), 0.6))
    s["cast_ice_pillar"] = lambda: mix(0.9, (0, rumble(0.5, 60), 0.6), (0, riser(0.4, 400, 1600, "tri"), 0.4), (0.3, ice_crack(0.5), 1.0))
    s["cast_frost_nova"] = lambda: mix(0.9, (0, whoosh(0.7, 3000, 700, 0.9, 0.15), 0.8), (0, ice_pings(0.8, 18, 2500, 7000, 0.3), 0.7), (0, thump(0.25, 160, 60), 0.5))
    s["cast_ice_bolt"] = lambda: mix(0.4, (0, whoosh(0.3, 3500, 1500, 1.4, 0.2), 0.7), (0, ice_pings(0.3, 4, 3500, 7000, 0.04), 0.6))
    s["cast_ball_lightning"] = lambda: mix(0.9, (0, zap(0.8, 120, 700, 0.012) * (0.6 + 0.4 * osc(9, 0.8)), 0.8), (0, osc(110, 0.8, "saw") * swell(0.8, 0.2), 0.15))
    s["cast_thunderstorm"] = lambda: mix(1.8, (0, rumble(1.6, 40), 0.7), (0.4, thunder(1.4), 1.0))
    s["cast_contagion"] = lambda: mix(0.8, (0, bubbles(0.7, 18, 200, 600), 0.8), (0, butter(noise(0.6), "band", (500, 1800)) * swell(0.6, 0.3), 0.5), (0, chaos(0.6, 70, 0.4), 0.3))
    s["cast_comet"] = lambda: mix(1.2, (0, whoosh(1.0, 4000, 500, 1.0, 0.85), 1.0), (0, shimmer(0.9, 5000, 10000), 0.4))
    s["cast_ailment_bomb"] = lambda: mix(0.8, (0, riser(0.25, 300, 1500, "square"), 0.5), (0.2, boom(0.6, 0.6, 4000), 0.8), (0.2, chime([660, 830, 990, 1240], 0.4, 0.02, "square"), 0.25))
    s["cast_frost_orb"] = lambda: mix(0.8, (0, chime([1567, 2093, 2637], 0.7, 0.06), 0.6), (0, whoosh(0.6, 2000, 800, 1.5, 0.3), 0.4), (0, ice_pings(0.6, 6), 0.4))
    s["cast_fire_wall"] = lambda: mix(1.1, (0, fire_burst(1.0, 200, 900, 1.5), 1.0), (0, whoosh(0.5, 200, 800, 0.8, 0.5, "pink"), 0.6))
    s["cast_phantom_ravens"] = lambda: mix(0.9, (0, caw(0.3, 600), 0.6), (0.08, caw(0.28, 700), 0.5), (0.16, caw(0.3, 540), 0.5), (0, whoosh(0.7, 400, 1600, 1.0, 0.3), 0.5), (0, chaos(0.7, 80, 0.3), 0.3))
    s["cast_meteor_shower"] = lambda: mix(1.4, (0, rumble(1.2, 50), 0.6), (0, whoosh(1.2, 3500, 400, 0.9, 0.7, "pink"), 0.9), (0.1, crackle(1.1, 70, 1500, 6000), 0.4))
    s["cast_blight_bloom"] = lambda: mix(0.9, (0, riser(0.4, 150, 500, "tri"), 0.4), (0.1, butter(noise(0.5, "pink"), "band", (300, 1200)) * swell(0.5, 0.4), 0.6), (0.2, bubbles(0.6, 10, 180, 450), 0.6), (0, chaos(0.8, 60, 0.6), 0.3))
    s["cast_bone_spear"] = lambda: mix(0.6, (0, bone_crack(0.2), 0.8), (0.02, whoosh(0.4, 1800, 500, 1.6, 0.2), 0.9), (0, thwip(0.15, 1200, 300), 0.4))
    s["cast_void_rift"] = lambda: mix(1.4, (0, chaos(1.3, 40, 0.8), 1.0), (0, riser(1.2, 80, 300, "saw"), 0.4), (0, gust(1.3, 150, 700), 0.5))
    s["cast_arcane_shards"] = lambda: mix(0.6, *[(i * 0.04, thwip(0.12, 3000 - i * 250, 1500 - i * 100), 0.5) for i in range(5)], (0, shimmer(0.5), 0.3))
    s["cast_starfall_lance"] = lambda: mix(1.4, (0, riser(0.35, 800, 3000, "tri"), 0.5), (0.3, chime([1046, 1318, 1568, 2093], 0.9, 0.03), 0.6), (0.3, boom(0.8, 0.6, 6000), 0.6), (0.3, shimmer(1.0, 3000, 9000), 0.5))

    # ---------------- Ranger ----------------
    s["cast_power_shot"] = lambda: mix(0.5, (0, air(0.45, 110, 1.4), 1.0), (0, thump(0.1, 200, 100), 0.4))
    s["cast_split_shot"] = lambda: mix(0.5, (0, air(0.4, 160), 0.9), (0.03, whoosh(0.18, 3000, 1500, 1.6, 0.3), 0.4), (0.05, whoosh(0.18, 2600, 1300, 1.6, 0.3), 0.4))
    s["cast_mirror_shot"] = lambda: mix(0.5, (0, air(0.4, 170), 0.9), (0.05, chime([1760, 2349], 0.3, 0.04), 0.3))
    s["cast_burning_arrow"] = lambda: mix(0.6, (0, air(0.4, 150), 0.8), (0.02, fire_burst(0.45, 500, 1500, 0.6), 0.6))
    s["cast_arrow_barrage"] = lambda: mix(1.0, *[(i * 0.07, air(0.3, 140 + i * 15, 0.6), 0.5) for i in range(5)], (0.3, whoosh(0.6, 3500, 1000, 1.4, 0.2), 0.5))
    s["cast_bomb_barrage"] = lambda: mix(0.7, (0, air(0.4, 120), 0.8), (0.05, osc(glide(500, 900, 0.4), 0.4, "tri") * env(0.4, 0.01, shape=2), 0.2), (0.03, crackle(0.5, 60, 2000, 6000), 0.3))
    s["cast_mines"] = lambda: mix(0.7, *[(i * 0.12, mix(0.2, (0, thwip(0.08, 1200, 500), 0.6), (0.03, metal(1100, 0.15), 0.3)), 0.8) for i in range(3)])
    s["cast_mirror_arrow"] = lambda: mix(0.9, (0, air(0.4, 160), 0.7), (0.1, chime([784, 1175, 1568, 2349], 0.7, 0.05), 0.5), (0.1, shimmer(0.6), 0.4))
    s["cast_barrage"] = lambda: mix(0.5, (0, air(0.35, 150), 0.7), (0.06, air(0.3, 158, 0.5), 0.5), (0.12, air(0.3, 145, 0.5), 0.5))
    s["cast_guiding_arrow"] = lambda: mix(0.6, (0, air(0.4, 160), 0.8), (0.05, osc(glide(1800, 2600, 0.4), 0.4) * swell(0.4, 0.3), 0.15), (0.05, shimmer(0.4), 0.3))
    s["cast_cyclone_shot"] = lambda: mix(0.8, (0, gust(0.7, 300, 1800), 0.8), (0.1, air(0.35, 150), 0.6))
    s["cast_escape_shot"] = lambda: mix(0.7, (0, whoosh(0.3, 400, 1600, 1.2, 0.4), 0.7), (0.05, air(0.35, 150), 0.7), (0.05, ice_pings(0.4, 8), 0.5))
    s["cast_frost_cone"] = lambda: mix(0.7, (0, air(0.35, 150), 0.6), (0.03, whoosh(0.5, 3000, 900, 0.8, 0.2), 0.7), (0.03, ice_pings(0.6, 14, 2500, 7000, 0.3), 0.5))
    s["cast_tornado_shot"] = lambda: mix(0.9, (0, air(0.4, 130), 0.7), (0.1, gust(0.7, 400, 2200), 0.7))
    s["cast_lightning_shot"] = lambda: mix(0.6, (0, air(0.35, 160), 0.7), (0.02, zap(0.3, 800, 4000), 0.6))
    s["cast_toxic_wave"] = lambda: mix(0.9, (0, whoosh(0.7, 300, 1200, 0.9, 0.3, "pink"), 0.8), (0.05, bubbles(0.7, 20, 250, 800), 0.6))
    s["cast_summon_companions"] = lambda: mix(1.4, (0, chime([523, 659, 784], 0.6, 0.06), 0.4), (0.1, screech(0.4), 0.4), (0.35, butter(noise(0.35), "high", 3000) * swell(0.35, 0.2), 0.4), (0.6, growl(0.7), 0.6))
    s["cast_blade_trap"] = lambda: mix(0.6, (0, thwip(0.1, 1500, 700), 0.5), (0.08, metal(1300, 0.4), 0.5), (0.1, blade(0.25), 0.5))
    s["cast_snipe_shot"] = lambda: mix(0.8, (0, butter(noise(0.04), "high", 1500) * env(0.04, 0.0005), 1.0), (0, air(0.5, 95, 1.8), 1.0), (0, thump(0.18, 260, 80), 0.6), (0.02, echo(whoosh(0.25, 4000, 1500, 2.0, 0.1), 0.09, 0.3, 2), 0.4))
    s["cast_serrated_volley"] = lambda: mix(0.6, (0, air(0.4, 170), 0.7), (0.04, blade(0.2), 0.4), (0.08, blade(0.2), 0.3))
    s["cast_explosive_arrow"] = lambda: mix(0.6, (0, air(0.4, 140), 0.8), (0.04, crackle(0.5, 120, 2500, 8000), 0.35))
    s["cast_boomerang_glaive"] = lambda: mix(0.9, (0, metal(700, 0.25), 0.4), (0.02, (whoosh(0.8, 600, 1800, 1.5, 0.5) * (0.5 + 0.5 * np.abs(osc(11, 0.8)))), 0.9))

    # ---------------- Barbarian ----------------
    s["cast_heavy_strike"] = lambda: swing(0.35, 200, 1000, 0.8)
    s["cast_cleave"] = lambda: mix(0.45, (0, swing(0.4, 250, 1500, 0.0), 1.0), (0.12, blade(0.2), 0.3))
    s["cast_leap_slam"] = lambda: mix(0.6, (0, whoosh(0.55, 300, 1000, 1.0, 0.7, "pink"), 0.8), (0, growl(0.35, 120, 90), 0.3))
    s["cast_cyclone"] = lambda: mix(0.35, (0, whoosh(0.3, 500, 1600, 1.4, 0.5, "pink"), 1.0), (0.12, whoosh(0.2, 600, 1800, 1.4, 0.5, "pink"), 0.5))
    s["cast_quake"] = lambda: mix(1.0, (0, swing(0.25, 200, 900, 0.0), 0.5), (0.18, boom(0.8, 1.2, 1200), 1.0), (0.18, rumble(0.8, 35), 0.6))
    s["cast_earthquake"] = lambda: mix(1.6, (0, rumble(1.5, 30), 1.0), (0.1, crackle(1.4, 40, 500, 3000, amp_env=env(1.4, 0.3, shape=2)), 0.6))
    s["cast_punt"] = lambda: mix(0.4, (0, swing(0.2, 300, 1200, 0.0), 0.6), (0.1, thump(0.25, 160, 60), 1.0), (0.1, butter(noise(0.05), "band", (300, 2000)) * env(0.05, 0.001), 0.6))
    s["cast_hammer_drop"] = lambda: mix(1.0, (0, whoosh(0.4, 2000, 400, 1.2, 0.8), 0.6), (0.35, metal(220, 0.6), 0.7), (0.35, boom(0.6, 1.0, 1500), 0.9))
    s["cast_earthen_roar"] = lambda: mix(1.1, (0, growl(0.9, 110, 75), 1.0), (0.1, rumble(0.9, 45), 0.6))
    s["cast_whirling_axes"] = lambda: mix(0.9, *[(i * 0.1, whoosh(0.3, 700, 2000, 1.6, 0.5), 0.6) for i in range(5)], (0, metal(500, 0.3), 0.3))
    s["cast_earth_wall"] = lambda: mix(0.9, (0, rumble(0.8, 50), 0.8), (0.1, crackle(0.7, 60, 400, 2500, amp_env=swell(0.7, 0.4)), 0.7), (0.5, thump(0.3, 100, 45), 0.7))
    s["cast_reap"] = lambda: mix(0.7, (0, swing(0.45, 900, 250, 0.0), 0.9), (0.05, chaos(0.5, 70, 0.4), 0.4), (0.1, blade(0.3), 0.4))
    s["cast_steel_skin_charge"] = lambda: mix(0.7, (0, metal(330, 0.5), 0.6), (0, metal(495, 0.5), 0.4), (0.05, whoosh(0.5, 300, 1400, 1.0, 0.3, "pink"), 0.8))
    s["cast_lightning_strike"] = lambda: mix(0.8, (0, swing(0.25, 300, 1500), 0.6), (0.05, thunder(0.7), 0.9))
    s["cast_strength_of_toukohama"] = lambda: mix(1.3, (0, growl(0.8, 90, 70), 0.6), (0.1, chime([196, 294, 392], 1.1, 0.08, "saw"), 0.25), (0, rumble(1.1, 40), 0.5))
    s["cast_flame_totems"] = lambda: mix(1.0, (0, thump(0.3, 140, 60), 0.8), (0.05, crackle(0.3, 50, 400, 2000), 0.5), (0.2, fire_burst(0.7, 250, 1000), 0.7))
    s["cast_molten_ball"] = lambda: mix(0.7, (0, swing(0.25, 250, 1000), 0.5), (0.03, fire_burst(0.5, 150, 700, 0.8), 0.8), (0.03, bubbles(0.4, 8, 100, 300), 0.5))
    s["cast_ground_slam"] = lambda: mix(1.0, (0, swing(0.2, 200, 900), 0.4), (0.12, boom(0.8, 1.3, 1500), 1.0), (0.12, thump(0.5, 90, 28), 0.8))
    s["cast_seismic_stomp"] = lambda: mix(1.1, (0, thump(0.35, 100, 35), 1.0), (0, rumble(1.0, 35), 0.8), (0.05, crackle(0.9, 60, 300, 2500, amp_env=env(0.9, 0.05, shape=2)), 0.5))
    s["cast_sunder"] = lambda: mix(1.0, (0, swing(0.2, 250, 1100), 0.5), (0.1, crackle(0.7, 120, 300, 2500, amp_env=env(0.7, 0.05, shape=1.5)), 0.9), (0.1, rumble(0.7, 45), 0.7))
    s["cast_earthshatter"] = lambda: mix(1.0, (0, thump(0.3, 120, 45), 0.9), (0.05, crackle(0.5, 80, 600, 3500), 0.6), (0.1, rumble(0.7, 50), 0.6))
    s["cast_rampage_combo"] = [
        lambda: swing(0.25, 350, 1500),
        lambda: swing(0.25, 300, 1300),
        lambda: mix(0.3, (0, swing(0.3, 250, 1100), 1.0), (0.1, thump(0.15, 120, 60), 0.4)),
    ]

    # ---------------- Auras / any ----------------
    s["cast_burning_aura"] = lambda: mix(1.0, (0, fire_burst(0.9, 200, 700, 0.6), 0.8), (0, riser(0.6, 150, 400), 0.3))
    s["cast_frost_aura"] = lambda: mix(1.0, (0, chime([1318, 1760, 2349], 0.9, 0.08), 0.5), (0, whoosh(0.8, 2000, 800, 1.2, 0.5), 0.4))
    s["cast_storm_aura"] = lambda: mix(1.0, (0, zap(0.6, 200, 1500, 0.01), 0.5), (0, rumble(0.9, 60), 0.4))
    s["cast_haste"] = lambda: mix(0.8, (0, whoosh(0.6, 500, 3000, 1.0, 0.7), 0.7), (0.2, chime([784, 988, 1175, 1568], 0.5, 0.04), 0.4))

    # ---------------- Basic weapons (no skill) ----------------
    s["bow_twang"] = [lambda k=k: twang(k) for k in range(1, 9)]
    s["weapon_melee"] = [lambda: swing(0.22, 350, 1500), lambda: swing(0.22, 300, 1300), lambda: swing(0.22, 400, 1700)]
    s["weapon_spell"] = [lambda: mix(0.3, (0, whoosh(0.25, 1000, 2600, 2.0, 0.3), 0.6), (0, chime([1046], 0.25, 0, "tri"), 0.3))]

    # ---------------- Impacts ----------------
    s["imp_explosion_physical"] = [lambda k=k: blast(k) for k in range(1, 9)]
    s["imp_explosion_fire"] = [lambda k=k: mix(1.2, (0, blast(k), 0.9), (0, fire_burst(0.7, 400, 1800, 1.3), 0.6)) for k in range(1, 9)]
    s["imp_explosion_cold"] = [lambda k=k: mix(1.2, (0, blast(k), 0.55), (0, shatter(0.8, 24), 0.9)) for k in range(1, 9)]
    s["imp_explosion_lightning"] = [lambda k=k: mix(1.2, (0, blast(k), 0.55), (0, zap(0.45, 600, 5000), 0.9)) for k in range(1, 9)]
    s["imp_explosion_chaos"] = [lambda k=k: mix(1.2, (0, blast(k), 0.6), (0, chaos(0.6, 60, 0.1), 0.8), (0, bubbles(0.4, 8, 150, 400), 0.4)) for k in range(1, 9)]
    s["imp_fireball"] = [lambda k=k: mix(1.0, (0, blast(k), 0.6), (0, fire_burst(0.5, 600, 2000, 1.2), 0.7)) for k in range(1, 9)]
    s["imp_meteor"] = [lambda: mix(1.2, (0, boom(1.1, 1.3, 2500), 1.0), (0, fire_burst(0.8, 300, 1200, 1.5), 0.6)) for _ in range(3)]
    s["imp_comet"] = lambda: mix(1.4, (0, boom(1.2, 1.4, 4000), 1.0), (0, shatter(1.0, 30), 0.8))
    s["imp_ice_shatter"] = [lambda: shatter(0.7, 26) for _ in range(3)]
    s["imp_molten_splash"] = [lambda: mix(0.9, (0, boom(0.6, 0.7, 2000), 0.7), (0, bubbles(0.5, 14, 100, 350), 0.7), (0, fire_burst(0.7, 200, 800), 0.6)) for _ in range(2)]
    s["imp_slam"] = [lambda: mix(1.0, (0, boom(0.9, 1.3, 1500), 1.0), (0, thump(0.5, 90, 28), 0.9)) for _ in range(2)]
    s["imp_leap_land"] = [lambda: mix(0.9, (0, boom(0.8, 1.2, 1800), 1.0), (0, crackle(0.6, 60, 500, 3000, amp_env=env(0.6, 0.02, shape=2)), 0.4)) for _ in range(2)]
    s["imp_spike_shatter"] = [lambda: mix(0.7, (0, crackle(0.5, 140, 400, 3000, amp_env=env(0.5, 0.002, shape=3)), 1.0), (0, thump(0.25, 180, 70), 0.6)) for _ in range(3)]
    s["imp_void_collapse"] = lambda: mix(1.2, (0, chaos(0.5, 35, 0.95), 0.6), (0.45, boom(0.8, 1.2, 2500), 1.0), (0.45, chaos(0.7, 50, 0.05), 0.6))
    s["imp_thunder"] = [lambda: thunder(1.2) for _ in range(3)]
    s["imp_zap"] = [lambda: zap(0.15, 600, 4000, 0.004) for _ in range(4)]
    s["imp_blight_puff"] = [lambda: mix(0.5, (0, butter(noise(0.4, "pink"), "band", (200, 900)) * swell(0.4, 0.2), 0.7), (0, bubbles(0.3, 5, 150, 400), 0.4)) for _ in range(3)]
    s["imp_bone_burst"] = [lambda: mix(0.4, (0, bone_crack(0.25), 1.0), (0.01, bone_crack(0.2), 0.6)) for _ in range(2)]
    s["imp_starfall_burn"] = [lambda: mix(0.3, (0, shimmer(0.25, 3000, 8000), 0.6), (0, butter(noise(0.2), "band", (800, 3000)) * env(0.2, 0.005), 0.4)) for _ in range(3)]
    s["imp_trap_snap"] = [lambda: mix(0.5, (0, metal(1500, 0.35), 0.6), (0, blade(0.25), 0.7)) for _ in range(2)]
    s["imp_arrow_wall"] = [lambda: mix(0.3, (0, butter(noise(0.05), "band", (800, 4000)) * env(0.05, 0.0005), 0.8), (0, pluck(320, 0.25, 0.99) * env(0.25, 0.001), 0.4)) for _ in range(3)]
    s["imp_bear_slam"] = [lambda: mix(1.0, (0, growl(0.5, 100, 70), 0.6), (0.2, boom(0.7, 1.0, 1500), 0.9)) for _ in range(2)]
    s["imp_falcon_dash"] = [lambda: mix(0.6, (0, screech(0.35), 0.5), (0, whoosh(0.4, 1000, 3500, 1.5, 0.4), 0.6)) for _ in range(2)]
    s["imp_cat_swipe"] = [lambda: mix(0.4, (0, butter(noise(0.25), "high", 3000) * swell(0.25, 0.1), 0.5), (0.05, blade(0.2), 0.5)) for _ in range(2)]
    s["imp_raven_peck"] = [lambda: mix(0.35, (0, caw(0.2, rng.uniform(560, 760)), 0.5), (0.05, butter(noise(0.03), "band", (1000, 4000)) * env(0.03, 0.0005), 0.6)) for _ in range(3)]
    s["imp_rift_pull"] = lambda: mix(1.2, (0, gust(1.1, 120, 600), 0.8), (0, chaos(1.1, 33, 0.7), 0.5))
    s["imp_glaive_return"] = [lambda: whoosh(0.4, 1800, 700, 1.6, 0.6) * (0.5 + 0.5 * np.abs(osc(12, 0.4))) for _ in range(2)]
    s["imp_seismic_wave"] = [lambda: mix(0.6, (0, thump(0.3, 90, 40), 0.8), (0, crackle(0.5, 50, 300, 2000, amp_env=env(0.5, 0.01, shape=3)), 0.6)) for _ in range(3)]
    s["imp_fire_wall_burn"] = lambda: fire_burst(0.6, 250, 900, 1.2)

    # ---------------- Hits on enemies ----------------
    s["hit_physical"] = [lambda: mix(0.2, (0, thump(0.12, 200, 90), 0.7), (0, butter(noise(0.06), "band", (300, 2500)) * env(0.06, 0.001), 0.8)) for _ in range(4)]
    s["hit_fire"] = [lambda: mix(0.3, (0, fire_burst(0.25, 800, 2500, 1.5), 0.8), (0, thump(0.08, 180, 90), 0.4)) for _ in range(3)]
    s["hit_cold"] = [lambda: mix(0.3, (0, ice_crack(0.25), 0.8), (0, thump(0.08, 220, 100), 0.4)) for _ in range(3)]
    s["hit_lightning"] = [lambda: zap(0.12, 800, 5000, 0.003) for _ in range(3)]
    s["hit_chaos"] = [lambda: mix(0.3, (0, chaos(0.25, 90, 0.1), 0.6), (0, thump(0.1, 160, 80), 0.5), (0, bubbles(0.2, 3, 200, 500), 0.4)) for _ in range(3)]
    s["hit_crit"] = [lambda: mix(0.4, (0, metal(rng.uniform(900, 1100), 0.35), 0.6), (0, thump(0.15, 260, 80), 0.8), (0, butter(noise(0.04), "high", 2500) * env(0.04, 0.0005), 0.8)) for _ in range(2)]
    s["enemy_die"] = [lambda: mix(0.4, (0, thump(0.2, 140, 50), 0.7), (0, butter(noise(0.3, "pink"), "band", (200, 1500)) * env(0.3, 0.005, shape=4), 0.7)) for _ in range(4)]
    s["elite_die"] = [lambda: mix(1.0, (0, boom(0.8, 0.8, 2500), 0.8), (0.05, chime([392, 311, 262], 0.8, 0.08, "saw"), 0.15)) for _ in range(2)]
    s["boss_die"] = lambda: mix(2.6, (0, boom(1.5, 1.5, 2000), 1.0), (0.3, rumble(2.2, 32), 0.8), (0.2, chime([196, 165, 131, 98], 2.2, 0.25, "saw"), 0.2))
    s["enemy_attack"] = [lambda: swing(0.18, 250, 900) for _ in range(3)]
    s["enemy_shot"] = [lambda: whoosh(0.2, 1500, 700, 1.4, 0.2) for _ in range(2)]
    s["fuse_beep"] = lambda: osc(1760, 0.07, "square") * env(0.07, 0.002, shape=2) * 0.6

    # ---------------- Player ----------------
    s["player_hurt"] = [lambda: mix(0.35, (0, thump(0.2, 240, 90), 0.9), (0, butter(noise(0.15), "band", (400, 2000)) * env(0.15, 0.002), 0.6), (0, osc(glide(420, 300, 0.2), 0.2, "saw") * env(0.2, 0.005), 0.1)) for _ in range(3)]
    s["player_die"] = lambda: mix(2.0, (0, boom(1.0, 1.0, 1500), 0.8), (0.1, chime([392, 370, 349, 262], 1.8, 0.3, "saw"), 0.25))
    s["dash"] = [lambda: whoosh(0.25, 700, 2400, 1.2, 0.3) for _ in range(2)]
    s["blink"] = lambda: mix(0.4, (0, osc(glide(400, 2400, 0.15), 0.15, "sine") * env(0.15, 0.002), 0.5), (0, shimmer(0.35), 0.5))
    s["level_up"] = lambda: mix(1.4, (0, chime([523, 659, 784, 1046, 1318], 1.3, 0.08, "tri"), 0.7), (0.3, shimmer(1.0, 3000, 9000), 0.3))
    s["gem_level_up"] = lambda: mix(0.9, (0, chime([784, 988, 1175, 1568], 0.8, 0.06), 0.6), (0, shimmer(0.6), 0.3))
    s["potion"] = lambda: mix(0.6, (0, bubbles(0.5, 12, 400, 1000), 0.8), (0.3, chime([880, 1318], 0.3, 0.05), 0.3))
    s["coin"] = [lambda k=k: mix(0.3, (0, bell(2200 * k, 0.25, (1, 2.4), (1, 0.4), (1, 0.4)), 0.5), (0.05, bell(2900 * k, 0.25, (1, 2.4), (1, 0.4), (1, 0.4)), 0.4)) for k in (1.0, 1.06, 0.95)]
    s["item_pickup"] = [lambda: mix(0.3, (0, butter(noise(0.08), "band", (500, 2500)) * env(0.08, 0.002), 0.6), (0.03, chime([660, 990], 0.25, 0.04, "tri"), 0.4)) for _ in range(2)]
    s["gem_pickup"] = lambda: mix(0.5, (0, chime([1318, 1760, 2637], 0.45, 0.04), 0.6), (0, shimmer(0.3), 0.3))
    s["chest_open"] = lambda: mix(1.2, (0, pluck(90, 0.3, 0.98) * env(0.3, 0.001), 0.6), (0.1, thump(0.2, 140, 70), 0.6), (0.2, chime([523, 659, 784, 1046, 1318, 1568], 1.0, 0.06), 0.6), (0.25, shimmer(0.9), 0.4))
    s["room_clear"] = lambda: mix(1.8, (0, chime([392, 523, 659, 784], 1.6, 0.12, "tri"), 0.7), (0.5, chime([1046, 1318], 1.2, 0.08), 0.4))
    s["portal_open"] = lambda: mix(1.4, (0, riser(1.0, 150, 900, "saw"), 0.6), (0.2, shimmer(1.1, 2000, 7000), 0.5), (0.6, chime([523, 784, 1046], 0.8, 0.07), 0.4))
    s["portal_enter"] = lambda: mix(0.9, (0, whoosh(0.8, 300, 3000, 1.0, 0.6), 0.8), (0, riser(0.7, 300, 1500, "tri"), 0.4))
    s["victory"] = lambda: mix(3.0, (0, chime([523, 659, 784], 0.8, 0.1, "tri"), 0.6), (0.5, chime([587, 740, 880], 0.8, 0.1, "tri"), 0.6), (1.0, chime([659, 830, 988, 1318], 1.9, 0.1, "tri"), 0.7))
    s["defeat"] = lambda: mix(3.0, (0, chime([392, 370], 1.4, 0.4, "saw"), 0.25), (0.8, chime([330, 311], 1.4, 0.4, "saw"), 0.25), (1.6, chime([262, 196], 1.4, 0.4, "saw"), 0.3), (0, rumble(2.5, 40), 0.3))

    # ---------------- UI and hub ----------------
    s["ui_click"] = lambda: mix(0.08, (0, butter(noise(0.015), "band", (1500, 5000)) * env(0.015, 0.0005), 0.6), (0, osc(1300, 0.04, "tri") * env(0.04, 0.001), 0.3))
    s["ui_open"] = lambda: whoosh(0.18, 600, 2000, 1.5, 0.4)
    s["ui_close"] = lambda: whoosh(0.18, 2000, 600, 1.5, 0.4)
    s["ui_error"] = lambda: osc(180, 0.2, "square") * env(0.2, 0.002, shape=2) * 0.4
    s["equip"] = [lambda: mix(0.3, (0, metal(rng.uniform(500, 700), 0.25), 0.5), (0, butter(noise(0.05), "band", (300, 1500)) * env(0.05, 0.001), 0.5)) for _ in range(2)]
    s["hub_swap"] = lambda: mix(1.0, (0, whoosh(0.5, 400, 2500, 1.0, 0.5), 0.6), (0.25, chime([392, 523, 659, 784], 0.7, 0.05, "tri"), 0.5), (0.3, shimmer(0.6), 0.4))
    s["skull_normal"] = lambda: mix(0.8, (0, bone_crack(0.2), 0.5), (0.05, chime([330, 392], 0.6, 0.06, "tri"), 0.4))
    s["skull_hard"] = lambda: mix(1.0, (0, bone_crack(0.2), 0.6), (0.05, fire_burst(0.6, 300, 1100, 0.7), 0.5), (0.05, chime([294, 349], 0.8, 0.08, "saw"), 0.2))
    s["skull_hell"] = lambda: mix(1.6, (0, bone_crack(0.25), 0.6), (0.05, fire_burst(1.0, 150, 700, 1.5), 0.8), (0.05, growl(1.2, 70, 50), 0.6), (0.05, chime([147, 156], 1.3, 0.1, "saw"), 0.25))
    s["tablet_open"] = lambda: mix(0.8, (0, butter(noise(0.4, "brown"), "low", 600) * swell(0.4, 0.3), 0.6), (0.1, chime([440, 554, 659], 0.6, 0.05, "tri"), 0.4))
    s["code_accept"] = lambda: mix(0.8, (0, chime([523, 659, 784, 1046], 0.7, 0.05), 0.6), (0.1, shimmer(0.5, 2000, 6000), 0.3))
    s["waypoint_charge"] = lambda: mix(1.0, (0, riser(0.9, 200, 1200, "tri"), 0.6), (0, shimmer(0.9, 3000, 8000), 0.4))
    s["waypoint_go"] = lambda: mix(1.6, (0, boom(0.8, 0.6, 6000), 0.5), (0, chime([523, 784, 1046, 1568, 2093], 1.4, 0.05), 0.6), (0, whoosh(1.2, 500, 4000, 0.9, 0.3), 0.6))
    return s


# --- Output --------------------------------------------------------------------

def finish(x, peak=0.9):
    x = np.asarray(x, dtype=float)
    x = trim(x)
    x = fade_tail(x, 0.015)
    m = np.max(np.abs(x)) + 1e-9
    return x / m * peak


def save(name, x):
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    out = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "5", out], check=True)
    os.remove(path)


def main():
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    os.makedirs(OUT, exist_ok=True)
    count = 0
    for name, make in S().items():
        if only and only not in name:
            continue
        makers = make if isinstance(make, list) else [make]
        for i, fn in enumerate(makers):
            # Reverb on everything, a bit more for big sounds.
            x = fn()
            x = reverb(x, 0.18 if len(x) < SR * 0.5 else 0.25, 0.5)
            save(name if len(makers) == 1 else "%s_%d" % (name, i + 1), finish(x))
            count += 1
    print("wrote %d sounds to %s" % (count, os.path.normpath(OUT)))


if __name__ == "__main__":
    main()
