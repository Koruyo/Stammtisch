# Zeichnet die Bilder des Lügenbechers: Tisch in der Taverne, Lederbecher (steht kopfüber), Symbol. Aufruf: python3 tools/becher.py
import io, os, subprocess
import numpy as np
from PIL import Image, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
def png(w, h, body, defs="", s=1):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs>{defs}</defs>{body}</svg>'
    return Image.open(io.BytesIO(subprocess.run(["rsvg-convert", "-w", str(w * s), "-h", str(h * s)], input=svg.encode(), capture_output=True, check=True).stdout)).convert("RGBA")
def save(im, name): im.save(os.path.join(OUT, name + ".tga"), compression="tga_rle")

# Tisch: dunkle Bohlen mit Maserung, Kerzenschein von oben, Ränder im Schatten
rng = np.random.default_rng(4)
W, H = 512, 512
def noise(kx, ky, seed):
    g = np.random.default_rng(seed).random((ky, kx))
    return np.asarray(Image.fromarray((g * 255).astype("uint8")).resize((W, H), Image.BICUBIC)) / 255.0
y, x = np.mgrid[0:H, 0:W]
v = np.zeros((H, W))
for a, (kx, ky) in zip((1, .8, .5, .35), ((3, 40), (6, 90), (12, 180), (40, 256))): v += a * (noise(kx, ky, kx) - .5)
plank = H / 6
row = (y // plank).astype(int)
tone = np.array([1.0, .88, 1.07, .93, 1.03, .86])[row.clip(0, 5)]
gap = np.minimum(y % plank, plank - y % plank)
v = tone * (1 + .42 * v) * np.clip(gap / 3.2, .25, 1)
v += .16 * np.exp(-((y % plank) - 4.5) ** 2 / 3)
img = np.stack([98 * v, 58 * v, 36 * v], -1)
for _ in range(9): # Astlöcher
    cx, cy, r = rng.integers(30, W - 30), rng.integers(30, H - 30), rng.uniform(5, 10)
    d = np.hypot((x - cx) / 1.9, y - cy) / r
    img *= (1 - .5 * np.exp(-d ** 2) - .13 * np.exp(-(d - 1.7) ** 2 * 9))[..., None]
for _ in range(5): # Ringe von Krügen
    cx, cy, r = rng.integers(40, W - 40), rng.integers(40, H - 40), rng.uniform(30, 42)
    img *= (1 - .2 * np.exp(-((np.hypot(x - cx, y - cy) - r) / 3) ** 2))[..., None]
d = np.hypot((x - W / 2) / W, (y - H * .5) / H) * 2
light = np.clip(1.55 - .95 * d ** 1.6, .28, 1.6)
img = img * light[..., None] + np.stack([26 * np.clip(1 - d, 0, 1), 13 * np.clip(1 - d, 0, 1), 0 * d], -1)
a = np.full((H, W, 1), 255.0)
save(Image.fromarray(np.concatenate([img, a], -1).clip(0, 255).astype("uint8")).resize((512, 512)), "gr_tavernentisch")

# Becher
O = 'stroke="#160d0a" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"'
defs = '''<linearGradient id="l" x1="0" x2="1"><stop offset="0" stop-color="#4a2413"/><stop offset=".22" stop-color="#a55a2c"/><stop offset=".42" stop-color="#d98a4c"/><stop offset=".7" stop-color="#8a4420"/><stop offset="1" stop-color="#3a1a0e"/></linearGradient>
<linearGradient id="g" x1="0" x2="1"><stop offset="0" stop-color="#7a4a10"/><stop offset=".3" stop-color="#ffe08a"/><stop offset=".55" stop-color="#e0a030"/><stop offset="1" stop-color="#6a3c0c"/></linearGradient>
<radialGradient id="t" cx=".45" cy=".4"><stop offset="0" stop-color="#c47a42"/><stop offset="1" stop-color="#6d3518"/></radialGradient>'''
cup = f'''<path d="M66 44 Q128 20 190 44 L222 216 Q128 256 34 216 Z" fill="url(#l)" {O}/>
<path d="M66 44 Q128 20 190 44 Q128 68 66 44 Z" fill="url(#t)" {O}/>
<path d="M60 76 Q128 104 196 76 L199 92 Q128 121 57 92 Z" fill="url(#g)" stroke="#160d0a" stroke-width="4"/>
<path d="M36 200 Q128 242 220 200 L223 218 Q128 260 33 218 Z" fill="url(#g)" stroke="#160d0a" stroke-width="5"/>
<path d="M54 112 Q128 142 202 112 M40 190 Q128 230 216 190" fill="none" stroke="#f0c890" stroke-width="3" stroke-dasharray="9 8" opacity=".75"/>
<g transform="translate(128 164)"><path d="M-66 -26 Q-40 -24 -20 -14 Q0 -34 20 -14 Q40 -24 66 -26 Q46 2 24 4 Q18 30 0 36 Q-18 30 -24 4 Q-46 2 -66 -26 Z" fill="#ffcf5e" stroke="#160d0a" stroke-width="5" stroke-linejoin="round"/><path d="M-14 -2 L-4 4 L-14 8 Z M14 -2 L4 4 L14 8 Z" fill="#160d0a"/><path d="M-11 17 Q0 25 11 17" fill="none" stroke="#160d0a" stroke-width="4" stroke-linecap="round"/></g>
<path d="M84 62 Q72 130 62 196" fill="none" stroke="#fff" stroke-width="9" opacity=".22" stroke-linecap="round"/>'''
save(png(256, 256, cup, defs), "gr_becher")
def die(cx, cy, s, rot, pips):
    P = {1: [(0, 0)], 5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 6: [(-1, -1), (-1, 0), (-1, 1), (1, -1), (1, 0), (1, 1)]}[pips]
    return f'<g transform="translate({cx} {cy}) rotate({rot})"><rect x="{-s}" y="{-s}" width="{2 * s}" height="{2 * s}" rx="{s * .3}" fill="#fff6e6" {O}/>' + "".join(f'<circle cx="{a * s * .52}" cy="{b * s * .52}" r="{s * .17}" fill="#b3261e"/>' for a, b in P) + '</g>'
save(png(256, 256, f'<g transform="translate(112 -6) scale(.72) rotate(17)">{cup}</g>{die(62, 194, 40, -14, 5)}{die(150, 212, 32, 11, 3)}', defs).resize((128, 128), Image.LANCZOS), "gr_becherbild")

# Augen von oben, flach und gut lesbar: sechs nebeneinander, je 128. Wird beim Zählen gefärbt.
sheet = Image.new("RGBA", (1024, 128))
P = {1: [(0, 0)], 2: [(-1, -1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 4: [(-1, -1), (1, -1), (-1, 1), (1, 1)]}
P[5], P[6] = P[4] + [(0, 0)], P[4] + [(-1, 0), (1, 0)]
for f in range(1, 7):
    b = '<rect x="8" y="12" width="112" height="112" rx="26" fill="#120a08" opacity=".55"/><rect x="8" y="6" width="112" height="112" rx="26" fill="url(#w)" stroke="#2a1a14" stroke-width="5"/><path d="M26 18 H102" stroke="#fff" stroke-width="5" stroke-linecap="round" opacity=".9"/>'
    b += "".join(f'<circle cx="{64 + x * 30}" cy="{62 + y * 30}" r="{16 if f == 1 else 12.5}" fill="{'#c0271d' if f == 1 else '#231a1c'}"/>' for x, y in P[f])
    sheet.paste(png(128, 128, b, '<linearGradient id="w" x2="0" y2="1"><stop offset="0" stop-color="#fffdf6"/><stop offset="1" stop-color="#d9ccb4"/></linearGradient>'), ((f - 1) * 128, 0))
save(sheet, "gr_augen")
