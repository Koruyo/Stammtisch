#!/usr/bin/env python3
"""Zeichnet die Liste aus tests/bild.lua. Aufruf: python3 tools/bild.py liste.txt bild.png [x0 y0 x1 y1] [Faktor]
Bilder aus dem Spiel selbst fehlen hier und erscheinen als graue Fläche."""
import sys, os, re
from functools import lru_cache
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageChops
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
src, dst = sys.argv[1:3]
box = [float(v) for v in sys.argv[3:7]] or [-190, -340, 190, 340]
K = float(sys.argv[7]) if len(sys.argv) > 7 else 2
W, H = int((box[2] - box[0]) * K), int((box[3] - box[1]) * K)
def px(r): return [(r[0] - box[0]) * K, (box[3] - r[3]) * K, (r[2] - box[0]) * K, (box[3] - r[1]) * K]
def nums(s): return [float(v) for v in s.split(",")] if s else None
@lru_cache(None)
def load(path):
    if "Stammtisch" in path:
        p = os.path.join(ROOT, path.split("Stammtisch\\")[-1].replace("\\", "/"))
        for e in ("", ".tga", ".jpg"):
            if os.path.isfile(p + e): return Image.open(p + e).convert("RGBA")
        print("fehlt:", path)
        return None
    if "WHITE8X8" in path: return Image.new("RGBA", (8, 8), "white")
    return None
@lru_cache(None)
def font(path, size): return ImageFont.truetype(os.path.join(ROOT, "Fonts", path.split("\\")[-1]), max(1, size * K))
canvas = Image.new("RGBA", (W, H), (52, 60, 50, 255))
def put(im, x, y, clip, add):
    global canvas
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0)); layer.paste(im, (int(round(x)), int(round(y))))
    if clip:
        c = px(clip); m = Image.new("L", (W, H), 0); ImageDraw.Draw(m).rectangle([c[0], c[1], c[2] - 1, c[3] - 1], fill=255)
        layer.putalpha(ImageChops.multiply(layer.split()[3], m))
    if add:
        a = np.asarray(layer, float); b = np.asarray(canvas, float).copy()
        b[..., :3] = np.clip(b[..., :3] + a[..., :3] * a[..., 3:] / 255, 0, 255); canvas = Image.fromarray(b.astype("uint8"), "RGBA")
    else: canvas = Image.alpha_composite(canvas, layer)
for line in open(src, encoding="utf-8"):
    kind, r, a, clip, tex, fill, vc, uv, blend, rot, fnt, fs, tc, just, wrap, mask, mrect, shadow, text = line.rstrip("\n").split("\t")
    r, a, clip = px(nums(r)), float(a), nums(clip)
    if a <= 0.003 or r[2] < 0 or r[0] > W or r[3] < 0 or r[1] > H: continue
    w, h = max(1, int(round(r[2]) - round(r[0]))), max(1, int(round(r[3]) - round(r[1])))
    if kind == "font":
        f = font(fnt, float(fs)); text = text.replace("\\n", "\n")
        text = re.sub(r"\|c[0-9a-fA-F]{8}|\|r|\|T.*?\|t", "", text)
        if wrap == "1":
            lines = []
            for part in text.split("\n"):
                cur = ""
                for word in part.split(" "):
                    t = (cur + " " + word).strip()
                    if f.getlength(t) > w + 2 and cur: lines.append(cur); cur = word
                    else: cur = t
                lines.append(cur)
            text = "\n".join(lines)
        al = {"LEFT": "left", "RIGHT": "right"}.get(just, "center")
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
        bb = d.multiline_textbbox((0, 0), text, font=f, align=al, spacing=2)
        n = text.count("\n") + 1
        asc, desc = f.getmetrics()
        tw = bb[2] - bb[0]
        x = r[0] if al == "left" else r[2] - tw if al == "right" else (r[0] + r[2] - tw) / 2
        y = (r[1] + r[3]) / 2 - n * (asc + desc) / 2
        c = nums(tc)
        if float(shadow) > 0: d.multiline_text((x + K, y + K), text, font=f, fill=(0, 0, 0, int(255 * a * float(shadow))), align=al, spacing=2)
        d.multiline_text((x, y), text, font=f, fill=tuple(int(255 * max(0, min(1, v))) for v in c[:3]) + (int(255 * a * c[3]),), align=al, spacing=2)
        put(im, 0, 0, clip, False); continue
    col = nums(vc)
    if fill:
        q = nums(fill); im = Image.new("RGBA", (w, h), tuple(int(255 * max(0, min(1, q[i] * col[i]))) for i in range(3)) + (int(255 * a * q[3]),))
    else:
        t = load(tex)
        if t is None: im = Image.new("RGBA", (w, h), (120, 110, 100, int(200 * a)))
        else:
            u = nums(uv)
            if len(u) == 8: u = [u[0], u[4], u[1], u[3]]
            x0, x1, y0, y1 = u[0] * t.width, u[1] * t.width, u[2] * t.height, u[3] * t.height
            fx, fy = x0 > x1, y0 > y1
            im = t.resize((w, h), Image.BILINEAR if w > abs(x1 - x0) else Image.LANCZOS, box=(max(0, min(x0, x1)), max(0, min(y0, y1)), min(t.width, max(x0, x1, min(x0, x1) + 0.5)), min(t.height, max(y0, y1, min(y0, y1) + 0.5))))
            if fx: im = im.transpose(Image.FLIP_LEFT_RIGHT)
            if fy: im = im.transpose(Image.FLIP_TOP_BOTTOM)
            m = np.asarray(im, float) * [max(0, min(1, col[0])), max(0, min(1, col[1])), max(0, min(1, col[2])), min(1, a)]
            im = Image.fromarray(m.astype("uint8"), "RGBA")
    if mask and mrect:
        q = px(nums(mrect)); mm = load(mask)
        if mm:
            big = Image.new("L", (w, h), 0); mw, mh = max(1, int(q[2] - q[0])), max(1, int(q[3] - q[1]))
            big.paste(mm.split()[3].resize((mw, mh)), (int(q[0] - r[0]), int(q[1] - r[1]))); im.putalpha(ImageChops.multiply(im.split()[3], big))
    if float(rot): im = im.rotate(float(rot) * 57.2958, expand=True); r[0] -= (im.width - w) / 2; r[1] -= (im.height - h) / 2
    put(im, r[0], r[1], clip, blend == "ADD")
canvas.convert("RGB").save(dst)
