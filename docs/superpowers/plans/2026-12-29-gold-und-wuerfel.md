# Stammtisch 1.1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Würfel mit der Maus schütteln und werfen, neun Spiele um Gold spielen, Schulden auf einem Deckel führen und beim Handeln mitzählen, dazu drei Glücksspiele und ein Testmodus für eine Person.

**Architecture:** Alles Rechenbare liegt in neuen Dateien ohne Oberfläche (`Physik.lua`, `Fair.lua`, `Deckel.lua`, `Trade.lua`, `Gamble.lua`) und wird mit `lua5.1` außerhalb des Spiels geprüft. Ein Testgerüst lädt die echten Logikdateien zweimal und lässt zwei Clients miteinander reden, auch 1.1 gegen 1.0. Die Oberfläche hängt sich über die vorhandenen Signale (`ns.On`/`ns.Fire`) und Bausteine (`UI_Kit.lua`) an.

**Tech Stack:** Lua 5.1 (WoW-Client, Interface 16001), `lua5.1` für Tests, `python3` zum Packen, git lokal.

**Spec:** `docs/superpowers/specs/2026-12-29-gold-und-wuerfel-design.md`

## Global Constraints

- Partien ohne Gold bleiben mit Version 1.0 spielbar. Neue Nachrichten müssen von 1.0 übergangen werden: nur neue Befehle auf dem Kanal `GPHN4` (1.0 verwirft unbekannte in `ns.OnGameMessage`), nie neue Buchstaben auf `GPHN4C`.
- `ns.GAMES` bleibt unverändert (elf Spiele, Reihenfolge steckt in der Bestenliste).
- Das Addon legt nie Gold ins Handelsfenster und nimmt nie einen Handel an.
- Augen stehen vor dem Wurf fest. Physik und Schütteln ändern sie nie.
- Einsatz: ganze Goldstücke, mindestens 1, höchstens 200000. Beträge auf dem Deckel in Kupfer (1 Gold = 10000).
- Startwerte: `goldOn = true`, `goldMax = 100`, `goldLast = 10`. „Um Gold" ist auf jeder Seite beim Öffnen aus.
- Nicht um Gold: `flug`, `schiff`. Nie Gold gegen Gobbo.
- Keine Werbung für Goldspiele in öffentlichen Kanälen oder im Gildenchat-Text.
- `ns.VERSION` bleibt bis Task 15 auf `1.0.0`. Sonst melden die Addons der Gilde schon beim Testen ein Update. Tests setzen die Version selbst.
- Texte deutsch, mit Umlauten, im Ton der vorhandenen. Code im Stil der Nachbardateien: Tabs, kurze deutsche Kommentare.
- `docs`, `tests`, `tools`, `.worktrees` und `.git` kommen nicht in die ZIP.
- Gebaut wird in `.worktrees/gold` (Zweig `gold`), damit ein `/reload` mitten in der Arbeit kein halbfertiges Addon lädt. Erst am Ende einer Stufe, mit grünen Tests, kommt der Stand in den echten Ordner: `git merge --ff-only gold` auf `main`.
- Neue Dateien erkennt WoW erst nach einem Neustart des Spiels, nicht nach `/reload`. Das steht in jeder Prüfung im Spiel.
- Commits enden mit `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. Es wird nichts hochgeladen.
- Testlauf immer aus dem Addon-Ordner: `lua5.1 tests/run.lua [name]`. Erwartet: letzte Zeile `N ok, 0 Fehler`, Rückgabewert 0.

## Review Focus

1. Betrag leer, `0`, `abc`, `12.5`, `1e9`: kein Fehler, kein Goldspiel mit krummem Betrag (Test in Task 6).
2. `/reload` oder Verbindungsabriss mitten in einer Goldpartie: beide Seiten schulden nichts, der Zähler „ohne Ergebnis" steigt (Task 7).
3. Handel angenommen, dann doch abgebrochen, danach neuer Handel mit jemand anderem: nichts wird gezählt (Task 9).
4. Nachrichten hängen minutenlang im Kampf fest: Danach stimmen beide Deckel überein, keine Schuld verschwindet durch einen veralteten Vergleich (Task 8).
5. Handy zu, Seite gewechselt oder Partie vorbei, während man Würfel in der Hand hält: kein hängender Würfel, kein Fehler, kein doppelter Wurf (Task 2).

## Dateien

| Datei | Aufgabe |
|---|---|
| `Physik.lua` neu | Würfel in Hand und Flug, Übergang in die Schlussbilder, Zustände von Drücken und Loslassen |
| `Fair.lua` neu | geheime Zahl, Fingerabdruck, gemeinsamer Zufall |
| `Deckel.lua` neu | Buchführung, Vergleich mit dem anderen, `ns.GoldText`, `ns.ParseStake` |
| `Trade.lua` neu | Handel beobachten und auf den Deckel buchen |
| `Gamble.lua` neu | Regeln der drei Glücksspiele |
| `Probe.lua` neu | gespielter Gegner und gespielter Handel |
| `UI_Gold.lua` neu | Einsatzzeile, Gold-Einladung, Deckel-Seite, Leiste unter dem Handelsfenster |
| `UI_Gamble.lua` neu | Bretter der Glücksspiele |
| `UI_Probe.lua` neu | Fenster des Testmodus |
| `Match.lua`, `Net.lua`, `Rules.lua`, `Rules2.lua`, `Core.lua` | Gold-Einladung, Durchlass für Deckel-Nachrichten, gemeinsamer Zufall, Startwerte, Befehle |
| `UI_Dice.lua`, `UI_Boards2.lua` | Greifen und Werfen |
| `UI_Games.lua`, `UI_Chat.lua`, `UI_Phone.lua`, `UI_Lists.lua`, `UI_Apps.lua`, `UI_More.lua`, `UI_Art.lua`, `Style.lua` | Anschluss der neuen Seiten |
| `tests/wow.lua`, `tests/client.lua`, `tests/run.lua`, `tests/t_*.lua` neu | Testgerüst und Tests |
| `tools/pack.py` neu | ZIP bauen |

Reihenfolge in der TOC: `Physik.lua`, `Fair.lua` nach `Core.lua`; `Deckel.lua` nach `Net.lua`; `Gamble.lua` nach `Rules2.lua`; `Trade.lua`, `Probe.lua` nach `Match.lua`; `UI_Gold.lua` nach `UI_More.lua`; `UI_Gamble.lua` nach `UI_Boards2.lua`; `UI_Probe.lua` zuletzt. Jede Aufgabe trägt ihre Dateien selbst ein.

## Neue Nachrichten (Kanal `GPHN4`)

| Nachricht | Bedeutung |
|---|---|
| `GI:id:spiel:modus:punkte:klasse:einsatz:fingerabdruck` | Gold-Einladung, einzeln oder an die Gilde |
| `GA:id:punkte:klasse:zahl` | angenommen, mit eigener Zahl |
| `GS:id:punkte:geheim` | Start, deckt die geheime Zahl auf |
| `GK:id` | Aufdeckung angekommen (nur Glücksspiele um Gold) |
| `D:id:nogold`, `D:id:limit` | Ablehnung, `D` gibt es schon |
| `TQ:nr:stand`, `TR:nr:stand` | Deckel-Vergleich: Frage und Antwort, Stand aus Sicht des Absenders in Kupfer |
| `TC:1` / `TC:0` | dieser Handel zählt / zählt nicht |

`W` bekommt ein viertes Feld mit der Wurfrichtung, das 1.0 übergeht.

---

# Stufe 1: Würfel schütteln und werfen

### Task 1: Git und Testgerüst

**Files:**
- Create: `.gitignore` (Inhalt: `dist/` und `.worktrees/`, noch vor dem ersten Commit), `tests/wow.lua`, `tests/client.lua`, `tests/run.lua`, `tests/t_basis.lua`

**Interfaces:**
- Produces: Tag `v1.0.0` mit dem unveränderten Stand.
- `W.New() -> welt` mit `welt:Run(sekunden)` (falsche Uhr in Schritten von 0,05 s, führt `C_Timer` aus), `welt.lock` (true hält alle Nachrichten fest wie im Kampf), `welt.drop[name]` (true: Spieler offline).
- `Client.New(welt, name, { guild = "G", version = "1.1.0", tag = nil, sv = nil }) -> c` mit `c.ns`, `c.env`, `c.money` (Kupfer, für `GetMoney`), `c:Event(name, ...)`, `c:Reload()` (lädt neu, behält gespeicherte Daten). `tag = "v1.0.0"` lädt die Dateien über `git show v1.0.0:<datei>`.
- Testdateien geben eine Tabelle `{ ["name"] = function(T) end }` zurück; `T.eq(ist, soll)`, `T.ok(wert)`, `T.near(ist, soll, abstand)`.

- [ ] **Step 1: Stand sichern.** Auf dem Rechner ist keine git-Identität eingerichtet, deshalb gilt eine neutrale nur für diesen Ordner.

```bash
git init -b main && git config user.name "Stammtisch" && git config user.email "stammtisch@localhost" && git add -- . && git commit -m "Stammtisch 1.0.0" && git tag v1.0.0
```

Danach die Baustelle anlegen; alle weiteren Schritte laufen dort:

```bash
git worktree add .worktrees/gold -b gold
```

- [ ] **Step 2: Test schreiben** in `tests/t_basis.lua`

```lua
["zwei Clients spielen Tic Tac Toe zu Ende"] = function(T)
	local w = W.New()
	local a, b = Client.New(w, "Anna", {}), Client.New(w, "Bert", {})
	w:Run(30)
	T.ok(a.ns.players["Bert"]) T.ok(b.ns.players["Anna"])
	a.ns.Invite("ttt", "Bert") w:Run(3)
	b.ns.Accept((next(b.ns.incoming))) w:Run(40) -- Auswürfeln läuft von selbst ab
	T.eq(a.ns.matches.ttt.state, "play")
	T.eq(a.ns.matches.ttt.beg, 3 - b.ns.matches.ttt.beg)
end
["1.1 und 1.0 finden sich"] = function(T) --[[ wie oben, b mit tag = "v1.0.0", Partie startet ]] end
```

- [ ] **Step 3: Laufen lassen, muss scheitern** (`lua5.1 tests/run.lua basis`, „client.lua fehlt")

- [ ] **Step 4: Gerüst bauen.** `client.lua` liest die TOC, überspringt `UI_*`, lädt jede Datei mit `loadfile`/`loadstring` und `setfenv` in eine eigene Umgebung (Rückfall auf die normalen Lua-Funktionen, nicht auf `_G` des Testlaufs) und ruft sie mit `("Stammtisch", ns)` auf. `ns.CreateUI` und `ns.Sound` sind leer. Danach `ADDON_LOADED`, `PLAYER_LOGIN`, `GUILD_ROSTER_UPDATE`. `GetBuildInfo` meldet 16001, damit `ns.forever` gilt. Der Nachrichtenbus stellt nach 0,1 s über `CHAT_MSG_ADDON` zu, Flüstern an Offline-Spieler liefert `ERR_CHAT_PLAYER_NOT_FOUND_S`, `InChatMessagingLockdown` folgt `welt.lock`. Fehler in Signalen (`geterrorhandler`) lassen den Test scheitern.

- [ ] **Step 5: Tests laufen grün. Commit** „Testgerüst"

### Task 2: Physik und Griff

**Files:**
- Create: `Physik.lua`, `tests/t_physik.lua`
- Modify: `Stammtisch.toc`

**Interfaces:**
- Consumes: `ns.DICEPATH` wandert von `UI_Dice.lua` nach `Physik.lua` (gleiche Werte).
- Produces, Längen in Würfelkanten, Bodenmitte 0/0, `z` Höhe der Würfelmitte (liegend 0,5):
  - `ns.Phys.New({ w = breite, h = tiefe, top = obersteTiefe }) -> P`
  - `P:Hold(list, mx, my, dt) -> stoesse`, `P:Toss(list, vx, vy)`, `P:Step(dt) -> ereignisse` mit `{ kind = "floor"|"wall"|"dice", b = koerper, first = bool }`
  - Körper: `{ x, y, z, vx, vy, vz, state = "hand"|"fly"|"film"|"rest", frame, side }`; `frame` 0 bis 35 zählt die Wurfbilder, `side` 1 oder -1.
  - `ns.Phys.Aim(vx, vy) -> "x.y"` (Zehntel, begrenzt), `ns.Phys.ParseAim(text) -> vx, vy | nil`
  - `ns.Phys.Grip({ can = fn, lift = fn, toss = fn(aim|nil), drop = fn }) -> g` mit `g:Down(x, y, t)`, `g:Move(x, y, t)`, `g:Up(t)`, `g:Cancel()`, `g.held`
  - `ns.TOSS_MAX = 3.4` (Sekunden, länger dauert kein Wurf)

Festgelegt: Schwerkraft 49 Kanten/s² (passt zur Bahn in `DICEPATH`), Handhöhe 2,2, Rückprall Boden 0,55, Wand und Würfel 0,6, Reibung je Aufschlag 0,72, Wurftempo 2,5 bis 9, fester Rechenschritt 1/120 s. Greifen nach 0,15 s Halten oder 6 Punkten Mausweg. Wurfrichtung aus den letzten 0,1 s.

Übergang in die fertigen Bilder: Bild 9 ist der erste Aufschlag. Berührt ein Würfel den Boden und ist langsamer als 4 Kanten/s oder länger als 2,2 s unterwegs, beginnt dort `state = "film"` mit `frame = 9`. Der Liegepunkt wird in diesem Moment festgelegt: 0,8 bis 2,2 Kanten weiter in Flugrichtung, im Feld, mindestens 1,25 Kanten von allen anderen Liegepunkten; `side` folgt der Richtung in x und kippt, wenn die Wand im Weg ist. Ort im Film: `start + (ziel - start) * (1 + DICEPATH[frame + 1][1] / 1.614)`, Höhe aus `DICEPATH`.

- [ ] **Step 1: Tests schreiben**

```lua
["Würfel bleiben im Feld, überlappen nicht, werden fertig"] = function(T)
	for seed = 1, 300 do math.randomseed(seed)
		-- fünf Würfel, Feld 7 x 7, top = 2.2, Wurf mit zufälliger Richtung und Tempo 0 bis 30
		-- nach TOSS_MAX: alle state == "rest", |x| <= 3, y zwischen -3 und 1.7, Abstand je zwei >= 1.2
	end
end
["Hand folgt der Maus und bleibt beisammen"]  -- 2 s Kreis mit der Maus: jeder Würfel höchstens 1.6 von der Maus, nie außerhalb
["still losgelassen fällt trotzdem"]          -- Toss(0, 0): nach TOSS_MAX alle "rest"
["großer Zeitsprung"]                         -- Step(0.1) statt 1/60 liefert auch nur gültige Orte
["Richtung hin und zurück"]                   -- ParseAim(Aim(-4.5, 3)) == -4.5, 3; ParseAim("x"), ParseAim("9e9.1"), ParseAim(nil) == nil; Aim(100, 0) ist auf 9 begrenzt
["kurzer Klick wirft ohne Richtung"]          -- Down, Up nach 0.05 s: toss(nil) genau einmal, lift nie
["Halten hebt auf, Loslassen wirft einmal"]   -- Down, Move nach 0.2 s: lift einmal; Up: toss(aim) einmal; zweites Up: nichts
["Abbruch in der Hand"]                       -- lift, Cancel: drop einmal; Up danach: nichts
["can = false"]                               -- Down, Move, Up: nichts wird gerufen
```

- [ ] **Step 2: scheitern sehen, dann `Physik.lua` bauen, Tests grün, Commit** „Würfelphysik"

### Task 3: Würfeltisch zum Anfassen

**Files:**
- Modify: `UI_Dice.lua` (`UI.DiceTable`)

**Interfaces:**
- Consumes: `ns.Phys`, `ns.Phys.Grip`.
- Produces an jedem Tisch `t`:
  - `t.can() -> liste | nil`: Nummern der Würfel, die der Spieler jetzt nehmen darf (setzt der Benutzer des Tisches)
  - `t.onThrow(aim | nil)`: ersetzt `OnClick`; `nil` heißt kurzer Klick
  - `t:Grab(liste)`, `t:Aim() -> aim | nil` (Richtung der Hand jetzt), `t.held`
  - `t:Toss(i, wert, aim, fertig)`: Wurf mit Flug. `t:Throw` bleibt für den kurzen Klick.
  - `t:Bounds(top)`: obere Grenze in Tischpunkten, darüber landet nichts

- [ ] **Step 1:** Umrechnung Tisch zu Physik: `x = px * X`, `y = px * SY * Y`, Kantenlänge `px` wie beim Tisch; Maus über `GetCursorPosition()` geteilt durch `t:GetEffectiveScale()`, relativ zur Tischmitte.
- [ ] **Step 2:** Neue Zustände in `t:Step`: `hand` und `fly` zeigen Schwebebilder (0 bis 23), schneller mit dem Tempo; `film` zeigt `HOVER + frame`. `put` und `hit` wie heute, Klang weiter über die Sperre `lastHit` (0,07 s). Zeichenreihenfolge beim Wurf nach `y`, vordere Würfel oben.
- [ ] **Step 3:** `OnMouseDown`, `OnMouseUp` und ein `OnUpdate` während des Haltens speisen den Griff. Ist die Maustaste los, ohne dass `OnMouseUp` kam (`IsMouseButtonDown`), gilt das als Loslassen. `OnHide` und `t:Clear()` rufen `g:Cancel()`; dabei schweben die Würfel wieder an ihrem Platz.
- [ ] **Step 4:** `luac5.1 -p UI_Dice.lua` ohne Ausgabe, alle Tests grün. Commit „Würfeltisch zum Anfassen"

### Task 4: „Wer fängt an?" und Kniffel

**Files:**
- Modify: `Match.lua:85-137` (`thrown`, `both`, `ns.Throw`), `Match.lua:664` (`on.W`), `UI_Dice.lua:260-349`, `UI_Boards2.lua:218-420`
- Create: `tests/t_wurf.lua`

**Interfaces:**
- Produces: `ns.Throw(m, aim)`; Signal `THROW(m, wer, augen, aim)`; `ns.Landed(m, wer)`.

- [ ] **Step 1: Tests schreiben**

```lua
["Richtung reist mit"]              -- a: ns.Throw(m, "-45.30") -> bei b kommt THROW(m, 2, augen, "-45.30") an
["1.0 versteht den Wurf"]           -- b mit tag v1.0.0: Auswürfeln läuft durch, beide sind sich einig, wer beginnt
["Unfug als Richtung"]              -- on.W mit "x:y", "", sehr langem Text: THROW mit aim == nil
["Landung beendet das Warten"]      -- nach ns.Landed für beide kommt ROLLED sofort, ohne Landed spätestens nach TOSS_MAX
["kein doppelter Wurf"]             -- ns.Throw zweimal: nur eine W-Nachricht, ein THROW
```

- [ ] **Step 2: scheitern sehen, dann bauen.** `r.busy` wird je Spieler geführt: ohne Richtung `ROLL_TIME`, mit Richtung `ns.TOSS_MAX`; `ns.Landed` setzt ihn auf jetzt und prüft neu.
- [ ] **Step 3: „Wer fängt an?" anschließen.** `can` liefert `{ 1 }`, solange die eigene Hand frei ist. Hält man beim automatischen Wurf nach 12 s den Würfel, wird `t:Aim()` benutzt. Text: „Klick zum Würfeln, halten zum Schütteln".
- [ ] **Step 4: Kniffel anschließen.** Erster Wurf über `T.onThrow`. Der Knopf „Nochmal würfeln" bekommt einen eigenen Griff: kurzer Klick wie heute, Halten ruft den bisherigen Ablauf bis `float(1, moving, true)` und danach `T:Grab`. Ab dem Aufheben ist der Nachwurf verbraucht; `drop` wirft deshalb ohne Richtung. Nach einem Halten darf `OnClick` des Knopfes nicht noch einmal werfen. `T:Bounds` liegt unter der Reihe der festgehaltenen Würfel (y = 90).
- [ ] **Step 5: Tests grün, Syntax aller Dateien sauber** (`for f in *.lua; do luac5.1 -p "$f"; done` ohne Ausgabe). Commit „Schütteln bei Wer fängt an und Kniffel"

**Prüfung im Spiel, Stufe 1** (der Besitzer, nach dem Zusammenführen und einem Neustart von WoW): Kniffel gegen Gobbo öffnen. Kurz klicken wirft wie früher. Halten und wackeln rasselt. Kräftig nach links und rechts werfen, Würfel prallen ab und liegen nicht übereinander. Zwei Würfel festhalten, „Nochmal würfeln" halten: nur drei kommen in die Hand. Handy schließen, während man Würfel hält. Danach Zahlen in `Physik.lua` nach seinem Gefühl nachstellen.

---

# Stufe 2: Gold, Deckel, Handel, Testmodus

### Task 5: Fairer Zufall

**Files:**
- Create: `Fair.lua`, `tests/t_fair.lua`
- Modify: `Match.lua` (`hash`, `salt` nach `Fair.lua`, `pips`, `start`), `Rules.lua:514`, `Rules.lua:639`, `Rules2.lua:197`

**Interfaces:**
- Produces: `ns.Fair.Secret() -> 32 Buchstaben a-z`, `ns.Fair.Hash(s)` (heutiges `hash`), `ns.Fair.Commit(id, geheim) -> text`, `ns.Fair.Key(id, geheim, zahl) -> text`, `ns.Fair.Int(key, n, max) -> 1..max` (n-te Zahl, n ab 1); an jeder Partie `m.rnd` (Goldspiel: gemeinsamer Schlüssel, sonst `m.id`).

`Fair.Int`: Startwert aus `Hash(key)`, dann Lehmer-Folge `s = s * 16807 % 2147483647`, die ersten zehn Werte verwerfen, Ergebnis `floor((s - 1) / 2147483646 * max) + 1`.

- [ ] **Step 1: Tests schreiben**

```lua
["gleich verteilt"]        -- 60000 Werte, max 6, wechselnde Schlüssel und n = 1..20: jede Augenzahl 9600 bis 10400
["beide rechnen gleich"]   -- Int(Key("ab12", s, z), n, 100) zweimal gleich, für n = 1..200 immer 1..100
["Nachbarn unabhängig"]    -- Paare (n, n + 1) mit max 2: jede der vier Kombinationen 23 bis 27 Prozent von 40000
["ohne Gold unverändert"]  -- gleiche m.id: Startstellung von kniffel, schub, murmel "y" und pips wie mit den Dateien aus v1.0.0
```

- [ ] **Step 2: scheitern sehen, bauen, grün, Commit** „Fairer Zufall". `pips`, Kniffel, Schiebekiste und Wildnis nehmen `m.rnd` statt `m.id`; `m.rnd` wird in `start` vor `init` gesetzt. Schiffe und Flug bleiben bei `m.id`.

### Task 6: Deckel, die Buchführung

**Files:**
- Create: `Deckel.lua`, `tests/t_deckel.lua`
- Modify: `Core.lua` (Startwerte `goldOn`, `goldMax`, `goldLast`, `goldTold = false`; `ns.Mine()` ergänzt fehlendes `tab = {}`)

**Interfaces:**
- Speicher `ns.Mine().tab[name] = { b, o, ok, void, c, log }`. `b`: mein Stand in Kupfer, positiv heißt der andere schuldet mir. `o`: zuletzt gehörter Stand des anderen, in meine Sicht gedreht. `ok`: seit der letzten Änderung verglichen. `log`: höchstens 20 Einträge `{ t, k, v, game, id }`, `k` = `g` Spiel, `p` Zahlung, `b` bezahlt markiert, `e` erlassen, `a` angeglichen.
- `ns.Deckel.Get(name)`, `.Game(name, id, game, kupfer, klasse)`, `.Pay(name, kupfer, ichZahle) -> gezählt`, `.Settle(name, kupfer, "b"|"e")`, `.Void(name)`, `.Due(name) -> kupfer`, `.Differs(name) -> o | nil`, `.CanAccept(name)`, `.Accept(name)`, `.Open(name)`, `.List() -> liste, sieMir, ichIhnen`, `.Resolve(b, o) -> "same" | "adopt", neu | "differ"`, `.Store(name) -> tabelle` (Einhängepunkt für den Testmodus)
- `ns.ParseStake(text) -> ganzzahl | nil`, `ns.GoldText(kupfer) -> text`, `ns.CanPay(einsatz) -> bool`
- Signal `DECKEL(name)` nach jeder Änderung.

- [ ] **Step 1: Tests schreiben**

```lua
["Spiele werden verrechnet"]     -- Game +50, Game -80 (Gold): b == -300000
["gleiche Partie nur einmal"]    -- Game mit derselben id zweimal: zählt einmal
["Zahlung"]                      -- b = -150 Gold: Pay(100, true) -> 100, Rest -50; Pay(80, true) -> 50, Rest 0
                                 -- b = -150: Pay(100, false) -> 0; b = +150: Pay(100, false) -> 100, Rest +50
["nur der Gläubiger streicht"]   -- b = -50: Settle ändert nichts; b = +50: Settle(20, "e") -> 30, Settle(999, "b") -> 0
["Abgleich"] -- Resolve(b, o), Gold:
	-- (0,0) same, (50,50) same, (-100,-50) adopt -50, (-100,0) adopt 0, (-100,50) adopt 0,
	-- (-50,-100) differ, (100,50) differ, (50,100) differ, (50,-50) differ, (0,-50) differ, (0,50) differ
["fällig ist die kleinere Zahl"] -- ok und b = 100, o = 50: Due 50; b = -50, o = -100: Due -50; b = 50, o = -50: Due 0; ok == false: Due == b
["bestätigen"]                   -- CanAccept nur bei ok und o < b; Accept setzt b = o und schreibt log "a"
["Verlauf bleibt kurz"]          -- 30 Spiele: #log == 20
["Beträge lesen"]                -- "50" -> 50, " 7 " -> 7; "", "0", "-5", "abc", "12.5", "1e9", "200001", nil -> nil
["Beträge zeigen"]               -- 1500000 "150 Gold", 1505000 "150 Gold 50 Silber", 42 "42 Kupfer", 0 "0 Gold", -500000 "50 Gold", 2000000000 "200000 Gold"
["übersteht Gildenwechsel und /reload"]
```

- [ ] **Step 2: scheitern sehen, bauen, grün, Commit** „Deckel-Buchführung". `Open` ist wahr, solange `b` oder `o` nicht 0 ist. Jede Änderung setzt `ok = false`.

### Task 7: Einladung um Gold

**Files:**
- Modify: `Match.lua` (`finish`, `start`, `ns.Invite`, `ns.Accept`, `ns.Rematch`, `on.I`, `on.D`, `ns.OnGameMessage`), `Net.lua` (`ns.Supports`), `Chat.lua:262` (Zeile im Verlauf mit Betrag)
- Create: `tests/t_gold.lua`

**Interfaces:**
- Consumes: Task 5, Task 6.
- Produces: `ns.GOLD = { ttt = true, ssp = true, vier = true, dame = true, murmel = true, schub = true, schach = true, raub = true, kniffel = true }`; `ns.Supports(name) -> true | false | nil` (Version ab 1.1.0, Hauptnummer unter 6; nil: Version noch unbekannt); `ns.Invite(game, to, mode, stake)`; `inv.stake`, `p.stake`, `m.stake` in Goldstücken; `m.host` (ich habe eingeladen); Signal `ASKGOLD(inv)`; `ns.Accept(id, gesehen)`: bei Gold ohne `gesehen = true` nur `ASKGOLD`.

- [ ] **Step 1: Tests schreiben**

```lua
["ganze Partie um Gold"]         -- 50 Gold, ttt bis zum Sieg: Sieger b == 500000, Verlierer b == -500000, m.rnd auf beiden Seiten gleich
["Unentschieden kostet nichts"]
["Aufgeben"]                     -- vor dem ersten Zug: beide 0, void 0; danach: Aufgebender -50, anderer +50
["Verbindung weg"]               -- b:Reload() mitten im Spiel: beide 0, void == 1 auf der Seite, die noch spielt
["1.0 bekommt kein Goldspiel"]   -- gegen tag v1.0.0: Hinweis, keine Nachricht; offener Ruf erzeugt dort keine Einladung und keinen Fehler
["Grenzen beim Eingeladenen"]    -- goldOn = false -> "nogold", stake > goldMax -> "limit", beides ohne die 5-Minuten-Sperre; bei offenem Ruf erscheint nichts
["zu wenig Gold"]                -- einladen und annehmen mit money < Einsatz: Hinweis, keine Nachricht, Einladung bleibt stehen
["nie von selbst"]               -- gleichzeitige Einladungen mit Gold: keine Partie, genau eine sichtbare Einladung; Rematch und Accept ohne gesehen: nur ASKGOLD
["falsche geheime Zahl"]         -- GS mit anderem Text: keine Partie, Hinweis "Unstimmiger Start, kein Spiel."
["krumme Nachricht"]             -- GI mit Einsatz "0", "-5", "1e9", "x", Spiel "flug" oder "schiff": wird übergangen
["ohne Gold wie bisher"]         -- Nachrichten einer normalen Partie sind bis auf Nummern gleich mit denen von v1.0.0
```

- [ ] **Step 2: scheitern sehen, dann bauen.** Bei `GI` geht der offene Ruf einzeln nur an Leute mit `ns.Supports`. Wer beginnt, ist `Fair.Int(m.rnd, 1, 2)` (1: der Einladende). `finish` bucht bei `m.stake`: Ergebnis 1 oder -1 über `Deckel.Game`, ohne Ergebnis und mit `m.moves > 0` über `Deckel.Void`. `ns.OnGameMessage` reicht bis zu sechs Felder durch. Hinweistexte: „Thorgal spielt nicht um Gold.", „Das ist Thorgal zu viel.", „So viel Gold hast du nicht dabei.", „Thorgal braucht dafür Stammtisch 1.1." (auch, wenn die Version noch unbekannt ist).
- [ ] **Step 3: grün, Commit** „Einladung um Gold"

### Task 8: Deckel vergleichen

**Files:**
- Modify: `Deckel.lua`, `Net.lua` (Durchlass in `onMessage`, `LIFE` für `TQ`/`TR` 120, `ns.GreetFriends`)
- Create: `tests/t_abgleich.lua`

**Interfaces:**
- Produces: `ns.Deckel.Compare(name)`, `ns.Deckel.Soon(name)` (15 s nach der letzten Änderung), Bearbeitung von `TQ`/`TR` über `ns.OnDeckel(sender, cmd, nr, stand)`.

Ablauf: `Compare` schickt `TQ` mit neuer Nummer und merkt sich `b`. Wer `TQ` bekommt, merkt sich `o`, antwortet mit `TR` und vergleicht selbst, wenn die Zahlen abweichen und er diese Abweichung noch nicht kennt. Übernommen wird nur nach `TR` mit passender Nummer und unverändertem `b`, denn dann hat der andere alle früheren Züge schon verarbeitet. Läuft mit ihm gerade ein Handel (`ns.Trade.Busy`), wird es verschoben. Anlässe: 15 s nach jeder Änderung, `CAMEONLINE`, Handel geöffnet, Deckel-Seite geöffnet, vier Sekunden nach dem Einloggen für alle mit offenem Deckel, die nicht in der Gilde und keine Freunde sind.

Durchlass: Von Leuten ohne `CanTalk` kommen auf `GPHN4` nur `^E:%w+:%d+:%d+:%w+:T[QRC]:` und `K:` durch, und nur bei `Deckel.Open(sender)`. Die Prüfung auf Blockierte steht davor und bleibt dort.

- [ ] **Step 1: Tests schreiben**

```lua
["erlassen kommt nach"]          -- a hat +50, b ist offline, a erlässt; b kommt wieder: beide 0
["verlorener letzter Zug"]       -- nur der Sieger hat gebucht: beide zeigen 50 und 0, Due 0 auf beiden Seiten; Verlierer Accept: beide einig
["Kampf hält alles fest"]        -- lock vor dem Aufgeben, 5 Minuten, lock aus: beide einig auf 50, nichts verschwunden
["nichts wächst von selbst"]     -- 200 zufällige Paare (b, o) und je drei Vergleiche: |b| wird auf keiner Seite größer
["kein Endlosgespräch"]          -- bei bleibender Abweichung in 10 Minuten höchstens 6 Deckel-Nachrichten
["nicht mehr in der Gilde"]      -- Freundschaft weg, Gilde verschieden, 50 offen: Vergleich klappt, Chat und Einladung kommen nicht durch
["blockiert"]                    -- b blockiert a: keine Antwort, nichts ändert sich
["Unfug"]                        -- TQ/TR mit "x", "1e99", "0.5", falscher Nummer: übergangen
```

- [ ] **Step 2: scheitern sehen, bauen, grün, Commit** „Deckel vergleichen"

### Task 9: Handel mitzählen

**Files:**
- Create: `Trade.lua`, `tests/t_handel.lua`
- Modify: `Core.lua` (`ns.UnitFull(unit)` aus dem Code in `PLAYER_LOGIN` herausziehen und dort benutzen)

**Interfaces:**
- Produces: `ns.Trade.api = { give = GetPlayerTradeMoney, get = GetTargetTradeMoney, who = fn }` (austauschbar für den Testmodus), `ns.Trade.now = { who, give, get, counts, iPay } | nil`, `ns.Trade.Feed(ereignis, ...)`, `ns.Trade.Count(an)`, `ns.Trade.Busy(name)`; Signal `TRADE()` bei jeder Änderung.

Regeln: Beträge werden bei `TRADE_MONEY_CHANGED` und `PLAYER_TRADE_MONEY` gelesen und bei `TRADE_ACCEPT_UPDATE` mit mindestens einer 1 festgehalten; das Schließen liest nicht mehr neu. Gebucht wird genau einmal, 2 s nachdem `UI_INFO_MESSAGE` den Text `ERR_TRADE_COMPLETE` gebracht hat, auch wenn das Fenster bis zu 5 s vorher zuging. Ein neuer Handel verwirft alles Alte. Es zählt das Gold des Schuldners, das des anderen wird nicht gegengerechnet. Geheime Werte (`ns.Secret`) gelten als unbekannt, dann wird nichts gebucht und ein Hinweis erscheint. `TC` schickt nur der Zahlende; es gilt für den laufenden Handel und bis zu 10 s im Voraus.

- [ ] **Step 1: Tests schreiben**

```lua
["erst fertig, dann zu"] ["erst zu, dann fertig"]  -- beide Reihenfolgen: 100 von 150 gezählt, auf beiden Clients gleich
["Fenster geht zweimal zu"]                        -- einmal gebucht
["abgebrochen nach Annahme"]                       -- zu, 6 s nichts, dann Handel mit Dritten abgeschlossen: Deckel unverändert
["Betrag nach Annahme geändert"]                   -- es zählt der zuletzt angenommene
["zählt nicht"]                                    -- Schuldner nimmt Häkchen weg: beide unverändert; Gläubiger ruft Count(false): wirkungslos
["mehr als offen"]                                 -- 200 bei 150 offen: beide 0
["Fremder ohne Deckel"]                            -- kein Eintrag, kein Fehler
["Name in zwei Teilen"]                            -- UnitName liefert "Thor", "Gal": gefunden als "Thor Gal"
```

- [ ] **Step 2: scheitern sehen, bauen, grün, Commit** „Handel mitzählen"

### Task 10: Oberfläche für den Einsatz

**Files:**
- Create: `UI_Gold.lua`
- Modify: `UI_Games.lua` (`buildIdle`, `buildTable`, `buildResult`), `UI_Chat.lua:360-393`, `UI_Phone.lua:266-325` (Banner), `UI_More.lua` (Einstellungen)

**Interfaces:**
- Produces: `UI.StakeRow(parent, w) -> r` mit `r:Get() -> einsatz | nil`, `r:Off()`; `UI.AskGold(inv)`; `UI.BuildGold()` (Aufruf in `ns.CreateUI` nach `UI.BuildMore`).

- [ ] **Step 1: Einsatzzeile:** Häkchen „Um Gold", Zahlenfeld (`SetNumeric`, sechs Stellen), „Gold". Aus bei jedem `OnShow`, Betrag aus `goldLast`. Angehakt mit unlesbarem Betrag: Feld rot, `Get` liefert `false`, und es wird nicht eingeladen.
- [ ] **Step 2: Startseite.** Neue Höhen: Zeile bei -362 (30 hoch), „Gegner suchen" -396 (42), „Kontakte"/„Üben" -444 (34), „Im großen Fenster" -481 (26). Bei `flug` und `schiff` bleibt alles, wie es ist. Mit Einsatz heißt der Knopf „Suchen um 50 Gold".
- [ ] **Step 3: Chat.** Zeile über dem Raster, Fenster dafür 34 höher. Spiele, die nicht um Gold gehen, sind dann blass und nicht anklickbar. Der Text der Einladung enthält den Betrag.
- [ ] **Step 4: Einladung.** Banner und `UI.AskGold` (Blatt mit `UI.Sheet`): „Thorgal fordert dich", darunter groß „Vier gewinnt um 50 Gold", Knöpfe „Annehmen" und „Ablehnen", darunter der offene Deckel mit dieser Person. Beide rufen `ns.Accept(id, true)`. `ASKGOLD` öffnet das Blatt.
- [ ] **Step 5: Partie und Ergebnis.** Einsatz unter dem „VS". Ergebnis: „50 Gold kommen auf den Deckel" mit „Thorgal schuldet dir jetzt 150 Gold" oder umgekehrt. Revanche heißt „Revanche um 50 Gold".
- [ ] **Step 6: Einstellungen.** Fünfter Reiter „Gold": Schalter „Goldspiele erlauben", Auswahl „Höchsteinsatz" 10, 25, 50, 100, 250, 500, 1000, 5000. Reiterschrift passt in 1/5 der Breite.
- [ ] **Step 7: Einmaliger Hinweis** vor der ersten eigenen Gold-Einladung oder Annahme (`goldTold`): „Das Addon zählt nur mit. Gold wechselt erst, wenn ihr handelt. Was offen ist, steht auf dem Deckel."
- [ ] **Step 8: Syntax sauber, Tests grün, Commit** „Einsatz in der Oberfläche"

### Task 11: Deckel-Seite und Handelsfenster

**Files:**
- Modify: `UI_Gold.lua`, `UI_Phone.lua:11-19,152-196` (Seite `deckel` als vierte in `apps`, `show = 4`), `UI_Apps.lua` (Kachel, `buildHome`), `Style.lua` (Symbol `deckel`, in `NOFILE`), `Core.lua` (Hilfetext)

- [ ] **Step 1: Seite.** Oben „Du bekommst 150 Gold" und „Du schuldest 40 Gold". Liste mit `UI.Scroller`: Bild, Name, Betrag; grün „schuldet dir", rot „du schuldest". Weichen die Zahlen ab, steht darunter „Du: 100, Thorgal: 50". Leer: „Alles bezahlt." `/handy deckel` öffnet sie.
- [ ] **Step 2: Karte je Person.** Verlauf mit Datum, „3 Goldspiele ohne Ergebnis" ab 1. Für Gläubiger: Betragsfeld (vorbelegt mit dem ganzen Betrag), „Bezahlt" und „Erlassen", beide mit Rückfrage. Bei `CanAccept`: „50 Gold bestätigen" mit Rückfrage.
- [ ] **Step 3: Leiste** an `TradeFrame`, unten angesetzt, nur wenn `Deckel.Open` und `Due ~= 0`. Drei Zeilen und Häkchen nach Abschnitt 7 des Entwurfs. Beim Gläubiger ist das Häkchen nur Anzeige. Sie nimmt keine Klicks des Handelsfensters weg und verändert es nicht.
- [ ] **Step 4: Syntax sauber, Tests grün, Commit** „Deckel-Seite und Handelsfenster"

### Task 12: Testmodus

**Files:**
- Create: `Probe.lua`, `UI_Probe.lua`, `tests/t_probe.lua`
- Modify: `Net.lua` (`reliable`, `ns.SendCtl`, `ns.CanTalk`), `Core.lua` (`/handy goldtest`), `Match.lua` (`on.M`: Prüfsumme bei Testpartien überspringen)

**Interfaces:**
- Produces: `ns.Probe2 = { NAME = "Testgobbo", on = bool }` mit `Start()`, `Stop()`, `Receive(cmd, ...)`, `Challenge(game, mode, stake)`, `Say(kupfer)` (welchen Stand er beim Vergleich nennt), `Trade(kupferEr, kupferIch, abschluss)`, `mood` = `"play" | "no" | "gone"`. (`ns.Probe` ist in `Net.lua` schon vergeben.)

- [ ] **Step 1: Tests schreiben**

```lua
["keine Nachricht verlässt den Rechner"] -- alles einmal durchspielen: der Bus sieht nichts an "Testgobbo" und keinen Ruf, der ihn nennt
["ganze Partie um Gold"]                 -- jedes Spiel aus ns.GOLD endet mit Buchung im Testdeckel
["echter Deckel unberührt"]              -- ns.Mine().tab vorher und nachher gleich, Bestenliste und Duelle ebenso
["Abweichung"]                           -- Say(100 Gold) bei -50: Differs meldet -100
["Handel"]                               -- 150 offen, Trade(0, 100, true): 50 offen; Trade(0, 100, false): unverändert
["aufräumen"]                            -- Stop: kein Eintrag in players, matches, incoming, chats; nichts davon in den gespeicherten Daten
```

- [ ] **Step 2: scheitern sehen, dann bauen.** Einziger Abzweig ist `reliable`: Geht es an `NAME`, landet der Text bei `Probe2.Receive`. Der gespielte Gegner zieht mit `ns.Rules[game].bot(m)` und antwortet nach 0,5 bis 1,2 s über die echten Empfangswege. `Deckel.Store("Testgobbo")` liefert eine Tabelle, die nur bis zum Schließen lebt. Summen auf der Deckel-Seite lassen ihn aus.
- [ ] **Step 3: Fenster** „Testmodus: hier fließt kein Gold": Spiel, Einsatz, „Er fordert mich", „Ich fordere ihn"; Verhalten „spielt mit", „lehnt ab", „verschwindet"; „Er nennt einen anderen Stand"; ein gespieltes Handelsfenster mit zwei Beträgen, „Abschließen" und „Abbrechen", darunter dieselbe Leiste wie am echten. Überall steht „Test" am Namen.
- [ ] **Step 4: Tests grün, Commit** „Testmodus"

**Prüfung im Spiel, Stufe 2** (zusammenführen, WoW neu starten): `/handy goldtest`. Herausfordern und annehmen, gewinnen, verlieren, aufgeben, Gegner verschwinden lassen. Deckel-Seite ansehen, Teilbetrag erlassen, Abweichung bestätigen. Gespielten Handel abschließen und abbrechen. Mit einem beliebigen Spieler ein echtes Handelsfenster öffnen: Ohne Deckel erscheint nichts.

---

# Stufe 3: Glücksspiele

### Task 13: Regeln und sofortige Buchung

**Files:**
- Create: `Gamble.lua`, `tests/t_glueck.lua`
- Modify: `Core.lua` (`ns.PLAY` = `ns.GAMES` und danach `"hoch", "tod", "muenze"`; Namen, Varianten, Symbole), `Match.lua` (Schleifen über `ns.PLAY`, `ns.MyRating`)

**Interfaces:**
- Produces: `ns.GAMBLE = { hoch = true, tod = true, muenze = true }` (auch in `ns.GOLD`), `ns.MyRating(game)` (1000 bei Glücksspielen), `ns.Gamble.Plan(game, mode, key) -> { first = "h"|"g", win = "h"|"g", steps = { { who = "h"|"g", v = wert | { a, b }, max } } }`, `ns.Rules.hoch|tod|muenze`, `m.fate` (Ergebnis aus meiner Sicht, 1 oder -1, nur mit Gold).
- Varianten: `hoch` `1` „Ein Würfel", `2` „Zwei Würfel"; `tod` `100` „Ab 100", `1000` „Ab 1000"; `muenze` `1` „Ein Wurf", `3` „Bester aus drei".
- Zug: `w`, wahlweise mit Wurfrichtung dahinter (`w-45.30`). Der Wert kommt immer aus dem Plan.

`h` ist der Einladende, beim Münzwurf hat er Kopf (1). `Fair.Int(key, 1, 2)` bestimmt `first`, Wurf k nimmt die Zahlen `10 + 2k` und `11 + 2k`.

- [ ] **Step 1: Tests schreiben**

```lua
["Pläne sind richtig"]            -- 5000 Schlüssel je Variante: hoch endet mit ungleicher Summe, davor nur Gleichstände; tod endet mit genau einer 1,
                                  -- max ist der vorige Wert, Verlierer ist der Werfer; muenze 3 endet bei zwei Siegen
["keiner ist im Vorteil"]         -- 20000 Schlüssel je Variante: h gewinnt 48 bis 52 Prozent
["sofort gebucht"]                -- nach dem Start, vor dem ersten Wurf: beide Deckel zeigen das Ergebnis des Plans
["Aufgeben und Trennen ändern nichts"] -- danach F, G, Reload: Deckel bleibt, void bleibt 0
["Annehmender verschwindet vor dem Start"] -- b:Reload() nach GA, vor GS: b holt beim nächsten Treffen nach, beide einig, genau eine Buchung
["Nachholen mit falscher Zahl"]   -- keine Buchung bei b
["kein Start"]                    -- a schickt nie GS: b hat void == 1 und keine Schuld
["Bestenliste bleibt gleich"]     -- Datensatz (pack) und Duelle unverändert, 1.0 liest ihn
["ohne Gold und gegen Gobbo"]     -- spielbar, keine Buchung
["1.0 als Gegner"]                -- Hinweis "braucht dafür Stammtisch 1.1", keine Nachricht
```

- [ ] **Step 2: scheitern sehen, dann bauen.** Glücksspiele starten ohne „Wer fängt an?". `finish` nimmt bei `m.fate` immer dieses Ergebnis und bucht nicht noch einmal. Merken: Der Annehmende speichert vor `GA` `ns.Mine().late[id] = { from, game, mode, stake, hash, num, t }`, der Einladende beim Start `ns.Mine().tell[id] = { to, secret, t }`. `GK` löscht `tell`, eine geprüfte Aufdeckung löscht `late`. Bei `CAMEONLINE` geht `GS` erneut raus. Beides verfällt nach 14 Tagen. Die Schleifen in `Match.lua` (Zeilen 511, 558, 574, 585, 704, 720, 727) laufen über `ns.PLAY`.
- [ ] **Step 3: grün, Commit** „Regeln der Glücksspiele"

### Task 14: Bretter der Glücksspiele

**Files:**
- Create: `UI_Gamble.lua`
- Modify: `UI_Games.lua` (Schleifen über `ns.PLAY`, `UI.PROPS`, `UI.HINT`, `WINART`, Startseite ohne Punkte), `UI_Phone.lua:14,16,155,229`, `UI_Chat.lua:310,371`, `UI_Lists.lua:213-222,252`, `UI_Apps.lua:63,67`, `UI_Art.lua` (`TOK`: `tod`, `kopf`, `zahl`), `Style.lua` (`ns.ICONS`), `UI_Probe.lua`

**Interfaces:**
- Consumes: Tisch aus Task 3, `info` aus `ns.Rules`: `{ v, max, time, aim }`.
- Produces: `UI.Boards.hoch`, `.tod`, `.muenze` mit `Reset(m)`, `Place(m, wer, info)`, `Refresh(m)`, `Prompt(m)`.

- [ ] **Step 1: Raster.** Kacheln der Spieleseite: 15 in fünf Reihen, Höhe 77, Abstand 6. Spielauswahl im Chat: vier Reihen. `UI_Lists.lua:45` (Filter der Bestenliste) bleibt bei `ns.GAMES`.
- [ ] **Step 2: Hoher Wurf.** Tisch 268 x 288, eigene Würfel links, die des Gegners rechts, Summen darunter, Schütteln wie bei Kniffel.
- [ ] **Step 3: Todeswurf.** Große Zahl, die in 0,9 s herunterrattert und langsamer wird, darüber „1 bis 73", die 1 mit `UI.Shake` und Klang `lose`. Klick oder Halten und Loslassen; beim Halten zittert die Zahl.
- [ ] **Step 4: Münzwurf.** Münze dreht sich 1,1 s (Breite über Kosinus, Bild wechselt), fällt mit Klang `gem`. Unter den Namen steht „Kopf" und „Zahl", beim Besten aus drei der Stand.
- [ ] **Step 5: Startseite.** Statt Punkten steht dort der offene Deckel. „Üben" startet ohne Frage nach der Stärke.
- [ ] **Step 6: Syntax sauber, Tests grün, Commit** „Glücksspiele in der Oberfläche"

**Prüfung im Spiel, Stufe 3** (zusammenführen, WoW neu starten): Jedes Glücksspiel in jeder Variante gegen Gobbo und im Testmodus mit Einsatz. Prüfen, dass Anzeige und Deckel übereinstimmen und alle Kacheln und Namen auf ihre Seite passen.

---

# Stufe 4: Fertigstellen

### Task 15: Version 1.1.0

**Files:**
- Modify: `Core.lua:4`, `Stammtisch.toc` (Version, Beschreibung), `LIESMICH.txt`, `UI_Welcome.lua:9` („Elf Spiele", dazu ein Satz zu Gold und Deckel)
- Create: `tools/pack.py`

- [ ] **Step 1:** Version `1.1.0`. LIESMICH: Schütteln, Goldspiele, Deckel, Handel, Glücksspiele, `/handy deckel`, `/handy goldtest`; dazu „Das Addon bewegt kein Gold, es zählt nur mit." und „Goldspiele brauchen auf beiden Seiten Version 1.1."
- [ ] **Step 2:** `tools/pack.py` baut `dist/Stammtisch-1.1.0.zip` aus `Stammtisch/` (Dateien der TOC, `Stammtisch.toc`, `Bindings.xml`, `LIESMICH.txt`, `Fonts`, `Sounds`, `Textures`) und dem Nachbarordner `Stammtisch_Bilder/`. Es bricht ab, wenn eine Datei der TOC fehlt.
- [ ] **Step 3: Prüfen**

Run: `lua5.1 tests/run.lua && python3 -I tools/pack.py && python3 -I -m zipfile -l dist/Stammtisch-1.1.0.zip | grep -cE 'docs/|tests/|tools/|\.worktrees|\.git'`
Expected: `N ok, 0 Fehler`, danach `0`.

- [ ] **Step 4: Commit** „Stammtisch 1.1.0" und Tag `v1.1.0`. Verteilen macht der Besitzer selbst.
