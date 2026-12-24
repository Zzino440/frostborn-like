#!/usr/bin/env bash
# C'è posto sul PC per un lavoro pesante (prove, foto in gioco, Blender)? Regola dell'utente del 2026-12-24: sessioni e agenti si
# regolano da soli; se il PC è carico ci si ferma e si riparte quando gli altri hanno finito.
#
#   tools/godot/pc_room.sh               una riga con CPU e RAM libera; esce con 0 se c'è posto, con 1 se no
#   tools/godot/pc_room.sh --wait 600    aspetta che ci sia posto, al massimo tanti secondi
#
# Mai in una pipe (`pc_room.sh | tail -1 && prova`): l'esito diventa quello di tail e la prova parte lo stesso.
set -u
MAX_CPU=75        # % già occupata
MIN_GB=5          # GB di RAM liberi: una prova di Godot ne prende quasi uno
LIMIT=0
[ "${1:-}" = --wait ] && LIMIT="${2:-600}"
while :; do
	read -r _ u n s i _ </proc/stat
	sleep 2
	read -r _ u2 n2 s2 i2 _ </proc/stat
	busy=$((u2 + n2 + s2 - u - n - s))
	cpu=$((100 * busy / (busy + i2 - i + 1)))
	gb=$(awk '/^Mem(Free|Available)/ {free = $2} END {print int(free / 1048576)}' /proc/meminfo)
	if [ "$cpu" -lt "$MAX_CPU" ] && [ "$gb" -ge "$MIN_GB" ]; then
		echo "C'è posto: CPU $cpu%, RAM libera $gb GB"
		exit 0
	fi
	if [ "$SECONDS" -ge "$LIMIT" ]; then
		echo "PC carico, aspetta: CPU $cpu%, RAM libera $gb GB"
		exit 1
	fi
	sleep 5
done
