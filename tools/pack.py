#!/usr/bin/env python3
# Packt dist/Stammtisch-<Version>.zip für die Gilde: Stammtisch/ und Stammtisch_Bilder/. Aufruf: python3 -I tools/pack.py
# Eigene Hintergrundbilder aus Stammtisch_Bilder kommen nicht mit, Tests, Werkzeuge und Entwürfe auch nicht.
import os, re, sys, zipfile
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def bilder():  # liegt neben dem Addon, aus einem Arbeitsordner heraus weiter oben
    d = HERE
    while os.path.dirname(d) != d:
        d = os.path.dirname(d)
        if os.path.isfile(os.path.join(d, "Stammtisch_Bilder", "Stammtisch_Bilder.toc")): return os.path.join(d, "Stammtisch_Bilder")
    sys.exit("Ordner Stammtisch_Bilder nicht gefunden")
toc = open(os.path.join(HERE, "Stammtisch.toc"), encoding="utf-8").read()
version = re.search(r"^## Version: (\S+)", toc, re.M).group(1)
code = [z.strip().replace("\\", "/") for z in toc.splitlines() if z.strip() and not z.startswith("#")]
files = {"Stammtisch/" + f: os.path.join(HERE, f) for f in ["Stammtisch.toc", "Bindings.xml", "LIESMICH.txt", *code]}
for d, ends in (("Fonts", (".ttf", ".txt")), ("Sounds", (".ogg",)), ("Textures", (".tga", ".blp", ".jpg"))):
    for f in sorted(os.listdir(os.path.join(HERE, d))):
        if f.lower().endswith(ends): files[f"Stammtisch/{d}/{f}"] = os.path.join(HERE, d, f)
own = bilder()
for f in ("Stammtisch_Bilder.toc", "LIESMICH.txt", "Zuschneiden.html"): files["Stammtisch_Bilder/" + f] = os.path.join(own, f)
gone = [k for k, p in files.items() if not os.path.isfile(p)]
if gone: sys.exit("Es fehlt: " + ", ".join(gone))
os.makedirs(os.path.join(HERE, "dist"), exist_ok=True)
out = os.path.join(HERE, "dist", f"Stammtisch-{version}.zip")
with zipfile.ZipFile(out + ".neu", "w", zipfile.ZIP_DEFLATED) as z:
    for k, p in files.items(): z.write(p, k)
os.replace(out + ".neu", out)
print(f"{out}: {len(files)} Dateien, {os.path.getsize(out) / 1e6:.1f} MB")
