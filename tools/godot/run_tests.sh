#!/usr/bin/env bash
# Lancia le prove headless del gioco in parallelo e riassume (tutte: ~10 minuti col PC occupato anche da altri).
#
#   tools/godot/run_tests.sh                 tutte: test_*.gd, balance_report.gd, check_character.gd
#   tools/godot/run_tests.sh wolf draugr     solo quelle il cui nome contiene una delle parole
#
# Di norma solo quelle dell'area toccata, anche prima di un commit. Tutte solo se si tocca qualcosa che usano tutti (giocatore,
# nemici, salvataggio) e prima di una versione.
#
#   JOBS=2 tools/godot/run_tests.sh          quante insieme (predefinito: la metà dei core, al massimo 6)
#   GODOT="/percorso/Godot_console.exe" …    eseguibile (predefinito: `godot` nel PATH, poi quello di Windows in CLAUDE.md)
#
# Si regola da sola sul carico del PC (pc_room.sh): prima di ogni prova aspetta che ci sia posto, e gira a priorità bassa.
# Ogni prova è uno script `extends SceneTree` che esce con 0 se passa. I log restano nella cartella stampata alla fine.
# Due copie del progetto (worktree) che le lanciano insieme scrivono nelle stesse cartelle user://test_*: una prova che legge un
# salvataggio può fallire solo per questo. Rilanciala da sola prima di cercare un difetto.
# Dopo aver aggiunto modelli, texture o classi serve prima un import: "$GODOT" --headless --path . --import
set -u
cd "$(dirname "$0")/../.." || exit 2

if [ -z "${GODOT:-}" ]; then
	if command -v godot >/dev/null 2>&1; then
		GODOT=godot
	else
		GODOT="/z/Zzino/Programs/Game Dev/Godot_v4.7.2-stable_win64.exe/Godot_Game_Engine_4.7.2_console.exe"
	fi
fi
JOBS="${JOBS:-$(( ($(nproc 2>/dev/null || echo 8) + 1) / 2 ))}"
[ "$JOBS" -gt 6 ] && JOBS=6
LOGS="$(mktemp -d)"
export GODOT LOGS

run_one() {
	local start end code
	# Una alla volta si guarda se c'è posto e si parte: la prossima vede già il peso di questa. Dopo tre minuti si parte comunque.
	until mkdir "$LOGS/_gate" 2>/dev/null; do sleep 0.3; done
	bash tools/godot/pc_room.sh --wait 180 >/dev/null
	start=$(date +%s)
	local pace="--fixed-fps 60"
	[ "$1" = test_sound_keeper ] && pace="--max-fps 60"   # l'audio conta i secondi veri: questa va a velocità vera
	timeout 170 nice -n 10 "$GODOT" --headless $pace --path . --script "tools/godot/$1.gd" >"$LOGS/$1.log" 2>&1 &
	local pid=$!
	sleep 1   # pc_room.sh misura due secondi: basta perché la prossima veda questa
	rmdir "$LOGS/_gate"
	# Un errore dentro `_run` ferma la prova senza chiudere Godot: inutile aspettare il tempo massimo.
	while kill -0 "$pid" 2>/dev/null; do
		sleep 1
		if grep -qE -A1 "^SCRIPT ERROR" "$LOGS/$1.log" && grep -A1 "^SCRIPT ERROR" "$LOGS/$1.log" | grep -q "at: _run (res://tools/"; then
			sleep 2
			kill "$pid" 2>/dev/null
			break
		fi
	done
	wait "$pid"
	code=$?
	end=$(date +%s)
	# Uno script che non si compila esce con 0 senza aver provato niente: per noi è fallito.
	if grep -qE "^SCRIPT ERROR: (Parse|Compile) Error|Failed to load script" "$LOGS/$1.log"; then code=99; fi
	# Un errore a metà di una funzione ne salta il resto, e la prova può passare lo stesso: per noi è fallita.
	if [ "$code" = 0 ] && grep -q "^SCRIPT ERROR" "$LOGS/$1.log"; then code=98; fi
	printf '%s %s %s\n' "$code" "$((end - start))" "$1" >>"$LOGS/_results"
}
export -f run_one

LIST=$(ls tools/godot/test_*.gd tools/godot/balance_report.gd tools/godot/check_character.gd | xargs -n1 basename | sed 's/\.gd$//')
if [ $# -gt 0 ]; then
	PATTERN=$(IFS='|'; echo "$*")
	LIST=$(printf '%s\n' "$LIST" | grep -E "$PATTERN")
fi
[ -z "$LIST" ] && { echo "Nessuna prova con quel nome"; exit 2; }

printf '%s\n' "$LIST" | xargs -P "$JOBS" -I{} bash -c 'run_one {}'

FAILED=$(awk '$1 != 0 {print $3}' "$LOGS/_results" | sort)
for name in $FAILED; do
	echo "== FALLITA $name (uscita $(awk -v n="$name" '$3 == n {print $1}' "$LOGS/_results"))"
	grep -vE '^$|^Godot Engine|^ +at: |ObjectDB instances|resources still in use|^WARNING: Copia' "$LOGS/$name.log" | tail -12 | cut -c1-240
done
TOTAL=$(wc -l <"$LOGS/_results")
BAD=$(printf '%s' "$FAILED" | grep -c . || true)
echo "PROVE: $((TOTAL - BAD)) passate, $BAD fallite su $TOTAL   (più lenta: $(sort -k2 -n "$LOGS/_results" | tail -1 | awk '{print $3" "$2" s"}'); log in $LOGS)"
[ "$BAD" -eq 0 ]
