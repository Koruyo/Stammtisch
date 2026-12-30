# Bauplan: drei Taktikspiele (1.5)

**Spec:** `docs/superpowers/specs/2026-12-30-drei-taktikspiele-design.md`. Ausführung in dieser Sitzung, Test zuerst, Zweig `gold`.

## Schnittstellen
`Geheim.lua` (nach Round3.lua, vor Arena.lua): `K.SEALED[spiel] = { codes, cut, time, first, show, text(s) -> Liste, resolve(s,t), sealed(s,t)?, line(s,i,v,max,t)?, later(s,max)?, limit(s)?, skip(s,j,t)? }`.
Stand: `s.stage`, `s.due`, `s.plan`, `s.part`, `s.luck`, `s.nr`, `s.idle`. Funktionen: `K.Sealed(X)` baut `entry/kick/gone`, `K.NextPlan(s,t)`, `K:Plan`, `K:Stamp`, `K.Codes`, `K.SealParts(game, code)`, `K.SealMark`.
Spiel je Datei: `Spur.lua` (`K.SpurFly`, `K.SpurPlan`), `Rallye.lua` (`K.RallyeRun`, `K.RallyePlan`), `Becher.lua` (`K.BecherDice`, `K.BecherMove`, `K:Bid`, `K:Liar`).
Tische: `UI_Spur.lua`, `UI_Rallye.lua`, `UI_Becher.lua` nach dem Muster `V.big.arena`.

## Schritte
1. Geheim.lua aus der Arena herauslösen, Arena-Tests unverändert grün.
2. Spur: Regeln (t_spur), Funk (t_spurnetz), Tisch (t_spurui), Bilder.
3. Rallye: ebenso.
4. Becher: ebenso.
5. Auswahlseite für zwölf Spiele, Texte, LIESMICH, Version 1.5.0, t_paket.
6. Bilder nd/hl/on, Zufallsrunden (gross.lua um die drei Spiele erweitert), unabhängige Prüfung, Übernahme.

## Darauf besonders achten
Ladebildschirm in jeder Stufe, Gehen mitten im Ansagen, 1.4 und 1.5 zusammen in der Arena, zwanzig Leute auf dem kleinen Feld, Maus außerhalb losgelassen, Handy zu beim Ziehen.
