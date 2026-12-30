#!/bin/sh
# Alle Tests gleichzeitig, jeder Test ein eigener Lauf. Rückgabewert 0 nur, wenn alles fehlerfrei ist und jeder Test gelaufen ist.
# Vier Kerne bleiben frei. Mit "zeit" als erstem Wort kommen die langsamsten Tests dazu.
D=$(mktemp -d)
N=$(lua5.1 tests/run.lua "" zahl)
P=$(($(nproc) - 4)); [ "$P" -lt 2 ] && P=2
export D N
[ "$1" = zeit ] && export ZEIT=1
seq 1 "$N" | xargs -P "$P" -I{} sh -c 'lua5.1 tests/run.lua "" "{}/$N" > "$D/{}.out" 2>&1; echo $? > "$D/{}.rc"'
cat "$D"/*.out | grep -A6 'FEHLER\|lua5.1:'
R=$(cat "$D"/*.out | awk '/ ok, [0-9]+ Fehler$/ { a += $1; b += $3 } END { print a + 0, b + 0 }')
echo "${R% *} ok, ${R#* } Fehler"
[ "$1" = zeit ] && grep -h '^ZEIT' "$D"/*.out | sort -k2 -rn | head -8
bad=$(cat "$D"/*.rc | grep -vc '^0$')
rm -r "$D"
[ "$bad" -eq 0 ] && [ "$((${R% *} + ${R#* }))" -eq "$N" ]
