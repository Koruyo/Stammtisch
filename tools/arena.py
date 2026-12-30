# Zeichnet die Bilder der Lava-Arena: Pfeil, Bodenring, Schild. Aufruf: python3 tools/arena.py
import io, os, subprocess
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")
def draw(name, w, h, body, defs=""):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs>{defs}</defs>{body}</svg>'
    png = subprocess.run(["rsvg-convert", "-w", str(w), "-h", str(h)], input=svg.encode(), capture_output=True, check=True).stdout
    Image.open(io.BytesIO(png)).convert("RGBA").save(os.path.join(OUT, name + ".tga"), compression="tga_rle")
# weiß, die Farbe kommt im Spiel dazu, der dunkle Rand bleibt
draw("gr_pfeil", 128, 128, '<path d="M8 48 H66 V20 L122 64 L66 108 V80 H8 Z" fill="url(#a)" stroke="#0b0f18" stroke-width="7" stroke-linejoin="round"/><path d="M15 53 H72 V36 L104 60 H15 Z" fill="#fff" opacity=".55"/>',
     '<linearGradient id="a" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#b9bcc6"/></linearGradient>')
draw("gr_bodenring", 128, 64, '<ellipse cx="64" cy="32" rx="56" ry="25" fill="#fff" fill-opacity=".28"/><ellipse cx="64" cy="32" rx="56" ry="25" fill="none" stroke="#000" stroke-opacity=".6" stroke-width="10"/><ellipse cx="64" cy="32" rx="56" ry="25" fill="none" stroke="#fff" stroke-width="6"/>')
draw("gr_schild", 64, 64, '<path d="M32 4 L56 12 V32 Q54 50 32 60 Q10 50 8 32 V12 Z" fill="url(#s)" stroke="#0b0f18" stroke-width="4" stroke-linejoin="round"/><path d="M32 10 V54 Q15 46 14 32 V16 Z" fill="#fff" opacity=".35"/>',
     '<linearGradient id="s" x2="0" y2="1"><stop offset="0" stop-color="#ffe9a8"/><stop offset="1" stop-color="#c98a22"/></linearGradient>')
