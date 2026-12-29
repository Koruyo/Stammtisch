# Große Runden – Bauplan
Entwurf: docs/superpowers/specs/2026-12-30-grosse-runden-design.md. Je Aufgabe Test rot, grün, Commit.
Feste Vorgaben wie in 2026-12-29-runde.md. Worauf die Prüfung achten soll: zwanzig Leute und die Drosselung, Weggehen im falschen Moment,
Grenze der Bank, Geld zwischen Leuten, die es nicht betrifft, alte Version als Mitspieler, lange Namen (255 Zeichen je Nachricht).

- [ ] **1 Round2.lua, Regeln** über `K.MORE[spiel] = { begin, entry, gone, idle }`. `K.New(game, mode, n, id, opt)` mit `opt.bank`, `opt.cap` (in Einsätzen).
- [ ] **2 Gruppenkanal** in Net.lua: `ns.TellGroup(to, cmd, ...)`, Stücke, nur von bekannten Leuten. `ns.Supports(name, 2)`.
- [ ] **3 Round.lua für 20**: Einladen, Liste, Start über den Gruppenkanal, Rauswerfen mehrerer, Ergebnis als Text (`e.win` Zahl oder Stände).
- [ ] **4 Gold beim Roulette**: `cap`, Buchen je Mitspieler mit der Bank, Grenzen beim Mitmachen.
- [ ] **5 Oberfläche** UI_Round.lua (Auswahl, Warteraum, Ergebnis) und UI_Round2.lua (drei Tische), Bilder aus tools/runden.py.
- [ ] **6 Üben, Lies-mich, Prüfung, ZIP.**
