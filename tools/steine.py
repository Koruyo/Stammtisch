#!/usr/bin/env python3
# Bilder für die Spiele zu zweit: Edelsteine, Zeichen für Tic Tac Toe, Stein/Papier/Dolch, Brett, Ring und Glaskuppel der Spielsteine, Gitter, Wasser, Schiffsdeck.
# Aufruf im Addon-Ordner, braucht rsvg-convert: python3 tools/steine.py [Zielordner]
import io, math, os, random, subprocess, sys
import numpy as np
from PIL import Image, ImageFilter
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
def save(im, name): im.convert("RGBA").save(os.path.join(OUT, name + ".tga"), compression="tga_rle")
def draw(n, body, defs=""):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{n * 2}" height="{n * 2}" viewBox="0 0 256 256"><defs>{defs}</defs>{body}</svg>'
    png = subprocess.run(["rsvg-convert", "-f", "png"], input=svg.encode(), stdout=subprocess.PIPE, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA").resize((n, n), Image.LANCZOS)
def noise(n, octaves, seed, fall=.55):
    r, out, amp = np.random.default_rng(seed), np.zeros((n, n)), 1.0
    for o in octaves:
        g = np.pad(r.random((o, o)), 3, mode="wrap")
        k = n / o
        im = Image.fromarray(g.astype("float32"), "F").resize((round((o + 6) * k), round((o + 6) * k)), Image.BICUBIC)
        c = round(3 * k)
        out += amp * np.asarray(im)[c:c + n, c:c + n]
        amp *= fall
    return (out - out.min()) / (out.max() - out.min())
def warp(a, dx, dy):
    n = a.shape[0]
    y, x = np.mgrid[0:n, 0:n]
    return a[(y + dy).astype(int) % n, (x + dx).astype(int) % n]
def ramp(v, stops):
    xs = [s[0] for s in stops]
    return np.dstack([np.interp(v, xs, [s[1][k] for s in stops]) for k in range(3)])
def pic(rgb, a=None):
    rgb = np.dstack([rgb, np.full(rgb.shape[:2], 255.) if a is None else a])
    return Image.fromarray(np.clip(rgb, 0, 255).astype("uint8"), "RGBA")
def light(h, k): return ((np.roll(h, -1, 1) - np.roll(h, 1, 1)) + (np.roll(h, -1, 0) - np.roll(h, 1, 0))) * k
def blur(v, r): return np.asarray(Image.fromarray((np.clip(v, 0, 1) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r)), float) / 255
def halo(im, r, col, k=1.0):
    a = np.clip(np.asarray(im.getchannel("A").filter(ImageFilter.GaussianBlur(r)), float) * k, 0, 255)
    return Image.alpha_composite(pic(np.ones((*a.shape, 3)) * np.array(col, float), a), im)
def drop(im, k=.55):  # Schlagschatten
    a = np.asarray(im.getchannel("A").filter(ImageFilter.GaussianBlur(im.width / 40)), float) * k
    a = np.roll(a, (im.width // 36, im.width // 60), (0, 1))
    return Image.alpha_composite(pic(np.zeros((*a.shape, 3)), a), im)

# ---------------------------------------------------------------- Edelsteine: Außenkante, Tafel innen, dazwischen Facetten mit Licht von links oben
def gem(name, outer, table, hue, seed=1):
    dark, mid, hot = [np.array(c, float) for c in hue]
    n, body = len(outer), ""
    col = lambda t: "rgb(%d,%d,%d)" % tuple((dark + (mid - dark) * min(1, t * 2) if t < .5 else mid + (hot - mid) * (t * 2 - 1)).clip(0, 255))
    rnd = random.Random(seed)
    cx, cy = sum(p[0] for p in outer) / n, sum(p[1] for p in outer) / n
    path = lambda ps: "M" + "L".join("%.1f %.1f" % p for p in ps) + "z"
    body += f'<path d="{path(outer)}" fill="{col(.3)}" stroke="#000" stroke-opacity=".65" stroke-width="7" stroke-linejoin="round"/>'
    for i in range(n):
        a, b, c, d = outer[i], outer[(i + 1) % n], table[(i + 1) % n], table[i]
        m1, m2 = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), ((c[0] + d[0]) / 2, (c[1] + d[1]) / 2)
        for tri, off in (((a, m1, d), -.05), ((m1, b, c), .06), ((m1, c, d), .0)):
            x, y = sum(p[0] for p in tri) / 3 - cx, sum(p[1] for p in tri) / 3 - cy
            l = math.hypot(x, y) or 1
            t = .46 - (x * .6 + y * .8) / l * .40 + off + (rnd.random() - .5) * .16
            body += f'<path d="{path(tri)}" fill="{col(max(.02, min(1, t)))}" stroke="#fff" stroke-opacity=".28" stroke-width="1.2" stroke-linejoin="round"/>'
    body += f'<path d="{path(table)}" fill="url(#t)" stroke="#fff" stroke-opacity=".75" stroke-width="2.4" stroke-linejoin="round"/>'
    k = [(cx + (p[0] - cx) * .55, cy + (p[1] - cy) * .55) for p in table]  # Spiegelung der Unterseite
    for i in range(n): body += f'<path d="{path([k[i], k[(i + 1) % n], (cx, cy)])}" fill="{col(.35 + .5 * ((i * 5 + 2) % n) / n)}" fill-opacity=".55"/>'
    top = sorted(table, key=lambda p: p[0] + p[1])[0]
    body += f'<path d="M{top[0] + 8:.0f} {top[1] + 26:.0f}Q{top[0] + 14:.0f} {top[1] + 9:.0f} {top[0] + 42:.0f} {top[1] + 8:.0f}L{top[0] + 34:.0f} {top[1] + 20:.0f}Q{top[0] + 20:.0f} {top[1] + 20:.0f} {top[0] + 16:.0f} {top[1] + 36:.0f}z" fill="#fff" fill-opacity=".9"/>'
    s = min(outer, key=lambda p: p[1] - p[0] * .55)
    sx, sy = cx + (s[0] - cx) * .74, cy + (s[1] - cy) * .74
    body += f'<path d="M{sx} {sy - 26}Q{sx + 2} {sy - 2} {sx + 26} {sy}Q{sx + 2} {sy + 2} {sx} {sy + 26}Q{sx - 2} {sy + 2} {sx - 26} {sy}Q{sx - 2} {sy - 2} {sx} {sy - 26}z" fill="#fff"/>'
    c = lambda v: "rgb(%d,%d,%d)" % tuple(v)
    im = draw(128, body, f'<linearGradient id="t" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{c(hot)}"/><stop offset=".5" stop-color="{c(mid)}"/><stop offset="1" stop-color="{c(dark * .5 + mid * .5)}"/></linearGradient>')
    save(drop(halo(im, 7, mid, .55)), name)
poly = lambda n, r, t=0, sx=1, sy=1, cy=128: [(128 + sx * r * math.sin(t + math.tau * i / n), cy - sy * r * math.cos(t + math.tau * i / n)) for i in range(n)]
gem("st_g1", poly(8, 108, math.pi / 8), poly(8, 62, math.pi / 8), ((70, 0, 14), (228, 18, 44), (255, 150, 150)))
gem("st_g2", poly(12, 108), poly(12, 60), ((4, 14, 92), (30, 96, 246), (150, 214, 255)), 2)
cut = lambda w, h, c: [(128 - w + c, 128 - h), (128 + w - c, 128 - h), (128 + w, 128 - h + c), (128 + w, 128 + h - c), (128 + w - c, 128 + h), (128 - w + c, 128 + h), (128 - w, 128 + h - c), (128 - w, 128 - h + c)]
gem("st_g3", cut(82, 106, 32), cut(46, 66, 20), ((0, 52, 22), (18, 178, 84), (150, 255, 180)), 3)
gem("st_g4", [(66, 46), (190, 46), (236, 104), (128, 232), (20, 104)], [(92, 72), (164, 72), (188, 104), (128, 168), (68, 104)], ((84, 124, 160), (190, 226, 246), (255, 255, 255)), 4)
gem("st_g5", poly(6, 110, 0), poly(6, 62, 0), ((112, 42, 0), (250, 160, 16), (255, 240, 150)), 5)
gem("st_g6", [(128, 16), (196, 88), (214, 156), (176, 216), (128, 236), (80, 216), (42, 156), (60, 88)], [(128, 70), (162, 108), (170, 148), (150, 178), (128, 188), (106, 178), (86, 148), (94, 108)], ((44, 4, 88), (150, 52, 232), (236, 180, 255)), 6)

# ---------------------------------------------------------------- Kreuz und Kreis: Metall mit Feuer, Kristall mit Eis
def rune(name, shape, cols, gl, seed):
    n = 256
    mask = np.asarray(draw(n, shape(56)).getchannel("A"), float) / 255
    core = np.asarray(draw(n, shape(20)).getchannel("A"), float) / 255
    h = np.clip(blur(mask, 9) * 2 - .9, 0, 1) ** .7
    s = noise(n, (6, 14, 30, 64), seed)
    li = np.clip(light(h * 9 + s * 1.2, 1.2), -.7, 1.3)
    rgb = ramp(np.clip(.2 + .5 * h + .22 * s, 0, 1), cols) * (1 + li)[..., None]
    edge = np.clip(blur(mask, 1.2) * 1.6 - .3, 0, 1)
    c = np.clip(blur(core, 5) * 1.3, 0, 1) * (.6 + .6 * s)
    rgb = rgb * (1 - c[..., None]) + ramp(c, gl) * c[..., None] * 1.15
    im = pic(rgb, edge * 255)
    save(drop(halo(im, 13, gl[1][1], .8)).resize((128, 128), Image.LANCZOS), name)
rune("st_x", lambda w: f'<g stroke="#fff" stroke-width="{w}" stroke-linecap="{"butt" if w > 30 else "round"}"><path d="M54 54L202 202M202 54L54 202"/></g>', [(0, (40, 10, 8)), (.5, (150, 34, 22)), (1, (255, 120, 80))], [(0, (190, 20, 0)), (.5, (255, 110, 12)), (1, (255, 246, 180))], 21)
rune("st_o", lambda w: f'<circle cx="128" cy="128" r="78" fill="none" stroke="#fff" stroke-width="{w}"/>', [(0, (6, 18, 54)), (.5, (24, 86, 176)), (1, (130, 214, 255))], [(0, (0, 60, 200)), (.5, (40, 170, 255)), (1, (232, 252, 255))], 22)

# ---------------------------------------------------------------- Stein, Papier, Dolch
def boulder(n, seed, lava=False):
    y, x = np.mgrid[0:n, 0:n].astype(float)
    dx, dy = (x - n / 2) / (n * .42), (y - n / 2) / (n * .42)
    th = np.arctan2(dy, dx)
    r = random.Random(seed)
    fac = sum(a * np.cos(k * th + r.random() * 6) for k, a in ((3, .05), (5, .045), (8, .022)))
    d = np.hypot(dx, dy) / (.93 + fac)
    z = np.sqrt(np.clip(1 - d ** 2, 0, 1))
    # kantig: Höhe aus wenigen Ebenen
    planes = np.full((n, n), 9.)
    for i in range(16):
        a, t = r.random() * math.tau, .25 + .75 * r.random()
        planes = np.minimum(planes, (1.12 - (dx * math.cos(a) + dy * math.sin(a)) * t) / math.sqrt(1 + t * t) * 1.15)
    s = noise(n, (7, 16, 36, 80), seed + 40, .6)
    h = np.minimum(planes, z * 1.5) * n * .22 + s * n * .016
    li = np.clip(light(h, .5), -.75, 1.0)
    rgb = np.array([126, 120, 124.]) * (.55 + .55 * s)[..., None] * (1 + li)[..., None]
    return pic(rgb, np.clip((1 - d) * n * .42, 0, 1) * 255)
save(drop(boulder(256, 5)).resize((128, 128), Image.LANCZOS), "st_fels")
save(boulder(128, 12).resize((64, 64), Image.LANCZOS), "st_stein")
save(drop(draw(128, '''
<g transform="rotate(-10 128 128)"><path d="M56 52Q128 40 200 52V206Q128 218 56 206z" fill="url(#p)" stroke="#6b4a1c" stroke-width="4"/>
<path d="M60 90Q128 80 196 90M60 170Q128 180 196 170" stroke="#8a6228" stroke-opacity=".25" stroke-width="10" fill="none"/>
<g stroke="#5a3a14" stroke-width="6" stroke-linecap="round" stroke-opacity=".8"><path d="M82 92h64M82 112h92M82 132h78M82 152h52"/></g>
<rect x="38" y="30" width="180" height="32" rx="16" fill="url(#r)" stroke="#5a3a12" stroke-width="4"/><rect x="38" y="194" width="180" height="32" rx="16" fill="url(#r)" stroke="#5a3a12" stroke-width="4"/>
<g fill="url(#g)" stroke="#4a2a06" stroke-width="3"><rect x="24" y="34" width="20" height="24" rx="7"/><rect x="212" y="34" width="20" height="24" rx="7"/><rect x="24" y="198" width="20" height="24" rx="7"/><rect x="212" y="198" width="20" height="24" rx="7"/></g>
<circle cx="168" cy="164" r="21" fill="url(#s)" stroke="#5a0608" stroke-width="3"/><path d="M168 151l4 9 10 1-7 7 2 10-9-5-9 5 2-10-7-7 10-1z" fill="#ff8a7a" fill-opacity=".8"/></g>''',
'''<linearGradient id="p" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff6d8"/><stop offset=".55" stop-color="#ecd29a"/><stop offset="1" stop-color="#b98e4e"/></linearGradient>
<linearGradient id="r" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c79a58"/><stop offset=".35" stop-color="#fff0c4"/><stop offset="1" stop-color="#8a6028"/></linearGradient>
<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffe9a0"/><stop offset=".5" stop-color="#d0922a"/><stop offset="1" stop-color="#6e430a"/></linearGradient>
<radialGradient id="s" cx=".4" cy=".35" r=".7"><stop offset="0" stop-color="#ff6a5a"/><stop offset="1" stop-color="#96101a"/></radialGradient>''')), "st_papier")
save(drop(halo(draw(128, '''
<g transform="rotate(45 128 128)"><path d="M128 2L150 44V158H106V44z" fill="url(#a)" stroke="#1c2430" stroke-width="4" stroke-linejoin="round"/><path d="M128 2L150 44V158H128z" fill="url(#b)"/><path d="M128 20V156" stroke="#fff" stroke-opacity=".8" stroke-width="2.5"/>
<path d="M122 60v84h12V60l-6-12z" fill="#3a4658" fill-opacity=".55"/><path d="M128 66l5 9-5 9-5-9zM128 90l5 9-5 9-5-9zM128 114l5 9-5 9-5-9z" fill="#ff8a1c"/>
<path d="M70 152Q128 172 186 152L196 168Q128 196 60 168z" fill="url(#g)" stroke="#4a2a06" stroke-width="4"/><circle cx="128" cy="170" r="12" fill="url(#s)" stroke="#ffe39a" stroke-width="3"/>
<rect x="114" y="184" width="28" height="46" rx="6" fill="#5a2412" stroke="#1e0a04" stroke-width="3"/><path d="M114 194l28 8M114 206l28 8M114 218l28 8" stroke="#d09048" stroke-width="4"/><circle cx="128" cy="239" r="14" fill="url(#g)" stroke="#4a2a06" stroke-width="3"/></g>''',
'''<linearGradient id="a"><stop offset="0" stop-color="#f4f8ff"/><stop offset="1" stop-color="#9aa8bc"/></linearGradient><linearGradient id="b"><stop offset="0" stop-color="#5c6a80"/><stop offset="1" stop-color="#a8b8cc"/></linearGradient>
<linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff0b0"/><stop offset=".5" stop-color="#d0922a"/><stop offset="1" stop-color="#6e430a"/></linearGradient>
<radialGradient id="s" cx=".4" cy=".35" r=".7"><stop offset="0" stop-color="#ffb0a0"/><stop offset=".5" stop-color="#e01828"/><stop offset="1" stop-color="#5a0410"/></radialGradient>'''), 6, (255, 130, 40), .45)), "st_dolch")

# ---------------------------------------------------------------- Runde Spielsteine: Metallring (wird eingefärbt) und Glaskuppel darüber
n = 256
y, x = np.mgrid[0:n, 0:n].astype(float)
dx, dy = (x - 127.5) / 127.5, (y - 127.5) / 127.5
r, th = np.hypot(dx, dy), np.arctan2(dy, dx)
prof = np.clip(1 - ((r - .865) / .125) ** 2, 0, 1) ** .5
nxy = (r - .865) / .125
li = .5 - .5 * nxy * np.cos(th - math.pi * .25)
notch = np.clip(np.cos(th * 24) * 6 - 4.6, 0, 1) * np.clip(1 - np.abs(nxy) * 1.6, 0, 1)
v = (.22 + .95 * li * prof + .55 * np.exp(-((nxy + .1) / .3) ** 2) * np.clip(np.cos(th + math.pi * .75), 0, 1) ** 4) * (1 - .5 * notch)
a = np.clip((.985 - r) * 100, 0, 1)
inner = np.clip((.75 - r) * 100, 0, 1)
v = v * (1 - inner) + .10 * inner
save(pic(np.dstack([v * 255] * 3), a * 255).resize((128, 128), Image.LANCZOS), "token")
R = .77
q = r / R
hi = np.exp(-(((dx + .26) * .8 + (dy + .34) * .6) / .17) ** 2 - (((dx + .26) * -.6 + (dy + .34) * .8) / .10) ** 2) * .85
hi += np.clip(1 - np.abs(q - .9) / .06, 0, 1) * np.clip(np.cos(th - math.pi * .28), 0, 1) ** 4 * .5
sh = np.clip((q - .55) / .45, 0, 1) ** 2 * .62
al = np.maximum(hi, sh) * np.clip((1 - q) * 60, 0, 1)
save(pic(np.dstack([np.where(hi > sh, 255., 0.)] * 3), al * 255).resize((128, 128), Image.LANCZOS), "st_kuppel")

# ---------------------------------------------------------------- Brett: 8 x 8 Felder zu 56, Rand 32
n = 512
y, x = np.mgrid[0:n, 0:n].astype(float)
m1, m2 = noise(n, (5, 12, 28, 60), 101), noise(n, (6, 14, 30, 70), 102)
ver = np.clip(1 - np.abs(warp(m1, m2 * 50, m2 * 30) - .5) * 15, 0, 1)
grain = noise(n, (90, 180), 103)
cream = np.array([206, 164, 124.]) * (.74 + .4 * m2)[..., None] * (1 - ver * .16)[..., None] + grain[..., None] * 14
glowv = np.clip(1 - np.abs(warp(m2, m1 * 60, m1 * 60) - .5) * 22, 0, 1)
obs = np.array([44, 32, 46.]) * (.6 + .7 * m1)[..., None] + (glowv ** 1.4)[..., None] * np.array([190, 52, 12.]) * .36
fx, fy = (x - 32) / 56, (y - 32) / 56
on = (x >= 32) & (x < 480) & (y >= 32) & (y < 480)
white = (np.floor(fx) + np.floor(fy)) % 2 == 0
u, w = (fx % 1) * 56, (fy % 1) * 56
rgb = np.where(white[..., None], cream, obs)
bev = np.where((u < 2.2) | (w < 2.2), .34, 0) + np.where((u > 53.8) | (w > 53.8), -.46, 0)
gl = np.clip(1 - np.hypot(u - 14, w - 12) / 46, 0, 1) * .22
rgb = rgb * (1 + bev + gl)[..., None]
vig = 1 - np.clip(np.hypot(x - 256, y - 256) / 360, 0, 1) ** 2 * .42
rgb *= vig[..., None]
e = np.minimum(np.minimum(x, n - 1 - x), np.minimum(y, n - 1 - y))
steel = np.array([52, 40, 40.]) * (.55 + .8 * m1)[..., None] + grain[..., None] * 10
top = np.minimum(y, n - 1 - y) < np.minimum(x, n - 1 - x)
side = np.where(top, np.where(y < 256, 1, -1), np.where(x < 256, 1, -1)).astype(float)
bar = lambda c, k: np.exp(-((e - c) / k) ** 2)
steel *= (1 + side * (np.clip((16 - e) / 16, -1, 1)) * .55)[..., None]
gold = ramp(np.clip(.52 + side * (12 - 0) * 0 + side * .3 + .25 * m2, 0, 1), [(0, (88, 48, 10)), (.5, (214, 150, 52)), (1, (255, 238, 170))])
for c, k in ((4, 2.0), (28.5, 1.9)): steel = steel * (1 - bar(c, k))[..., None] + gold * bar(c, k)[..., None]
rgb = np.where(on[..., None], rgb, steel)
bd = pic(rgb, np.clip((e + .5) * 2, 0, 1) * 255)
deco = ""
for cx in (18, 238):
    for cy in (18, 238):
        deco += f'<g transform="translate({cx} {cy})"><path d="M-17 0L0 -17L17 0L0 17z" fill="url(#g)" stroke="#2a1404" stroke-width="1.5"/><path d="M-9 0L0 -9L9 0L0 9z" fill="url(#r)" stroke="#3a0406" stroke-width="1"/><path d="M-6 -1L0 -7L2 -4L-3 1z" fill="#fff" fill-opacity=".8"/></g>'
for t in range(4):
    for i in range(1, 8): deco += f'<g transform="rotate({t * 90} 128 128)"><path d="M{16 + i * 28} 5.2l2.4 3-2.4 3-2.4-3z" fill="url(#g)"/></g>'
save(Image.alpha_composite(bd, draw(n, deco, '<linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff3c0"/><stop offset=".5" stop-color="#cf9434"/><stop offset="1" stop-color="#6a400a"/></linearGradient><radialGradient id="r" cx=".35" cy=".3" r=".9"><stop offset="0" stop-color="#ff8a7a"/><stop offset=".5" stop-color="#d4141e"/><stop offset="1" stop-color="#4a020a"/></radialGradient>')), "board")

# ---------------------------------------------------------------- Vier gewinnt: eine Zelle mit Loch
n = 256
y, x = np.mgrid[0:n, 0:n].astype(float)
r = np.hypot(x - 127.5, y - 127.5)
th = np.arctan2(y - 127.5, x - 127.5)
s = noise(n, (8, 20, 48, 100), 111, .6)
rgb = np.array([46, 60, 104.]) * (.62 + .6 * s)[..., None] * (1.18 - .36 * y / n)[..., None]
ringp = (r - 113) / 9
rg = np.clip(1 - np.abs(ringp), 0, 1) ** .5
lit = np.clip(.5 - .5 * ringp * np.cos(th - math.pi * .25) - .28 * np.cos(th - math.pi * .25), 0, 1)
gold = ramp(lit, [(0, (70, 38, 8)), (.5, (206, 144, 48)), (1, (255, 244, 186))])
rgb = rgb * (1 - rg)[..., None] + gold * rg[..., None]
for cx in (0, 255):
    for cy in (0, 255):
        d = np.hypot(x - cx, y - cy)
        k = np.clip((17 - d) / 2, 0, 1)[..., None]
        rgb = rgb * (1 - k) + ramp(np.clip(.75 - ((x - cx) + (y - cy)) / 34, 0, 1), [(0, (70, 40, 10)), (.5, (200, 140, 50)), (1, (255, 240, 180))]) * k
save(pic(rgb, np.clip(r - 105, 0, 1) * 255).resize((128, 128), Image.LANCZOS), "cell")

# ---------------------------------------------------------------- Wasser und Schiffsdeck
n = 256
w1, w2 = noise(n, (4, 8, 16), 121), noise(n, (4, 8, 16), 122)
c1 = warp(noise(n, (6, 12, 26), 123), w1 * 40, w2 * 40)
c2 = warp(noise(n, (9, 18, 38), 124), w2 * 34, w1 * 34)
net = np.clip(1 - np.abs(c1 - .5) * 11, 0, 1) ** 1.5 + .6 * np.clip(1 - np.abs(c2 - .5) * 13, 0, 1) ** 1.5
rgb = ramp(np.clip(w1 * .7 + c2 * .3, 0, 1), [(0, (3, 26, 66)), (.5, (8, 66, 122)), (1, (20, 122, 168))]) + net[..., None] * np.array([70, 150, 170]) * .42
save(pic(rgb), "wasser")
save(drop(draw(128, '''
<rect x="6" y="6" width="244" height="244" rx="26" fill="url(#h)" stroke="#1c0e04" stroke-width="6"/><rect x="22" y="22" width="212" height="212" rx="14" fill="url(#d)"/>
<g stroke="#4a260c" stroke-width="5">''' + "".join(f'<path d="M22 {22 + 42.4 * i:.0f}H234"/>' for i in range(1, 5)) + '''</g><g stroke="#ffdca0" stroke-opacity=".35" stroke-width="2">''' + "".join(f'<path d="M22 {26 + 42.4 * i:.0f}H234"/>' for i in range(5)) + '''</g>
<rect x="6" y="6" width="244" height="244" rx="26" fill="none" stroke="url(#g)" stroke-width="9"/>
<circle cx="128" cy="128" r="54" fill="#1b2028" stroke="url(#g)" stroke-width="9"/><circle cx="128" cy="128" r="38" fill="url(#s)"/><rect x="112" y="40" width="32" height="92" rx="13" fill="url(#k)" stroke="#0a0d12" stroke-width="4"/><rect x="108" y="38" width="40" height="17" rx="6" fill="url(#k)" stroke="#0a0d12" stroke-width="4"/>
<g fill="url(#g)"><circle cx="34" cy="34" r="8"/><circle cx="222" cy="34" r="8"/><circle cx="34" cy="222" r="8"/><circle cx="222" cy="222" r="8"/></g>''',
'''<linearGradient id="h" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#8a5226"/><stop offset="1" stop-color="#3a1c08"/></linearGradient><linearGradient id="d" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#d79a56"/><stop offset="1" stop-color="#7c4418"/></linearGradient>
<linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff0b8"/><stop offset=".5" stop-color="#cf9434"/><stop offset="1" stop-color="#6a400a"/></linearGradient>
<radialGradient id="s" cx=".36" cy=".3" r=".8"><stop offset="0" stop-color="#9aa8bc"/><stop offset="1" stop-color="#222a36"/></radialGradient><linearGradient id="k"><stop offset="0" stop-color="#2a323e"/><stop offset=".35" stop-color="#b4c0d0"/><stop offset="1" stop-color="#1a2028"/></linearGradient>'''), .4), "planke")

# ---------------------------------------------------------------- Totenkopf mit glühenden Augen (Todeswurf)
sk = draw(256, '''
<path d="M128 14C62 14 26 58 26 112C26 140 36 158 52 170C60 176 60 186 62 200C64 214 76 218 88 218L92 236Q128 248 164 236L168 218C180 218 192 214 194 200C196 186 196 176 204 170C220 158 230 140 230 112C230 58 194 14 128 14z" fill="url(#b)" stroke="#120a08" stroke-width="7" stroke-linejoin="round"/>
<path d="M128 22C70 22 36 62 36 110C40 74 74 40 128 38C182 40 216 74 220 110C220 62 186 22 128 22z" fill="#fff8e4" fill-opacity=".6"/>
<path d="M40 122Q56 100 84 104Q112 108 114 132Q114 160 88 166Q56 170 46 148z" fill="#0c0406"/><path d="M216 122Q200 100 172 104Q144 108 142 132Q142 160 168 166Q200 170 210 148z" fill="#0c0406"/>
<path d="M40 116Q60 90 112 118" fill="none" stroke="#6e5236" stroke-width="7" stroke-linecap="round"/><path d="M216 116Q196 90 144 118" fill="none" stroke="#6e5236" stroke-width="7" stroke-linecap="round"/>
<circle cx="82" cy="136" r="26" fill="url(#e)"/><circle cx="174" cy="136" r="26" fill="url(#e)"/>
<path d="M128 150L112 186Q120 192 128 184Q136 192 144 186z" fill="#0c0406"/>
<path d="M84 202Q128 216 172 202L168 218Q128 230 88 218z" fill="#0c0406"/>
<g fill="url(#z)" stroke="#2a1a10" stroke-width="2.5">''' + "".join(f'<path d="M{82 + i * 13.4:.1f} {199 + 6 * math.sin((i + .5) / 7 * math.pi):.1f}h12v{15 + 2 * math.sin((i + .5) / 7 * math.pi):.1f}q-6 5 -12 0z"/>' for i in range(7)) + '''</g>
<path d="M150 18L140 46L154 62L144 84" fill="none" stroke="#2a180e" stroke-width="4.5" stroke-linejoin="round"/><path d="M154 62L170 70" stroke="#2a180e" stroke-width="3.5"/>
<path d="M54 172Q66 180 68 200M202 172Q190 180 188 200" stroke="#5a4028" stroke-width="5" fill="none" stroke-linecap="round"/>''',
'''<radialGradient id="b" cx=".36" cy=".22" r=".95"><stop offset="0" stop-color="#fff4d8"/><stop offset=".45" stop-color="#d8bc8c"/><stop offset="1" stop-color="#5c3c22"/></radialGradient>
<radialGradient id="e"><stop offset="0" stop-color="#fffbd0"/><stop offset=".25" stop-color="#ffc03a"/><stop offset=".6" stop-color="#ff4a08" stop-opacity=".75"/><stop offset="1" stop-color="#ff2000" stop-opacity="0"/></radialGradient>
<linearGradient id="z" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff2d0"/><stop offset="1" stop-color="#a88454"/></linearGradient>''')
save(halo(sk, 16, (255, 84, 20), .7), "st_schaedel")

# ---------------------------------------------------------------- Welpen-Flug: Himmel, Bergkette davor (beide waagrecht nahtlos), Säule
n = 512
y, x = np.mgrid[0:n, 0:n].astype(float)
cl = warp(noise(n, (4, 9, 20, 44), 201), noise(n, (4, 8), 202) * 70, noise(n, (4, 8), 203) * 30)
t = y / n
sky = ramp(t, [(0, (10, 8, 38)), (.35, (52, 20, 82)), (.62, (168, 48, 78)), (.82, (255, 128, 56)), (1, (255, 206, 110))])
sky += (np.clip(cl - .48, 0, 1) * 2.4 * (.3 + t))[..., None] * np.array([150, 70, 90.])
rs = random.Random(7)
for _ in range(120):
    sx, sy, b = rs.randrange(n), int(rs.random() ** 1.6 * n * .55), rs.random()
    sky[sy, sx] += 230 * b
    if b > .75: sky[sy, (sx + 1) % n] += 90; sky[min(n - 1, sy + 1), sx] += 90
d = np.hypot(x - 360, y - 120)
moon = np.clip((44 - d) * .8, 0, 1)
crater = noise(n, (10, 24, 50), 204)
sky = sky * (1 - moon)[..., None] + (np.array([255, 226, 190.]) * (.72 + .4 * crater)[..., None]) * moon[..., None] + (np.exp(-np.clip(d - 44, 0, None) / 38) * (1 - moon))[..., None] * np.array([150, 96, 80.])
def ridge(seed, base, amp):
    r = np.random.default_rng(seed); xs = np.arange(n); v = np.zeros(n)
    for k in range(1, 40): v += np.cos(math.tau * k * xs / n + r.random() * math.tau) / k ** 1.15 * (1 if k > 1 else .5)
    v = (v - v.min()) / (v.max() - v.min())
    return base - amp * v
for seed, base, amp, c in ((211, 420, 130, (92, 34, 82)), (212, 468, 120, (52, 20, 60))):
    h = ridge(seed, base, amp)[None, :]
    m = np.clip(y - h, 0, 1)[..., None]
    lit = np.clip(1 - (y - h) / 90, 0, 1)[..., None]
    sky = sky * (1 - m) + (np.array(c, float) * (.75 + .3 * crater[..., None]) + lit * np.array([70, 26, 20])) * m
save(pic(sky), "st_himmel")
h = ridge(213, 380, 210)[None, :]
s = noise(n, (12, 28, 60, 120), 214, .6)
li = np.clip(light(s * 18, .6), -.6, 1)
near = np.array([34, 18, 36.]) * (.6 + .7 * s)[..., None] * (1 + li)[..., None] + np.exp(-np.clip(y - h, 0, None) / 7)[..., None] * np.array([255, 116, 50.]) * .8
crack = np.clip(1 - np.abs(warp(s, cl * 40, cl * 40) - .5) * 26, 0, 1) ** 2 * np.clip((y - h - 60) / 120, 0, 1)
near += crack[..., None] * np.array([255, 90, 14.]) * .8
save(pic(near, np.clip(y - h, 0, 1) * 255), "st_berge")
w, hh = 128, 1024
y, x = np.mgrid[0:hh, 0:w].astype(float)
s = np.tile(noise(256, (10, 24, 52, 100), 221, .6), (4, 1))[:, :w]
u = (x - 63.5) / 63.5
wide = np.where(y < 74, .98, .80)
q = u / wide
rnd = np.sqrt(np.clip(1 - q ** 2, 0, 1))
sh = np.clip(.22 + .85 * rnd - .42 * (q + .25), .06, 1.4)
rgb = np.array([74, 62, 86.]) * (.6 + .6 * s)[..., None] * sh[..., None] * (1 + np.clip(light(s * 9, .6), -.5, .7))[..., None]
seam = np.minimum((y - 74) % 119, 119 - (y - 74) % 119)
rgb *= np.where((y > 80) & (seam < 3.5), .35, 1)[..., None]
rgb += np.where((y > 80) & (np.abs((y - 74) % 119 - 5) < 1.5), 26, 0)[..., None] * rnd[..., None]
gold = ramp(np.clip(.95 * rnd - .4 * q + .1 * s - .1, 0, 1), [(0, (60, 30, 8)), (.5, (206, 140, 46)), (1, (255, 242, 184))])
band = ((y < 15) | ((y > 58) & (y < 74)))
rgb = np.where(band[..., None], gold * np.where((y < 2) | (np.abs(y - 58) < 2) | (np.abs(y - 73) < 2), .45, 1)[..., None], rgb)
body = pic(rgb, np.clip((wide - np.abs(u)) * 64, 0, 1) * 255)
runes = [f'M{0} -26L16 0L0 26L-16 0zM0 -10V10', 'M-12 -24V24M-12 -24L12 -8L-12 6', 'M-14 24L0 -24L14 24M-8 6H8', 'M-12 -24L12 0L-12 24M12 -24V24', 'M0 -26V26M-14 -10L0 4L14 -10']
def glyph(k):
    return draw(128, f'<g transform="translate(128 128) scale(1.7)"><path d="{runes[k % 5]}" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/></g>').getchannel("A")
gl = np.zeros((hh, w))
for k in range(8):
    top = 74 + 119 * k - 4
    g = np.asarray(glyph(k), float) / 255
    e = min(hh, top + 128)
    gl[top:e] = np.maximum(gl[top:e], g[:e - top])
soft = np.clip(blur(gl, 7) * 2.2, 0, 1)
b = np.asarray(body, float).copy()
b[..., :3] = b[..., :3] * (1 - .8 * gl[..., None]) + soft[..., None] * np.array([255, 92, 14.]) * .8 + gl[..., None] * np.array([255, 224, 150.]) * .9
body = Image.fromarray(np.clip(b, 0, 255).astype("uint8"), "RGBA")
gemi = draw(128, '<path d="M128 74L160 100L128 134L96 100z" fill="url(#r)" stroke="#3a0406" stroke-width="5"/><path d="M128 74L142 100L128 134L114 100z" fill="#ff8a7a" fill-opacity=".45"/><path d="M110 98L126 82" stroke="#fff" stroke-width="5" stroke-linecap="round"/>', '<linearGradient id="r" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ff7a68"/><stop offset=".5" stop-color="#d8141e"/><stop offset="1" stop-color="#4a020a"/></linearGradient>')
body.alpha_composite(halo(gemi, 5, (255, 60, 40), .7).crop((0, 16, 128, 88)))
save(body.resize((64, 512), Image.LANCZOS), "st_saeule")
