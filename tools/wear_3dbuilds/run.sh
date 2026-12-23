#!/usr/bin/env bash
# Dalla scultura (art/wear_bases/hunter/sculpt/) ai quattro capi pesati, coi controlli WEAR, fino ai candidati nel viewer (outfit «hunterbase»).
# Dalla radice del progetto: bash tools/wear_3dbuilds/run.sh [da quale passo: shell|reduce|uv|bake|paint|weights|export]
# Escono in art/blender/items/wear/hunter/ (solo in locale): work.blend, glb/ = capi interi, glb/cut/ = tagliati alle giunture come in gioco.
set -u
HERE="$(cd "$(dirname "$0")" && pwd -W)"; B="/z/Zzino/Programs/Game Dev/Blender/blender.exe"; FROM="${1:-shell}"; OUT=art/blender/items/wear/hunter/glb; mkdir -p "$OUT/cut"
V10=art/blender/characters/char_body_base_male_v10.blend
go() { "$B" --background --factory-startup --python "$HERE/$1.py" -- "$OUT" 2>&1 | grep -E "^(HEAL|UNFOLD|LOW|UV|BAKE|SKIN|WEIGHTS|EXPORT|SHELL|SPLIT)|FORO|AGO|Error|Traceback|File \"" ; }
case "$FROM" in shell) go shell;; esac
case "$FROM" in shell|reduce) go reduce;; esac
case "$FROM" in shell|reduce|uv) go uv;; esac
case "$FROM" in shell|reduce|uv|bake) go bake;; esac
case "$FROM" in shell|reduce|uv|bake|paint) PYTHONIOENCODING=utf-8 python "$HERE/paint_hunter.py" || exit 1;; esac
case "$FROM" in shell|reduce|uv|weights) go weights;; esac
go export
for x in "coat chest" "trousers legs"; do set -- $x; "$B" --background --factory-startup --python tools/blender/split_wear.py -- "$OUT/wear_$1_hunter.glb" "$OUT/cut/wear_$1_hunter.glb" --slot $2 2>&1 | grep -E "SPLIT|Error|Traceback"; done
cp "$OUT/wear_boots_hunter.glb" "$OUT/wear_bracers_hunter.glb" "$OUT/cut/"
for x in "coat chest torso,upperarm,waist" "trousers legs pelvis,thigh,shin" "boots feet feet,leg_end" "bracers hands hands,sleeve_end"; do set -- $x; "$B" --background "$V10" --python tools/blender/wear_check.py -- "$OUT/cut/wear_$1_hunter.glb" --slot $2 --hides $3 2>&1 | grep -E "^WEAR|^  !|^  ✗|Error|Traceback"; done
python "$HERE/to_godot.py" "$OUT/cut"
