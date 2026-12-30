# Zeichnet die Bilder der Gobbo-Rallye: Kiste (wird gefärbt), Fahrer mit Rädern, Piste, Öl, Kartenblatt. Aufruf: python3 tools/rallye.py
import io, os, subprocess
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
FONT = "Lilita One, Luckiest Guy, Fredoka, DejaVu Sans, sans-serif"
def png(w, h, body, defs=""):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs>{defs}</defs>{body}</svg>'
    return Image.open(io.BytesIO(subprocess.run(["rsvg-convert", "-w", str(w), "-h", str(h)], input=svg.encode(), capture_output=True, check=True).stdout)).convert("RGBA")
def save(im, name): im.save(os.path.join(OUT, name + ".tga"), compression="tga_rle")
O = 'stroke="#14101a" stroke-width="7" stroke-linejoin="round" stroke-linecap="round"'

# Kiste: Rakete auf Rädern, fährt nach rechts. Weiß, die Klassenfarbe kommt dazu.
save(png(256, 128, f'''<path d="M34 92 L30 62 Q40 54 74 56 L96 60 L152 60 Q214 58 246 84 Q240 98 214 100 L52 100 Q38 100 34 92 Z" fill="url(#b)" {O}/>
<path d="M40 70 Q100 64 160 70 Q206 72 232 84" fill="none" stroke="#fff" stroke-width="7" stroke-linecap="round" opacity=".8"/>
<path d="M42 58 L16 30 L52 34 L78 56 Z" fill="url(#b)" {O}/><path d="M168 62 L190 62 Q200 72 190 82 L168 82 Z" fill="#2a2734" opacity=".55"/>
<path d="M60 88 H214" stroke="#14101a" stroke-width="4" opacity=".45"/>''', '<linearGradient id="b" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#a9acba"/></linearGradient>'), "gr_kart")
def wheel(x, r): return f'<circle cx="{x}" cy="{118 - r}" r="{r}" fill="#26232e" {O}/><circle cx="{x}" cy="{118 - r}" r="{r * .48}" fill="#c9ccd6" stroke="#14101a" stroke-width="4"/><path d="M{x} {118 - r * 1.45} V{118 - r * .55} M{x - r * .45} {118 - r} H{x + r * .45}" stroke="#5a5d6c" stroke-width="4"/>'
save(png(256, 128, f'''<path d="M88 62 Q84 40 104 34 L132 36 Q142 48 138 62 Z" fill="#c23a2a" {O}/><path d="M124 46 L156 54 L150 64" fill="none" stroke="#14101a" stroke-width="16" stroke-linecap="round"/><path d="M124 46 L156 54" fill="none" stroke="#5fae34" stroke-width="9" stroke-linecap="round"/>
<path d="M96 26 Q70 6 48 12 Q62 30 92 38 Z" fill="#6cbf3c" {O}/><path d="M66 17 Q80 22 92 32" fill="none" stroke="#3f7f22" stroke-width="4"/>
<circle cx="116" cy="26" r="21" fill="#6cbf3c" {O}/><path d="M132 26 Q156 24 162 34 Q148 40 130 36 Z" fill="#6cbf3c" {O}/><path d="M95 22 Q98 2 118 3 Q138 4 138 20 Q116 14 95 22 Z" fill="#e8b23c" {O}/>
<circle cx="124" cy="22" r="8" fill="#dff6ff" stroke="#14101a" stroke-width="5"/><circle cx="127" cy="22" r="3" fill="#14101a"/><path d="M116 41 Q126 47 136 41" fill="#fff" stroke="#14101a" stroke-width="4"/>
<path d="M12 74 L36 66 V92 L12 86 Z" fill="#6a6d7c" {O}/><path d="M160 62 L164 44" stroke="#14101a" stroke-width="6" stroke-linecap="round"/>{wheel(68, 23)}{wheel(206, 19)}'''), "gr_fahrer")

# Piste aus festgefahrenem Sand, von oben, nahtlos nach rechts
def noise(w, h, octs, seed):
    r = np.random.default_rng(seed); o = np.zeros((h, w)); a = 1; s = 0
    for kx, ky in octs:
        g = r.random((ky + 1, kx)); g = np.concatenate([g, g[:, :1]], 1)
        im = Image.fromarray((g * 255).astype("uint8")).resize((w + w // kx, h + h // ky), Image.BICUBIC).crop((0, 0, w, h))
        o += np.asarray(im) / 255 * a; s += a; a *= 0.6
    return o / s
w, h = 512, 256
n = noise(w, h, ((4, 4), (8, 8), (32, 16), (64, 64), (128, 128)), 5) - 0.5
ruts = noise(w, h, ((3, 14), (6, 30), (12, 60)), 6) - 0.5
v = 1 + n * 0.55 + ruts * 0.5
im = np.zeros((h, w, 4)); im[..., :3] = np.stack([122 * v, 94 * v, 72 * v], -1); im[..., 3] = 255
rng = np.random.default_rng(9)
for _ in range(260):
    x, y, r = rng.integers(0, w), rng.integers(2, h - 3), rng.integers(1, 3)
    c = rng.uniform(0.75, 1.45); im[max(0, y - r):y + r, x:x + r + 1, :3] *= c
save(Image.fromarray(im.clip(0, 255).astype("uint8")), "gr_piste")
oil = png(64, 256, "".join(f'<path d="M{20 + (k * 7) % 5} {k * 16 - 8} Q{2 + k * 5 % 9} {k * 16} {8 + k * 3 % 7} {k * 16 + 8} H{56 - k * 3 % 7} Q{62 - k * 5 % 9} {k * 16} {44 - k % 5} {k * 16 - 8} Z" fill="#0c0a14" stroke="#0c0a14" stroke-width="6"/>' for k in range(17)) + "".join(f'<path d="M{20 + k % 3 * 3} {k * 37 + 8} q9 12 1 26" fill="none" stroke="#8f6cff" stroke-width="4" opacity=".7" stroke-linecap="round"/><path d="M{34 + k % 2 * 4} {k * 37 + 14} q7 9 0 18" fill="none" stroke="#4fd8c0" stroke-width="3.2" opacity=".6" stroke-linecap="round"/>' for k in range(7)))
save(oil, "gr_oel")

# Karten: fünf nebeneinander, zwei Reihen. 1 bis 6, Rempler, Öl, Turbo, Rückseite
COL = ["#3fa65a", "#58b24a", "#c6b02e", "#e39a26", "#e2702a", "#d8402f", "#8a4fd0", "#30303f", "#2f7fe0"]
sheet = Image.new("RGBA", (1024, 512))
def face(k):
    c = COL[k]
    t = f'<rect x="6" y="6" width="192" height="244" rx="26" fill="#f6efdd" {O}/><rect x="20" y="20" width="164" height="216" rx="16" fill="{c}"/><rect x="20" y="20" width="164" height="90" rx="16" fill="#fff" opacity=".16"/>'
    if k < 6:
        a = -90 + (k + .5) * 30
        t += f'<path d="M42 206 A60 60 0 0 1 162 206" fill="none" stroke="#14101a" stroke-width="22"/><path d="M42 206 A60 60 0 0 1 162 206" fill="none" stroke="#f6efdd" stroke-width="12" stroke-dasharray="26 5.4"/><path d="M102 206 L102 162" stroke="#14101a" stroke-width="11" stroke-linecap="round" transform="rotate({a} 102 206)"/><circle cx="102" cy="206" r="12" fill="#14101a"/>'
        t += f'<text x="102" y="128" text-anchor="middle" font-family="{FONT}" font-weight="900" font-size="122" fill="#fff" stroke="#14101a" stroke-width="13" paint-order="stroke" stroke-linejoin="round">{k + 1}</text>'
    elif k == 6:
        t += f'<path d="M34 128 L64 128 M40 98 L66 108 M40 158 L66 148" stroke="#ffe066" stroke-width="11" stroke-linecap="round"/><path d="M84 92 Q92 68 122 70 Q166 70 168 116 Q170 164 132 172 L96 172 Q76 170 78 148 Q66 146 68 128 Q68 112 84 108 Z" fill="#e8402f" {O}/><path d="M84 108 Q100 104 110 118" fill="none" stroke="#14101a" stroke-width="7" stroke-linecap="round"/><path d="M104 84 Q134 78 150 98" fill="none" stroke="#ff9d8c" stroke-width="9" stroke-linecap="round"/><path d="M98 172 L98 200 Q114 208 132 200 L132 172 Z" fill="#f6efdd" {O}/>'
    elif k == 7:
        t += f'<path d="M58 78 Q102 62 146 78 V176 Q102 194 58 176 Z" fill="#5b6bd0" {O}/><ellipse cx="102" cy="78" rx="44" ry="15" fill="#8794ec" {O}/><path d="M58 112 Q102 128 146 112 M58 146 Q102 162 146 146" fill="none" stroke="#14101a" stroke-width="6"/><path d="M102 108 Q120 132 102 142 Q84 132 102 108 Z" fill="#14101a"/><path d="M40 208 Q60 192 100 200 Q150 190 166 210 Q140 228 100 220 Q56 226 40 208 Z" fill="#0c0a14"/><path d="M70 208 Q100 202 134 208" fill="none" stroke="#8f6cff" stroke-width="5" stroke-linecap="round"/>'
    else:
        t += f'<path d="M66 214 Q40 160 84 128 Q80 158 98 160 Q92 110 126 74 Q122 116 146 136 Q168 176 138 214 Z" fill="#ff7a1c" {O}/><path d="M86 214 Q74 184 98 172 Q104 184 112 176 Q110 154 122 142 Q124 164 134 180 Q140 200 126 214 Z" fill="#ffe066"/><text x="102" y="76" text-anchor="middle" font-family="{FONT}" font-weight="900" font-size="60" fill="#fff" stroke="#14101a" stroke-width="11" paint-order="stroke" stroke-linejoin="round">×2</text>'
    return t
back = f'<rect x="6" y="6" width="192" height="244" rx="26" fill="#f6efdd" {O}/><rect x="20" y="20" width="164" height="216" rx="16" fill="#8c2f24"/><path d="M34 34 H170 V222 H34 Z" fill="none" stroke="#e8b23c" stroke-width="5"/><circle cx="102" cy="128" r="46" fill="#e8b23c" {O}/><text x="102" y="152" text-anchor="middle" font-family="{FONT}" font-weight="900" font-size="66" fill="#8c2f24">?</text>'
for k in range(10): sheet.paste(png(204, 256, face(k) if k < 9 else back), (k % 5 * 204, k // 5 * 256))
save(sheet, "gr_rallyekarten")

# Symbol
a, b = Image.open(os.path.join(OUT, "gr_kart.tga")).convert("RGBA"), Image.open(os.path.join(OUT, "gr_fahrer.tga")).convert("RGBA")
t = np.asarray(a).astype(float); t[..., :3] *= np.array([1, 0.52, 0.2]); a = Image.fromarray(t.clip(0, 255).astype("uint8"))
im = Image.new("RGBA", (256, 256)); im.alpha_composite(a, (0, 64)); im.alpha_composite(b, (0, 64)); save(im.resize((128, 128), Image.LANCZOS), "gr_rallye")
