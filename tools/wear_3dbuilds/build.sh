#!/usr/bin/env bash
# Forma: dal disegno (gen_hunter.py, o quello indicato) agli STL dei capi, col costruttore di 3D Builds. Dalla radice del progetto:
# bash tools/wear_3dbuilds/build.sh <cartella di lavoro> [gen_<outfit>.py] [pezzo…]
# La cartella di lavoro (fuori dal progetto) contiene artifact-type/, preso dall'artefatto, e cad.sum, la sua somma di controllo (README). Foto e STL escono lì.
# Un pezzo per volta, tre insieme, solo quelli cambiati: un outfit intero supera il tetto dei passi del costruttore. Coi nomi dei pezzi rifà solo quelli.
set -u
HERE="$(cd "$(dirname "$0")" && pwd -W)"; SCULPT="$(pwd -W)/art/wear_bases/hunter/sculpt"; B="/z/Zzino/Programs/Game Dev/Blender/blender.exe"; GEN="${2:-gen_hunter.py}"; export PYTHONIOENCODING=utf-8 PYTHONUTF8=1 PYTHONHASHSEED=0 PYTHONDONTWRITEBYTECODE=1
cd "$1" || exit 1; mkdir -p project; sha256sum -c --quiet --strict cad.sum || exit 1
[ -f project/manifest.txt ] || echo '{"kernel":3,"assets":1}' > project/manifest.txt      # 3 dalla versione del 2026-12-25 del costruttore (cartella v3/)
[ -f project/body.stl.txt ] || node artifact-type/cli.mjs project --import "$SCULPT/body.stl"
D=2.8 python "$HERE/$GEN" project "$SCULPT/body.json" || exit 1
ALL=$(sed -n 's/.*part("\(.*\)\.part").*/\1/p' project/main.asm.txt | grep -v mannequin); P="${*:3}"
one() {
  grep -q 'body = import("' "project/$1.part.txt" && [ -f "$1.stl" ] && return      # pelo di pelt.py: l'STL lo scrive il generatore
  local h; h=$(grep -v "^  material" "project/$1.part.txt" | sha256sum); [ -f "$1.stl" ] && [ "$(cat "$1.sum" 2>/dev/null)" = "$h" ] && return
  rm -f "$1.sum"; timeout 120 node artifact-type/cli.mjs project --only "$1.part.txt" --stl "$1.stl" < /dev/null > "$1.log" 2>&1 && echo "$h" > "$1.sum" || echo "NON COSTRUITO $1"; grep -E "ERROR|lost" "$1.log" | head -3
}
export -f one; printf '%s\n' ${P:-$ALL} | xargs -P 3 -I{} bash -c 'one {}'
python "$HERE/mesh.py" $ALL > bordi.txt; echo "pezzi $(grep -c 'bordi aperti' bordi.txt), con difetti: $(grep 'bordi aperti' bordi.txt | grep -v 'aperti 0 non-manifold 0 girate 0' || echo nessuno)" &      # dettagli di ogni pezzo in bordi.txt
"$B" --background --factory-startup --python "$HERE/cover.py" -- "$SCULPT/body.stl" $ALL < /dev/null 2>&1 | grep -E "^COPRE|Error|Traceback" &
"$B" --background --factory-startup --python "$HERE/shot.py" -- "$SCULPT/body.stl" look.png . "0,0,0,0,930,1950;180,0,0,0,930,1950;-90,0,0,0,930,1950;35,15,0,0,930,1950" < /dev/null 2>&1 | grep -E "Error|Traceback" & wait
