#!/usr/bin/env bash
# Misura le prestazioni sul telefono collegato (USB, debug USB attivo) con la sonda game/systems/debug/perf_probe.gd.
# Uso (Git Bash, dalla radice del progetto): tools/godot/probe_android.sh [vk|gl] [world_map | "barrow smith nameless"]
#   world_map = misura la mappa del mondo (sonda: _world_map_steps) invece della mappa di gioco; barrow, barrow_off, barrow_play =
#   tumuli e cripte (sonda: _barrows).
#   place_dark_wood = una terra; "moments dark_wood" = i momenti che possono scattare fuori dai tumuli (sonda: _map_steps, _moments).
#   giro = tutte le terre sempre uguali, col costo di ogni passaggio della GPU e i FPS al limite di 60; "giro base dark_wood:rain" =
#   solo quelle, la seconda sotto la pioggia (sonda: _tour). È la prova da rifare uguale prima e dopo un'ottimizzazione.
#   PRONTO=1 davanti = l'APK è già quello esportato l'ultima volta: per le serie dopo la prima, senza rifare l'export.
#   vk = renderer del progetto (Mobile, Vulkan); gl = esporta una variante Compatibility (OpenGL) senza toccare il progetto.
# Esporta l'APK di debug, riavvia adb (l'export lo spegne), installa, attiva la sonda, avvia il gioco, salva gli
# screenshot chiesti dalla sonda e stampa le righe PERF. Alla fine toglie il file che attiva la sonda.
# Le prove si scelgono nella lista `steps` di perf_probe.gd. Regole e storico: docs/optimization.md.
set -u
cd "$(dirname "$0")/../.."
MODE="${1:-vk}"
A="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
P=com.example.frostbornlike
OUT="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/../frostborn-like-builds/android"   # la stessa anche da un worktree
APK="$OUT/frostborn-like-$MODE.apk"
SHOTS="$OUT/probe"; mkdir -p "$SHOTS"

if [ "${PRONTO:-}" != 1 ]; then
BAK="$(mktemp)"; cp project.godot "$BAK"
PRESETS="$(mktemp)"; cp export_presets.cfg "$PRESETS"
# Senza vsync (Swappy è già spento nel progetto, 2026-12-14): con il vsync i FPS restano agganciati a 120/n e la GPU rallenta
# per riempire l'attesa, e prove diverse danno tutte lo stesso tempo (docs/optimization.md)
sed -i 's|^\[display\]|&\n\nwindow/vsync/vsync_mode=0|' project.godot
[ "$MODE" = gl ] && sed -i 's|^renderer/rendering_method="mobile"|&\nrenderer/rendering_method.mobile="gl_compatibility"|' project.godot
# I tempi della GPU passaggio per passaggio, e terre sempre uguali (righe «PERF passi», modo `giro`)
sed -i 's|^command_line/extra_args=.*|command_line/extra_args="--gpu-profile -- --seed=7"|' export_presets.cfg
bash tools/godot/export_android.sh "$APK" 2>&1 | grep -E "Parse Error|Failed to load script|^MANCA|^APK"; DONE=${PIPESTATUS[0]}
cp "$BAK" project.godot; cp "$PRESETS" export_presets.cfg; rm -f "$BAK" "$PRESETS"
[ "$DONE" = 0 ] || { echo "Export fallito: niente da installare"; exit 1; }
fi

"$A" kill-server >/dev/null 2>&1; "$A" start-server >/dev/null 2>&1
timeout 30 "$A" wait-for-device || { echo "Telefono non trovato: cavo, debug USB, autorizzazione sul telefono"; exit 1; }
"$A" install -r "$APK" | tail -1
heat() { echo "batteria a $("$A" shell dumpsys battery | tr -d '\r' | awk '/temperature/ {print $2 / 10}') gradi"; }   # caldo = numeri falsi
heat
# FRESCO=1: come appena installato, senza la grafica già preparata (shader e pipeline); i salvataggi restano
[ "${FRESCO:-}" = 1 ] && "$A" shell "run-as $P rm -rf files/shader_cache files/vulkan"
"$A" shell "run-as $P sh -c 'mkdir -p files; echo ${2:-} > files/perf_probe'"
"$A" shell am force-stop $P; "$A" logcat -G 16M; "$A" logcat -c   # registro grande: col piccolo le prime righe PERF si perdono
"$A" shell monkey -p $P -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1

taken=""
for _ in $(seq 1 400); do
  sleep 2
  L=$("$A" logcat -d -s godot:V)
  for t in $(echo "$L" | grep -oE "PERF screenshot [a-z0-9_]+" | awk '{print $3}'); do
    case " $taken " in *" $t "*) ;; *) sleep 1; "$A" exec-out screencap -p > "$SHOTS/$MODE-$t.png"; taken="$taken $t"; echo "screenshot $SHOTS/$MODE-$t.png";; esac
  done
  echo "$L" | grep -q "PERF fine" && break
  echo "$L" | grep -qE "SCRIPT ERROR|Parse Error" && break
done
"$A" logcat -d -s godot:V | grep -E "PERF|PICCO|SCRIPT ERROR|Parse Error|OpenGL API|Vulkan [0-9]" | grep -v "PERF screenshot" | sed -E 's/^.*godot\s*:\s*//'
heat
"$A" shell run-as $P rm -f files/perf_probe
