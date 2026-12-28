"""I .glb di un outfit in playground/model_review/candidate_wear/ (fuori da git), con import sulle ossa del gioco e ItemData di prova: nel viewer sono l'outfit candidato.
to_godot.py <cartella dei .glb> [nome dei file, nome nel viewer]; i capi si leggono da items.json accanto ai .glb (outfit_export.py), senza è la base hunter."""
import json, os, re, shutil, subprocess, sys
from pathlib import Path
import fur_godot
SRC=Path(sys.argv[1]); SET,ID=sys.argv[2:4] or ("hunter","hunterbase"); ROOT=Path.cwd(); OUT=ROOT/"playground/model_review/candidate_wear"; OUT.mkdir(parents=True,exist_ok=True)
GODOT=os.environ.get("GODOT",r"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe")      # fuori dal PC (sessione cloud): GODOT=<eseguibile>
SUBRES=re.search(r'SUBRES = """(.*?)"""',(ROOT/"tools/finish_wear.py").read_text(encoding="utf-8"),re.S).group(1)
SLOTS=("head","chest","hands","legs","feet","back")                          # ItemData.Slot
ITEMS=json.loads((SRC/"items.json").read_text(encoding="utf-8")) if (SRC/"items.json").exists() else {"coat":dict(slot="chest",hides="torso,upperarm,waist",name="casacca"),"bracers":dict(slot="hands",hides="hands,sleeve_end",name="guanti"),"trousers":dict(slot="legs",hides="pelvis,thigh,shin",name="braghe"),"boots":dict(slot="feet",hides="feet,leg_end",name="stivali")}
for n in ITEMS: shutil.copyfile(SRC/f"wear_{n}_{SET}.glb",OUT/f"wear_{n}_{SET}.glb")
FUR={n:fur_godot.name(OUT/f"wear_{n}_{SET}.glb") for n in ITEMS}
for f in {*FUR.values()}-{None}: fur_godot.place(f,OUT,ROOT)
imp=lambda: subprocess.run([GODOT,"--headless","--path",".","--import"],cwd=ROOT,capture_output=True,text=True,encoding="utf-8",errors="replace",timeout=600)
imp()
for n in ITEMS:
    p=OUT/f"wear_{n}_{SET}.glb.import"; t=p.read_text(encoding="utf-8"); sub=fur_godot.link(SUBRES,FUR[n],OUT,ROOT) if FUR[n] else SUBRES
    p.write_text(re.sub(r"_subresources=\{.*?\n(?=gltf/naming_version)",lambda m:sub,t,flags=re.S),encoding="utf-8")
imp()
for n,x in ITEMS.items():
    assert "retarget/bone_map" in (OUT/f"wear_{n}_{SET}.glb.import").read_text(encoding="utf-8"),n
    (OUT/f"wear_{n}_{ID}.tres").write_text(f'''[gd_resource type="Resource" script_class="ItemData" format=3]

[ext_resource type="Script" path="res://game/items/item_data.gd" id="1"]
[ext_resource type="PackedScene" path="res://playground/model_review/candidate_wear/wear_{n}_{SET}.glb" id="2"]

[resource]
script = ExtResource("1")
id = &"wear_{n}_{ID}"
kind = 3
display_name = "[candidata] {x["name"]} {ID}"
slot = {SLOTS.index(x["slot"])}
wear_male = ExtResource("2")
hides = PackedStringArray({", ".join(json.dumps(h) for h in x["hides"].split(","))})
''',encoding="utf-8",newline="\n")
print("GODOT",sorted(x.name for x in OUT.iterdir()))
