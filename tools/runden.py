#!/usr/bin/env python3
# Bilder für die großen Runden: Bombe mit Glut, Explosion in 16 Bildern, Rauch, Druckwelle, Steinplatte, Lava, Roulettekessel, Filz, Kugel, Chip.
# Aufruf im Addon-Ordner, braucht rsvg-convert: python3 tools/runden.py [Zielordner]
import io, math, os, random, subprocess, sys
import numpy as np
from PIL import Image, ImageFilter
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")

def save(im, name): im.convert("RGBA").save(os.path.join(OUT, name + ".tga"), compression="tga_rle")
def draw(n, body, defs=""):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{n * 2}" height="{n * 2}" viewBox="0 0 256 256"><defs>{defs}</defs>{body}</svg>'
    png = subprocess.run(["rsvg-convert", "-f", "png"], input=svg.encode(), stdout=subprocess.PIPE, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA").resize((n, n), Image.LANCZOS)
def star(cx, cy, spikes, r1, r2, turn=0, jag=0, seed=1):
    rnd, p = random.Random(seed), []
    for i in range(spikes * 2):
        r = (r1 if i % 2 == 0 else r2) * (1 + (rnd.random() - .5) * jag)
        a = turn + math.pi * i / spikes
        p.append("%.1f,%.1f" % (cx + r * math.sin(a), cy - r * math.cos(a)))
    return " ".join(p)
# Rauschen, das an den Rändern nahtlos weitergeht
def noise(n, octaves, seed, fall=.55):
    r, out, amp = np.random.default_rng(seed), np.zeros((n, n)), 1.0
    for o in octaves:
        g = r.random((o, o))
        g = np.pad(g, 3, mode="wrap")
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
def ramp(v, stops):  # v 0..1 -> Farbe
    xs = [s[0] for s in stops]
    return np.dstack([np.interp(v, xs, [s[1][k] for s in stops]) for k in range(len(stops[0][1]))])
def pic(rgb, a=None):
    n = rgb.shape[0]
    if a is not None: rgb = np.dstack([rgb, a if a.ndim == 2 else a])
    elif rgb.shape[2] == 3: rgb = np.dstack([rgb, np.full(rgb.shape[:2], 255.)])
    return Image.fromarray(np.clip(rgb, 0, 255).astype("uint8"), "RGBA")
def light(h, k):  # Licht von links oben auf ein Höhenbild
    gx, gy = np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0)
    return (gx + gy) * k
def glow(im, r, col, k=1.0):  # weicher Schein hinter einem Bild
    a = np.asarray(im.getchannel("A").filter(ImageFilter.GaussianBlur(r)), float) * k
    g = pic(np.ones((*a.shape, 3)) * np.array(col), np.clip(a, 0, 255))
    return Image.alpha_composite(g, im)

# ---------------------------------------------------------------- Bombe
n = 256
y, x = np.mgrid[0:n, 0:n].astype(float)
CX, CY, RAD = 128, 150, 88
dx, dy = (x - CX) / RAD, (y - CY) / RAD
d2 = dx * dx + dy * dy
z = np.sqrt(np.clip(1 - d2, 0, 1))
grain = noise(n, (9, 20, 45, 90), 5)
hm = grain * 1.4
nx, ny = dx - (np.roll(hm, -1, 1) - np.roll(hm, 1, 1)) * 1.3, dy - (np.roll(hm, -1, 0) - np.roll(hm, 1, 0)) * 1.3
L = np.array([-.5, -.62, .6]) / np.linalg.norm([-.5, -.62, .6])
dif = np.clip(nx * L[0] + ny * L[1] + z * L[2], 0, 1)
H = np.array([-.25, -.33, .91])
spec = np.clip(nx * H[0] + ny * H[1] + z * H[2], 0, 1) ** 60
rim = (1 - z) ** 2.6
fire = np.clip(dy * .9 + dx * .35 + .1, 0, 1) * rim
rgb = np.array([20, 24, 32.]) + dif[..., None] * np.array([84, 96, 118]) * (.75 + .4 * grain[..., None])
rgb += spec[..., None] * np.array([200, 215, 235]) + fire[..., None] * np.array([430, 150, 30]) + (rim * np.clip(-dy, 0, 1))[..., None] * np.array([60, 110, 190])
alpha = np.clip((1 - np.sqrt(d2)) * RAD + .5, 0, 1) * 255
ball = pic(rgb, alpha)
# Risse: Linien, an denen zwei Rauschbilder gleich hoch sind
c1 = noise(n, (5, 11, 24), 31)
crack = np.clip(1 - np.abs(warp(c1, grain * 14, grain * 10) - .5) * 26, 0, 1) * np.clip((z - .1) * 2, 0, 1)
crack *= np.clip((np.abs(dy - .12) - .02) * 3, .15, 1)
dark = pic(np.zeros((n, n, 3)), crack * 190)
ball = Image.alpha_composite(ball, dark)
ears = draw(n, '''
<g stroke="#0c1a05" stroke-width="4" stroke-linejoin="round">
<path d="M52 122Q18 104 3 62Q40 62 76 90Q70 110 52 122z" fill="url(#e)"/><path d="M204 122Q238 104 253 62Q216 62 180 90Q186 110 204 122z" fill="url(#e)"/></g>
<path d="M54 112Q30 98 16 72Q44 76 68 94z" fill="#23400f"/><path d="M202 112Q226 98 240 72Q212 76 188 94z" fill="#23400f"/>
<path d="M50 108Q32 96 22 78" stroke="#a9e05a" stroke-opacity=".6" stroke-width="3" fill="none"/><path d="M206 108Q224 96 234 78" stroke="#a9e05a" stroke-opacity=".6" stroke-width="3" fill="none"/>
<circle cx="27" cy="92" r="8" fill="none" stroke="#ffd15a" stroke-width="4"/>''',
'<linearGradient id="e" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9bdc48"/><stop offset=".55" stop-color="#4f8f1d"/><stop offset="1" stop-color="#1f420a"/></linearGradient>')
face = draw(n, '''
<g transform="rotate(20 128 150)"><path d="M96 74V44q0-6 6-6h52q6 0 6 6v30q-32-13-64 0z" fill="url(#m)" stroke="#3a2205" stroke-width="3"/><rect x="92" y="54" width="72" height="9" rx="4" fill="url(#m2)" stroke="#3a2205" stroke-width="2"/>
<ellipse cx="128" cy="39" rx="29" ry="8" fill="#2a1804" stroke="#ffdf8a" stroke-width="3"/></g>
<path d="M52 116l58 26-4 10-60-24z" fill="#0a0d12"/><path d="M204 116l-58 26 4 10 60-24z" fill="#0a0d12"/>
<path d="M58 134l50 20q-6 20-26 18-22-4-24-38z" fill="url(#y)" stroke="#1a0800" stroke-width="3"/><path d="M198 134l-50 20q6 20 26 18 22-4 24-38z" fill="url(#y)" stroke="#1a0800" stroke-width="3"/>
<ellipse cx="88" cy="157" rx="4.5" ry="10" fill="#200500"/><ellipse cx="168" cy="157" rx="4.5" ry="10" fill="#200500"/><circle cx="84" cy="151" r="3" fill="#fff"/><circle cx="164" cy="151" r="3" fill="#fff"/>
<path d="M58 180q70 30 140 0q-8 50-70 52-62-2-70-52z" fill="url(#f)" stroke="#100400" stroke-width="4"/>
<path d="M61 182l15 25 13-17 13 23 13-19 13 22 13-22 13 19 13-23 13 17 15-25q-67 27-134 0z" fill="url(#t)" stroke="#5a3a10" stroke-width="1.5"/>
<path d="M84 224l10-15 11 20zM118 231l10-17 10 17zM151 229l11-20 10 15z" fill="url(#t)"/>
<path d="M100 98l22 6M112 90l2 20" stroke="#fff" stroke-opacity=".18" stroke-width="3" stroke-linecap="round"/>''',
'''<linearGradient id="m"><stop offset="0" stop-color="#6e4109"/><stop offset=".3" stop-color="#ffe08a"/><stop offset=".55" stop-color="#c98a26"/><stop offset="1" stop-color="#4f2c05"/></linearGradient>
<linearGradient id="m2"><stop offset="0" stop-color="#8a5a14"/><stop offset=".3" stop-color="#fff0b0"/><stop offset="1" stop-color="#6a3d08"/></linearGradient>
<radialGradient id="y" cx=".5" cy=".6" r=".6"><stop offset="0" stop-color="#fff9b0"/><stop offset=".5" stop-color="#ffcb1c"/><stop offset="1" stop-color="#f06a00"/></radialGradient>
<radialGradient id="f" cx=".5" cy=".9" r=".9"><stop offset="0" stop-color="#ffd23a"/><stop offset=".35" stop-color="#ff6a10"/><stop offset=".75" stop-color="#8a1204"/><stop offset="1" stop-color="#2a0402"/></radialGradient>
<linearGradient id="t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fffdf0"/><stop offset="1" stop-color="#e0c88a"/></linearGradient>''')
bomb = Image.alpha_composite(Image.alpha_composite(ears, ball), face)
save(bomb, "gr_bombe")
# Glut: dieselben Risse leuchtend, dazu Augen und Maul, wird je nach Lunte stärker eingeblendet
hot = np.clip(crack * 1.3, 0, 1)
g = np.asarray(Image.fromarray((hot * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(5)), float) / 255
v = np.clip(hot + g * 1.1 + rim * np.clip(1 - np.maximum(0, np.sqrt(d2) - 1) * 9, 0, 1) * .7 * (d2 < 1), 0, 1) * (alpha / 255)
save(pic(ramp(v, [(0, (120, 10, 0)), (.4, (255, 70, 5)), (.75, (255, 170, 40)), (1, (255, 245, 190))]), v * 255), "gr_glut")
# Funke mit Strahlen
sp = draw(128, f'<polygon points="{star(128, 128, 9, 124, 22, 0, .5, 4)}" fill="#ff7a14"/><polygon points="{star(128, 128, 9, 92, 20, .35, .5, 9)}" fill="#ffc62e"/><circle cx="128" cy="128" r="30" fill="#fffbe0"/>')
save(glow(sp, 8, (255, 120, 20), 1.2), "gr_funke")

# ---------------------------------------------------------------- Explosion: 4 x 4 Bilder zu 128
def frame(k, m=128):
    p = k / 15
    y, x = np.mgrid[0:m, 0:m].astype(float)
    dx, dy = (x - m / 2 + .5) / (m / 2), (y - m / 2 + .5) / (m / 2)
    r = np.sqrt(dx * dx + dy * dy)
    zoom = 1 - .35 * p
    a = noise(m, (4, 9, 19, 40), 77, .6)
    b = noise(m, (5, 11, 23, 46), 78, .6)
    t = a * .6 + warp(b, 0, p * 40) * .55
    size = .5 + .6 * (1 - (1 - p) ** 2.6)
    edge = r / size + (t - .55) * (1.0 + .7 * p)
    body = np.clip((1.02 - edge) * 5, 0, 1)
    heat = np.clip(1.4 - edge * .8 - p * 1.0 + (t - .5) * 1.1, 0, 1)
    rgb = ramp(heat, [(0, (26, 22, 24)), (.18, (70, 40, 34)), (.32, (190, 40, 8)), (.52, (255, 110, 14)), (.75, (255, 205, 70)), (1, (255, 252, 225))])
    rgb *= (.75 + .5 * np.clip(.5 + light(t, 5), 0, 1))[..., None]
    al = body * np.clip(2.1 - p * 2.1, 0, 1) * np.clip((1 - r) * 8, 0, 1)
    if k < 2: rgb, al = rgb + 90, np.maximum(al, np.clip(1 - r / (.5 + .3 * k), 0, 1))
    return pic(rgb, al * 255)
sheet = Image.new("RGBA", (512, 512))
for k in range(16): sheet.paste(frame(k), (k % 4 * 128, k // 4 * 128))
save(sheet, "gr_knall")
m = 128
y, x = np.mgrid[0:m, 0:m].astype(float)
r = np.hypot(x - 63.5, y - 63.5) / 64
t = noise(m, (4, 9, 20), 91)
save(pic(np.ones((m, m, 3)) * (150 + 90 * t[..., None]), np.clip((1 - r - (1 - t) * .45) * 2.2, 0, 1) * 200), "gr_rauch")
w = np.exp(-((r - .84) / .045) ** 2) + .35 * np.clip((r - .35) / .5, 0, 1) * (r < .84)
save(pic(ramp(np.clip(w, 0, 1), [(0, (255, 90, 10)), (.5, (255, 170, 70)), (1, (255, 250, 225))]), np.clip(w * 255, 0, 255) * (r < 1)), "gr_welle")

# ---------------------------------------------------------------- Steinplatten: vier verschiedene auf einem Bogen, dazu ihre glühenden Risse
def blur(v, r): return np.asarray(Image.fromarray((np.clip(v, 0, 1) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r)), float) / 255
def stone(k, n=256):
    y, x = np.mgrid[0:n, 0:n].astype(float)
    s = noise(n, (6, 13, 29, 60, 120), 3 + k * 10, .6)
    wob = (noise(n, (7, 15, 31), 8 + k * 10) - .5) * 16
    ax, ay = np.abs(x - 127.5), np.abs(y - 127.5)
    q = np.hypot(np.maximum(ax - 78, 0), np.maximum(ay - 78, 0)) + wob * .55
    top = np.clip((34 - q) / 14, 0, 1)
    cr = np.clip(1 - np.abs(noise(n, (4, 9, 22, 45), 14 + k * 10) - .5) * 34, 0, 1) * np.clip((40 - q) / 30, 0, 1)
    li = light(top * 1.5 + s * .55 - cr * .5, 2.6)
    rgb = np.array([104, 100, 104.]) * (.62 + .55 * s[..., None]) * (1 + np.clip(li, -.75, 1.1))[..., None] * (1 - cr * .72)[..., None]
    rgb += (np.clip((q - 30) / 14, 0, 1) * np.clip(.5 + (y - 128) / 150, .15, 1))[..., None] * np.array([230, 74, 8])
    a = pic(rgb, np.clip((46 - q) * .8, 0, 1) * 255)
    b = pic(ramp(cr, [(0, (255, 60, 0)), (.6, (255, 150, 30)), (1, (255, 240, 170))]), np.clip(blur(cr, 3) * 330 + cr * 200, 0, 255) * np.clip((40 - q) / 8, 0, 1))
    return a.resize((128, 128), Image.LANCZOS), b.resize((128, 128), Image.LANCZOS)
sa, sb = Image.new("RGBA", (256, 256)), Image.new("RGBA", (256, 256))
for k in range(4):
    a, b = stone(k)
    sa.paste(a, (k % 2 * 128, k // 2 * 128))
    sb.paste(b, (k % 2 * 128, k // 2 * 128))
    if k == 0: save(a, "gr_platte")
save(sa, "gr_platten")
save(sb, "gr_risse")
# Felsrand um die Lava: außen angenagt, innen glüht er
n = 512
y, x = np.mgrid[0:n, 0:n].astype(float)
s = noise(n, (9, 20, 44, 90, 180), 51, .62)
wob = (noise(n, (11, 23, 50), 52) - .5)
ax, ay = np.abs(x - 255.5), np.abs(y - 255.5)
q = np.hypot(np.maximum(ax - 205, 0), np.maximum(ay - 205, 0)) + np.minimum(np.maximum(ax, ay) - 205, 0)
inn, outr = q - 24 + wob * 12, 49 - q + wob * 5
h = np.clip(np.minimum(inn, outr) / 11, 0, 1) ** .7
rgb = np.array([78, 70, 74.]) * (.5 + .75 * s[..., None]) * (1 + np.clip(light(h * 1.7 + s * .8, 2.8), -.8, 1.2))[..., None]
rgb += np.clip(1 - inn / 9, 0, 1)[..., None] * np.array([240, 88, 12]) * .9
save(pic(rgb, np.clip(np.minimum(inn, outr) * .9, 0, 1) * 255), "gr_grube")

# ---------------------------------------------------------------- Lava, nahtlos
n = 512
w1, w2 = noise(n, (4, 9, 18), 41), noise(n, (4, 9, 18), 42)
a = warp(noise(n, (5, 11, 23, 48), 11), w1 * 90, w2 * 90)
b = warp(noise(n, (9, 19, 40, 80), 23, .6), w2 * 50, w1 * 50)
vein = np.clip(1 - np.abs(a - .5) * 6.5, 0, 1)
fine = np.clip(1 - np.abs(b - .5) * 13, 0, 1) * .55
heat = np.clip(vein ** 1.5 + fine * (.3 + vein) + .16 * b, 0, 1)
crust = 1 - np.clip(heat * 1.8, 0, 1)
rgb = ramp(heat, [(0, (22, 10, 12)), (.2, (58, 16, 10)), (.38, (160, 28, 6)), (.58, (242, 88, 10)), (.8, (255, 178, 44)), (1, (255, 246, 186))])
rgb *= (1 + np.clip(light(b * .8 + a * .4, 9), -.5, .9) * crust)[..., None]
save(pic(rgb), "gr_lava")
g = np.asarray(Image.fromarray((np.clip(vein ** 2.2, 0, 1) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(7)), float) / 255
save(pic(ramp(g, [(0, (255, 60, 0)), (1, (255, 200, 80))]), np.clip(g * 1.3, 0, 1) * 255).resize((256, 256), Image.LANCZOS), "gr_lavaglut")

# ---------------------------------------------------------------- Roulette
ORDER = [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
RED = {1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36}
def ring(r1, r2, i, fill, extra=""):
    w = math.tau / 37
    a, b = (i - .5) * w, (i + .5) * w
    p = lambda r, t: "%.2f %.2f" % (128 + r * math.sin(t), 128 - r * math.cos(t))
    return f'<path d="M{p(r2, a)}A{r2} {r2} 0 0 1 {p(r2, b)}L{p(r1, b)}A{r1} {r1} 0 0 0 {p(r1, a)}z" fill="{fill}" {extra}/>'
body = '<circle cx="128" cy="128" r="127" fill="url(#go)"/>'
for i, k in enumerate(ORDER):
    c = "gr" if k == 0 else "ro" if k in RED else "sw"
    body += ring(64, 124, i, f"url(#{c})") + ring(64, 95, i, "#000", 'fill-opacity=".42"')
for i in range(37):
    t = (i + .5) * 360 / 37
    body += f'<g transform="rotate({t:.3f} 128 128)"><rect x="126.9" y="4" width="2.2" height="60" fill="url(#st)"/><circle cx="128" cy="33" r="2.6" fill="#fff0b8"/></g>'
body += '<circle cx="128" cy="128" r="95" fill="none" stroke="url(#go)" stroke-width="3"/><circle cx="128" cy="128" r="124.5" fill="none" stroke="url(#go)" stroke-width="3"/>'
for i, k in enumerate(ORDER): body += f'<text x="128" y="22" font-family="DejaVu Sans" font-weight="bold" font-size="14" fill="#fff" stroke="#000" stroke-width="2.6" stroke-opacity=".55" paint-order="stroke" text-anchor="middle" transform="rotate({i * 360 / 37:.3f} 128 128)">{k}</text>'
body += '<circle cx="128" cy="128" r="65" fill="url(#w)" stroke="url(#go)" stroke-width="4"/>'
for i in range(16): body += f'<path d="M128 128L{128 + 62 * math.sin(math.tau * (i - .25) / 16):.1f} {128 - 62 * math.cos(math.tau * (i - .25) / 16):.1f}A62 62 0 0 1 {128 + 62 * math.sin(math.tau * (i + .25) / 16):.1f} {128 - 62 * math.cos(math.tau * (i + .25) / 16):.1f}z" fill="#ffcf80" fill-opacity=".13"/>'
body += '<circle cx="128" cy="128" r="44" fill="none" stroke="url(#go)" stroke-width="2"/>'
for i in range(4): body += f'<g transform="rotate({i * 90 + 45} 128 128)"><path d="M123 128L125 78h6L133 128z" fill="url(#g)" stroke="#4a2a05" stroke-width="1"/><circle cx="128" cy="75" r="8" fill="url(#k)" stroke="#4a2a05" stroke-width="1"/></g>'
body += '<circle cx="128" cy="128" r="23" fill="url(#k)" stroke="#5a3508" stroke-width="2"/><circle cx="128" cy="128" r="14" fill="url(#ru)" stroke="#ffe7a0" stroke-width="2"/><path d="M119 122l9-6 9 6-9 3z" fill="#fff" fill-opacity=".55"/>'
save(draw(512, body, '''
<linearGradient id="go" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff3bf"/><stop offset=".3" stop-color="#d9a23a"/><stop offset=".55" stop-color="#7c4c0c"/><stop offset=".8" stop-color="#ffd978"/><stop offset="1" stop-color="#8a5510"/></linearGradient>
<linearGradient id="st" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#8a5a14"/><stop offset=".5" stop-color="#fff2bd"/><stop offset="1" stop-color="#8a5a14"/></linearGradient>
<radialGradient id="ro" gradientUnits="userSpaceOnUse" cx="128" cy="128" r="124"><stop offset=".5" stop-color="#5e0608"/><stop offset=".85" stop-color="#d81f1c"/><stop offset="1" stop-color="#ff5a45"/></radialGradient>
<radialGradient id="sw" gradientUnits="userSpaceOnUse" cx="128" cy="128" r="124"><stop offset=".5" stop-color="#050608"/><stop offset=".85" stop-color="#1b1e26"/><stop offset="1" stop-color="#3c4252"/></radialGradient>
<radialGradient id="gr" gradientUnits="userSpaceOnUse" cx="128" cy="128" r="124"><stop offset=".5" stop-color="#04391a"/><stop offset=".85" stop-color="#12984a"/><stop offset="1" stop-color="#46e08a"/></radialGradient>
<radialGradient id="w"><stop offset="0" stop-color="#c47a34"/><stop offset=".6" stop-color="#7a3a10"/><stop offset="1" stop-color="#2c1204"/></radialGradient>
<linearGradient id="g"><stop offset="0" stop-color="#8a5510"/><stop offset=".45" stop-color="#fff1b8"/><stop offset="1" stop-color="#7a470a"/></linearGradient>
<radialGradient id="k" cx=".36" cy=".3" r=".8"><stop offset="0" stop-color="#fffbe0"/><stop offset=".45" stop-color="#e2ab42"/><stop offset="1" stop-color="#6a3f08"/></radialGradient>
<radialGradient id="ru" cx=".4" cy=".3" r=".8"><stop offset="0" stop-color="#ff9a9a"/><stop offset=".4" stop-color="#d8102a"/><stop offset="1" stop-color="#4a0010"/></radialGradient>'''), "gr_kessel")
# Rand: poliertes Holz mit Maserung, Goldringen und Rauten
n = 512
y, x = np.mgrid[0:n, 0:n].astype(float)
r, th = np.hypot(x - 255.5, y - 255.5) / 2, np.arctan2(y - 255.5, x - 255.5)
g = noise(n, (6, 14, 30), 61)
grainw = .5 + .5 * np.sin(r * 2.1 + g * 9 + np.sin(th * 3) * 1.5)
prof = np.clip(1 - ((r - 115.5) / 12) ** 2, 0, 1) ** .5
sh = .45 + .75 * np.clip(-np.cos(th - math.pi / 4) * (115.5 - r) / 12 * .6 + .55, 0, 1)
rgb = (np.array([92, 36, 12.]) + grainw[..., None] * np.array([66, 34, 14])) * (prof * sh)[..., None] * 1.35
hl = np.exp(-((r - 119) / 2.2) ** 2) * np.clip(np.cos(th + math.pi * .75), 0, 1) ** 3 + np.exp(-((r - 112) / 2.5) ** 2) * np.clip(np.cos(th - math.pi * .25), 0, 1) ** 3 * .6
rgb += hl[..., None] * np.array([210, 180, 140])
wood = pic(rgb, np.clip((127.5 - r) * 2, 0, 1) * np.clip((r - 103) * 2, 0, 1) * 255)
deco = '<circle cx="128" cy="128" r="104.5" fill="none" stroke="url(#go)" stroke-width="3.4"/><circle cx="128" cy="128" r="126" fill="none" stroke="url(#go)" stroke-width="3"/>'
for i in range(8): deco += f'<g transform="rotate({i * 45} 128 128)"><path d="M128 6.5l4.5 9-4.5 9-4.5-9z" fill="url(#go)" stroke="#3a1c04" stroke-width="1"/><path d="M128 10l2 5.5h-4z" fill="#fff" fill-opacity=".7"/></g>'
rimpic = Image.alpha_composite(wood, draw(n, deco, '<linearGradient id="go" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff6cc"/><stop offset=".3" stop-color="#e0a940"/><stop offset=".55" stop-color="#83520f"/><stop offset=".8" stop-color="#ffdf88"/><stop offset="1" stop-color="#8a5510"/></linearGradient>'))
save(rimpic, "gr_kranz")
# Glanz auf dem Kessel: steht still, während er sich darunter dreht
r2 = r / 104
gl = np.clip(np.cos(2 * (th + math.pi * .75)), 0, 1) ** 5 * np.clip(r2 * 1.3 - .25, 0, 1) * (r2 < 1)
gl = np.asarray(Image.fromarray((gl * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(5)), float) * .34 * (r2 < 1)
sd = np.clip((r2 - .8) / .2, 0, 1) ** 2 * (r2 < 1) * 120 + np.exp(-((r2 - .62) / .05) ** 2) * 60
save(pic(np.where((gl > sd)[..., None], 255., 0.) * np.ones(3), np.abs(gl - sd)).resize((256, 256), Image.LANCZOS), "gr_glanz")
save(draw(64, '<circle cx="128" cy="128" r="118" fill="url(#k)"/><ellipse cx="92" cy="80" rx="34" ry="22" transform="rotate(-35 92 80)" fill="#fff"/>', '<radialGradient id="k" cx=".38" cy=".32" r=".8"><stop offset="0" stop-color="#fff"/><stop offset=".5" stop-color="#e2e6ee"/><stop offset=".85" stop-color="#7f8898"/><stop offset="1" stop-color="#c9d4ea"/></radialGradient>'), "gr_kugel")
chip = '<circle cx="128" cy="132" r="120" fill="#000" fill-opacity=".5"/><circle cx="128" cy="126" r="120" fill="url(#c)"/>' + "".join(f'<path d="M108 9.5L148 9.5L143 50L113 50z" fill="#fff" transform="rotate({i * 60} 128 126)"/><path d="M112 14L144 14L141 46L115 46z" fill="#777" fill-opacity=".35" transform="rotate({i * 60} 128 126)"/>' for i in range(6)) + '<circle cx="128" cy="126" r="82" fill="url(#c2)" stroke="#fff" stroke-width="5"/><circle cx="128" cy="126" r="72" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="3" stroke-dasharray="9 7"/><path d="M48 76a96 96 0 0 1 90-46" stroke="#fff" stroke-opacity=".7" stroke-width="7" fill="none" stroke-linecap="round"/>'
save(draw(64, chip, '<linearGradient id="c" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#d8d8d8"/><stop offset="1" stop-color="#7a7a7a"/></linearGradient><radialGradient id="c2" cx=".4" cy=".3" r=".9"><stop offset="0" stop-color="#e2e2e2"/><stop offset="1" stop-color="#6e6e6e"/></radialGradient>'), "gr_chip")
# Filz
n = 256
f = noise(n, (6, 13), 71) * .5 + np.random.default_rng(5).random((n, n)) * .28 + noise(n, (128,), 72) * .3
y, x = np.mgrid[0:n, 0:n] / 255 - .5
v = 1 - np.clip(np.hypot(x, y) * 1.05, 0, 1) * .75
save(pic(np.array([18, 118, 74.]) * ((.62 + .55 * f) * v)[..., None]), "gr_filz")

# Feld auf dem Tisch: weiß, wird eingefärbt
y, x = np.mgrid[0:64, 0:64].astype(float)
v = 255 * (1.0 - .38 * (y / 63)) * np.where(y < 2.5, 1.35, np.where(y > 60.5, .5, 1))
save(pic(np.dstack([v] * 3)), "gr_feld")
