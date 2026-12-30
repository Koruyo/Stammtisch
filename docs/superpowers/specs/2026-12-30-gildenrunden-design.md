# Gildenrunden ohne Gruppe (1.6)

Wunsch: „bau es für die gilde auch ohne gruppe ein, nur zum spaß musst halt sagen dass es dann kein roll gibt". **(E)** = eigene Entscheidung.

## Was man sieht
- Auf der Seite „Runde" wählt man „Meine Gruppe" oder „Meine Gilde". Bei der Gilde gibt es keinen Einsatz, dafür steht dort: nur zum Spaß, das Addon würfelt, kein /roll.
- Alle zwölf Gruppenspiele gehen auch in der Gilde. Alle brauchen 1.6.
- Eingeladen wird, wer aus der Gilde gerade mit Addon online ist. Wer das nicht will, schaltet es in den Einstellungen ab. **(E)** Kein Text im Gildenchat, keine Zeile im privaten Chat.
- Hinweis auf „kein /roll" steht in Auswahl, Einladung und Warteraum.
- Um Gold geht es nie: weder beim Eröffnen noch bei einer Einladung von außen.

## Wie es rechnet
- Statt des Chats führt der Gastgeber eine nummerierte Liste (`Kette.lua`). Mitspieler schicken Wünsche („eine Zahl bis max"), sein Addon würfelt, hängt die Zeile an und verteilt sie. Alle rechnen daraus denselben Stand wie bisher aus dem Chat.
- Uhrzeiten kommen vom Gastgeber und stehen in der Liste. Dadurch entscheidet jeder Client auch Fristen gleich.
- Fehlt jemandem eine Zeile, fragt er nach. Wünsche werden wiederholt, bis sie in der Liste stehen, abwechselnd geflüstert und über die Gilde.
- Eigener Nachrichtenkanal, damit Partien und Chat nicht warten müssen.

## Weggehen
- Wer neu lädt oder 90 Sekunden stumm ist, gilt als gegangen. Das trägt der Gastgeber in die Liste ein.
- Geht der Gastgeber aus der Runde, würfelt sein Addon weiter, solange er online ist. **(E)** Lädt er neu oder ist er weg, endet die Runde ohne Sieger.

## Grenzen
- Der Gastgeber könnte mit einem veränderten Addon schummeln. Darum nur zum Spaß.
