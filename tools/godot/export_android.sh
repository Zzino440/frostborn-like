#!/usr/bin/env bash
# Esporta l'APK Android di debug (preset "Android") senza gli asset che il gioco non cita.
# Uso (Git Bash, dalla radice del progetto): tools/godot/export_android.sh [percorso.apk]
#
# Esporta tutte le risorse tranne:
#  - playground/ (scene di prova);
#  - modelli e suoni in assets/ che nessun file del gioco cita (per percorso o uid), insieme alle
#    texture estratte dal modello (stesso prefisso del file: <modello>_*) se nessuno usa nemmeno quelle, e icone non citate.
# Le esclusioni si ricalcolano a ogni export: una risorsa che il gioco inizia a usare torna da sola.
# Le cartelle lette per percorso (data/items/, terrain_data/) non vengono mai toccate.
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="Z:/Zzino/Programs/Game Dev/Godot_v4.7.2-stable_win64.exe/Godot_Game_Engine_4.7.2_console.exe"
OUT="${1:-../frostborn-like-builds/android/frostborn-like.apk}"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# Testo in cui un file del gioco può citare un asset (non playground, sorgenti, doc, tool, preset).
find . \( -path ./.godot -o -path ./art -o -path ./playground -o -path ./comfy -o -path ./tools -o -path ./docs \) -prune \
  -o -type f \( -name '*.tscn' -o -name '*.tres' -o -name '*.gd' -o -name 'project.godot' -o -name '*.gdextension' -o -name '*.gdshader' \) \
  -print0 | xargs -0 cat > "$TMP/refs.txt"

cited() {  # $1 = file in assets/: citato per percorso o per uid?
  grep -qF "res://$1" "$TMP/refs.txt" && return 0
  local uid; uid=$(grep -m1 -oE 'uid://[a-z0-9]+' "$1.import" 2>/dev/null || true)
  [ -n "$uid" ] && grep -qF "$uid\"" "$TMP/refs.txt"
}

EXCL="playground/*"
while read -r f; do
  cited "$f" && continue
  case "$f" in
    *.glb|*.obj|*.fbx)
      if grep -qF "res://${f%.*}_" "$TMP/refs.txt"; then   # un materiale usa ancora le sue texture: via solo il modello
        EXCL="$EXCL, $f"
      else
        EXCL="$EXCL, ${f%.*}*"                             # modello + sue texture estratte
      fi ;;
    *) EXCL="$EXCL, $f" ;;
  esac
done < <(find assets -type f \( -name '*.glb' -o -name '*.obj' -o -name '*.fbx' -o -name '*.ogg' -o -name '*.wav' -o -name '*_icon_v*.png' \) | sort)

sed -i -E 's|^export_filter=.*|export_filter="all_resources"|; /^export_files=/d; s|^include_filter=.*|include_filter=""|' export_presets.cfg
sed -i -E "s|^exclude_filter=.*|exclude_filter=\"$EXCL\"|" export_presets.cfg
# Vibrazione dei colpi (Haptics): senza il permesso il telefono non vibra e non dice niente.
if grep -q '^permissions/vibrate=' export_presets.cfg; then
  sed -i -E 's|^permissions/vibrate=.*|permissions/vibrate=true|' export_presets.cfg
else
  sed -i -E 's|^(\[preset\.[0-9]+\.options\])$|\1\n\npermissions/vibrate=true|' export_presets.cfg
fi
grep -q '^permissions/vibrate=true' export_presets.cfg || echo "ATTENZIONE: permesso di vibrazione non acceso in export_presets.cfg"
echo "Esclusi: $(echo "$EXCL" | tr ',' '\n' | wc -l) voci"

mkdir -p "$(dirname "$OUT")"
"$GODOT" --headless --path . --export-debug "Android" "$OUT" 2>&1 | grep -vE '^ADDING:|^\[ *[0-9]+% \]' || true
ls -la "$OUT"
python tools/godot/check_apk.py "$OUT"
