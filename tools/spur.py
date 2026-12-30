# Zeichnet die Bilder der Drachenspur: Drache von oben (vier Flügelstellungen), Feuerspur, Boden, Glutfeld. Aufruf: python3 tools/spur.py
import io, math, os, subprocess
import numpy as np
from PIL import Image, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
def png(w, h, body, defs="", k=1):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs>{defs}</defs>{body}</svg>'
    return Image.open(io.BytesIO(subprocess.run(["rsvg-convert", "-w", str(w * k), "-h", str(h * k)], input=svg.encode(), capture_output=True, check=True).stdout)).convert("RGBA")
def save(im, name): im.save(os.path.join(OUT, name + ".tga"), compression="tga_rle")
rng = np.random.default_rng(7)
def noise(n, octs, seed=0):
    r = np.random.default_rng(seed); o = np.zeros((n, n)); a = 1; s = 0
    for k in octs:
        g = r.random((k, k)); g = np.concatenate([g, g[:1]], 0); g = np.concatenate([g, g[:, :1]], 1)
        im = Image.fromarray((g * 255).astype("uint8")).resize((n + n // k, n + n // k), Image.BICUBIC).crop((0, 0, n, n))
        o += np.asarray(im) / 255 * a; s += a; a *= 0.55
    return o / s

# Drache, Blick nach rechts wie der Pfeil. Hell gezeichnet, die Klassenfarbe kommt im Spiel dazu.
DEF = '''<linearGradient id="b" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset=".5" stop-color="#d9dbe4"/><stop offset="1" stop-color="#ffffff"/></linearGradient>
<linearGradient id="f" x2="1" y2="0"><stop offset="0" stop-color="#8d90a0"/><stop offset="1" stop-color="#f4f5fa"/></linearGradient>'''
def dragon(sp):
    o = 'stroke="#0a0c14" stroke-width="3.4" stroke-linejoin="round" stroke-linecap="round"'
    t = ""
    for m in (1, -1):
        y = lambda v: 64 + m * v
        a, b = 60 * sp, 40 * sp
        # Flügel: Arm, drei Finger, Haut dazwischen
        t += f'<path d="M88 {y(8)} L78 {y(a)} Q64 {y(a-13)} 50 {y(a-4)} Q42 {y(a-20)} 26 {y(a-12)} Q28 {y(b-12)} 12 {y(b-14)} Q30 {y(17)} 44 {y(8)} Z" fill="url(#f)" {o}/>'
        t += f'<path d="M82 {y(12)} L77 {y(a-3)} M74 {y(11)} L51 {y(a-7)} M66 {y(10)} L28 {y(a-14)}" fill="none" stroke="#3a3d4c" stroke-width="2.4" stroke-linecap="round"/>'
    t += f'<path d="M4 64 Q22 56 42 56 Q62 44 84 51 L95 52 Q110 47 125 64 Q110 81 95 76 L84 77 Q62 84 42 72 Q22 72 4 64 Z" fill="url(#b)" {o}/>'
    t += f'<path d="M4 64 L-2 56 L10 60 M4 64 L-2 72 L10 68" fill="none" {o}/>'
    for x in (30, 42, 54, 66, 78): t += f'<path d="M{x} 60 L{x+7} 64 L{x} 68 Z" fill="#4b4e5e"/>'
    t += f'<path d="M101 52 L84 40 L95 54 Z M101 76 L84 88 L95 74 Z" fill="#fff" {o}/>'
    t += '<ellipse cx="108" cy="57" rx="4" ry="2.8" fill="#120a02"/><ellipse cx="108" cy="71" rx="4" ry="2.8" fill="#120a02"/><circle cx="118" cy="62" r="1.3" fill="#222"/><circle cx="118" cy="66" r="1.3" fill="#222"/>'
    return t
sheet = Image.new("RGBA", (512, 128))
for k, sp in enumerate((1.0, 0.82, 0.55, 0.78)): sheet.paste(png(128, 128, dragon(sp), DEF), (k * 128, 0))
save(sheet, "gr_drache")

# Spur: gerade und Kurve, je Schein (weiß, wird gefärbt) und heller Kern. Die Kurve verbindet links und unten.
N = 64
yy, xx = np.mgrid[0:N, 0:N] + 0.5
wob = (noise(N, (4, 8, 16), 3) - 0.5) * np.clip(np.minimum(np.minimum(xx, N - xx), np.minimum(yy, N - yy)) / 12, 0, 1) # am Rand glatt, damit die Felder aneinanderpassen
def band(d, width, soft):
    return np.clip(1 - (np.abs(d) - width) / soft, 0, 1) ** 1.6
def flame(d, w1, s1, w2, s2, name):
    glow = band(d + wob * 9, w1, s1); core = band(d + wob * 6, w2, s2)
    g = np.zeros((N, N, 4)); g[..., :3] = 255; g[..., 3] = glow * 235
    c = np.zeros((N, N, 4)); c[..., 0] = 255; c[..., 1] = 205 + 50 * core; c[..., 2] = 120 + 120 * core; c[..., 3] = core * 255
    save(Image.fromarray(g.astype("uint8")), "gr_spur" + name); save(Image.fromarray(c.astype("uint8")), "gr_kern" + name)
flame(yy - N / 2, 9, 20, 1, 8, "g")
r = np.hypot(xx, yy - N)
flame(r - N / 2, 9, 20, 1, 8, "k")

# Boden: verkohlter Fels mit feinen Fugen, wie man ihn nachts von oben sieht
M = 512
n1, n2, n3 = noise(M, (4, 8, 16, 32, 64), 11), noise(M, (16, 32, 64, 128), 12), noise(M, (3, 6, 12), 13)
crack = np.clip(1 - np.abs(noise(M, (6, 12, 24, 48), 14) - 0.5) * 34, 0, 1) ** 2
v = 0.32 + (n1 - 0.5) * 0.55 + (n2 - 0.5) * 0.35
base = np.stack([30 + 46 * v, 32 + 44 * v, 48 + 52 * v], -1)
base *= (1 - 0.62 * crack)[..., None]
hot = np.clip((n3 - 0.55) * 4, 0, 1) * crack
base += hot[..., None] * np.array([150, 52, 8])
gx = np.gradient(n2, axis=0); base += (gx * 900).clip(-16, 16)[..., None]
im = np.zeros((M, M, 4)); im[..., :3] = base.clip(0, 255); im[..., 3] = 255
save(Image.fromarray(im.astype("uint8")), "gr_asche")

# Glutfeld: ein Feld vom Rand, das brennt
a = noise(N, (4, 8, 16, 32), 21); e = np.minimum(np.minimum(xx, N - xx), np.minimum(yy, N - yy)) / 7
al = np.clip(e, 0, 1); hotv = np.clip(a * 1.7 - 0.35, 0, 1)
im = np.zeros((N, N, 4)); im[..., 0] = 170 + 85 * hotv; im[..., 1] = 34 + 170 * hotv ** 1.6; im[..., 2] = 8 + 70 * hotv ** 3; im[..., 3] = al * (150 + 105 * hotv)
save(Image.fromarray(im.clip(0, 255).astype("uint8")), "gr_glutfeld")

# Symbol: Drache mit Feuerschweif, schräg nach oben
body = f'''<g transform="rotate(-38 64 64)"><path d="M2 66 Q-6 44 30 50 Q52 54 60 64 Q50 78 28 80 Q-6 84 2 66 Z" fill="url(#g)"/><path d="M8 66 Q10 55 34 58 Q50 60 58 65 Q48 71 32 72 Q10 76 8 66 Z" fill="#fff3b8"/>
<g transform="translate(16 0)" fill="#7fd0ff">{dragon(1.0).replace("url(#f)", "url(#w)").replace("url(#b)", "url(#k)")}</g></g>'''
save(png(128, 128, f'<g transform="translate(6 6) scale(.9)">{body}</g>', '''<linearGradient id="g"><stop offset="0" stop-color="#ff3d00" stop-opacity="0"/><stop offset=".4" stop-color="#ff6a00"/><stop offset="1" stop-color="#ffd23c"/></linearGradient>
<linearGradient id="w" x2="1" y2="0"><stop offset="0" stop-color="#1f5fb8"/><stop offset="1" stop-color="#6cc4ff"/></linearGradient><linearGradient id="k" x2="0" y2="1"><stop offset="0" stop-color="#d6f0ff"/><stop offset=".5" stop-color="#58aef0"/><stop offset="1" stop-color="#d6f0ff"/></linearGradient>'''), "gr_spurbild")
