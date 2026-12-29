#!/bin/sh
# Eine Testdatei, jeder Test ein eigener Lauf, gleichzeitig: sh tests/ein.sh goldui
N=$(lua5.1 tests/run.lua "$1" zahl); P=$(($(nproc) - 4)); [ "$P" -lt 2 ] && P=2
O=$(seq 1 "$N" | xargs -P "$P" -I{} sh -c 'lua5.1 tests/run.lua "'"$1"'" "{}/'"$N"'" 2>&1 | sed "s/^/{}\t/"' | sort -s -n -k1,1 | cut -f2-)
echo "$O" | grep -v '^[01] ok, [01] Fehler$'
echo "$O" | awk '/^[01] ok, [01] Fehler$/ { a += $1; b += $3 } END { print a + 0 " ok, " b + 0 " Fehler von '"$N"'"; exit b > 0 || a != '"$N"' }'
