#!/bin/bash
# Rifà il plastico della mappa del mondo da capo (docs/world.md → «Mappa del mondo» → *Plastico*): rilievo, riprese dei modelli veri,
# luce, texture e mesh in assets/ui/world_map/. Circa due minuti; apre Godot in secondo piano due volte. Poi va rifatto l'import.
#   tools/world_map_bake.sh <cartella di lavoro> [land shoot paint build]   senza passi li fa tutti
# Serve rifarlo se si spostano i luoghi (PLACES in world_map_ground.py). Se cambiano solo i loro modellini in world_map.tscn bastano le
# ombre, senza riprendere gli alberi: land places paint build.
set -e
cd "$(dirname "$0")/.."
work="$1"; shift
steps="${*:-land shoot paint build}"
out=assets/ui/world_map
mkdir -p "$work"
for step in $steps; do
	case $step in
		land) python tools/world_map_ground.py land "$work" ;;
		places) tools/godot/godot_bg.sh --headless --path . --script tools/godot/bake_world_map.gd -- "$work" places | grep "MODELLINI\|ERROR" ;;
		shoot) tools/godot/godot_bg.sh --path . --resolution 640x360 --script tools/godot/bake_world_map.gd -- "$work" shoot | grep "MODELLINI\|CELLE\|ERROR"
			python tools/world_map_ground.py trees "$work" "$out/ui_world_map_trees_v01.png" ;;
		paint) python tools/world_map_ground.py paint "$work" "$out/ui_world_map_color_v03.png" "$out/ui_world_map_grain_v01.png" ;;
		build) tools/godot/godot_bg.sh --path . --resolution 640x360 --script tools/godot/bake_world_map.gd -- "$work" build | grep "SALVATO\|ERROR" ;;
	esac
done
