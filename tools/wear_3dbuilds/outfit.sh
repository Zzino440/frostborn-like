#!/usr/bin/env bash
# Outfit sopra una base: dalle sculture ai capi pesati, provati e colorati, coi controlli WEAR, fino ai candidati nel viewer.
# La prova nei gesti (prova.png) viene prima del colore, che è il passo lungo: se un capo si buca ci si ferma lì.
# Dalla radice del progetto: bash tools/wear_3dbuilds/outfit.sh <outfit> [da quale passo: low|uv|weights|test|bake|paint|export]
# Outfit scolpito da script (c'è tools/sculpt/<outfit>.py, come seer): forma, UV e colore escono insieme, i passi sono sculpt|weights|test|export.
# <outfit> = nome di outfit_<outfit>.py (pezzi, capi, colori). Escono in WORK di quel file (solo in locale): low.blend, work.blend, prova.png, tex/, glb/, glb/cut/.
# I passi divisi per capo vanno tre capi insieme: di più la memoria (32 GB) non li regge.
set -u
# Fuori dal PC: BLENDER=tools/blender/bpy_run.py e GODOT=<eseguibile>.
HERE="$(cd "$(dirname "$0")" && { pwd -W 2>/dev/null || pwd; })"; B="${BLENDER:-/z/Zzino/Programs/Game Dev/Blender/blender.exe}"; O="$1"; V10=art/blender/characters/char_body_base_male_v10.blend; export PYTHONIOENCODING=utf-8 PYTHONDONTWRITEBYTECODE=1
export FROSTBORN_ROOT="${FROSTBORN_ROOT:-$(pwd -W 2>/dev/null || pwd)}"
cfg() { sed -nE "s/.*\\b$1=\"([^\"]+)\".*/\\1/p" "$HERE/outfit_$O.py" | head -1; }
ID="$(cfg ID)"; WORK="$(cfg WORK)"; G="$WORK/glb"; CAPI=$(grep -oE '^"[a-z_]+":dict\(slot' "$HERE/outfit_$O.py" | cut -d'"' -f2); STEPS="low uv weights test bake paint export"; [ -f tools/sculpt/$O.py ] && STEPS="sculpt weights test export"; FROM="${2:-${STEPS%% *}}"; on=0
go() { timeout 600 "$B" --background --factory-startup --python "$HERE/outfit_$1.py" -- "$O" "${@:2}" < /dev/null 2>&1 | grep -E "^(LOW|ITEM|UV|BAKE|WEIGHTS|TEST|SKIN|EXPORT)|VUOTO|Error|Traceback|File \""; }
taglia() { timeout 100 "$B" --background --factory-startup --python tools/blender/split_wear.py -- "$G/wear_$1_$ID.glb" "$G/cut/wear_$1_$ID.glb" --slot $2 < /dev/null 2>&1 | grep -E "SPLIT|Error|Traceback"; }
controlla() { timeout 100 "$B" --background "$V10" --python tools/blender/wear_check.py -- "$G/cut/wear_$1_$ID.glb" --slot $2 --hides $3 < /dev/null 2>&1 | grep -E "^WEAR|^  !|^  ✗|Error|Traceback"; }
export -f go taglia controlla; export HERE B O V10 G ID
three() { xargs -P 3 -I{} bash -c "$1"; }                                    # una riga = un lavoro, tre insieme
for s in $STEPS; do
  [ "$s" = "$FROM" ] && on=1; [ $on = 1 ] || continue; t=$SECONDS
  case $s in
    sculpt) python tools/sculpt/build.py "$O" "$WORK" 1024 || exit 1; go sculpt;;
    low) printf '%s\n' $CAPI | three "go low {} +capo"; go low unisci;;
    test) go test & go skin & wait;;
    bake) printf '%s\n' $CAPI | three "go bake {}";;
    paint) python "$HERE/paint_$O.py" || exit 1;;
    *) go $s;;
  esac
  echo "== $s $((SECONDS-t)) s"
done
t=$SECONDS; cp "$G"/*_"$ID".glb "$G/cut/"; printf '%s\n' "coat chest" "trousers legs" | three "taglia {}"
python -c "import json,sys; [print(k,x['slot'],x['hides']) for k,x in json.load(open(sys.argv[1],encoding='utf-8')).items()]" "$G/cut/items.json" | tr -d '\r' | three "controlla {}"
python "$HERE/to_godot.py" "$G/cut" "$ID" "$ID"; echo "== taglio, WEAR e viewer $((SECONDS-t)) s"
