#!/usr/bin/env bash
# Outfit sopra una base: dalle sculture ai capi pesati, provati e colorati, coi controlli WEAR, fino ai candidati nel viewer.
# La prova nei gesti (prova.png) viene prima del colore, che è il passo lungo: se un capo si buca ci si ferma lì.
# Dalla radice del progetto: bash tools/wear_3dbuilds/outfit.sh <outfit> [da quale passo: low|uv|weights|test|bake|paint|export]
# <outfit> = nome di outfit_<outfit>.py (pezzi, capi, colori). Escono in WORK di quel file (solo in locale): low.blend, work.blend, prova.png, tex/, glb/, glb/cut/.
set -u
HERE="$(cd "$(dirname "$0")" && pwd -W)"; B="/z/Zzino/Programs/Game Dev/Blender/blender.exe"; O="$1"; FROM="${2:-low}"; V10=art/blender/characters/char_body_base_male_v10.blend; export PYTHONIOENCODING=utf-8
cfg() { sed -nE "s/.*\\b$1=\"([^\"]+)\".*/\\1/p" "$HERE/outfit_$O.py" | head -1; }
ID="$(cfg ID)"; WORK="$(cfg WORK)"; STEPS="low uv weights test bake paint export"; on=0
go() { "$B" --background --factory-startup --python "$HERE/outfit_$1.py" -- "$O" ${2:-} 2>&1 | grep -E "^(LOW|ITEM|UV|BAKE|WEIGHTS|TEST|EXPORT)|VUOTO|Error|Traceback|File \""; }
for s in $STEPS; do
  [ "$s" = "$FROM" ] && on=1; [ $on = 1 ] || continue
  case $s in
    bake) for i in $(grep -oE '^"[a-z_]+":dict\(slot' "$HERE/outfit_$O.py" | cut -d'"' -f2); do go bake $i & done; wait;;      # un processo per capo
    paint) python "$HERE/paint_$O.py" || exit 1;;
    *) go $s;;
  esac
done
G="$WORK/glb"; cp "$G"/*_"$ID".glb "$G/cut/"
for x in "coat chest" "trousers legs"; do set -- $x; "$B" --background --factory-startup --python tools/blender/split_wear.py -- "$G/wear_$1_$ID.glb" "$G/cut/wear_$1_$ID.glb" --slot $2 2>&1 | grep -E "SPLIT|Error|Traceback"; done
python - "$G/cut/items.json" <<'PY' | tr -d '\r' | while read -r k slot hides; do "$B" --background "$V10" --python tools/blender/wear_check.py -- "$G/cut/wear_${k}_$ID.glb" --slot $slot --hides $hides 2>&1 < /dev/null | grep -E "^WEAR|^  !|^  ✗|Error|Traceback"; done
import json, sys
for k, x in json.load(open(sys.argv[1])).items(): print(k, x["slot"], x["hides"])
PY
python "$HERE/to_godot.py" "$G/cut" "$ID" "$ID"
