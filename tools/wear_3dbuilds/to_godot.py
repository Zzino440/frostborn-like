"""I quattro .glb in playground/model_review/candidate_wear/ (fuori da git), con import sulle ossa del gioco e ItemData di prova: nel viewer sono l'outfit «hunterbase»."""
import re, shutil, subprocess, sys
from pathlib import Path
SRC=Path(sys.argv[1]); ROOT=Path.cwd(); OUT=ROOT/"playground/model_review/candidate_wear"; OUT.mkdir(parents=True,exist_ok=True)
GODOT=r"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe"
SUBRES=re.search(r'SUBRES = """(.*?)"""',(ROOT/"tools/finish_wear.py").read_text(encoding="utf-8"),re.S).group(1)
ITEMS={"coat":(1,'"torso", "upperarm", "waist"',"casacca"),"bracers":(2,'"hands", "sleeve_end"',"guanti"),"trousers":(3,'"pelvis", "thigh", "shin"',"braghe"),"boots":(4,'"feet", "leg_end"',"stivali")}
for n in ITEMS: shutil.copyfile(SRC/f"wear_{n}_hunter.glb",OUT/f"wear_{n}_hunter.glb")
imp=lambda: subprocess.run([GODOT,"--headless","--path",".","--import"],cwd=ROOT,capture_output=True,text=True,encoding="utf-8",errors="replace",timeout=600)
imp()
for n in ITEMS:
    p=OUT/f"wear_{n}_hunter.glb.import"; t=p.read_text(encoding="utf-8")
    p.write_text(re.sub(r"_subresources=\{.*?\n(?=gltf/naming_version)",lambda m:SUBRES,t,flags=re.S),encoding="utf-8")
imp()
for n,(slot,hides,name) in ITEMS.items():
    assert "retarget/bone_map" in (OUT/f"wear_{n}_hunter.glb.import").read_text(encoding="utf-8"),n
    (OUT/f"wear_{n}_hunterbase.tres").write_text(f'''[gd_resource type="Resource" script_class="ItemData" format=3]

[ext_resource type="Script" path="res://game/items/item_data.gd" id="1"]
[ext_resource type="PackedScene" path="res://playground/model_review/candidate_wear/wear_{n}_hunter.glb" id="2"]

[resource]
script = ExtResource("1")
id = &"wear_{n}_hunterbase"
kind = 3
display_name = "[candidata] {name} cacciatore"
slot = {slot}
wear_male = ExtResource("2")
hides = PackedStringArray({hides})
''',encoding="utf-8",newline="\n")
print("GODOT",sorted(x.name for x in OUT.iterdir()))
