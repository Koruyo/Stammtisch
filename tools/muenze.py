#!/usr/bin/env python3
# Die zwei Seiten der Münze für den Münzwurf: Kopf (Krone) und Zahl (1). Aufruf im Addon-Ordner, braucht rsvg-convert.
import io, math, os, subprocess
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
N = 256
DEFS = '''<defs>
<linearGradient id="r" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffeaa0"/><stop offset=".45" stop-color="#d9992b"/><stop offset="1" stop-color="#7c4a0c"/></linearGradient>
<radialGradient id="f" cx=".38" cy=".3" r=".85"><stop offset="0" stop-color="#ffe28a"/><stop offset=".55" stop-color="#e2a634"/><stop offset="1" stop-color="#a86a16"/></radialGradient>
<linearGradient id="i" x1="1" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#ffe9a8"/><stop offset="1" stop-color="#8a5510"/></linearGradient></defs>'''
beads = "".join('<circle cx="%.1f" cy="%.1f" r="3" fill="#ffe7a0" fill-opacity=".85"/>' % (128 + 97 * math.cos(a), 128 + 97 * math.sin(a)) for a in (i * math.tau / 40 for i in range(40)))
BASE = '<circle cx="128" cy="128" r="122" fill="url(#r)"/><circle cx="128" cy="128" r="108" fill="url(#i)"/><circle cx="128" cy="128" r="104" fill="url(#f)"/>' + beads
def raised(shape):  # geprägt: dunkel nach unten rechts, hell nach oben links
    return f'<g fill="#6e3f08" transform="translate(3 4)">{shape}</g><g fill="#fff0b8" transform="translate(-2 -2)">{shape}</g><g fill="#c98a22">{shape}</g>'
KRONE = '<path d="M70 160l-10-68 34 26 34-46 34 46 34-26-10 68z"/><rect x="70" y="168" width="116" height="15" rx="5"/><circle cx="60" cy="86" r="8"/><circle cx="128" cy="64" r="9"/><circle cx="196" cy="86" r="8"/>'
ZAHL = '<path d="M104 86l32-24h16v112h20v18H98v-18h22V94l-16 10z"/>'
for name, shape in (("muenze_k", KRONE), ("muenze_z", ZAHL)):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{N}" height="{N}" viewBox="0 0 256 256">{DEFS}{BASE}{raised(shape)}</svg>'
    png = subprocess.run(["rsvg-convert", "-f", "png"], input=svg.encode(), stdout=subprocess.PIPE, check=True).stdout
    Image.open(io.BytesIO(png)).convert("RGBA").save(os.path.join(OUT, name + ".tga"), compression="tga_rle")
