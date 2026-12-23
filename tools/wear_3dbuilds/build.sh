#!/usr/bin/env bash
# Forma: dal disegno (gen_hunter.py, o quello indicato) agli STL dei capi, col costruttore di 3D Builds. Dalla radice del progetto:
# bash tools/wear_3dbuilds/build.sh <cartella di lavoro> [gen_hunter_leather.py]
# La cartella di lavoro (fuori dal progetto) contiene artifact-type/, preso dall'artefatto (README). Foto e STL escono lì.
set -u
HERE="$(cd "$(dirname "$0")" && pwd -W)"; SCULPT="$(pwd -W)/art/wear_bases/hunter/sculpt"; GEN="${2:-gen_hunter.py}"; cd "$1" || exit 1; mkdir -p project
cad() { node artifact-type/cli.mjs project "$@" 2>&1; }
[ -f project/body.stl.txt ] || cad --import "$SCULPT/body.stl"
D=2.8 python "$HERE/$GEN" project "$SCULPT/body.json"
cad --picture look.png --view iso,front,back,left | grep -E "ERROR|OVERLAP|Fault"
python "$HERE/ray.py" w "$SCULPT/body.stl"; T=coat; [ -f project/coat.part.txt ] || T=shirt,vest; cad --probe trousers,sleeves,$T,boots,gloves:r.txt >/dev/null; python "$HERE/ray.py" r
P=$(sed -n 's/.*part("\(.*\)\.part").*/\1/p' project/main.asm.txt | grep -v mannequin)
printf '%s\n' $P | xargs -P 6 -I{} node artifact-type/cli.mjs project --only {}.part.txt --stl {}.stl 2>&1 | grep ERROR; python "$HERE/mesh.py" $P
