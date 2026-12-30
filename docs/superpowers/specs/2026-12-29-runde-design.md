# Runden für 2 bis 5 Leute (noch in 1.1.0)

Wunsch des Besitzers: „mach auch spiele für mehr als 2 personen, können auch glückspiele sein oder erweiterung von vorhandenen".
Freigegeben am 29.12.2026 („Noch in 1.1.0. Alles wie vorgeschlagen, aber die ZIP kommt erst danach").

## Ziel
Die eigene Gruppe spielt zusammen, um Gold oder ohne: Hoher Wurf, Todeswurf, Einundzwanzig (neu). Ohne Gold: Kniffel bis zu viert.

## Nicht dabei
Brettspiele und Münzwurf zu mehrt, Mitspieler ohne Stammtisch 1.1, Schlachtzüge über 5 Leute, Bestenliste für Runden.

## Regeln
- **Hoher Wurf:** alle werfen zugleich, ein oder zwei Würfel. Höchster gewinnt, bei Gleichstand werfen nur die Besten nochmal.
- **Todeswurf:** reihum, ab 100 oder 1000. Wer die 1 wirft, ist raus, dann wieder von oben. Der Letzte gewinnt.
- **Einundzwanzig:** reihum, ein oder zwei Würfel je Wurf, so oft man will, dann „Halten". Über 21 ist raus. Am nächsten an 21
  gewinnt, bei Gleichstand (oder wenn alle drüber sind) spielen diese nochmal.
- **Kniffel:** wie zu zweit, jeder mit eigenem Zettel, kurz oder ganz.
- **Gold:** Jeder riskiert nur seinen Einsatz. Jeder Verlierer schuldet dem Sieger genau den Einsatz, auch wer gegangen ist.

## Ansätze
1. **Eigene Runden neben den Partien zu zweit (gewählt).** Die 14 geprüften Spiele bleiben unberührt.
2. Match.lua auf viele Spieler umbauen: ein Weg für alles, aber jedes Spiel müsste neu geprüft werden.

## Aufbau
- **Der Chat des Servers ist das Protokoll.** Alle in einer Gruppe sehen dieselben Würfe in derselben Reihenfolge. Aus dieser Liste
  rechnet jeder den Stand selbst aus (Round.lua). Nachrichten braucht es nur zum Einladen und für die Züge bei Kniffel.
- Auch Zeichen, die kein Wurf sind, stehen im Protokoll: Los, wer anfängt = 1 bis Anzahl der Spieler (würfelt der Gastgeber beim Start),
  „Halten" = 1 bis 1, „Ich gehe" = 1 bis 2000, „Platz n rauswerfen" = 1 bis 2000+n.
- Start: Der Gastgeber schickt die Sitzordnung, alle prüfen sie (Gruppe, Kontakte, Gold) und bestätigen mit einer Zeile im Chat (1 bis zu
  einer Zahl über 3000, die nur für diesen Start gilt). Erst wenn alle Zeilen da sind, zählt der nächste Wurf des Gastgebers als Los. So
  sehen alle denselben Anfang, und vorher gelost zählt für niemanden.
- Rauswerfen kann jeder Mitspieler, wenn der Platz, der dran ist, 90 Sekunden nichts getan hat (Kniffel: 180).
- Neu geladen oder Gruppe verlassen: Der Platz bleibt leer und wird rausgeworfen. Das Ergebnis melden die anderen am Ende, dann bucht auch
  er. Nur dem angeblichen Sieger allein wird dabei erst nach einer Minute geglaubt.
- Alle Mitspieler müssen in derselben Gruppe und gegenseitig Kontakte (Gilde oder Freunde) sein.
- Würfel und Zahlen werden wie bisher mit der Maus geworfen, nichts würfelt von selbst außer dem Los.
- Üben: Runde gegen drei gespielte Gegner, nur auf dem eigenen Rechner. Im Testmodus auch um gespieltes Gold.

## Oberfläche
Breite Karte „Runde" oben in der Spieleliste, eigene Seite mit vier Ansichten: Auswahl, Warteraum, Tisch, Ergebnis. Oben am Tisch
sitzen alle mit Bild, Name und Stand, wer dran ist, leuchtet. Alle 13 Styles.
