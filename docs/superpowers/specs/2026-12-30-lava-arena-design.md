# Lava-Arena (1.4.0)

Wunsch des Besitzers am 30.12.2026: „die spiele brauchen alle zuwenig bis garkeinen skill taktiken oder sonst was". Aus vier Vorschlägen
gewählt: „Lava-Arena: Lavaboden wird zur Schubs-Arena ohne Würfel. Du siehst erst den Entwurf". Stand: Entwurf, noch nicht freigegeben.

## Ziel
Ein Gruppenspiel für 2 bis 20 Leute, zum Spaß oder um Gold, bei dem Entscheidungen den Ausgang bestimmen. Eine Runde dauert zwei bis drei
Minuten. Man versteht es in einem Satz: Schubs die anderen in die Lava, bevor sie dich schubsen.
Kein Ziel: ein Reaktionsspiel (Schummeln wäre zu leicht), Karten, Leben, Ausrüstung. Es darf nie wieder ein Wurf über das Ausscheiden bestimmen.

## Regeln
1. **Feld.** Quadratische Platten auf Lava: 5 x 5 bis fünf Leute, 6 x 6 bis zehn, 7 x 7 bis zwanzig. Alle starten mit gleichem Abstand am Rand.
   Auf einer Platte steht immer nur einer. Nur die Startplätze lost der Server aus.
2. **Planen.** Alle planen gleichzeitig und geheim zwei Schritte, 15 Sekunden lang. Jeder Schritt ist eins davon:
   - **Laufen**: eine Platte weiter, in eine von vier Richtungen.
   - **Schubsen**: Wer auf der Platte daneben steht, fliegt eine Platte weiter. Stehen dahinter noch welche, rutscht die ganze Reihe.
   - **Festhalten**: Man wird nicht geschubst, der Schubser prallt selbst eine Platte zurück. Nie zweimal hintereinander, auch nicht über zwei Züge.
   - **Stehen**: nichts tun. Das gilt auch für jeden, der nicht rechtzeitig fertig ist.
3. **Auflösen.** Sind alle fertig oder ist die Zeit um, läuft bei allen erst Schritt 1, dann Schritt 2. In jedem Schritt gilt: zuerst alle Schubser
   zugleich, dann alle Läufer. Wer geschubst wird, läuft in diesem Schritt nicht mehr. Wollen zwei auf dieselbe Platte, bleiben beide stehen.
   Schubser aus zwei Richtungen zählen zusammen, genau gegeneinander heben sie sich auf. Jeder rutscht höchstens eine Platte je Schritt.
   Würden zwei Geschubste auf derselben Platte landen, bleiben beide stehen.
4. **Risse.** Vor jedem Zug glühen die Platten, die danach versinken, zuerst außen, dann nach innen (3, 4 oder 5 Platten je nach Feld). Alle sehen sie vorher.
5. **Ende.** Wer auf keiner Platte steht, ist raus. Der Letzte gewinnt. Fallen die Letzten zugleich, gewinnt von ihnen, wer mehr Leute
   rausgeschubst hat. Ist auch das gleich, teilen sie.
6. **Gold** wie beim Gobbo-Rennen: Jeder Verlierer schuldet einen Einsatz, gleich gute Sieger teilen. Wer geht oder zweimal hintereinander nichts plant und
   dann rausgeworfen wird, hat verloren. Einsatz-Standard bleibt 10 Silber.

## Geprüft am Rechner
Regeln mit Computerspielern durchgespielt (vorausdenkende, planlose, Eckensteher). Kein Beweis für Menschen, aber für die Regeln:
- Einer, der zwei Schritte vorausdenkt, gewinnt gegen vier planlose 83 % der Runden (Glück wären 20 %), gegen neun 65 % (10 %), gegen neunzehn 47 % (5 %).
- Wer nur in der Mitte steht und sich festhält, gewinnt gegen vier vorausdenkende 3 % (20 %). Gegen neun planlose hilft es (42 %).
- 4 bis 10 Züge je Runde. Mehr als die Hälfte der Ausgeschiedenen wurde geschubst, wenn gute Spieler dabei sind.
- Schubsen um zwei Platten statt einer brachte mehr Zufall und belohnte Eckensteher. Darum eine.
- Ohne die Regel „mehr rausgeschubst" teilten sich acht gleich gute fast jede zweite Runde, mit ihr 7 %.

## Ansätze
- **Beide Schritte gleichzeitig planen (gewählt).** Man muss die anderen durchschauen, keiner wartet, auch mit zwanzig Leuten schnell.
- Reihum ziehen: wie Schach, aber mit zehn Leuten wartet man minutenlang.
- In Echtzeit steuern: Der Addon-Chat erlaubt auf Dauer etwa eine Nachricht pro Sekunde, und um Gold wäre Schummeln zu leicht.

## Geheim und fair
Nach zwei Prüfungen am 30.12.2026 umgebaut: Alles, was in einem Zug zählt, steht als Würfelzeile im Server-Chat, den alle gleich und in derselben Reihenfolge sehen.
Addon-Nachrichten braucht ein Zug nicht. Es kann also keine verloren gehen, und keiner kann eine zurückhalten oder nur an einen Teil der Gruppe schicken.
- Mit „Fertig" setzt das Addon zwei Zahlen in den Chat. Beide folgen aus Plan, geheimem Schlüssel und Stand (SHA-256), die zweite auch aus dem Wurf der ersten.
  Während der Planzeit lässt sich im Addon so kein zweiter Plan finden, der zu beiden passt.
- Sind alle fertig oder ist die Zeit um, deckt jeder mit drei Zeilen Schlüssel und Plan auf. Mit der letzten Zeile geht es los.
- Deckt einer nicht oder falsch auf, steht er still, beim zweiten Mal in Folge kann er rausgeworfen werden.
- Überspringen braucht zwei verschiedene Stimmen, sobald außer dem Stummen noch zwei dabei sind. Meldet sich kein Zweiter, reicht nach langem Warten einer, der es dreimal sagt.
  Wer gerade geladen hat, erkennt an den nächsten Zeilen des Abstimmenden, dass dessen Stimme gegolten hat, und zieht nach.
- Nach einem Ladebildschirm rechnet das Addon die eigene Planzeit ab dem frühesten möglichen Beginn, damit die anderen nicht schon weiter sind.
- Weicht der Stand eines Mitspielers von dem der anderen ab, hört er auf und gilt als gegangen. Das Ergebnis kommt von den anderen.
Bei Verlust einer Nachricht wird sie wiederholt. Grenze: Abgesprochene Spieler können sich weiterhin gegenseitig helfen.

## Bedienung und Bild
Skizze: ![Lava-Arena](2026-12-30-lava-arena.png)

- Die eigene Figur mit der Maus nehmen und auf eine Nachbarplatte ziehen: laufen. Auf einen Nachbarn ziehen: schubsen. Figur anklicken: festhalten.
  Unten stehen dieselben drei Aktionen als Knöpfe. Geplante Schritte liegen als leuchtende Pfeile 1 und 2 auf dem Feld, antippen löscht sie.
- „Fertig" sperrt den Plan. Es wird nie etwas von selbst gewählt. Ein Ring zeigt die Zeit, Haken zeigen, wer fertig ist.
- Führt ein Schritt selbst in die Lava, ist der Pfeil rot.
- Figuren sind die Gobbos mit Namen, Klassenfarbe am Boden, die eigene leuchtet. Schubsen mit Aufprall, Staub und Rutschen, bei einer Reihe wie Domino.
  Wer fällt, rudert mit den Armen, dann Lavaspritzer, Funken und Wackeln. Bei großen Feldern werden die Figuren kleiner. „Funken und Feuer" schaltet Effekte aus.
- Wer raus ist, sieht weiter zu.
- Dunkel, Hell und Original wie bisher, das Handy drumherum bleibt.

## Gesichter der Charaktere
Wunsch des Besitzers am 30.12.2026: „kann man die wow charakter bilder als avatar in den spielen verwenden?", „und den ring darum in der klassenfarbe oder so".
- In allen Spielen zeigen die runden Köpfe das Porträt des WoW-Charakters (`SetPortraitTexture`), darum ein kräftiger Ring in der Klassenfarbe.
- Das geht für einen selbst und für Leute in der eigenen Gruppe. Ist kein Porträt da (nicht in der Gruppe, offline, zu weit weg), bleibt es wie heute:
  gewähltes Profilbild oder Anfangsbuchstabe, mit demselben Ring. Kommt jemand in Sichtweite, wechselt das Bild von selbst zum Porträt.
- Auf dem Feld der Arena bleiben die Gobbos, weil sie laufen, schubsen und fallen können. Ihr Bodenring hat die Klassenfarbe.
- Im Spiel zu prüfen: ob WoW Forever das Porträt eines weit entfernten Mitspielers behält oder ein Platzhalterbild liefert.

## Allein ausprobieren
„Üben" mit einer wählbaren Zahl Gobbos, leicht (planlos) oder schwer (denkt zwei Schritte voraus). Um Gold allein im Testmodus wie bisher.

## Was sich sonst ändert
Die Arena ersetzt den Lavaboden in der Auswahl. Alle Mitspieler brauchen Version 1.4. Bombe, Roulette, Rennen und Blackjack bleiben, wie sie sind.

## Dem Bauen überlassen
Aufteilung der Dateien, Form der Nachrichten, genaue Zeiten der Bewegungen, Reihenfolge der Risse innerhalb eines Rings.
