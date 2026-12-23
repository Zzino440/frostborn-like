"""Finitura di un capo (skill asset-outfit, passo 5): dal glb del capo al file di prova nel gioco, con i controlli.

    python tools/finish_wear.py <capo.glb> wear_<capo>_<outfit> [--v NN]

1. taglio della parte coperta (`split_wear.py`, solo torso e braghe: slot dal .tres);
2. copia in assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb
   (NN = la versione dopo l'ultima; --v NN riscrive quella versione, per i giri di uno stesso candidato non approvato);
3. import di Godot, `.import` col bone_map e texture_map_mode=1 come gli altri capi, secondo import;
4. `wear_male` del .tres sul file nuovo (stampa la versione di prima, per tornare indietro);
5. WEAR (wear_check.py, slot e hides dal .tres) e CHECK (check_character.gd).
Dopo: l'utente ricarica il progetto in Godot.
"""
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
sys.stderr.reconfigure(encoding="utf-8")
ROOT = Path(__file__).resolve().parent.parent
BLENDER = r"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"
GODOT = r"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe"
BODY = ROOT / "art/blender/characters/char_body_base_male_v10.blend"
SLOTS = ["head", "chest", "hands", "legs", "feet", "back"]  # ItemData.Slot, stesso ordine
SUBRES = """_subresources={
"nodes": {
"PATH:Armature/Skeleton3D": {
"retarget/bone_map": Resource("res://assets/characters/human/animations/humanpack_bone_map.tres")
}
}
}
"""

args = sys.argv[1:]
src, item = Path(args[0]).resolve(), args[1]
outfit = item.split("_")[-1]
tres = ROOT / f"data/items/wear/{item}.tres"
text = tres.read_text(encoding="utf-8")
m = re.search(r"^slot = (\d)", text, re.M)
slot = SLOTS[int(m.group(1))] if m else "chest"  # default di ItemData
m = re.search(r"^hides = PackedStringArray\((.*)\)", text, re.M)
hides = [h.strip().strip('"') for h in m.group(1).split(",")] if m and m.group(1) else []

dest_dir = ROOT / f"assets/items/wear/{outfit}"
dest_dir.mkdir(parents=True, exist_ok=True)
if "--v" in args:
    v = int(args[args.index("--v") + 1])
else:
    found = [int(p.stem[-2:]) for p in dest_dir.glob(f"{item}_male_model_v[0-9][0-9].glb")]
    v = max(found, default=0) + 1
dest = dest_dir / f"{item}_male_model_v{v:02d}.glb"
if dest.exists() and subprocess.run(["git", "ls-files", "--error-unmatch", str(dest)], cwd=ROOT,
                                   capture_output=True).returncode == 0:
    sys.exit(f"FINISH errore: {dest.name} è su git (approvato): non si riscrive, usa una versione nuova")
print(f"FINISH {item}: slot {slot}, hides {hides}, -> {dest.relative_to(ROOT)}")


def run(cmd, timeout=600):
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
                       timeout=timeout)
    return r.stdout + r.stderr


# 1. taglio
if slot in ("chest", "legs"):
    cut = src.with_name(src.stem + "_cut.glb")
    out = run([BLENDER, "--background", "--factory-startup", "--python", "tools/blender/split_wear.py", "--",
               str(src), str(cut), "--slot", slot])
    print("\n".join(l for l in out.splitlines() if l.startswith("SPLIT")) or out[-2000:])
    if not cut.exists():
        sys.exit("FINISH errore: taglio non riuscito")
    src = cut

# 2. copia
shutil.copyfile(src, dest)

# 3. import, bone_map, import di nuovo
run([GODOT, "--headless", "--path", ".", "--import"])
imp = dest.with_name(dest.name + ".import")
t = imp.read_text(encoding="utf-8")
t = re.sub(r"_subresources=\{.*?\n(?=gltf/naming_version)", SUBRES, t, flags=re.S)
t = t.replace("gltf/texture_map_mode=0", "gltf/texture_map_mode=1")
imp.write_text(t, encoding="utf-8")
run([GODOT, "--headless", "--path", ".", "--import"])
if "retarget/bone_map" not in imp.read_text(encoding="utf-8"):
    sys.exit("FINISH errore: bone_map tolto da Godot nel .import")

# 4. .tres
m = re.search(r'path="(res://assets/items/wear/[^"]+\.(?:glb|tscn))"', text)
new = "res://" + dest.relative_to(ROOT).as_posix()
if m:
    print(f"FINISH .tres: prima {m.group(1)}")
    tres.write_text(text.replace(m.group(1), new), encoding="utf-8")
    print(f"FINISH .tres: ora {new}")
else:
    print(f"FINISH .tres: nessun wear_male, collegalo a mano a {new}")

# 5. controlli
out = run([BLENDER, "--background", str(BODY), "--python", "tools/blender/wear_check.py", "--", str(dest),
           "--slot", slot] + (["--hides", ",".join(hides)] if hides else []))
print("\n".join(l for l in out.splitlines() if l.startswith(("WEAR", "  !", "  ✗"))))
out = run([GODOT, "--headless", "--path", ".", "--script", "tools/godot/check_character.gd"], timeout=60)
print("\n".join(l for l in out.splitlines() if "CHECK" in l or "ERR" in l) or out[-1500:])
print("FINISH: l'utente ricarica il progetto in Godot (Progetto → Ricarica progetto corrente)")
