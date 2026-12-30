# Stammtisch 1.1: Würfel schütteln, Spielen um Gold, Deckel, Glücksspiele

Stand: 29.12.2026. Vom Besitzer freigegeben, mit Testmodus. Gebaut ist noch nichts.

Markierung: **(Wunsch)** hat der Besitzer des Addons so gesagt oder bestätigt. **(Vorschlag)** habe ich
festgelegt, er hat es noch nicht ausdrücklich bestätigt.

## 1. Worum es geht

Das Addon ist ein Gilden-Messenger mit elf Spielen für zwei Spieler. Es soll mehr Spannung bekommen:

- Würfel soll man mit der Maus in die Hand nehmen, schütteln und werfen können. **(Wunsch)**
- Die vorhandenen Spiele soll man um Gold spielen können. **(Wunsch)**
- Dazu kommen Glücksspiele um Gold. **(Wunsch)**
- Das Addon merkt sich, wer wem wie viel Gold schuldet, zählt beim Handeln mit und zeigt unter dem
  Handelsfenster, wie viel Gold fällig ist. **(Wunsch)**

Warum: Es soll sich wie ein echter Stammtisch anfühlen, an dem um etwas gespielt wird. Gedacht ist es
für die Gilde und befreundete Spieler, nicht als Casino für Fremde. **(Vorschlag, so verstanden)**

## 2. Ziele, Nicht-Ziele, was nicht passieren darf

Ziele

- Würfeln fühlt sich nach Hand und Tisch an, sieht aber weiter so gut aus wie heute.
- Ein Goldspiel ist so leicht zu starten wie ein normales, und der Einsatz ist für beide unübersehbar.
- Nach dem Spiel weiß jeder ohne Nachrechnen, was offen ist, und beim Handeln, was er eintippen muss.

Nicht-Ziele (diese Fassung)

- Runden mit mehr als zwei Spielern, gemeinsamer Pott, eine Bank. **(Wunsch: erst nur zu zweit)**
- Gold gegen den Übungsbot Gobbo.
- Zahlungen per Post automatisch erkennen.
- Schulden von Hand eintragen, die nicht aus einem Spiel stammen.
- Schutz gegen jemanden, der sein Addon umschreibt, über das hinaus, was in Abschnitt 8 steht.

Was nicht passieren darf

- Jemand spielt um Gold, ohne den Einsatz gesehen und angenommen zu haben.
- Jemand mit Version 1.0 landet in einem Goldspiel.
- Eine Schuld wächst durch etwas anderes als ein Goldspiel, an dem beide teilgenommen haben.
- Schütteln oder Werfen ändert, welche Augen fallen.
- Das Addon wirbt in öffentlichen Kanälen für Goldspiele.

## 3. Was heute da ist und was feststeht

- 28 Lua-Dateien, Oberfläche und Regeln getrennt. Einladen, Annehmen, Starten und Beenden einer Partie
  stehen in `Match.lua`, die Spielregeln in `Rules.lua` und `Rules2.lua`, der Würfeltisch in `UI_Dice.lua`.
- Die Würfel sind vorgerechnete Bilder: 24 Bilder Schweben, danach 36 Bilder Wurf, davon die ersten 16
  für alle Augenzahlen gleich und die letzten 20 je Augenzahl. Der Wurf folgt einer festen Bahn
  (`ns.DICEPATH`, 30 Bilder je Sekunde), gespiegelt für manche Würfel. Frei drehen lassen sich die
  Bilder nicht.
- Welche Augen fallen, steht vor dem Wurf fest und wird auf beiden Seiten gleich berechnet. Die
  Animation landet nur darauf.
- Gewürfelt wird heute bei „Wer fängt an?" (je ein Würfel pro Spieler) und in Kniffel (fünf Würfel,
  festgehaltene liegen oben in einer Reihe).
- Zufall kommt heute aus der Nummer der Partie, und die vergibt der Einladende. Das gilt für „Wer fängt
  an?", die Kniffel-Würfel, die Steine der Schiebekiste, die Insel „Wildnis" und die Strecke im
  Welpen-Flug.
- Nachrichten laufen über Addon-Nachrichten mit Warteschlange und Bestätigung. Der Server lässt nach
  einem kurzen Schub nur etwa eine Nachricht pro Sekunde durch. In manchen Kämpfen hält WoW sie an.
- Die Bestenliste wird in der Gilde abgeglichen. Die Reihenfolge der Spiele in `ns.GAMES` steckt im
  Format dieser Daten.

Grenzen des Clients (WoW Forever, Interface 16001)

- Ein Addon kann kein Gold bewegen. Laut einer Notiz im Wuber-Addon auf demselben Rechner kann nur die
  Oberfläche des Spiels selbst Gold ins Handelsfenster legen, und nur der Klick des Spielers nimmt den
  Handel an. Selbst geprüft ist das nicht. Das Addon legt deshalb nie Gold ins Fenster.
- Ein Addon kann mitlesen, mit wem gehandelt wird und wie viel Gold beide Seiten anbieten. Andere
  Addons in diesem Client tun das (`TRADE_SHOW`, `TRADE_MONEY_CHANGED`, `TRADE_ACCEPT_UPDATE`,
  `TRADE_CLOSED`, `GetPlayerTradeMoney`, `GetTargetTradeMoney`).
- Ob ein Handel wirklich abgeschlossen wurde, meldet der Client in wechselnder Reihenfolge. Wuber
  (`Wuber/Net/Rides.lua`, Abschnitt „Paying") hat dafür eine erprobte Lösung: Der Stand beim Schließen
  wird einige Sekunden behalten und zählt erst, wenn „Handel abgeschlossen" kommt.
- Ob das Spiel Wetten um Gold per Addon duldet, ist nicht geprüft. In WoW war das bisher eine Grauzone.

Grenzen beim Bauen

- Im Spiel testen kann nur der Besitzer. Rechenlogik muss deshalb ohne Spiel prüfbar sein; auf dem
  Rechner gibt es `lua5.1`. Für alles Sichtbare braucht es eine kurze Prüfliste zum Durchklicken.
- Einsatz, Deckel und Handel brauchen sonst zwei Spieler mit der neuen Version. Damit der Besitzer alles
  allein prüfen kann, gibt es einen Testmodus mit gespieltem Gegner und gespieltem Handel. **(Wunsch)**
  Er ist als Test beschriftet, führt einen eigenen Deckel, berührt den echten nicht und schickt keine
  Nachrichten an andere Spieler. **(Vorschlag)**
- Der Ordner ist kein Git-Repository und wird als ZIP an die Gilde verteilt. Der Ordner `docs` gehört
  nicht in die ZIP.

## 4. Wege, die zur Wahl standen

Würfel werfen

1. **Echter Flug, Würfel wie jetzt.** In der Hand und im Flug wird die Bewegung berechnet, erst das
   Ausrollen nutzt die fertigen Bilder. Sieht aus wie heute, fühlt sich nach Physik an. Die Drehung des
   Würfels ist gespielt, nicht berechnet.
2. Ganz echte Würfel, live aus drei Flächen gezeichnet, mit voller Physik. Größter Umbau, flacherer Look.
3. Nur schütteln, der Wurf bleibt die feste Bahn. Billig, aber ohne Physik.

Gewählt: Weg 1. **(Wunsch)** Er behält die schönen Würfel und liefert das Gefühl, um das es geht.

Gold abrechnen

1. **Deckel.** Das Addon führt Buch und hilft beim Bezahlen per Handel.
2. Einsatz vorher einbehalten und automatisch auszahlen. Geht nicht, ein Addon kann kein Gold bewegen.
3. Würfeln über den Server (`/roll`) wie klassische Gold-Addons. Passt nicht zu den vorhandenen Spielen
   und zum Würfeltisch.

Gewählt: Weg 1. **(Wunsch)**

## 5. Teil A: Würfel schütteln und werfen

Gilt für jeden Würfeltisch: „Wer fängt an?", Kniffel und die neuen Würfelspiele.

Bedienung **(Wunsch)**

- Maustaste auf dem Tisch drücken und halten nimmt die eigenen, noch nicht festgehaltenen Würfel in die
  Hand. Sie folgen der Maus.
- Wackeln mit der Maus lässt sie rasseln.
- Loslassen wirft sie.
- Ein kurzer Klick wirft wie heute. Das muss sich so schnell anfühlen wie heute. **(Vorschlag)**

Verhalten **(Vorschlag)**

- In der Hand: Jeder Würfel hängt träge an der Maus, wie an einem kurzen Gummiband. Die Würfel stoßen
  aneinander und bleiben in einem kleinen Kreis um die Maus. Je schneller die Bewegung, desto schneller
  taumeln die Bilder. Stöße rasseln hörbar, aber nicht öfter als etwa 15-mal pro Sekunde. Die Würfel
  verlassen den Tisch nicht, auch wenn die Maus es tut.
- Beim Loslassen: Richtung und Tempo kommen aus der Mausbewegung der letzten rund 100 Millisekunden, mit
  Unter- und Obergrenze. Bei fast stiller Maus fallen die Würfel mit leichter Streuung.
- Im Flug: Jeder Würfel fliegt, fällt, springt mit Schwungverlust auf, prallt von der Tischkante und von
  anderen Würfeln ab und wird langsamer. Der Bereich der festgehaltenen Kniffel-Würfel ist tabu.
  Aufschläge nutzen Funken, Tischwackeln und Klang von heute.
- Ausrollen: Ist ein Würfel nach mindestens einem Aufschlag langsam genug, spätestens nach etwa 2,5
  Sekunden, spielt er die fertigen Schlussbilder seiner Augenzahl. Deren Rollrichtung wird nach der
  Flugrichtung gespiegelt. Am Ende liegen alle Würfel auf dem Tisch und überlappen nicht.
- Danach geht es weiter wie heute (in Kniffel gleiten die Würfel in ihre Reihe).
- Das Ergebnis stand vorher fest. Die Nachricht an den Gegner geht beim Loslassen raus, so wie heute
  beim Klick.
- Wer bei „Wer fängt an?" die Würfel in der Hand hält, wenn die 12 Sekunden um sind, wirft sie
  automatisch aus der Hand.
- Der Gegner sieht das Wackeln nicht live. Wo es heute schon eine Wurf-Nachricht gibt, reist die
  Wurfrichtung mit, und er sieht einen Wurf in dieselbe Richtung. Wo nicht (Kniffel zeigt die Würfe des
  Gegners erst nachträglich), sieht er einen Standardwurf. Die Flüge müssen auf beiden Seiten nicht
  bildgleich sein.
- Nachwurf in Kniffel (geändert nach dem ersten Ausprobieren): Der Knopf „Nochmal würfeln" wirft nicht
  mehr selbst. Die nicht festgehaltenen Würfel steigen auf und warten wie beim ersten Wurf auf Klick oder
  Halten. Hält man schon den Knopf gedrückt, kommen sie gleich in die Hand.
- Die Einstellung „Effekte" (`opts.fx`) gilt weiter.

## 6. Teil B: Spielen um Gold

Einsatz festlegen **(Wunsch, Einzelheiten Vorschlag)**

- Auf der Startseite jedes Spiels gibt es „Um Gold spielen" mit einem Betrag in ganzen Goldstücken,
  mindestens 1. Der zuletzt benutzte Betrag bleibt stehen.
- Auf der Startseite gilt das für „Gegner suchen" an die ganze Gilde.
- Eine einzelne Person lädt man heute über die Spielauswahl im Chat ein. Dort kommt eine Zeile „Um Gold"
  mit Betrag über die Spiele. Sie zeigt den Einsatz, bevor man ein Spiel antippt.
- „Um Gold" ist an beiden Stellen jedes Mal zuerst aus. Gemerkt wird nur der Betrag. So verschickt
  niemand versehentlich eine Gold-Herausforderung.
- Gold-Einladungen werden nie von selbst angenommen. Heute passiert das an drei Stellen: wenn man im
  Chat ein Spiel antippt, zu dem schon eine Einladung wartet, bei der Revanche, und wenn sich beide
  gleichzeitig einladen. Bei Gold erscheint dort stattdessen die Einladung mit dem Einsatz.
- Der Eingeladene sieht den Einsatz groß in der Einladung, zum Beispiel „Thorgal fordert dich: Vier
  gewinnt um 50 Gold". Annehmen heißt zustimmen. Feilschen gibt es nicht.
- Während der Partie steht der Einsatz bei den Spielernamen, im Ergebnis steht, was auf den Deckel kommt.
- Eine Revanche läuft um denselben Einsatz und muss wie jede Einladung angenommen werden.

Regeln **(Vorschlag, soweit nicht anders markiert)**

- Nur gegen Gildenmitglieder und Freunde, wie bisher, und nur wenn beide Version 1.1 oder neuer haben.
  **(Wunsch)**
- Nicht gegen Gobbo. **(Wunsch)**
- Man kann nicht mehr setzen, als man gerade besitzt. Geprüft wird beim Einladen und beim Annehmen,
  jeweils auf dem eigenen Rechner. **(Wunsch)**
- Einstellungen: „Goldspiele erlauben" (an) und „Höchsteinsatz" (100 Gold). Wer Goldspiele abschaltet,
  sieht offene Gold-Herausforderungen nicht; direkte werden leise abgelehnt mit „spielt nicht um Gold".
  Einladungen über dem eigenen Höchsteinsatz werden abgelehnt mit „über dem Limit". **(Wunsch, die
  Startwerte sind Vorschlag)**
- Beim ersten Goldspiel erklärt ein Hinweis einmal, dass das Addon nur mitzählt und das Gold per Handel
  wechselt.
- Ausgang: Sieg heißt, der Gegner schuldet den Einsatz. Niederlage heißt, man schuldet ihn selbst.
  Unentschieden und jede Partie ohne Ergebnis (Verbindung weg, nicht mehr synchron, wegen Untätigkeit
  verlassen, vor dem ersten Zug abgebrochen) ändern nichts. Aufgeben nach dem ersten Zug zählt als
  verloren, wie heute bei der Wertung. **(Wunsch)**
- Brettspiele um Gold zählen wie bisher für die Bestenliste.
- Welpen-Flug und Schiffe versenken gibt es nicht um Gold, siehe Abschnitt 8.
- Jeder Spieler sieht bei einer Person, wie viele Goldspiele mit ihr ohne Ergebnis endeten.

Fairer Zufall **(Vorschlag)**

- In jedem Goldspiel kommt aller Zufall aus einer Zahl, die beide gemeinsam bestimmen: Der Einladende
  schickt mit der Einladung den Fingerabdruck einer geheimen Zahl, der Annehmende schickt seine Zahl
  offen, der Einladende deckt seine beim Start auf. Passt sie nicht zum Fingerabdruck, kommt keine
  Partie zustande. Das Verfahren gibt es schon bei Schere Stein Papier.
- Aus dieser gemeinsamen Zahl kommen: wer anfängt, alle Würfel, Steine, Inseln und alle Würfe der
  Glücksspiele.
- Partien ohne Gold bleiben, wie sie sind, damit sie mit Version 1.0 spielbar bleiben.

## 7. Teil C: Der Deckel

Was er speichert **(Wunsch, Einzelheiten Vorschlag)**

- Pro eigenem Charakter und pro Gegenüber eine Zahl: wer wem wie viel schuldet. Gewinne und Verluste
  gegen dieselbe Person werden verrechnet.
- Dazu die letzten etwa 20 Einträge (Spiel, Zahlung, gestrichen) mit Datum und die Zahl der Goldspiele
  ohne Ergebnis.
- Er übersteht Ausloggen, Gildenwechsel und das Entfernen eines Freundes.

Seite „Deckel" im Handy **(Vorschlag)**

- Eigene App auf der Startseite, erreichbar auch mit `/handy deckel`.
- Liste aller Personen mit offenem Betrag: „schuldet dir" und „du schuldest", darüber die Summe.
- Antippen zeigt den Verlauf. Wer Gold zu bekommen hat, kann dort den ganzen Betrag oder einen Teil
  „als bezahlt markieren" oder „erlassen". Der Schuldner kann das nicht.

Unter dem Handelsfenster **(Wunsch)**

```
┌─ Handel mit Thorgal ─────────────┐
│   (das normale Handelsfenster)   │
└──────────────────────────────────┘
  Stammtisch-Deckel
  Du schuldest Thorgal      150 Gold
  Du gibst gerade           100 Gold
  Danach noch offen          50 Gold
  [x] zählt für den Deckel
```

- Erscheint nur, wenn zwischen beiden etwas offen ist. Die Zahlen folgen dem, was im Fenster liegt.
- Der Gläubiger sieht dasselbe von seiner Seite: „Thorgal schuldet dir 150 Gold, gibt gerade 100,
  danach noch offen 50".
- Das Addon trägt den Betrag nicht ein. Eintippen muss der Spieler.

Mitzählen beim Handeln **(Wunsch, Einzelheiten Vorschlag)**

- Nur ein abgeschlossener Handel zählt. Ein abgebrochener zählt nicht.
- Es zählt nur das Gold, das der Schuldner gibt, und höchstens bis zum offenen Betrag. Der Deckel dreht
  sich durch eine Zahlung nie um.
- Teilzahlungen summieren sich.
- Das Häkchen „zählt für den Deckel" ist gesetzt. Nur der Zahlende kann es wegnehmen, etwa wenn er Gold
  für einen Gegenstand gibt. Der andere sieht dann „zählt nicht für den Deckel", und bei beiden zählt
  dieser Handel nicht.
- Beide Spieler zählen denselben Handel jeweils selbst mit.

Wenn die Zahlen auseinanderlaufen **(Vorschlag)**

- Begegnen sich zwei Spieler mit offenem Deckel, vergleichen ihre Addons die Zahl.
- Nennt der Gläubiger weniger als der Schuldner, übernimmt der Schuldner die kleinere Zahl. So kommen
  „bezahlt" und „erlassen" auch an, wenn der andere gerade offline war.
- Nennt der Gläubiger mehr, zeigen beide Seiten beide Zahlen. Der Gläubiger kann die kleinere
  übernehmen, der Schuldner kann die größere bestätigen. Von selbst wächst nichts.
- Sagt jede Seite, die andere schulde ihr etwas, gilt nichts als fällig, bis einer von beiden die Zahl
  des anderen bestätigt.
- Bis zur Einigung rechnen Handelsfenster und Zahlung mit der kleineren Zahl.
- Das kommt auch ohne Schummeln vor, zum Beispiel wenn die Verbindung genau beim letzten Zug abreißt.
  Jede Seite speichert deshalb die eigene Zahl und die zuletzt gehörte des anderen.

Wer den Deckel abgleichen darf **(Vorschlag)**

- Heute verwirft das Addon Nachrichten von Leuten, die weder in der Gilde noch Freunde sind. Solange
  zwischen zweien etwas offen ist, kommen Deckel-Nachrichten trotzdem durch: Vergleich, „bezahlt",
  „erlassen" und das Häkchen im Handel. Chat und Einladungen bleiben gesperrt.
- Blockieren hat Vorrang. Von Blockierten kommt nichts an, jeder zählt dann nur für sich.

## 8. Teil D: Glücksspiele

Drei neue Spiele für zwei Spieler, mit oder ohne Gold spielbar. **(Wunsch: Glücksspiele um Gold; welche
und wie sie aussehen ist Vorschlag)**

- **Hoher Wurf.** Beide werfen, die höhere Augensumme gewinnt, bei Gleichstand wird neu geworfen.
  Varianten: ein Würfel, zwei Würfel. Läuft auf dem Würfeltisch mit Schütteln und Werfen.
- **Todeswurf.** Abwechselnd wird eine Zahl von 1 bis zur zuletzt geworfenen Zahl gewürfelt. Wer die 1
  wirft, verliert. Varianten: ab 100, ab 1000. Gezeigt werden Zahlen, keine Augenwürfel: eine große
  Zahl, die beim Wurf herunterrattert. Geworfen wird mit Klick oder mit Halten und Loslassen.
- **Münzwurf.** Der Einladende hat Kopf, der andere Zahl. Varianten: ein Wurf, bester aus drei. Die
  Münze dreht sich und fällt.

Regeln **(Vorschlag)**

- Sie stehen bei den Spielen, haben Einladung, Varianten und Revanche wie die anderen.
- Sie zählen nicht für die Bestenliste und tauchen dort nicht auf. Die Daten der Bestenliste müssen mit
  Version 1.0 verträglich bleiben.
- Gegen Gobbo kann man sie ohne Gold ausprobieren.
- Mit Gold gilt: Sobald beide geheimen Zahlen ausgetauscht sind, steht das Ergebnis fest und wird sofort
  auf den Deckel gebucht. Das Würfeln danach ist Vorführung. Wer mittendrin die Verbindung trennt,
  entkommt der Schuld nicht.
- Verliert der Annehmende die Verbindung, bevor er die geheime Zahl des anderen bekommen hat, merkt sich
  sein Addon Fingerabdruck, eigene Zahl und Einsatz. Beim nächsten Kontakt schickt der Einladende die
  Zahl noch einmal, das Addon prüft sie und bucht nach. Sind die gemerkten Daten weg, etwa nach einem
  Absturz, bleibt es bei zwei abweichenden Zahlen, siehe Abschnitt 7.

Bekannte Lücken, bewusst hingenommen

- Der Einladende erfährt das Ergebnis eines Glücksspiels einen Moment früher und könnte den Start
  verweigern. Dann kommt keine Partie zustande, und beim Gegner wächst der Zähler „ohne Ergebnis".
- Wer in einem Brettspiel um Gold kurz vor der Niederlage die Verbindung trennt, schuldet nichts. Auch
  das zählt der Zähler.
- Wer sein Addon umschreibt, kann in Kniffel die kommenden Würfel vorhersehen.
- Im Welpen-Flug meldet jeder seine Punkte selbst, bei Schiffe versenken reist die Flotte lesbar zum
  Gegner. Beide Spiele wären mit einem umgeschriebenen Addon sicher zu gewinnen und sind deshalb nicht
  um Gold spielbar.

## 9. Reihenfolge

Vier Stufen, jede für sich im Spiel prüfbar, in dieser Reihenfolge **(Vorschlag, nicht widersprochen)**:

1. Teil A: Würfel schütteln und werfen.
2. Teil B und C: Einsatz, fairer Zufall, Deckel mit Seite und Handelsfenster.
3. Teil D: die drei Glücksspiele.
4. Versionsnummer 1.1.0, LIESMICH ergänzen.

## 10. Dem Bauenden überlassen

- Zahlenwerte der Physik (Federhärte, Schwerkraft, Schwungverlust, Grenzen fürs Wurftempo) und der
  genaue Übergang vom Flug in die Schlussbilder. Der Besitzer stellt nach dem ersten Test nach.
- Wie die neuen Nachrichten heißen und aufgebaut sind. Bedingung: Version 1.0 muss sie übergehen.
- Wie Glücksspiele von den elf gewerteten Spielen getrennt geführt werden.
- Ob das Mitzählen die Beträge im Handelsfenster liest oder den Goldbestand vor und nach dem Handel
  vergleicht.
- Aussehen der neuen Seiten und Zeilen, im Stil der vorhandenen (`UI_Kit.lua`, `Style.lua`).
- Aufteilung auf Dateien.

## 11. Nachtrag: /roll und Style „Hell" (Wünsche des Besitzers, noch in 1.1.0)

**/roll:** Schalter „Mit /roll" bei den drei Glücksspielen, aus als Vorgabe. Geworfen wird weiter mit der Maus, die Zahl
kommt vom Server und steht für alle im Chat.

- Es zählt der erste passende Wurf in der Reihenfolge des Servers, auch ein selbst getippter. Nachwürfeln geht nicht.
- Um Gold müssen beide in derselben Gruppe sein, sonst reicht die Nähe. Sieht einer einen Wurf nicht, gibt es kein Ergebnis.
- Start: Wer beginnt, setzt eine Marke, der andere bestätigt sie. Wurde davor schon gewürfelt, beginnt der Start neu, egal wie
  hoch der Wurf war. So kann niemand vorwürfeln.
- Der Chat entscheidet, nicht die Meldung des anderen. Gebucht wird, sobald der entscheidende Wurf im Chat steht.
- Um Gold verliert, wer nach dem ersten Wurf aufgibt, neu lädt, die Gruppe verlässt, den anderen rauswirft, eine Minute offline ist
  oder drei Minuten nicht würfelt. Wer im Bosskampf nur keine Nachrichten senden kann, gilt nicht als offline.
- Grenze: Ein verändertes Addon kann die Gruppe verlassen, ohne aufzugeben. Dann gibt es kein Ergebnis und der Zähler steigt.
- Nur eine Partie mit /roll auf einmal. Ein offener Ruf geht nur an die eigene Gruppe.

**Fingerabdruck:** Alles, wovon Gold abhängt, nutzt SHA-256 (160 Bit). Der alte Fingerabdruck gilt nur noch ohne Gold
gegenüber Version 1.0.

**„Hell" (`hl`):** Gegenstück zu „Dunkel" mit demselben Aufbau, denselben Symbolen und hellem Glas. Schrift und Zeichen
werden auf hellem Grund automatisch dunkel (`UI.Ink`), auf bunten Knöpfen, eigenen Chatblasen und Spielfeldern bleiben sie hell.
