"""Finitura dei capi (skill asset-outfit, passo 5): dai glb dei capi ai file di prova nel gioco, con i controlli.

    python tools/finish_wear.py <capo.glb> wear_<capo>_<outfit> [<capo.glb> wear_<capo>_<outfit> …] [--v NN]

Più capi si danno insieme: gli import di Godot, la parte lenta, sono due in tutto e non due per capo.
1. taglio della parte coperta (`split_wear.py`, solo torso e braghe: slot dal .tres);
2. copia in assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb
   (NN = la versione dopo l'ultima; --v NN riscrive quella versione, per i giri di uno stesso candidato non approvato);
3. import di Godot, `.import` col bone_map e texture_map_mode=1 come gli altri capi, texture compresse, secondo import; se il capo ha il
   pelo (materiale <outfit>_fur) anche il materiale ritagliato condiviso dell'outfit (`wear_3dbuilds/fur_godot.py`);
4. `wear_male` del .tres sul file nuovo (stampa la versione di prima, per tornare indietro);
5. WEAR (wear_check.py, slot e hides dal .tres) e CHECK (check_character.gd).
Dopo: l'utente ricarica il progetto in Godot.
Fuori dal PC: BLENDER=tools/blender/bpy_run.py e GODOT=<eseguibile>, come in wear_3dbuilds/outfit.sh.
"""
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from types import SimpleNamespace

sys.stdout.reconfigure(encoding="utf-8")
sys.stderr.reconfigure(encoding="utf-8")
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools/wear_3dbuilds"))
import fur_godot
BLENDER = os.environ.get("BLENDER", r"Z:\Zzino\Programs\Game Dev\Blender\blender.exe")
GODOT = os.environ.get("GODOT", r"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe")
os.environ.setdefault("FROSTBORN_ROOT", str(ROOT))   # wear_check.py e wear_lengths.py cercano qui i loro file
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
version = 0
if "--v" in args:
    i = args.index("--v")
    version = int(args[i + 1])
    del args[i:i + 2]


def run(cmd, timeout=600):
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
                       timeout=timeout)
    return r.stdout + r.stderr


def piece(src, item):
    p = SimpleNamespace(src=Path(src).resolve(), tres=ROOT / f"data/items/wear/{item}.tres")
    p.text = p.tres.read_text(encoding="utf-8")
    m = re.search(r"^slot = (\d)", p.text, re.M)
    p.slot = SLOTS[int(m.group(1))] if m else "chest"  # default di ItemData
    m = re.search(r"^hides = PackedStringArray\((.*)\)", p.text, re.M)
    p.hides = [h.strip().strip('"') for h in m.group(1).split(",")] if m and m.group(1) else []
    p.dir = ROOT / f"assets/items/wear/{item.split('_')[-1]}"
    p.dir.mkdir(parents=True, exist_ok=True)
    found = [int(f.stem[-2:]) for f in p.dir.glob(f"{item}_male_model_v[0-9][0-9].glb")]
    p.dest = p.dir / f"{item}_male_model_v{version or max(found, default=0) + 1:02d}.glb"
    if p.dest.exists() and subprocess.run(["git", "ls-files", "--error-unmatch", str(p.dest)], cwd=ROOT,
                                          capture_output=True).returncode == 0:
        sys.exit(f"FINISH errore: {p.dest.name} è su git (approvato): non si riscrive, usa una versione nuova")
    print(f"FINISH {item}: slot {p.slot}, hides {p.hides}, -> {p.dest.relative_to(ROOT)}")
    return p


def cut(p):
    glb = p.src.with_name(p.src.stem + "_cut.glb")
    out = run([BLENDER, "--background", "--factory-startup", "--python", "tools/blender/split_wear.py", "--",
               str(p.src), str(glb), "--slot", p.slot])
    print("\n".join(l for l in out.splitlines() if l.startswith("SPLIT")) or out[-2000:])
    if not glb.exists():
        sys.exit(f"FINISH errore: taglio di {p.src.name} non riuscito")
    p.src = glb


def compress(folder, stem):
    """texture del capo compresse per la scheda grafica (un quarto della memoria video): da sé Godot lo fa solo quando
    l'editor le vede in 3D, e un import da riga di comando non ci passa mai"""
    for imp in folder.glob(stem + "_*.import"):
        t = imp.read_text(encoding="utf-8")
        for key, value in {"compress/mode": 2, "compress/normal_map": int("_normal." in imp.name), "roughness/mode": 1,
                           "detect_3d/compress_to": 0}.items():
            t = re.sub(rf"^{key}=.*$", f"{key}={value}", t, flags=re.M)
        imp.write_text(t, encoding="utf-8")


def check(p):
    out = run([BLENDER, "--background", str(BODY), "--python", "tools/blender/wear_check.py", "--", str(p.dest),
               "--slot", p.slot] + (["--hides", ",".join(p.hides)] if p.hides else []))
    print("\n".join(l for l in out.splitlines() if l.startswith(("WEAR", "  !", "  ✗"))) or f"WEAR errore: {p.dest.name}\n{out[-1500:]}")


pieces = [piece(src, item) for src, item in zip(args[::2], args[1::2])]
pool = ThreadPoolExecutor(3)

# 1. taglio
list(pool.map(cut, [p for p in pieces if p.slot in ("chest", "legs")]))

# 2. copia
for p in pieces:
    shutil.copyfile(p.src, p.dest)
    p.fur = fur_godot.name(p.dest)
    if p.fur:
        fur_godot.place(p.fur, p.dir, ROOT)

# 3. import, bone_map, import di nuovo
run([GODOT, "--headless", "--path", ".", "--import"])
for p in pieces:
    imp = p.dest.with_name(p.dest.name + ".import")
    t = imp.read_text(encoding="utf-8")
    subres = fur_godot.link(SUBRES, p.fur, p.dir, ROOT) if p.fur else SUBRES
    t = re.sub(r"_subresources=\{.*?\n(?=gltf/naming_version)", lambda _: subres, t, flags=re.S)
    t = t.replace("gltf/texture_map_mode=0", "gltf/texture_map_mode=1")
    imp.write_text(t, encoding="utf-8")
    compress(p.dir, p.dest.stem)
run([GODOT, "--headless", "--path", ".", "--import"])

# 4. .tres
for p in pieces:
    if "retarget/bone_map" not in p.dest.with_name(p.dest.name + ".import").read_text(encoding="utf-8"):
        sys.exit(f"FINISH errore: bone_map tolto da Godot nel .import di {p.dest.name}")
    m = re.search(r'path="(res://assets/items/wear/[^"]+\.(?:glb|tscn))"', p.text)
    new = "res://" + p.dest.relative_to(ROOT).as_posix()
    if m:
        p.tres.write_text(p.text.replace(m.group(1), new), encoding="utf-8")
        print(f"FINISH {p.tres.name}: prima {m.group(1)}, ora {new}")
    else:
        print(f"FINISH {p.tres.name}: nessun wear_male, collegalo a mano a {new}")

# 5. controlli
list(pool.map(check, pieces))
out = run([GODOT, "--headless", "--path", ".", "--script", "tools/godot/check_character.gd"], timeout=60)
print("\n".join(l for l in out.splitlines() if "CHECK" in l or "ERR" in l) or out[-1500:])
print("FINISH: l'utente ricarica il progetto in Godot (Progetto → Ricarica progetto corrente)")
