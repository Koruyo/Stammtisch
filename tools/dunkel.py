#!/usr/bin/env python3
"""Zeichnet alle Bilder der Styles "Dunkel" (nd_*) und "Hell" (hl_*). Aufruf: python3 tools/dunkel.py  (braucht PIL, numpy, rsvg-convert)"""
import io, subprocess, sys, os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
SS = 4  # feiner rechnen, dann verkleinern

def grid(w, h):
    y, x = np.mgrid[0:h * SS, 0:w * SS]
    return (x + 0.5) / SS, (y + 0.5) / SS

def rounded(x, y, x0, y0, x1, y1, rx, ry=None):
    """Abstand zum Rand einer runden Fläche in Pixeln, innen negativ (rx, ry: Eckradien)"""
    ry = ry or rx
    k = rx / ry  # Ellipsen: senkrecht so strecken, dass die Ecke rund wird
    yy, a, b = y * k, y0 * k, y1 * k
    dx = np.maximum(np.maximum(x0 + rx - x, x - (x1 - rx)), 0)
    dy = np.maximum(np.maximum(a + rx - yy, yy - (b - rx)), 0)
    edge = np.maximum(np.maximum(x0 - x, x - x1), np.maximum(a - yy, yy - b))
    return np.where((dx > 0) & (dy > 0), np.hypot(dx, dy) - rx, edge)

class Bild:
    """vorab mit Deckkraft malgenommene Farben, damit beim Verkleinern keine dunklen Säume entstehen"""
    def __init__(s, w, h, under=(255, 255, 255)):
        s.w, s.h, s.under = w, h, under
        s.x, s.y = grid(w, h)
        s.c = np.zeros((h * SS, w * SS, 3)); s.a = np.zeros((h * SS, w * SS))
    def over(s, rgb, alpha):
        rgb = np.asarray(rgb, float) / 255
        alpha = np.clip(alpha, 0, 1)
        s.c = rgb * alpha[..., None] + s.c * (1 - alpha[..., None])
        s.a = alpha + s.a * (1 - alpha)
    def image(s):
        def small(v): return v.reshape(s.h, SS, s.w, SS, -1).mean((1, 3))
        c, a = small(s.c), small(s.a)
        rgb = np.where(a > 0.002, c / np.maximum(a, 0.002), np.asarray(s.under) / 255.0)
        return Image.fromarray((np.clip(np.concatenate([rgb, a], 2), 0, 1) * 255 + 0.5).astype("uint8"), "RGBA")

def save(im, name):
    im.save(os.path.join(OUT, name + ".tga"), compression="tga_rle")

def lerp(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t

def glass(b, d, top, bottom, px, rim=1.0, sheen=0.0):
    """Lichtkante: oben hell, an den Seiten schwächer, unten kaum. d: Abstand zum Rand, px: Breite der Kante"""
    t = np.clip((b.y - top) / (bottom - top), 0, 1)
    inside = d <= 0
    line = np.clip(1 + d / px, 0, 1) * inside
    b.over((255, 255, 255), line * rim * (0.55 * (1 - t) ** 2.2 + 0.13))
    if sheen: b.over((255, 255, 255), inside * sheen * np.clip(1 - (b.y - top) / ((bottom - top) * 0.5), 0, 1) ** 1.3)

# ---- Karten: neun Teile, Ecke 25 Pixel. Mitte ist gleichmäßig, der Glanz sitzt im oberen Streifen
def panel(name, fill, rim, sheen):
    b = Bild(256, 128)
    d = rounded(b.x, b.y, 1, 1, 255, 127, 24)
    b.over((255, 255, 255), (d <= 0) * (fill + sheen * np.clip(1 - (b.y - 1) / 24, 0, 1) ** 1.5))
    glass(b, d, 1, 127, 2.6, rim)
    save(b.image(), name)
panel("nd_panel2", 0.105, 0.85, 0.075)
panel("nd_panel", 0.065, 0.5, 0.03)
panel("nd_panelh", 0.30, 1.0, 0.10)  # ausgewählt, wird im Addon blau gefärbt

# Unterlage für Menüs und Fenster: gleiche Form, deckend, wird im Addon dunkel gefärbt
b = Bild(128, 128)
b.over((255, 255, 255), rounded(b.x, b.y, 1, 1, 127, 127, 24.5) <= 0)
save(b.image(), "nd_back")

# ---- Knöpfe: r Hauptknopf blau, x rot, g grün, d Glas. Kappe 66,5 Pixel breit entspricht 0,62 der Höhe
KIND = {"r": ((52, 150, 255), (0, 98, 226), 0.94), "x": ((255, 98, 88), (214, 42, 40), 0.94),
        "g": ((66, 214, 104), (26, 158, 66), 0.94), "d": ((255, 255, 255), (222, 226, 240), 0.17)}
for k, (hi, lo, alpha) in KIND.items():
    for name, w, h, rx, ry in (("btn", 512, 128, 0.13 * 512 / 0.62 / 2 - 1, 62), ("sq", 128, 128, 40, 40)):
        b = Bild(w, h, lo)
        d = rounded(b.x, b.y, 1, 2, w - 1, h - 2, rx, ry)
        b.over(lerp(hi, lo, b.y / h), (d <= 0) * alpha)
        glass(b, d, 2, h - 2, 3.2, 1.0 if k != "d" else 0.95, 0.20 if k != "d" else 0.12)
        save(b.image(), "nd_%s_%s" % (name, k))

# ---- Linien, leere Bilder für alles, was es hier nicht gibt
def strich(name, w, h, y, a):
    b = Bild(w, h)
    fade = np.clip(np.minimum(b.x, w - b.x) / (w * 0.12), 0, 1)
    b.over((255, 255, 255), (np.abs(b.y - y) < 1.0) * a * fade)
    save(b.image(), name)
strich("nd_line", 512, 64, 22, 0.20)
strich("nd_div", 512, 128, 40, 0.20)
for n in ("drache", "krone"): save(Image.new("RGBA", (32, 32), (0, 0, 0, 0)), "nd_" + n)

# ---- Rahmen um Symbole: feine Kante, das Symbol selbst wird mit nd_maske rund geschnitten
b = Bild(128, 128)
glass(b, rounded(b.x, b.y, 10.5, 10.5, 117.5, 117.5, 28), 10, 118, 2.6, 0.8)
save(b.image(), "nd_iconframe")
b = Bild(128, 128)
b.over((255, 255, 255), rounded(b.x, b.y, 2, 2, 126, 126, 33) <= 0)
save(b.image(), "nd_maske")

# Ring um die runden Profilbilder, bekommt die Klassenfarbe
b = Bild(128, 128)
r = np.hypot(b.x - 64, b.y - 64)
b.over((255, 255, 255), (r <= 62.5) & (r >= 56.5))
save(b.image(), "nd_ring")

# ---- Handyrand: Bildschirm 288 x 600, ringsum 10 Punkte. Titankante, schwarzer Rand, Insel oben
M, SW, SH = 10, 288, 600
b = Bild(512, 1024, (0, 0, 0))
u, v = b.x / 512 * (SW + 2 * M), b.y / 1024 * (SH + 2 * M)
out = rounded(u, v, 0, 0, SW + 2 * M, SH + 2 * M, 34)
inn = rounded(u, v, M + 0.8, M + 0.8, SW + M - 0.8, SH + M - 0.8, 26)  # deckt den Bildschirmrand, sonst sieht man dort die Welt
b.over(lerp((150, 152, 160), (74, 75, 82), np.abs(np.sin(v / (SH + 2 * M) * 6.0 + u * 0.004))), out <= 0)
b.over((40, 40, 45), out <= -1.6)
b.over((4, 4, 6), out <= -2.6)
hole = inn <= 0
b.c[hole] = 0; b.a[hole] = 0
mx = M + SW / 2
b.over((0, 0, 0), rounded(u, v, mx - 36, M + 6, mx + 36, M + 23, 8.5) <= 0)
b.over((22, 26, 44), np.hypot(u - mx - 26, v - M - 14.5) <= 3.4)
save(b.image(), "nd_frame")

# ---- Hintergrund: weicher Verlauf aus großen Lichtflecken, leicht gekörnt gegen Streifen
def verlauf(w, h, spots, base=(6, 7, 13)):
    y, x = np.mgrid[0:h, 0:w]
    x, y = x / w, y / h * (h / w) / 2
    im = np.zeros((h, w, 3)) + base
    for cx, cy, r, c in spots:
        g = np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / (r * r)))
        im += g[..., None] * np.asarray(c, float)
    im += np.random.default_rng(1).normal(0, 1.1, (h, w, 1))
    return Image.fromarray(np.clip(im, 0, 255).astype("uint8"), "RGB")
SPOTS = [(0.08, 0.04, 0.46, (13, 30, 82)), (1.00, 0.36, 0.40, (46, 15, 66)), (0.02, 0.74, 0.42, (0, 36, 52)), (0.90, 1.00, 0.40, (20, 20, 70))]
bg = verlauf(512, 1024, SPOTS)
bg.save(os.path.join(OUT, "bg2_nd.jpg"), quality=93, subsampling=0)

# ---- Flache Symbole: farbige Glaskachel mit weißem Zeichen (64er Raster)
S = 'fill="none" stroke="#fff" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"'
S5 = S.replace('"4"', '"5"')
F = 'fill="#fff"'
def dots(*p, r=3.4, c="#fff"): return "".join('<circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (x, y, r, c) for x, y in p)
def text(t, y=43, s=30): return '<text x="32" y="%g" font-family="Adwaita Sans" font-weight="700" font-size="%g" text-anchor="middle" fill="#fff">%s</text>' % (y, s, t)
BLUE, GREEN, ORANGE, YELLOW, GRAY, PURPLE, TEAL, RED, PINK, INDIGO, DARK = ("2f95ff", "0060df"), ("4ade72", "1f9e46"), ("ffa63d", "e06c00"), ("ffd23f", "d99a00"), ("a0a2ab", "5d5f68"), ("c07bff", "7a35d6"), ("4fd3e6", "138aa3"), ("ff7a70", "d92b2b"), ("ff7db4", "d92f74"), ("8583ff", "4640cf"), ("70737f", "2c2e38")
ICON = {
    "chat": (GREEN, f'<path {F} d="M32 14c-11.6 0-20 7.2-20 16.4 0 5.300 2.900 9.900 7.300 12.900-.3 2.700-1.500 5-3.300 6.900 3.900-.3 7.400-1.700 10.100-3.900 1.900.4 3.900.6 5.900.6 11.600 0 20-7.300 20-16.500S43.600 14 32 14z"/>'),
    "hub": (BLUE, f'<path {F} d="M21 22h22c7 0 10.500 6 11.500 14 .8 6.500-1 11-5.200 11-3.600 0-5.300-3.300-7.300-6H22c-2 2.700-3.700 6-7.300 6-4.200 0-6-4.500-5.200-11C10.500 28 14 22 21 22z"/><path fill="none" stroke="#0a63d8" stroke-width="3.4" stroke-linecap="round" d="M22 27v8M18 31h8"/>' + dots((40, 34), (45, 29), r=2.5, c="#0a63d8")),
    "rank": (YELLOW, f'<path {F} d="M21 13h22v11c0 7.500-4.500 13-11 13s-11-5.500-11-13z"/><path {S} d="M21 18h-7c0 7 3 11 8 12M43 18h7c0 7-3 11-8 12M32 37v9M23 49h18"/>'),
    "home": (BLUE, f'<path {S} d="M13 31l19-16 19 16"/><path {F} d="M18 32l14-11.500L46 32v17H36V38h-8v11H18z"/>'),
    "apps": (INDIGO, "".join('<rect x="%d" y="%d" width="14" height="14" rx="4.500" fill="#fff"/>' % p for p in ((16, 16), (34, 16), (16, 34), (34, 34)))),
    "gear": (GRAY, f'<g transform="translate(32 32)">' + "".join('<rect x="-4.200" y="-20" width="8.400" height="11" rx="2.500" fill="#fff" transform="rotate(%d)"/>' % (i * 45) for i in range(8)) + f'<circle r="10.500" fill="none" stroke="#fff" stroke-width="7"/></g>'),
    "group": (GREEN, dots((20, 25), (44, 25), r=5.5) + f'<circle cx="32" cy="21" r="7.500" {F}/><path {F} d="M18 47c0-9 5.500-15 14-15s14 6 14 15z"/><path {F} d="M9 44c0-7 3-11 8.500-11.500C15 36 14 40 14 44zM55 44c0-7-3-11-8.500-11.500C49 36 50 40 50 44z"/>'),
    "week": (ORANGE, f'<path {S} d="M28 20h20M28 32h20M28 44h20"/><path {S} d="M14 20l2.500 2.500 4.500-5M14 32l2.500 2.500 4.500-5"/><circle cx="17" cy="44" r="3" {F}/>'),
    "gold": (YELLOW, f'<circle cx="32" cy="32" r="17" {F}/><circle cx="32" cy="32" r="11.500" fill="none" stroke="#c98a00" stroke-width="3"/>'),
    "deckel": (ORANGE, f'<circle cx="32" cy="32" r="20" {F}/><path fill="none" stroke="#c25e00" stroke-width="3.6" stroke-linecap="round" d="M23 24v16M29 24v16M35 24v16M41 24v16M19 36l26-9"/>'),
    "guild": (INDIGO, f'<path {F} d="M18 13h28v32l-14-8-14 8z"/>'),
    "flag": (RED, f'<path {S} d="M19 13v39"/><path {F} d="M21 15h26l-6 9 6 9H21z"/>'),
    "friends": (PINK, f'<path {F} d="M32 50C18 41 12 34 12 25.500 12 19 16.800 15 22 15c4.200 0 7.800 2.200 10 6 2.200-3.800 5.800-6 10-6 5.200 0 10 4 10 10.500C52 34 46 41 32 50z"/>'),
    "flower": (PINK, "".join('<ellipse cx="32" cy="20.500" rx="6.500" ry="8.500" fill="#fff" transform="rotate(%d 32 32)"/>' % (i * 72) for i in range(5)) + dots((32, 32), r=5, c="#d92f74")),
    "call": (GREEN, f'<path {F} d="M20 13l7 2.500 2 9.500-5 4c2.500 5 6 8.500 11 11l4-5 9.500 2L51 44c-1 5-4 7.500-8 7C26 49 15 38 13 21c-.5-4 2-7 7-8z"/>'),
    "bell": (RED, f'<path {F} d="M32 12c8 0 13 6 13 14 0 9 3 12 5 15H14c2-3 5-6 5-15 0-8 5-14 13-14z"/><path {F} d="M26 45h12c0 4-2.500 6.500-6 6.500S26 49 26 45z"/>'),
    "bot": (TEAL, f'<rect x="15" y="22" width="34" height="26" rx="8" {F}/><path {S} d="M32 22v-6"/>' + dots((32, 14), r=3.5) + dots((25, 34), (39, 34), r=3.6, c="#138aa3") + '<path fill="none" stroke="#138aa3" stroke-width="3" stroke-linecap="round" d="M27 42h10"/>'),
    "dragon": (PURPLE, f'<path {F} d="M32 11l5.500 13L51 25l-10.500 9L44 48l-12-7.500L20 48l3.500-14L13 25l13.500-1z"/>'),
    "ttt": (BLUE, f'<path {S} d="M26 14v36M38 14v36M14 26h36M14 38h36"/>'),
    "ssp": (ORANGE, f'<circle cx="21" cy="45" r="6" {S}/><circle cx="43" cy="45" r="6" {S}/><path {S} d="M24.500 40L42 13M39.500 40L22 13"/>'),
    "vier": (INDIGO, dots(*[(x, y) for x in (17, 27, 37, 47) for y in (22, 32, 42)], r=3.9, c="rgba(255,255,255,.42)") + dots((17, 42), (27, 42), (37, 42), (47, 42), r=4.6)),
    "dame": (RED, f'<ellipse cx="32" cy="40" rx="17" ry="8.500" {F}/><ellipse cx="32" cy="31" rx="17" ry="8.500" fill="#fff" stroke="#d92b2b" stroke-width="2.500"/><ellipse cx="32" cy="22" rx="17" ry="8.500" fill="#fff" stroke="#d92b2b" stroke-width="2.500"/>'),
    "murmel": (TEAL, f'<circle cx="25" cy="37" r="13" {F}/><circle cx="45" cy="22" r="8" {F}/><path fill="none" stroke="#138aa3" stroke-width="3" stroke-linecap="round" d="M17.500 35c.8-4 3.500-6.500 7-7"/>'),
    "schub": (PURPLE, '<rect x="13" y="13" width="18" height="18" rx="4.500" fill="#fff"/><rect x="33" y="13" width="18" height="18" rx="4.500" fill="#fff" fill-opacity=".45"/><rect x="13" y="33" width="18" height="18" rx="4.500" fill="#fff" fill-opacity=".45"/>' + f'<path {S} d="M36 42h13M44 36.500l5.500 5.500-5.500 5.500"/>'),
    "schach": (GRAY, f'<path {F} d="M29 9h6v4h4v5h-4v4h-6v-4h-4v-5h4z"/><path {F} d="M20 24c4-2 8-1 12 2 4-3 8-4 12-2 4 2.500 3.500 8 0 12l-3 5H23l-3-5c-3.500-4-4-9.500 0-12zM20 44h24v7H20z"/>'),
    "raub": (RED, f'<path {S5} d="M20 13c-1 14-3 25-8 36M34 12c0 15-1 27-5 39M48 13c1 14 0 26-3 36"/>'),
    "schiff": (BLUE, f'<path {F} d="M11 38h42l-5 11H17z"/><path {F} d="M30 12v22H15zM34 18v16h13z"/>'),
    "kniffel": (GREEN, f'<rect x="14" y="14" width="36" height="36" rx="9" {F}/>' + dots((24, 24), (40, 24), (32, 32), (24, 40), (40, 40), r=3.8, c="#1f9e46")),
    "zufall": (PURPLE, f'<path {S} d="M12 22h8c10 0 13 20 23 20h7M12 42h8c4 0 7-3 9.500-7M35 28c2-3.500 4.500-6 8-6h7M46 16.500l5.500 5.500-5.500 5.500M46 36.500l5.500 5.500-5.500 5.500"/>'),
    "flug": (ORANGE, f'<path {F} d="M53 11L9 29l14 6.500zM53 11L27.500 38.500V52l7.500-9 9.500 5z"/>'),
    "hoch": (PINK, f'<rect x="11" y="24" width="27" height="27" rx="7" {F}/>' + dots((18.5, 31.5), (30.5, 31.5), (24.5, 37.5), (18.5, 43.500), (30.5, 43.500), r=2.9, c="#d92f74") + f'<path {S5} d="M46 43V17M38 24l8-8 8 8"/>'),
    "tod": (DARK, f'<path {F} d="M32 11c-11.500 0-19 7.500-19 18 0 6 2.500 10 7 13v7c0 1.700 1.300 3 3 3h18c1.700 0 3-1.300 3-3v-7c4.500-3 7-7 7-13 0-10.500-7.500-18-19-18z"/>' + dots((24.500, 30), (39.500, 30), r=4.8, c="#2c2e38") + '<path fill="#2c2e38" d="M32 36l3.200 6h-6.400z"/><path fill="none" stroke="#2c2e38" stroke-width="2.600" stroke-linecap="round" d="M28 47v5M36 47v5"/>'),
    "muenze": (TEAL, f'<circle cx="23.500" cy="25" r="13.500" fill="#fff" fill-opacity=".5"/><circle cx="37" cy="37" r="16.500" fill="#fff" stroke="#1c93ab" stroke-width="2.500"/>' + '<path fill="none" stroke="#138aa3" stroke-width="4" stroke-linecap="round" stroke-linejoin="round" d="M33.500 32.500l4.500-4v17"/>'),
    "tank": (BLUE, f'<path {F} d="M32 11l18 6v14c0 11-7 18-18 22-11-4-18-11-18-22V17z"/>'),
    "heal": (GREEN, f'<path {F} d="M26 13h12v13h13v12H38v13H26V38H13V26h13z"/>'),
    "dps": (RED, f'<path {F} d="M51 11l-2 11-21 21-7-7 21-21z"/><path {S5} d="M17 33l14 14M23 41L13 51"/>'),
}
def svg(body, size, box=64):
    s = f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {box} {box}">{body}</svg>'
    return Image.open(io.BytesIO(subprocess.run(["rsvg-convert", "-f", "png"], input=s.encode(), stdout=subprocess.PIPE, check=True).stdout)).convert("RGBA")
def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
def tile(name, w=128):
    (hi, lo), body = ICON[name]
    b = Bild(w, w, rgb(lo))
    d = rounded(b.x, b.y, 1, 1, w - 1, w - 1, w * 0.26)
    b.over(lerp(rgb(hi), rgb(lo), b.y / w), (d <= 0) * 0.96)
    glass(b, d, 1, w - 1, 2.8, 0.95, 0.20)
    im = b.image()
    im.alpha_composite(svg(body, w))
    return im
for n in ICON: save(tile(n), "nd_i_" + n)
save(tile("hub"), "nd_kopf")

# ---- Karte in der Willkommensseite
card = verlauf(512, 256, [(0.05, 0.05, 0.42, (24, 60, 170)), (0.95, 0.35, 0.42, (104, 32, 142))]).convert("RGBA")
b = Bild(512, 256, (12, 14, 28))
d = rounded(b.x, b.y, 4, 4, 508, 252, 30)
b.over((255, 255, 255), (d <= 0) * 1.0)
mask = b.image().split()[3]
b = Bild(512, 256)
glass(b, d, 4, 252, 3.0, 0.9, 0.05)
card.alpha_composite(b.image())
for i, n in enumerate(("chat", "hub", "rank", "gear")): card.alpha_composite(tile(n, 64), (36 + i % 2 * 76, 56 + i // 2 * 76))
card.putalpha(mask)
save(card, "w_nd")
print(len([f for f in os.listdir(OUT) if f.startswith("nd_")]), "Bilder")

# ---- Style „Hell": gleiche Formen, helles Glas mit feiner grauer Kante. Symbole, Masken und Unterlage kommen von „Dunkel"
def kante(b, d, px, dark):
    """graue Außenlinie, damit helles Glas auf hellem Grund zu sehen ist"""
    b.over((70, 84, 120), np.clip(1 + d / px, 0, 1) * (d <= 0) * dark)
def hell_panel(name, fill, dark):
    b = Bild(256, 128)
    d = rounded(b.x, b.y, 1, 1, 255, 127, 24)
    b.over((255, 255, 255), (d <= 0) * fill)
    kante(b, d, 2.2, dark)
    b.over((255, 255, 255), np.clip(1 - np.abs(d + 3.2) / 1.4, 0, 1) * 0.7 * np.clip(1 - b.y / 90, 0, 1))
    save(b.image(), name)
hell_panel("hl_panel2", 0.66, 0.20)
hell_panel("hl_panel", 0.46, 0.15)
hell_panel("hl_panelh", 0.36, 0.30)  # ausgewählt, wird im Addon blau gefärbt
KIND["d"] = ((255, 255, 255), (238, 241, 248), 0.80)
for k, (hi, lo, alpha) in KIND.items():
    for name, w, h, rx, ry in (("btn", 512, 128, 0.13 * 512 / 0.62 / 2 - 1, 62), ("sq", 128, 128, 40, 40)):
        b = Bild(w, h, lo)
        d = rounded(b.x, b.y, 1, 2, w - 1, h - 2, rx, ry)
        b.over(lerp(hi, lo, b.y / h), (d <= 0) * alpha)
        if k == "d": kante(b, d, 2.6, 0.24)
        else: glass(b, d, 2, h - 2, 3.2, 0.8, 0.18)
        save(b.image(), "hl_%s_%s" % (name, k))
def grau(name, w, h, y):
    b = Bild(w, h)
    b.over((60, 72, 104), (np.abs(b.y - y) < 1.0) * 0.20 * np.clip(np.minimum(b.x, w - b.x) / (w * 0.12), 0, 1))
    save(b.image(), name)
grau("hl_line", 512, 64, 22)
grau("hl_div", 512, 128, 40)
for n in ("drache", "krone"): save(Image.new("RGBA", (32, 32), (0, 0, 0, 0)), "hl_" + n)
b = Bild(128, 128)
kante(b, rounded(b.x, b.y, 10.5, 10.5, 117.5, 117.5, 28), 2.2, 0.16)
save(b.image(), "hl_iconframe")
save(tile("hub"), "hl_kopf")
# Handyrand in Silber mit weißem Rahmen
b = Bild(512, 1024, (255, 255, 255))
b.over(lerp((226, 228, 233), (168, 171, 180), np.abs(np.sin(v / (SH + 2 * M) * 6.0 + u * 0.004))), out <= 0)
b.over((150, 154, 166), out <= -1.6)
b.over((250, 250, 252), out <= -2.4)
b.over((196, 200, 210), inn <= 0.9)
b.c[hole] = 0; b.a[hole] = 0
b.over((10, 10, 14), rounded(u, v, mx - 36, M + 6, mx + 36, M + 23, 8.5) <= 0)
b.over((38, 44, 70), np.hypot(u - mx - 26, v - M - 14.5) <= 3.4)
save(b.image(), "hl_frame")
def zart(w, h, spots): return verlauf(w, h, [(x, y, r, tuple(k - 255 for k in c)) for x, y, r, c in spots], (238, 241, 248))
zart(512, 1024, [(0.08, 0.04, 0.46, (206, 226, 255)), (1.00, 0.36, 0.40, (240, 222, 252)), (0.02, 0.74, 0.42, (214, 242, 246)), (0.90, 1.00, 0.40, (218, 220, 252))]).save(os.path.join(OUT, "bg2_hl.jpg"), quality=93, subsampling=0)
card = zart(512, 256, [(0.05, 0.05, 0.42, (188, 214, 255)), (0.95, 0.35, 0.42, (236, 206, 250))]).convert("RGBA")
b = Bild(512, 256)
kante(b, rounded(b.x, b.y, 4, 4, 508, 252, 30), 2.4, 0.35)
card.alpha_composite(b.image())
for i, n in enumerate(("chat", "hub", "rank", "gear")): card.alpha_composite(tile(n, 64), (36 + i % 2 * 76, 56 + i // 2 * 76))
card.putalpha(mask)
save(card, "w_hl")

# ---- Helle Würfel: Marmor des vorhandenen Bildes aufgehellt und beruhigt
v = np.asarray(Image.open(os.path.join(OUT, "dice_b.tga")).convert("RGBA"), float) / 255
v = np.concatenate([np.clip(0.30 + 0.86 * v[..., :3] ** 0.72, 0, 1), v[..., 3:]], 2)
save(Image.fromarray((v * 255 + 0.5).astype("uint8"), "RGBA"), "nd_dice_b")

# ---- Schrift: Adwaita Sans (aus Inter, SIL OFL 1.1) auf zwei feste Stärken und die nötigen Zeichen gekürzt
def schrift(wght, name, style):
    from fontTools.ttLib import TTFont
    from fontTools.varLib.instancer import instantiateVariableFont
    from fontTools import subset
    f = TTFont("/usr/share/fonts/Adwaita/AdwaitaSans-Regular.ttf")
    axes = {a.axisTag: a.defaultValue for a in f["fvar"].axes}
    axes["wght"] = wght
    f = instantiateVariableFont(f, axes)
    o = subset.Options(); o.layout_features = ["kern", "mark", "mkmk", "ccmp"]; o.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14]; o.notdef_outline = True
    s = subset.Subsetter(o)
    s.populate(unicodes=list(range(0x20, 0x180)) + [0x2013, 0x2014, 0x2018, 0x2019, 0x201A, 0x201C, 0x201D, 0x201E, 0x2022, 0x2026, 0x20AC, 0x2190, 0x2192, 0x2212, 0x00D7])
    s.subset(f)
    for i, v in ((1, "Stammtisch Schlicht"), (2, "Regular"), (3, "Stammtisch " + style), (4, "Stammtisch " + style), (6, "Stammtisch-" + style)): f["name"].setName(v, i, 3, 1, 0x409)
    f.save(os.path.join(OUT, "..", "Fonts", name))
schrift(560, "Schlicht.ttf", "Schlicht")
schrift(680, "SchlichtFett.ttf", "SchlichtFett")
