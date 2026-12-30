#!/usr/bin/env python3
# Bilder für die großen Runden: Bombe, Funke, Knall, Steinplatte, Lava, Roulettekessel, Kugel, Chip. Aufruf im Addon-Ordner, braucht rsvg-convert.
import io, math, os, random, subprocess
import numpy as np
from PIL import Image, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")

def save(im, name): im.convert("RGBA").save(os.path.join(OUT, name + ".tga"), compression="tga_rle")
def draw(name, n, body, defs="", out=None):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{n * 2}" height="{n * 2}" viewBox="0 0 256 256"><defs>{defs}</defs>{body}</svg>'
    png = subprocess.run(["rsvg-convert", "-f", "png"], input=svg.encode(), stdout=subprocess.PIPE, check=True).stdout
    im = Image.open(io.BytesIO(png)).convert("RGBA").resize((n, n), Image.LANCZOS)
    if name: save(im, name)
    return im
def star(cx, cy, spikes, r1, r2, turn=0, jag=0, seed=1):
    rnd, p = random.Random(seed), []
    for i in range(spikes * 2):
        r = (r1 if i % 2 == 0 else r2) * (1 + (rnd.random() - .5) * jag)
        a = turn + math.pi * i / spikes
        p.append("%.1f,%.1f" % (cx + r * math.sin(a), cy - r * math.cos(a)))
    return " ".join(p)

# ---- Bombe mit Gobbo-Grinsen
draw("gr_bombe", 128, '''
<g transform="rotate(24 128 146)"><rect x="100" y="30" width="56" height="34" rx="8" fill="url(#m)"/><rect x="100" y="52" width="56" height="8" fill="#6b4310" fill-opacity=".55"/><ellipse cx="128" cy="32" rx="22" ry="7" fill="#5a3a10"/></g>
<circle cx="124" cy="150" r="94" fill="url(#b)"/><circle cx="124" cy="150" r="94" fill="none" stroke="#000" stroke-opacity=".5" stroke-width="3"/>
<ellipse cx="86" cy="100" rx="34" ry="20" transform="rotate(-38 86 100)" fill="url(#h)"/>
<path d="M66 134l44 18-6 14q-30 4-38-32z" fill="#ffd23a"/><path d="M182 134l-44 18 6 14q30 4 38-32z" fill="#ffd23a"/>
<circle cx="93" cy="154" r="6" fill="#2a0b00"/><circle cx="155" cy="154" r="6" fill="#2a0b00"/>
<path d="M64 178q60 26 120 0q-10 50-60 50t-60-50z" fill="#3a0a06"/>
<path d="M66 180l14 20 14-13 14 19 16-16 16 16 14-19 14 13 14-20q-58 24-116 0z" fill="#fff3d0"/>''',
'''<radialGradient id="b" cx=".36" cy=".28" r=".85"><stop offset="0" stop-color="#6d7a8c"/><stop offset=".4" stop-color="#333c49"/><stop offset="1" stop-color="#0c0f14"/></radialGradient>
<linearGradient id="m"><stop offset="0" stop-color="#8a5a18"/><stop offset=".4" stop-color="#ffd777"/><stop offset="1" stop-color="#7c4a0c"/></linearGradient>
<linearGradient id="h" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".75"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>''')
draw("gr_funke", 64, f'<polygon points="{star(128, 128, 8, 122, 40, 0, .3, 4)}" fill="#ff8a1c"/><polygon points="{star(128, 128, 8, 92, 34, .2, .2, 9)}" fill="#ffd23a"/><circle cx="128" cy="128" r="34" fill="#fffbe0"/>')
draw("gr_knall", 256, f'''<polygon points="{star(128, 128, 14, 126, 82, 0, .22, 3)}" fill="#c9260c"/><polygon points="{star(128, 128, 13, 108, 68, .15, .22, 5)}" fill="#ff7a14"/>
<polygon points="{star(128, 128, 12, 84, 50, .1, .2, 8)}" fill="#ffd23a"/><polygon points="{star(128, 128, 10, 54, 32, 0, .2, 2)}" fill="#fff8d8"/>''')

# ---- Steinplatte und Lava
rng = np.random.default_rng(7)
def noise(n, octaves, seed):
    r, out, amp = np.random.default_rng(seed), np.zeros((n, n)), 1.0
    for o in octaves:
        im = Image.fromarray((r.random((o, o)) * 255).astype("uint8")).resize((n, n), Image.BICUBIC)
        out += amp * np.asarray(im, float) / 255
        amp *= .55
    return (out - out.min()) / (out.max() - out.min())
n = 128
s = noise(n, (5, 11, 24, 60), 3)[..., None]
rgb = np.array([118, 112, 108]) * (0.72 + 0.5 * s)
plate = Image.fromarray(np.clip(np.dstack([rgb, np.full((n, n), 255)]), 0, 255).astype("uint8"))
frame = draw(None, n, '''<rect x="6" y="6" width="244" height="244" rx="30" fill="#fff"/>''')
edge = draw(None, n, '''<rect x="12" y="12" width="232" height="232" rx="25" fill="none" stroke="url(#e)" stroke-width="13"/><path d="M52 196l26-22 8-34 22-12M196 60l-20 18 4 26" fill="none" stroke="#000" stroke-opacity=".4" stroke-width="4"/>
<path d="M55 199l26-22 8-34 22-12M199 63l-20 18 4 26" fill="none" stroke="#fff" stroke-opacity=".22" stroke-width="3"/>''',
'<linearGradient id="e" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".6"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".6"/></linearGradient>')
plate.putalpha(frame.getchannel("A"))
save(Image.alpha_composite(plate, edge), "gr_platte")
n = 256
a, b = noise(n, (6, 13, 27), 11), noise(n, (7, 15, 40), 23)
vein = np.clip(1 - np.abs(a - .5) * 7, 0, 1) ** 1.6
heat = np.clip(vein + .35 * b, 0, 1)[..., None]
dark, mid, hot = np.array([74, 14, 6]), np.array([232, 74, 12]), np.array([255, 222, 96])
rgb = np.where(heat < .55, dark + (mid - dark) * heat / .55, mid + (hot - mid) * (heat - .55) / .45)
save(Image.fromarray(np.dstack([rgb, np.full((n, n), 255)]).astype("uint8")), "gr_lava")

# ---- Roulette
ORDER = [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
RED = {1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36}
def ring(r1, r2, i, color):
    w = math.tau / 37
    a, b = (i - .5) * w, (i + .5) * w
    p = lambda r, t: "%.2f %.2f" % (128 + r * math.sin(t), 128 - r * math.cos(t))
    return f'<path d="M{p(r2, a)}A{r2} {r2} 0 0 1 {p(r2, b)}L{p(r1, b)}A{r1} {r1} 0 0 0 {p(r1, a)}z" fill="{color}" stroke="#e8c980" stroke-width="1"/>'
body = '<circle cx="128" cy="128" r="126" fill="#e8c980"/>'
for i, k in enumerate(ORDER):
    c = "#12803c" if k == 0 else "#b8201c" if k in RED else "#17181c"
    body += ring(66, 124, i, c) + ring(66, 94, i, "#000000") .replace('fill="#000000"', 'fill="#000" fill-opacity=".28"')
    body += f'<text x="128" y="21" font-family="DejaVu Sans" font-weight="bold" font-size="14.5" fill="#fff" text-anchor="middle" transform="rotate({i * 360 / 37:.3f} 128 128)">{k}</text>'
body += '<circle cx="128" cy="128" r="66" fill="url(#w)" stroke="#e8c980" stroke-width="3"/>'
for i in range(4): body += f'<rect x="124" y="74" width="8" height="54" rx="4" fill="url(#g)" transform="rotate({i * 90 + 45} 128 128)"/>'
body += '<circle cx="128" cy="128" r="20" fill="url(#k)"/>'
draw("gr_kessel", 256, body, '''<radialGradient id="w"><stop offset="0" stop-color="#9a5a22"/><stop offset="1" stop-color="#4a2408"/></radialGradient>
<linearGradient id="g"><stop offset="0" stop-color="#a87420"/><stop offset=".5" stop-color="#ffe7a0"/><stop offset="1" stop-color="#8a5510"/></linearGradient>
<radialGradient id="k" cx=".36" cy=".3" r=".8"><stop offset="0" stop-color="#fff2c0"/><stop offset="1" stop-color="#94600f"/></radialGradient>''')
draw("gr_kranz", 256, '<circle cx="128" cy="128" r="115" fill="none" stroke="url(#w)" stroke-width="22"/><circle cx="128" cy="128" r="104.5" fill="none" stroke="#ffe0a0" stroke-opacity=".8" stroke-width="2"/><circle cx="128" cy="128" r="125.5" fill="none" stroke="#2a1204" stroke-width="2"/>',
'<linearGradient id="w" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#b8743a"/><stop offset=".5" stop-color="#6a3814"/><stop offset="1" stop-color="#3a1c08"/></linearGradient>')
draw("gr_kugel", 32, '<circle cx="128" cy="128" r="116" fill="url(#k)"/>', '<radialGradient id="k" cx=".36" cy=".3" r=".8"><stop offset="0" stop-color="#fff"/><stop offset=".5" stop-color="#e6e9ee"/><stop offset="1" stop-color="#7d8592"/></radialGradient>')
chip = '<circle cx="128" cy="128" r="120" fill="#fff"/>' + "".join(f'<rect x="112" y="8" width="32" height="34" fill="#000" fill-opacity=".45" transform="rotate({i * 60} 128 128)"/>' for i in range(6)) + '<circle cx="128" cy="128" r="80" fill="none" stroke="#000" stroke-opacity=".35" stroke-width="7"/><circle cx="128" cy="128" r="120" fill="none" stroke="#000" stroke-opacity=".5" stroke-width="7"/>'
draw("gr_chip", 64, chip)
