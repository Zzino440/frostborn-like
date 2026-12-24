"""Pelo dei capi in Godot: un materiale ritagliato solo (<outfit>_fur.tres con l'atlante di make_fur_atlas.py) per tutti i capi dell'outfit, accanto ai loro .glb.
Nel .glb c'è solo il nome del materiale (outfit_export.py); lo collegano to_godot.py (candidati) e finish_wear.py (gioco)."""
import json, re, shutil, struct
from pathlib import Path
ATLAS=Path(__file__).resolve().parents[2]/"art/wear_bases/fur/fur_color.png"
IMPORT={"compress/mode":"2","mipmaps/generate":"true","process/fix_alpha_border":"true","detect_3d/compress_to":"0"}
def name(glb):
    """nome del materiale del pelo in un .glb, None se il capo non ne ha"""
    b=Path(glb).read_bytes(); return next((m["name"] for m in json.loads(b[20:20+struct.unpack("<I",b[12:16])[0]]).get("materials",[]) if m["name"].endswith("_fur")),None)
def place(fur,out,root):
    """materiale e atlante in `out` (prima dell'import); un materiale già lì resta com'è. L'atlante è quello del progetto, o quello dell'outfit se in art/wear_bases/fur/ c'è <outfit>_fur_color.png"""
    png=out/(fur+"_color.png"); own=ATLAS.with_name(png.name); shutil.copyfile(own if own.exists() else ATLAS,png); res="res://"+out.relative_to(root).as_posix(); tres=out/(fur+".tres")
    if not tres.exists(): tres.write_text(f'''[gd_resource type="StandardMaterial3D" format=3]

[ext_resource type="Texture2D" path="{res}/{png.name}" id="1"]

[resource]
resource_name = "{fur}"
transparency = 2
alpha_scissor_threshold = 0.4
alpha_antialiasing_mode = 1
cull_mode = 2
vertex_color_use_as_albedo = true
albedo_color = Color(0.95, 0.9, 0.84, 1)
albedo_texture = ExtResource("1")
roughness = 0.95
''',encoding="utf-8",newline="\n")
def link(subres,fur,out,root):
    """dopo il primo import: atlante compresso per la GPU, e `_subresources` del capo col materiale esterno"""
    p=out/(fur+"_color.png.import"); t=p.read_text(encoding="utf-8")
    for k,v in IMPORT.items(): t=re.sub(rf"^{k}=.*$",f"{k}={v}",t,flags=re.M)
    p.write_text(t,encoding="utf-8"); res="res://"+(out/(fur+".tres")).relative_to(root).as_posix()
    return subres.replace("_subresources={\n",'_subresources={\n"materials": {\n"%s": {\n"use_external/enabled": true,\n"use_external/fallback_path": "%s",\n"use_external/path": "%s"\n}\n},\n'%(fur,res,res),1)
