#!/usr/bin/env bash
# Lancia Godot con la finestra sul secondo schermo, dietro a tutte le altre e senza prendere il focus: per gli screenshot e le
# prove di Claude, che altrimenti coprono quello a cui l'utente sta lavorando. Stessi argomenti di Godot:
#
#   tools/godot/godot_bg.sh --path . --resolution 1608x720 --script tools/godot/ui_shot.gd -- Hud C:/foto.png
#   timeout 120 tools/godot/godot_bg.sh --path . res://playground/character_viewer/character_viewer.tscn -- --shot=C:/foto.png
#
# Lavora sul progetto in cui sta questo script. Per la durata del lancio crea `override.cfg` nella radice (ignorato da git): la
# finestra parte ridotta a icona e background/background_window.gd la apre in fondo. Un F5 dell'utente nel frattempo resta normale.
# Parte senza audio (richiesta dell'utente del 2026-12-22); per sentirlo: GODOT_AUDIO=WASAPI davanti al comando. E senza sincronia
# verticale: a schermo spento o bloccato Windows darebbe 4 fotogrammi al secondo e le foto non finirebbero mai.
# Con --headless non serve (nessuna finestra). Su Linux e in cloud lancia Godot e basta.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [ -z "${GODOT:-}" ]; then
	if command -v godot >/dev/null 2>&1; then
		GODOT=godot
	else
		GODOT="/z/Zzino/Programs/Game Dev/Godot_v4.7.2-stable_win64.exe/Godot_Game_Engine_4.7.2_console.exe"
	fi
fi
case "$(uname -s)" in MINGW* | MSYS*) ;; *) exec "$GODOT" "$@" ;; esac

HERE="$ROOT/tools/godot/background"
TOOL="$ROOT/.godot/background_window.exe"
RUNS="$ROOT/.godot/background_runs"
mkdir -p "$RUNS"
if [ ! -f "$TOOL" ] || [ "$HERE/background_window.cs" -nt "$TOOL" ]; then
	/c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe -nologo -target:winexe -out:"$(cygpath -w "$TOOL")" \
		"$(cygpath -w "$HERE/background_window.cs")" || exit 1
fi

# L'ultimo lancio ancora aperto toglie override.cfg (possono essercene più d'uno insieme).
finish() {
	rm -f "$RUNS/$$"
	for run in "$RUNS"/*; do
		[ -e "$run" ] || continue
		kill -0 "$(basename "$run")" 2>/dev/null && return
		rm -f "$run"
	done
	rm -f "$ROOT/override.cfg"
}
trap finish EXIT
trap 'kill "$PID" 2>/dev/null; exit 143' TERM INT
touch "$RUNS/$$"
cp "$HERE/override.cfg.txt" "$ROOT/override.cfg"
GODOT_BACKGROUND=1 "$GODOT" --audio-driver "${GODOT_AUDIO:-Dummy}" --disable-vsync "$@" &
PID=$!
wait "$PID"
