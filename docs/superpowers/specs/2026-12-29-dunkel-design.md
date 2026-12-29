# Style „Dunkel" (Entwurf, freigegeben am 29.12.2026)

**Wunsch:** ein schlichtes dunkles Design wie auf einem modernen iPhone, mit Transparenz und Glas. Ruhig, gut lesbar, ohne Drachen und Goldrahmen.

**Ziele**
- Zwölfter Style `nd`, Name „Dunkel", auswählbar in Einstellungen und Willkommensfenster. Die elf vorhandenen bleiben unverändert.
- Glas: durchsichtige Flächen mit heller Lichtkante oben und sanftem Glanz über einem weichen dunklen Farbverlauf. Fenster über anderem Inhalt (Menüs, Blätter, Hinweise) sind fast deckend, damit Text lesbar bleibt.
- Schmaler Handyrand mit runden Ecken. Flache Symbole. Blaue Hauptknöpfe, Grün für Annehmen, Rot für Ablehnen, Glas für Nebensachen.
- Schlichte Schrift wie auf dem iPhone (Adwaita Sans/Inter, gekürzt, freie Lizenz), auch für Überschriften, ohne Schatten.
- Keine Funken, kein Feuer, leise kurze Töne. Würfeltisch dunkel, eigene Würfel hell.

**Nicht:** Aufbau, Bedienung, Spielbretter und Figuren ändern. Kein echtes Weichzeichnen des Hintergrunds (kann ein Addon nicht), der weiche Verlauf ersetzt es. Der Standard-Style bleibt Onyxia.

**Wege**
1. Eigene Bilder nach dem Muster der gemalten Styles (`nd_*.tga`), gezeichnet von `tools/dunkel.py`. **Gewählt:** nur so werden Ecken rund und Flächen zu Glas.
2. Spielfenster dunkel einfärben. Schneller, sieht aber nach altem WoW-Fenster aus.

**Umsetzung:** Merkmal `flat = true` am Style. `UI_Kit.lua` (Flächen, Schrift, Farben, Symbole), `UI_Art.lua` (Knöpfe), `UI_Case.lua` (Rand, Effekte), dazu Hintergrund, Würfeltisch, Willkommensseite. Umschalten zurück muss alles wieder so machen wie vorher (Test). Geprüft wird mit gerenderten Bildern aller Seiten aus dem Testgerüst.
