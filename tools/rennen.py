#!/usr/bin/env python3
# Bilder für Gobbo-Rennen und Blackjack: sechs laufende Gobbos, Bahn, Tribüne, Zielbogen, Kartenspiel, Kartenschlitten.
# Aufruf im Addon-Ordner, braucht rsvg-convert: python3 tools/rennen.py [Zielordner]
import io, math, os, random, subprocess, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "Textures")
INK = "#14100c"

def save(im, name): im.convert("RGBA").save(os.path.join(OUT, name + ".tga"), compression="tga_rle")
def draw(w, h, body, vw=256, vh=256, defs=""):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w * 2}" height="{h * 2}" viewBox="0 0 {vw} {vh}"><defs>{DEFS}{defs}</defs>{body}</svg>')
    png = subprocess.run(["rsvg-convert", "-f", "png"], input=svg.encode(), stdout=subprocess.PIPE, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA").resize((w, h), Image.LANCZOS)
def grad(i, a, b, c=None):
    m = f'<stop offset=".5" stop-color="{b}"/>' if c else ""
    return f'<linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{a}"/>{m}<stop offset="1" stop-color="{c or b}"/></linearGradient>'
DEFS = (grad("skin", "#a8dc4a", "#6fae2a", "#3f7418") + grad("skind", "#6f9e34", "#355f16") + grad("eye", "#fff6a8", "#ffc21e") + grad("gold", "#fff0a0", "#f2b52a", "#9a5c10")
        + grad("steel", "#e8eef4", "#97a4b4", "#4a5462") + grad("fire", "#fff3a0", "#ff9a1e", "#e8330c") + grad("wood", "#b9793c", "#6b3d18"))

# ---------------------------------------------------------------- Kopf, Blick nach rechts, Mitte bei 0,0, Radius etwa 46
def ear(x, y, turn, fill, k=1):
    return (f'<g transform="translate({x} {y}) rotate({turn}) scale({k})"><path d="M0 -13 C-30 -34 -70 -36 -96 -22 C-74 -14 -52 10 0 15 Z" fill="{fill}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'
            f'<path d="M-8 -5 C-32 -20 -56 -24 -76 -20 C-54 -12 -36 4 -8 7 Z" fill="#d98a5a" opacity=".55"/></g>')
def head(mood="run", flap=0, extra_back="", extra=""):
    b = extra_back + ear(18, -8, 24 + flap * .6, "url(#skind)", .8)
    b += f'<path d="M-44 -4 C-46 -40 -16 -52 8 -50 C36 -48 50 -28 48 -8 C52 14 38 38 12 42 C-16 46 -42 30 -44 -4 Z" fill="url(#skin)" stroke="{INK}" stroke-width="6"/>'
    b += '<path d="M-30 -22 C-20 -40 0 -44 16 -42" fill="none" stroke="#e2ff9a" stroke-width="6" stroke-linecap="round" opacity=".7"/>'
    if mood == "out":
        for cx in (6, 36): b += f'<path d="M{cx - 8} -18 l16 14 M{cx + 8} -18 l-16 14" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>'
        b += f'<path d="M4 24 q14 -12 30 0" fill="none" stroke="{INK}" stroke-width="6" stroke-linecap="round"/><path d="M22 22 q4 16 12 12 q4 -4 -2 -13 z" fill="#e8596a" stroke="{INK}" stroke-width="4"/>'
    else:
        b += f'<ellipse cx="36" cy="-13" rx="12" ry="14" fill="url(#eye)" stroke="{INK}" stroke-width="5"/><circle cx="40" cy="-11" r="5" fill="{INK}"/>'
        b += f'<ellipse cx="8" cy="-12" rx="16" ry="17" fill="url(#eye)" stroke="{INK}" stroke-width="5"/><circle cx="14" cy="-10" r="6.5" fill="{INK}"/><circle cx="11" cy="-15" r="3" fill="#fff"/>'
        b += f'<path d="M-10 -32 L22 -24 M30 -26 L48 -32" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>'
        o = 20 if mood == "cheer" else 11
        b += f'<path d="M-8 16 Q18 26 42 12 Q40 {16 + o} 18 {20 + o} Q0 {20 + o} -8 16 Z" fill="#5c1220" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>'
        b += '<path d="M-3 18 l5 9 l6 -6 l6 8 l6 -8 l6 7 l6 -9 l3 -3 Q18 24 -3 18 Z" fill="#fffbe6"/>'
    b += f'<path d="M20 -8 C34 -8 62 0 72 10 C60 16 34 14 22 10 Z" fill="url(#skin)" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>'
    return b + extra + ear(-26, -4, -4 + flap, "url(#skin)")

# Kopfschmuck je Gobbo: hinter dem Kopf, davor
def goggles(c): return (f'<path d="M-44 -20 Q0 -44 48 -22" fill="none" stroke="{INK}" stroke-width="15"/><path d="M-44 -20 Q0 -44 48 -22" fill="none" stroke="#6b4524" stroke-width="8"/>'
                        + "".join(f'<circle cx="{x}" cy="-34" r="{r}" fill="url(#gold)" stroke="{INK}" stroke-width="5"/><circle cx="{x}" cy="-34" r="{r - 6}" fill="{c}"/><path d="M{x - 5} -38 l7 -4" stroke="#fff" stroke-width="4" stroke-linecap="round"/>' for x, r in ((4, 15), (34, 13))))
HATS = [
    ("", f'<path d="M-46 -14 C-48 -58 -14 -70 10 -66 C36 -62 50 -42 48 -24 Q4 -40 -46 -14 Z" fill="url(#c)" stroke="{INK}" stroke-width="6"/><path d="M-30 -40 Q-10 -58 14 -56" stroke="#fff" stroke-width="6" fill="none" stroke-linecap="round" opacity=".6"/>' + goggles("#7ce6ff")),
    ("", f'<path d="M-44 -22 C-42 -60 -10 -66 12 -62 C34 -58 44 -42 44 -30 Z" fill="url(#c)" stroke="{INK}" stroke-width="6"/><path d="M36 -38 Q74 -36 82 -22 Q54 -22 34 -28 Z" fill="url(#c)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/><circle cx="0" cy="-64" r="6" fill="#fff" stroke="{INK}" stroke-width="4"/>'),
    ("", f'<path d="M-40 -20 Q-66 -46 -50 -56 Q-44 -84 -24 -74 Q-10 -102 8 -80 Q32 -96 34 -68 Q52 -60 36 -40 Q0 -54 -40 -20 Z" fill="url(#c)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/><path d="M-30 -46 Q-20 -64 -14 -66 M0 -56 Q4 -74 10 -74" stroke="#fff" stroke-width="5" fill="none" stroke-linecap="round" opacity=".55"/>'),
    ("", f'<path d="M-62 -20 Q0 -52 60 -30 Q56 -18 40 -22 L12 -58 Q0 -86 -44 -90 Q-26 -78 -32 -42 Q-58 -8 -62 -20 Z" fill="url(#c)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/><path d="M-33 -42 Q0 -56 28 -42" stroke="url(#gold)" stroke-width="9" fill="none"/><path d="M-10 -72 l4 8 l9 1 l-7 6 l2 9 l-8 -5 l-8 5 l2 -9 l-7 -6 l9 -1 z" fill="#ffe27a"/>'),
    (f'<path d="M-30 30 Q-84 24 -112 50 Q-92 46 -84 60 Q-62 36 -20 46 Z" fill="url(#c)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>',
     f'<path d="M-46 -4 C-50 -56 -16 -66 10 -62 C32 -60 48 -44 46 -30 Q22 -40 -4 -34 Q-24 -28 -28 10 Q-44 10 -46 -4 Z" fill="#7a4a24" stroke="{INK}" stroke-width="6"/>' + goggles("#ffd36a")),
    (f'<path d="M-40 -22 Q-74 -30 -84 -12 Q-66 -14 -62 0 Q-48 -14 -34 -10 Z" fill="url(#c)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>',
     f'<path d="M-46 -16 C-44 -56 -12 -64 12 -60 C36 -56 48 -42 47 -28 Q0 -44 -46 -16 Z" fill="url(#c)" stroke="{INK}" stroke-width="6"/><g fill="#fff"><circle cx="-20" cy="-40" r="5"/><circle cx="4" cy="-50" r="5"/><circle cx="26" cy="-44" r="5"/></g><path d="M-30 -30 L50 6" stroke="{INK}" stroke-width="5"/><ellipse cx="36" cy="-12" rx="15" ry="14" fill="{INK}"/>'),
]
COLORS = [("#ff6a50", "#c41e14"), ("#5fb0ff", "#1c56c8"), ("#ffe05a", "#d99a10"), ("#c98cff", "#6a2cc0"), ("#ffa348", "#c85a08"), ("#5ff0d8", "#0f9488")]

def limb(p, q, l1, l2, bend):  # Gelenk zwischen zwei Punkten
    dx, dy = q[0] - p[0], q[1] - p[1]
    d = max(1, min(l1 + l2 - .5, math.hypot(dx, dy)))
    a = math.atan2(dy, dx) + bend * math.acos(max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
    return p[0] + l1 * math.cos(a), p[1] + l1 * math.sin(a)
def tube(pts, w, col):
    d = "M" + " L".join("%.1f %.1f" % p for p in pts)
    return f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{w + 10}" stroke-linecap="round" stroke-linejoin="round"/><path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def shoe(x, y, turn): return f'<g transform="translate({x:.1f} {y:.1f}) rotate({turn:.0f})"><path d="M-13 -9 Q0 -15 10 -8 Q30 -6 30 7 L-14 7 Z" fill="url(#c)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/><path d="M-13 7 H30" stroke="#fff" stroke-width="4"/></g>'
def hand(x, y): return f'<circle cx="{x:.1f}" cy="{y:.1f}" r="10" fill="url(#skin)" stroke="{INK}" stroke-width="5"/>'
def torso(nr, lean): return (f'<g transform="rotate({lean})"><path d="M-24 -30 Q0 -42 24 -28 Q32 6 22 26 Q0 36 -22 26 Q-32 0 -24 -30 Z" fill="url(#c)" stroke="{INK}" stroke-width="6"/><path d="M-22 14 Q0 24 24 14 L22 27 Q0 36 -22 26 Z" fill="#5b3a1c"/>'
                             f'<circle cx="2" cy="-8" r="16" fill="#fff" stroke="{INK}" stroke-width="3"/><text x="2" y="0" font-family="Noto Sans" font-weight="900" font-size="24" text-anchor="middle" fill="{INK}">{nr}</text></g>')
def runner(g, k, mood="run"):
    c = grad("c", *COLORS[g])
    back, hat = HATS[g]
    if mood == "out":  # liegt auf dem Bauch, Beine in der Luft
        s = 5 * math.sin(k * math.pi / 2)
        b = tube([(104, 204), (74, 186 + s), (50, 160 + s)], 14, "#4b8a1e") + shoe(46, 152 + s, -120) + tube([(100, 210), (66, 208), (40, 186 - s)], 14, "#6fae2a") + shoe(36, 178 - s, -110)
        b += f'<g transform="translate(122 204) rotate(78)">{torso(g + 1, 0)}</g>' + tube([(136, 214), (164, 224), (190, 222)], 12, "#6fae2a") + hand(194, 222)
        return draw(128, 128, b + f'<g transform="translate(182 186) rotate(38) scale(.9)">{head("out", 14, back, hat)}</g>', defs=c)
    if mood == "cheer":
        s = math.sin(k * math.pi / 2)
        y = -10 * abs(s)
        b = tube([(112, 176 + y), (102, 204 + y * .5), (98, 226)], 14, "#4b8a1e") + shoe(96, 226, 0) + tube([(130, 176 + y), (138, 204 + y * .5), (142, 226)], 14, "#6fae2a") + shoe(142, 226, 0)
        b += tube([(102, 132 + y), (74, 118 + y), (62 - 8 * s, 82 + y)], 12, "#4b8a1e") + hand(62 - 8 * s, 78 + y) + f'<g transform="translate(120 {150 + y})">{torso(g + 1, 0)}</g>'
        b += f'<g transform="translate(124 {88 + y}) scale(.92)">{head("cheer", -10 * s, back, hat)}</g>' + tube([(142, 134 + y), (176, 124 + y), (192 + 8 * s, 86 + y)], 12, "#6fae2a") + hand(192 + 8 * s, 82 + y)
        return draw(128, 128, f'<g transform="translate(8 15) scale(.935)">{b}</g>', defs=c)
    p = 2 * math.pi * k / 8
    bob = -9 * abs(math.sin(p + .6))
    hip = (110, 178 + bob)
    def leg(q, col):
        fx, fy = hip[0] + 46 * math.cos(q), 226 - max(0, 40 * math.sin(q))
        fx -= 14 * max(0, math.sin(q))
        kn = limb(hip, (fx, fy - 6), 30, 32, -1)
        return tube([hip, kn, (fx, fy - 8)], 14, col) + shoe(fx, fy, 34 * max(0, math.sin(q)) * (1 if math.cos(q) < 0 else -.6))
    sh = (124, 136 + bob)
    def arm(q, col):
        hx, hy = sh[0] + 6 + 38 * math.cos(q), sh[1] + 24 - 14 * math.cos(q)
        return tube([sh, limb(sh, (hx, hy), 24, 24, 1), (hx, hy)], 12, col) + hand(hx, hy)
    pack = ""
    if g == 0: pack = f'<g transform="translate(84 {146 + bob}) rotate(8)"><rect x="-14" y="-30" width="24" height="52" rx="11" fill="url(#steel)" stroke="{INK}" stroke-width="6"/><path d="M-14 -20 Q-2 -50 10 -20 Z" fill="#e8330c" stroke="{INK}" stroke-width="5"/><path d="M-10 22 h16 l5 12 h-26 z" fill="#4a5462" stroke="{INK}" stroke-width="5"/></g>'
    b = arm(p, "#4b8a1e") + leg(p + math.pi, "#4b8a1e") + pack + leg(p, "#6fae2a")
    b += f'<g transform="translate(118 {152 + bob})">{torso(g + 1, 14)}</g><g transform="translate(142 {92 + bob}) rotate(4) scale(.92)">{head("run", 14 * math.sin(p * 2), back, hat)}</g>' + arm(p + math.pi, "#6fae2a")
    return draw(128, 128, b, defs=c)
def runners():
    sheet = Image.new("RGBA", (1024, 1024))
    jobs = [((k * 128, g * 128), g, k, "run") for g in range(6) for k in range(8)]
    # Reihe 7: Jubel, Reihe 8: gestürzt. Je Gobbo ein Bild, die letzten zwei Felder bleiben leer
    jobs += [((g * 128, 768), g, 1, "cheer") for g in range(6)] + [((g * 128, 896), g, 1, "out") for g in range(6)]
    with ThreadPoolExecutor(6) as ex:
        for (pos, *_), im in zip(jobs, ex.map(lambda j: runner(*j[1:]), jobs)): sheet.paste(im, pos)
    save(sheet, "gr_gobbos")

# ---------------------------------------------------------------- Bahn: zweimal nebeneinander dasselbe, damit sie endlos laufen kann
def noise(w, h, ow, oh, seed, octs=3):
    r, out, amp = np.random.default_rng(seed), np.zeros((h, w)), 1.
    for o in range(octs):
        a, b = ow << o, oh << o
        g = r.random((b, a)); g = np.pad(g, 3, mode="wrap")
        im = Image.fromarray(g.astype("float32"), "F").resize((round((a + 6) * w / a), round((b + 6) * h / b)), Image.BICUBIC)
        x, y = round(3 * w / a), round(3 * h / b)
        out += amp * np.asarray(im)[y:y + h, x:x + w]; amp *= .55
    return (out - out.min()) / (out.max() - out.min())
def track():
    w, h, lane = 512, 256, 256 / 6
    y, x = np.mgrid[0:h, 0:w].astype(float)
    n, m = noise(w, h, 24, 14, 3), noise(w, h, 90, 60, 4)
    base = np.array([150, 98, 52.]) * (0.72 + .38 * n + .22 * m)[..., None]
    f = (y % lane) / lane
    base *= (1 - .28 * np.abs(f * 2 - 1) ** 3)[..., None]
    base *= (.94 + .12 * (np.floor(y / lane) % 2))[..., None]
    rut = np.exp(-((f - .74) / .05) ** 2) * (.6 + .4 * n)
    base *= (1 - .22 * rut)[..., None]
    im = Image.fromarray(np.clip(base, 0, 255).astype("uint8")).convert("RGBA")
    r, s = random.Random(5), ""
    for _ in range(70):  # Steinchen
        px, py, z = r.uniform(12, 500), r.uniform(6, 250), r.uniform(1.5, 4)
        s += f'<ellipse cx="{px:.0f}" cy="{py + z:.0f}" rx="{z * 1.4:.1f}" ry="{z * .7:.1f}" fill="#000" opacity=".35"/><ellipse cx="{px:.0f}" cy="{py:.0f}" rx="{z * 1.3:.1f}" ry="{z:.1f}" fill="#c9ab84"/>'
    for k in range(1, 6):  # Kreidelinien
        for q in range(16): s += f'<rect x="{q * 32 + 3}" y="{k * lane - 1.4:.1f}" width="22" height="2.8" rx="1.4" fill="#fff" opacity=".7"/>'
    im = Image.alpha_composite(im, draw(w, h, s, w, h))
    out = Image.new("RGBA", (1024, 256)); out.paste(im, (0, 0)); out.paste(im, (512, 0)); save(out, "gr_bahn")
def crowd():
    w, h = 512, 128
    r, s = random.Random(11), f'<rect width="{w}" height="{h}" fill="#1c1430"/>'
    s += "".join(f'<rect y="{18 + 26 * k}" width="{w}" height="30" fill="{c}"/>' for k, c in enumerate(("#2b2046", "#35274f", "#402e58", "#4a3560")))
    for row in range(4):
        y, z = 28 + row * 25, .19 + row * .035
        n = 18 - row * 2
        for k in range(n):
            px, c = (k + .5) * w / n + r.uniform(-4, 4), r.choice(COLORS)
            dark = .55 - row * .13
            for ox in (0,) if 30 < px < w - 30 else (-w, 0, w):
                up = f'<path d="M-40 60 L-66 -24 M40 60 L66 -24" stroke="#6fae2a" stroke-width="16" stroke-linecap="round"/>' if r.random() < .45 else ""
                s += (f'<g transform="translate({px + ox:.0f} {y}) scale({z:.3f})">{up}<path d="M-46 110 Q-50 34 0 32 Q50 34 46 110 Z" fill="{c[r.randrange(2)]}"/>'
                      f'<path d="M-40 -8 Q-110 -44 -118 -20 Q-80 6 -40 14 Z M40 -8 Q110 -44 118 -20 Q80 6 40 14 Z" fill="#5a9422"/><circle r="46" fill="#7dbb32"/><ellipse cx="-16" cy="-8" rx="13" ry="15" fill="#ffe27a"/><ellipse cx="16" cy="-8" rx="13" ry="15" fill="#ffe27a"/>'
                      f'<circle cx="-14" cy="-6" r="6" fill="#14100c"/><circle cx="14" cy="-6" r="6" fill="#14100c"/><path d="M-20 18 Q0 40 20 18 Z" fill="#5c1220"/><rect x="-120" y="-60" width="240" height="190" fill="#1c1430" opacity="{dark:.2f}"/></g>')
    for k in range(16):  # Wimpelkette
        c = COLORS[k % 6][0]
        s += f'<path d="M{k * 32} {6 + 5 * math.sin((k % 4) / 4 * math.pi):.1f} L{k * 32 + 16} {24 + 5 * math.sin(((k + .5) % 4) / 4 * math.pi):.1f} L{k * 32 + 32} {6 + 5 * math.sin(((k + 1) % 4) / 4 * math.pi):.1f} Z" fill="{c}" stroke="{INK}" stroke-width="1.5"/>'
    s += f'<rect y="112" width="{w}" height="16" fill="url(#wood)"/><rect y="111" width="{w}" height="3" fill="#e2a860"/>' + "".join(f'<rect x="{k * 64}" y="112" width="3" height="16" fill="#3a200c"/>' for k in range(8))
    im = draw(w, h, s, w, h)
    out = Image.new("RGBA", (1024, 128)); out.paste(im, (0, 0)); out.paste(im, (512, 0)); save(out, "gr_tribuene")
def finish():
    s = "".join(f'<rect x="{18 + 14 * (k % 2)}" y="{k * 14 + 26}" width="14" height="14" fill="#fff"/><rect x="{32 - 14 * (k % 2)}" y="{k * 14 + 26}" width="14" height="14" fill="#15131a"/>' for k in range(17))
    s = f'<rect x="16" y="24" width="32" height="232" fill="{INK}"/>' + s
    save(draw(64, 256, s, 64, 256), "gr_ziel")

# ---------------------------------------------------------------- Kartenspiel: 8 Spalten zu 128, 7 Reihen zu 146. Karte 104 x 146 in der Mitte. Karte 53 ist die Rückseite
SUIT = {  # Pik, Herz, Kreuz, Karo, Mitte bei 0,0, etwa 40 hoch
    0: "M0 -22 C6 -10 21 -3 21 9 C21 20 8 22 3 13 C4 19 6 21 9 23 H-9 C-6 21 -4 19 -3 13 C-8 22 -21 20 -21 9 C-21 -3 -6 -10 0 -22 Z",
    1: "M0 22 C-6 11 -22 2 -22 -9 C-22 -22 -5 -23 0 -11 C5 -23 22 -22 22 -9 C22 2 6 11 0 22 Z",
    2: "M-3 11 C-8 19 -22 15 -21 4 C-20 -5 -11 -7 -7 -4 C-14 -12 -9 -23 0 -23 C9 -23 14 -12 7 -4 C11 -7 20 -5 21 4 C22 15 8 19 3 11 C4 18 6 21 9 23 H-9 C-6 21 -4 18 -3 11 Z",
    3: "M0 -23 L17 0 L0 23 L-17 0 Z"}
INKS = ["#1d2230", "#d3202c", "#1d2230", "#d3202c"]
RANK = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "B", "D", "K"]
PIPS = {2: [(0, -1), (0, 1)], 3: [(0, -1), (0, 0), (0, 1)], 4: [(-1, -1), (1, -1), (-1, 1), (1, 1)], 5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
        6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)], 7: [(-1, -1), (1, -1), (0, -.5), (-1, 0), (1, 0), (-1, 1), (1, 1)],
        8: [(-1, -1), (1, -1), (0, -.5), (-1, 0), (1, 0), (0, .5), (-1, 1), (1, 1)], 9: [(-1, -1), (1, -1), (-1, -.34), (1, -.34), (0, 0), (-1, .34), (1, .34), (-1, 1), (1, 1)],
        10: [(-1, -1), (1, -1), (0, -.67), (-1, -.34), (1, -.34), (-1, .34), (1, .34), (0, .67), (-1, 1), (1, 1)]}
def suit(s, x, y, k, turn=0, fill=None): return f'<path transform="translate({x} {y}) rotate({turn}) scale({k})" d="{SUIT[s]}" fill="{fill or INKS[s]}"/>'
CROWN = f'<path d="M-40 -34 L-48 -84 L-22 -62 L0 -96 L22 -62 L48 -84 L42 -34 Q0 -50 -40 -34 Z" fill="url(#gold)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/><circle cy="-58" r="7" fill="#e02a3a" stroke="{INK}" stroke-width="3"/><circle cx="-26" cy="-50" r="4" fill="#3ad0ff"/><circle cx="26" cy="-50" r="4" fill="#3ad0ff"/>'
FACE = {
    10: ("", f'<path d="M-46 -16 Q-90 -30 -80 -74 Q-40 -70 -10 -56 Q10 -100 56 -92 Q40 -70 46 -26 Q0 -46 -46 -16 Z" fill="url(#c)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/><circle cx="-82" cy="-72" r="9" fill="url(#gold)" stroke="{INK}" stroke-width="4"/><circle cx="58" cy="-92" r="9" fill="url(#gold)" stroke="{INK}" stroke-width="4"/>'),
    11: (f'<path d="M-40 -30 Q-76 0 -58 62 Q-30 74 -14 40 Z" fill="#b8431c" stroke="{INK}" stroke-width="6"/>', f'<path d="M-46 -8 C-48 -58 -10 -62 12 -58 C38 -54 50 -40 47 -26 Q14 -44 -10 -34 Q-32 -24 -46 -8 Z" fill="#d85a26" stroke="{INK}" stroke-width="6"/><path d="M-28 -48 L-18 -80 L0 -60 L14 -86 L26 -56 L42 -70 L42 -40 Q4 -56 -28 -48 Z" fill="url(#gold)" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/><path d="M-10 -20 l-12 -8 M-6 -26 l-9 -10" stroke="{INK}" stroke-width="5" stroke-linecap="round"/><circle cx="-32" cy="22" r="7" fill="#fff" stroke="{INK}" stroke-width="4"/>'),
    12: ("", f'<path d="M-30 22 Q-26 78 14 76 Q46 72 44 22 Q30 40 14 34 Q-8 42 -30 22 Z" fill="#f2efe6" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/><path d="M-6 40 V64 M12 42 V68 M28 38 V60" stroke="#b9b2a0" stroke-width="4" stroke-linecap="round"/>' + CROWN)}
def card(c):
    if c == 52:
        lat = "".join(f'<path d="M{-160 + k * 22} -20 l200 200 M{k * 22 + 100} -20 l-200 200" stroke="#ffce6a" stroke-width="1.6" opacity=".5"/>' for k in range(14))
        b = ('<rect x="13" y="1" width="102" height="144" rx="11" fill="#fdf8ec"/><clipPath id="k"><rect x="19" y="7" width="90" height="132" rx="7"/></clipPath><g clip-path="url(#k)"><rect width="128" height="146" fill="url(#bk)"/>' + lat +
             f'<circle cx="64" cy="73" r="30" fill="#4a0d14" stroke="url(#gold)" stroke-width="4"/><g transform="translate(60 78) scale(.42)">{head("run")}</g></g><rect x="19" y="7" width="90" height="132" rx="7" fill="none" stroke="url(#gold)" stroke-width="3"/><rect x="13" y="1" width="102" height="144" rx="11" fill="none" stroke="#3a2c20" stroke-width="1.6"/>')
        return draw(128, 146, b, 128, 146, grad("bk", "#b3202e", "#5e0c18"))
    v, s = c % 13, c // 13
    b = '<rect x="13" y="1" width="102" height="144" rx="11" fill="url(#pp)"/>'
    if v == 0: b += suit(s, 66, 78, 1.75) + (suit(s, 66, 78, 1.05, 0, "#ffffff22"))
    elif v < 10:
        for x, y in PIPS[v + 1]: b += suit(s, 70 + x * 19, 75 + y * 46, .46, 180 if y > 0 else 0)
    else:
        back, hat = FACE[v]
        b += (f'<rect x="33" y="17" width="72" height="112" rx="8" fill="{"#ffe9c2" if s in (1, 3) else "#d9e4f4"}" stroke="{INKS[s]}" stroke-width="1.6"/><clipPath id="k"><rect x="34" y="18" width="70" height="110" rx="7"/></clipPath><g clip-path="url(#k)">'
              f'<path d="M36 130 Q40 96 68 96 Q98 96 102 130 Z" fill="url(#c)" stroke="{INK}" stroke-width="3"/>{suit(s, 69, 116, .5, 0, "#ffe27a")}<g transform="translate(66 70) scale(.56)">{head("cheer" if v == 10 else "run", 0, back, hat)}</g></g>')
    z = 27 if v != 9 else 23
    edge = '<rect x="15" y="4" width="21" height="50" rx="7" fill="#fffdf6" opacity=".88"/>' + f'<text x="{25 if v != 9 else 28}" y="29" font-family="Noto Serif" font-weight="900" font-size="{z}" text-anchor="middle" fill="{INKS[s]}">{RANK[v]}</text>' + suit(s, 25, 43, .42)
    b += edge
    if v >= 10 or v == 0: b += f'<g transform="rotate(180 64 73)">{edge}</g>'
    b += '<rect x="13" y="1" width="102" height="144" rx="11" fill="none" stroke="#5a4a38" stroke-width="1.6"/><path d="M20 5 H108" stroke="#fff" stroke-width="2" opacity=".8"/>'
    return draw(128, 146, b, 128, 146, grad("pp", "#ffffff", "#f1e8d4") + (grad("c", "#ff7a5a", "#b81c1c") if s in (1, 3) else grad("c", "#6d8ae0", "#24346e")))
def cards():
    sheet = Image.new("RGBA", (1024, 1024))
    with ThreadPoolExecutor(6) as ex:
        for c, im in enumerate(ex.map(card, range(53))): sheet.paste(im, (c % 8 * 128, c // 8 * 146))
    save(sheet, "gr_karten")
def shoe_box():
    b = (f'<ellipse cx="128" cy="222" rx="108" ry="18" fill="#000" opacity=".4"/><path d="M34 96 L178 56 L230 110 L230 200 L86 226 L34 170 Z" fill="url(#wood)" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>'
         f'<path d="M34 96 L178 56 L230 110 L86 146 Z" fill="#d89a56" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/><path d="M86 146 V226" stroke="{INK}" stroke-width="6"/>'
         + "".join(f'<path d="M{60 + k * 9} {101 - k * 2.4} L{168 + k * 4} {70 + k * 5}" stroke="#fdf8ec" stroke-width="5"/>' for k in range(5)) +
         f'<path d="M104 164 L212 138 L212 184 L104 208 Z" fill="#4a0d14" stroke="url(#gold)" stroke-width="7" stroke-linejoin="round"/>{suit(0, 158, 173, .75, -13, "#ffd36a")}'
         f'<path d="M40 112 L40 164 M80 152 L80 212" stroke="#ffcf8a" stroke-width="4" opacity=".5"/><circle cx="60" cy="128" r="6" fill="url(#gold)"/><circle cx="60" cy="182" r="6" fill="url(#gold)"/>')
    save(draw(128, 128, b), "gr_schlitten")

def icons():
    im = runner(0, 0)
    bed = Image.new("RGBA", (128, 128)); bed.alpha_composite(draw(128, 128, "".join(f'<path d="M4 {y} H{x}" stroke="#ffe9b0" stroke-width="7" stroke-linecap="round" opacity=".8"/>' for x, y in ((40, 120), (28, 156), (46, 190)))))
    bed.alpha_composite(im); save(bed, "gr_rennen")
    two = Image.new("RGBA", (128, 128))
    for c, turn, x in ((13, 13, -4), (11, -13, 30)):
        k = card(c).resize((102, 116), Image.LANCZOS).rotate(turn, Image.BICUBIC, expand=True)
        two.alpha_composite(k.crop(k.getbbox()).resize((92, 118), Image.LANCZOS), (x if x > 0 else 0, 5))
    save(two, "gr_blatt")

if __name__ == "__main__":
    for f in (runners, track, crowd, finish, cards, shoe_box, icons): f()
