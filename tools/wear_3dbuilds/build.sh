#!/usr/bin/env bash
# Forma: da gen_hunter.py agli STL dei capi, col costruttore di 3D Builds. Dalla radice del progetto: bash tools/wear_3dbuilds/build.sh <cartella di lavoro>
# La cartella di lavoro (fuori dal progetto) contiene artifact-type/, preso dall'artefatto (README). Foto e STL escono lì.
set -u
HERE="$(cd "$(dirname "$0")" && pwd -W)"; SCULPT="$(pwd -W)/art/wear_bases/hunter/sculpt"; cd "$1" || exit 1; mkdir -p project
cad() { node artifact-type/cli.mjs project "$@" 2>&1; }
[ -f project/body.stl.txt ] || cad --import "$SCULPT/body.stl"
D=2.8 python "$HERE/gen_hunter.py" project "$SCULPT/body.json"
cad --picture look.png --view iso,front,back,left | grep -E "ERROR|OVERLAP|Fault"
python "$HERE/ray.py" w "$SCULPT/body.stl"; cad --probe trousers,sleeves,coat,boots,gloves:r.txt >/dev/null; python "$HERE/ray.py" r
for b in coat sleeves trousers boots gloves; do cad --stl $b.stl --body $b | grep ERROR; done; python "$HERE/mesh.py"
