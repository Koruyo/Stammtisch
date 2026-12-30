# Entwurf: Drachenspur, Gobbo-Rallye, Lügenbecher (Stammtisch 1.5)

Grundlage: `2026-12-30-drei-taktikspiele-vorschlag.md`, vom Besitzer am 30.12.2026 freigegeben („Alle drei", nacheinander, zusammen als 1.5).
Mit (E) markiert: eigene Entscheidung, im Vorschlag so nicht genannt.

## Gemeinsam
- Runde mit der Gruppe, zum Spaß oder um Gold, Üben gegen Gobbos (Anzahl und Stärke wählbar), alle Styles, Porträts mit Klassenring.
- Alles, was zählt, steht als Würfelzeile im Chat des Servers. Kein Zug braucht eine Addon-Nachricht.
- Geheime Züge wie in der Lava-Arena: zwei Siegelzeilen, dann drei Aufdeckzeilen. Dieser Teil zieht aus `Arena.lua` in eine eigene Datei
  `Geheim.lua` um, die alle vier Spiele nutzen. Die Zeichen der Arena bleiben gleich, 1.4 und 1.5 können zusammen Arena spielen.
- Die neuen Spiele brauchen bei allen 1.5.
- Nichts geschieht ohne die Hand des Spielers. Aufdecken macht das Addon allein.
- Um Gold zahlt jeder Verlierer seinen Einsatz an den Sieger, mehrere Sieger teilen.

## Drachenspur (2 bis 20)
- Feld: 11 (zu zweit), 13 (bis 4), 15 (bis 8), 17 (bis 12), 19 (bis 20) Felder je Seite. Start auf einem Ring zwei Felder vom Rand, Blick nach innen, Plätze gelost.
- Zug: drei Schritte, je geradeaus, links oder rechts. Zeit 12 s. Wer nichts plant, fliegt geradeaus.
- Jedes besuchte Feld brennt. Rand, Feuer oder zwei auf demselben Feld: raus. Das Feuer der Gefallenen bleibt.
- Sprung, einmal je Runde: Ein Schritt geht zwei Felder weit, das Feld dazwischen ist egal und fängt kein Feuer. Über den Rand geht es nicht.
- (E) Ab dem vierten Zug brennt nach jedem Zug der äußerste Ring ab, einen Zug vorher glüht er. So ist nach höchstens 14 Zügen Schluss.
- Letzter gewinnt. Fallen die Letzten zugleich, gewinnt (E), in wessen Spur mehr andere geflogen sind, sonst teilen sie.
- Plan als Zahl: Sprung (0 bis 3) mal 27 plus drei Ziffern zur Basis 3.
- Bedienen: vom Drachen aus mit der Maus ziehen, der Weg folgt der Maus, zurück löscht. Oder Knöpfe Links, Geradeaus, Rechts, Sprung. „Fertig" schickt ab.

## Gobbo-Rallye (2 bis 20)
- (E) Ziel ist Feld 24, das sind etwa acht bis zehn Züge.
- Karten: Tempo 1 bis 6, Rempler, Ölfass, Turbo, jede einmal, danach neuer Satz. Zeit 12 s. Wer nichts legt, bleibt stehen und behält die Karten.
- Gleiches Tempo stößt zusammen und fährt nur ein Feld: unter acht Leuten ab zwei, (E) bis dreizehn ab drei, darüber ab vier Gleichen. Tempo 1 ist damit immer sicher.
- Reihenfolge: aufdecken, Zusammenstöße, Rempler, dann fahren alle zugleich.
- Rempler: Alle auf dem nächsten besetzten Feld vor dir rutschen zwei zurück (E: höchstens zwei je Zug, egal wie viele rempeln). (E) Du selbst fährst eins.
- Ölfass: liegt auf deinem Feld, (E) du fährst eins. Wer später darüber fährt, bleibt dort stehen, das Öl ist weg.
- Turbo: Du stehst diesen Zug, deine nächste Tempokarte zählt doppelt. Stößt sie zusammen, ist der Turbo weg.
- Wer das Ziel erreicht, gewinnt; kommen mehrere zugleich an, der Weiteste, bei gleicher Weite teilen sie.
- Bedienen: Karte antippen oder auf die Bahn ziehen, „Fertig" legt sie. Antippen eines Fahrers zeigt, welche Karten er noch hat.

## Lügenbecher (2 bis 8)
- Zwei Arten: fünf Würfel (Vorgabe), (E) drei Würfel, wenn es schneller gehen soll.
- Runde: Alle nehmen den Becher mit der Maus, schütteln und stellen ihn ab. Das ist der Wurf (20 s). Dann sieht jeder nur die eigenen Würfel.
- Reihum: höher ansagen (mehr Würfel, oder gleich viele einer höheren Zahl) oder „Lügner!". 30 s Zeit. Keine Joker.
- Bei „Lügner!" heben alle die Becher. Sind es weniger als angesagt, verliert der Ansager einen Würfel, sonst der Rufer. Der Verlierer fängt die nächste Runde an.
- Letzter mit Würfeln gewinnt.
- Würfel: aus der eigenen verschlossenen Zahl und den Zahlen, die der Server beim Verschließen aller würfelt.
- (E) Wer nicht schüttelt, nicht ansagt oder nicht aufdeckt, verliert selbst einen Würfel. In den letzten beiden Fällen gilt die Runde für die anderen nicht. So bringt Wegbleiben nie einen Vorteil.
- (E) Geht einer mitten in der Runde, wird neu geschüttelt.

## Prüfen
Regeln, Funk (Verlust, Laden, Gehen, Betrug) und Tisch je Spiel mit Tests, Bilder in Dunkel, Hell, Original, Zufallsrunden mit dem Schiedsrichter, am Ende ein unabhängiger Prüfer.
