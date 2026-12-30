#!/usr/bin/env bash
# Foto, filmati e misure degli alberi dentro il gioco vero, senza toccare il salvataggio (tree_shot.gd).
#   bash tools/trees/shots/shots.sh <cosa> <cartella di uscita, percorso Windows> [opzioni]
#   row    l'albero di confronto e le forme della specie, dalla camera di gioco
#   close  piede, centro e cima da vicino, e l'attacco delle fronde ai rami
#   low    tronchi a terra: dalla camera di gioco, da vicino e di fianco (--gap=metri fra l'uno e l'altro)
#   notch  tacca ai tre colpi, ceppo appena tagliato e ceppo di un salvataggio       (--near=1.7 metri)
#   map    la terra com'è, dove gli alberi sono più fitti   (--n=3 --only=tree_fir · --near=3: il piede dei primi n alberi, da vicino)
#   wind   filmato: aria calma, raffica, calma                                        (--near)
#   chop   filmato: il PG abbatte l'albero   (--from=<gradi, da dove taglia> --look=<forma> --mirror --yaw=<giro> --only=30,300
#          --frames=420 · --near=3.2 --nx --ny --nz camera ferma sul ceppo · --walk=<fotogramma> --wx --wz il PG va lì)
#   cost   millisecondi di GPU di 40 alberi per tipo, a turno (il numero di «vuoto» si toglie dagli altri)
#   cover  metri quadri di suolo che ogni albero nasconde dalla camera di gioco
# Per tutti: --atmosphere=snowfall --snow=0.7 (poca neve 0.4; bufera: blizzard 1.0), rain, night, sunset · --place=base ·
#            --tree=<scena della specie> --today=<scena di confronto> · --at=x,z (dove, se lì c'è un masso)
set -u
WHAT=$1; OUT=$2; shift 2
cd "$(dirname "$0")/../../.."
bash tools/godot/pc_room.sh --wait 600 || exit 1
mkdir -p "$OUT"
shoot() { local limit=$1; shift; timeout "$limit" bash tools/godot/godot_bg.sh --path . --resolution 1608x720 "$@" 2>&1 | grep "COPRE\|COSTO\|ERROR\|WARNING: Zona" | grep -v "still in use"; }
G="--script tools/trees/shots/tree_shot.gd -- --mode=$WHAT"
FIR=res://assets/environment/trees/fir/tree_fir
case $WHAT in
	row | close | low | notch | map) shoot 150 $G --out="$OUT" "$@" ;;
	cost)  shoot 260 $G --out="$OUT" "$@" ;;
	cover) shoot 90 --script tools/trees/shots/cover.gd -- "${1:-res://game/world/tree_pine/tree_pine.tscn,${FIR}_a_model_v01.glb,${FIR}_b_model_v01.glb,${FIR}_c_model_v01.glb}" ;;
	wind | chop)
		mkdir -p "$OUT/$WHAT"
		shoot 260 --fixed-fps 30 $G --out="$OUT/$WHAT" "$@"
		[ -f "$OUT/$WHAT/f0001.jpg" ] && ffmpeg -y -loglevel error -framerate 30 -i "$OUT/$WHAT/f%04d.jpg" -c:v libx264 -crf 21 -pix_fmt yuv420p "$OUT/$WHAT.mp4" ;;
	*)     echo "row, close, low, notch, map, wind, chop, cost o cover"; exit 1 ;;
esac
ls "$OUT"
