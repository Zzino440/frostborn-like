"""Mette nel gioco gli alberi fatti da uno script: forme e texture in assets/environment/trees/<cartella>/, import, materiali, scene in
game/world/tree_<cartella>/.
  python tools/trees/into_game.py <cartella dove ha scritto lo script> <script senza .py> [specie]
Lo script della specie ha in fondo GAME = {specie: dict(folder, version, materials, scenes)}: numeri e nomi si cambiano là, poi si rilancia.
  materials: nome -> campi di WOOD o FRONDS che cambiano ("ground" = texture del terreno ai piedi, "tex" = file se non è <nome>.png)
  scenes:    nome -> campi di TREE che cambiano (tronchi a terra: "log"); looks, stump, butt = file .glb della specie, senza tree_ e .glb
  wood_of:   quale materiale del legno prende ogni .glb: pezzo del nome -> materiale; "" = tutti gli altri
Importa in un progetto Godot a parte con gli stessi percorsi: va bene anche con l'editor aperto e con più specie insieme."""
import importlib, os, re, shutil, subprocess, sys, tempfile
from pathlib import Path
HERE = Path(__file__).resolve().parent; ROOT = HERE.parent.parent; sys.path.insert(0, str(HERE))
GODOT = "Z:/Zzino/Programs/Game Dev/Godot_v4.7.2-stable_win64.exe/Godot_Game_Engine_4.7.2_console.exe"
SHADERS = ["game/world/ambience/" + n for n in ("snow.gdshaderinc", "tree_sway.gdshaderinc", "tree_fronds.gdshader", "tree_wood.gdshader")]
GROUND = {0: ("grass/ground_grass_base_albedo_height_v02.png", (0.077, 0.079, 0.033)), 1: ("dirt/ground_dirt_base_albedo_height_v01.png", (0.121, 0.085, 0.052)),
    2: ("forest_floor/ground_forest_floor_base_albedo_height_v02.png", (0.056, 0.043, 0.033)), 3: ("gravel/ground_gravel_base_albedo_height_v02.png", (0.132, 0.127, 0.109)), 4: ("rock/ground_rock_base_albedo_height_v01.png", (0.161, 0.160, 0.143))}
WOOD = dict(tex=None, albedo=(1, 1, 1), height=5.6, bend=.045, cut=None, ground=2, extra={})
FRONDS = dict(tex=None, albedo=(1.13, 1.08, .97), height=5.6, bend=.045, extra={})
TREE = dict(node=None, looks=[], butt=None, stump=None, hits=4, tier=1, girth=.19, sway=1.5, fx="fir", icon="tree", drop="res_wood_base", radius=.3, lying=None, sheds=None, litter=2, litter_far=2.7, mirrors=True, fall="tree_fall_timber", log=None, plate=None, under=None)

def imports(name, kind, wood, fronds):
    """il file .import di una forma o di una texture"""
    if kind == "png": return ('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')
    out = lambda n, m: f'"{n}": {{\n"use_external/enabled": true,\n"use_external/fallback_path": "{m}",\n"use_external/path": "{m}"\n}}'
    mats = [out("legno", wood)] + ([out("fronde", fronds)] if fronds else [])
    return ('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[params]\n\nmeshes/ensure_tangents=true\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\nanimation/import=false\n_subresources={\n"materials": {\n' + ",\n".join(mats) + "\n}\n}\ngltf/naming_version=2\n")

def material(name, m, base, version):
    wood = "cut" in m; tex = m["tex"] or name; col = ", ".join(f"{c:g}" for c in m["albedo"]); ext = [("Shader", "res://game/world/ambience/tree_%s.gdshader" % ("wood" if wood else "fronds")), ("Texture2D", f"{base}/{tex}_{version}.png")]; lines = []
    if wood: ext += [("Texture2D", f"{base}/{m['cut']}_{version}.png"), ("Texture2D", "res://assets/environment/ground/" + GROUND[m["ground"]][0])]; lines = ['shader_parameter/cut_tex = ExtResource("3")', 'shader_parameter/floor_tex = ExtResource("4")']
    if wood and m["ground"] != 2: lines.append("shader_parameter/floor_mean = Vector3(%g, %g, %g)" % GROUND[m["ground"]][1])
    lines += [f"shader_parameter/{k} = {v}" for k, v in m["extra"].items()]
    return "[gd_resource type=\"ShaderMaterial\" format=3]\n\n" + "".join(f'[ext_resource type="{t}" path="{p}" id="{i + 1}"]\n' for i, (t, p) in enumerate(ext)) + f'\n[resource]\nresource_name = "{"legno" if wood else "fronde"}"\nshader = ExtResource("1")\nshader_parameter/albedo_tex = ExtResource("2")\nshader_parameter/albedo = Color({col}, 1)\nshader_parameter/height = {m["height"]:g}\nshader_parameter/bend = {m["bend"]:g}\n' + "\n".join(lines) + ("\n" if lines else "")

CYL = 'type="CylinderShape3D" id="trunk_shape"]\nheight = %g\nradius = %g\n'
def tree_scene(name, t, base, version, folder):
    glb = lambda n: f"{base}/tree_{n}_model_{version}.glb"; stump = f"res://game/world/tree_{folder}/tree_{t['stump']}.tscn"; ids = "abcdefgh"
    ext = [("Script", "res://game/systems/harvest/tree_node.gd", "rn_script"), ("Resource", "res://data/items/tools/tool_axe_base.tres", "rn_tool"), ("Resource", f"res://data/items/resources/{t['drop']}.tres", "rn_drop"), ("PackedScene", stump, "rn_stump")]
    ext += [("PackedScene", glb(n), ids[i]) for i, n in enumerate(t["looks"])] + [("PackedScene", glb(t["butt"]), "butt"), ("PackedScene", f"res://game/systems/harvest/hit_fx_{t['fx']}.tscn", "rn_fx"), ("AudioStream", "res://game/systems/harvest/hit_sound_wood.tres", "rn_sound"), ("AudioStream", "res://game/systems/harvest/hit_debris_wood.tres", "rn_debris"),
        ("AudioStream", f"res://assets/third_party/freesound/{t['fall']}.ogg", "rn_fall"), ("Script", "res://game/ui/minimap/map_marker.gd", "mm_script"), ("Resource", f"res://data/map_icons/map_icon_{t['icon']}.tres", "mm_icon")]
    more = ([f"tier = {t['tier']}"] if t["tier"] != 1 else []) + ([f"litter_id = {t['litter']}"] if t["litter"] != 2 else []) + ([f"litter_far = {t['litter_far']:g}"] if t["litter_far"] != 2.7 else []) + ([] if t["mirrors"] else ["mirrors = false"])
    more += ["lying = Vector3(%g, %g, %g)" % t["lying"]] if t["lying"] else []; more += ["sheds = {" + ", ".join(f"{k}: {v}" for k, v in t["sheds"].items()) + "}"] if t["sheds"] else []
    return "[gd_scene format=3]\n\n" + "".join(f'[ext_resource type="{a}" path="{p}" id="{i}"]\n' for a, p, i in ext) + f"\n[sub_resource {CYL % (2.0, t['radius'])}\n" + f'[node name="{t["node"]}" type="StaticBody3D"]\nscript = ExtResource("rn_script")\nlooks = Array[PackedScene]([' + ", ".join(f'ExtResource("{ids[i]}")' for i in range(len(t["looks"]))) + '])\nbutt = ExtResource("butt")\n' + "".join(q + "\n" for q in more) + \
        f'tool = ExtResource("rn_tool")\ndrop = ExtResource("rn_drop")\ndrop_per_hit = 1\nhits = {t["hits"]}\nfalls = true\nstump = ExtResource("rn_stump")\nhit_fx = ExtResource("rn_fx")\nhit_height = 0.68\nhit_radius = {t["girth"]:g}\nhit_sound = ExtResource("rn_sound")\ndebris_sound = ExtResource("rn_debris")\ndebris_volume_db = -6.0\nfall_sound = ExtResource("rn_fall")\nsway_deg = {t["sway"]:g}\n\n' + \
        '[node name="Model" parent="." instance=ExtResource("a")]\n\n[node name="Collision" type="CollisionShape3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0)\nshape = SubResource("trunk_shape")\n\n[node name="MapMarker" type="Node3D" parent="."]\nscript = ExtResource("mm_script")\nicon = ExtResource("mm_icon")\n'
def stump_scene(t, base, version, mesh_node):
    return f'[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="{base}/tree_{t["stump"]}_model_{version}.glb" id="1"]\n\n[sub_resource {CYL % (.7, t["radius"])}\n[node name="{t["node"]}Stump" type="StaticBody3D"]\n\n[node name="Model" parent="." instance=ExtResource("1")]\n\n[node name="{mesh_node}" parent="Model"]\ninstance_shader_parameters/wind_weight = 0.0\n\n' + \
        '[node name="Collision" type="CollisionShape3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.35, 0)\nshape = SubResource("trunk_shape")\n'
def log_scene(t, base, version):
    """tronco a terra (game/world/terrain/fallen_log.gd): forma e lato dal posto; `log` = lungo, alto, largo della collisione e raggio che occupa, `plate` = la zolla: dove sta lungo il tronco, spessa, alta, larga; `under` = il profilo di sotto (x, quanto sta su da solo), se non è dritto"""
    x, y, z, r = t["log"]; ids = "abcdefgh"; p = t["plate"]
    return "[gd_scene format=3]\n\n" + '[ext_resource type="Script" path="res://game/world/terrain/fallen_log.gd" id="script"]\n' + "".join(f'[ext_resource type="PackedScene" path="{base}/tree_{n}_model_{version}.glb" id="{ids[i]}"]\n' for i, n in enumerate(t["looks"])) + f'\n[sub_resource type="BoxShape3D" id="shape"]\nsize = Vector3({x:g}, {y:g}, {z:g})\n' + (f'\n[sub_resource type="BoxShape3D" id="plate"]\nsize = Vector3({p[1]:g}, {p[2]:g}, {p[3]:g})\n' if p else "") + f'\n[node name="{t["node"]}" type="StaticBody3D"]\nscript = ExtResource("script")\nlooks = Array[PackedScene]([' + ", ".join(f'ExtResource("{ids[i]}")' for i in range(len(t["looks"]))) + "])\n" + (f'under = PackedVector2Array({", ".join(f"{v:g}" for v in t["under"])})\n' if t["under"] else "") + f'metadata/radius = {r:g}\nmetadata/surface = &"wood"\n\n[node name="Model" parent="." instance=ExtResource("a")]\n\n[node name="Collision" type="CollisionShape3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, {y / 2:g}, 0)\nshape = SubResource("shape")\n' + (f'\n[node name="Plate" type="CollisionShape3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {p[0]:g}, {p[2] / 2:g}, 0)\nshape = SubResource("plate")\n' if p else "")

def bring(name, there, touched, needs, skip=""):
    """importa `touched` in un progetto a parte con gli stessi percorsi e le stesse variabili globali degli shader, e riporta qui il risultato; `there` = la loro cartella (`skip` = cosa lasciare lì), `needs` = altri file che servono"""
    lab = Path(tempfile.gettempdir()) / f"frostborn_alberi_{name}"; (lab / "game/world/ambience").mkdir(parents=True, exist_ok=True); text = (ROOT / "project.godot").read_text(encoding="utf-8"); (lab / "project.godot").write_text('config_version=5\n\n[application]\n\nconfig/name="alberi"\nconfig/features=PackedStringArray("4.7", "Mobile")\n\n[rendering]\n\nrenderer/rendering_method="mobile"\ntextures/vram_compression/import_etc2_astc=true\n\n[shader_globals]\n' + text.split("[shader_globals]", 1)[1], encoding="utf-8")
    shutil.rmtree(lab / "assets", ignore_errors=True); shutil.copytree(there, lab / there.relative_to(ROOT), ignore=shutil.ignore_patterns(skip)); done = lab / ".godot/imported"
    for s in SHADERS + needs:
        for q in (s, s + ".uid", s + ".import"):
            if (ROOT / q).exists(): (lab / q).parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(ROOT / q, lab / q)
    log = subprocess.run([GODOT, "--headless", "--path", str(lab), "--import"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240); bad = [l for l in (log.stdout + log.stderr).splitlines() if "ERROR" in l and "leaked" not in l and "in use at exit" not in l]
    for f in touched:
        made = list(done.glob(f.name + "-*")); assert made, f"non importato: {f.name}\n" + "\n".join(bad[:8]); shutil.copyfile(str(lab / f.relative_to(ROOT)) + ".import", str(f) + ".import"); (ROOT / ".godot/imported").mkdir(exist_ok=True); [shutil.copyfile(m, ROOT / ".godot/imported" / m.name) for m in made]
    print("IMPORT ok" if not bad else "IMPORT con errori:\n" + "\n".join(bad[:8]), len(touched), "file")

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]; src = Path(args[0]); sys.argv = [args[1], str(src)] + args[2:3]; game = importlib.import_module(args[1]).GAME; kind = args[2] if len(args) > 2 else next(iter(game)); g = game[kind]
    folder, version = g["folder"], g.get("version", "v01"); there = ROOT / "assets/environment/trees" / folder; base = f"res://assets/environment/trees/{folder}"; there.mkdir(parents=True, exist_ok=True); scenes = ROOT / f"game/world/tree_{folder}"; scenes.mkdir(exist_ok=True); touched = []
    for f in sorted([*src.glob(f"tree_{kind}_*.glb"), *src.glob(f"tree_{kind}_*.png")]):
        glb = f.suffix == ".glb"; to = there / (f"{f.stem}_model_{version}.glb" if glb else f"{f.stem}_{version}.png"); shutil.copyfile(f, to); touched.append(to)
        wood = next(v for k, v in sorted(g["wood_of"].items(), key=lambda q: -len(q[0])) if k in f.stem); has = glb and b'"fronde"' in f.read_bytes()[:200000]; imp = Path(str(to) + ".import")
        if not imp.exists(): imp.write_text(imports(f.stem, f.suffix[1:], f"{base}/{wood}_material.tres", f"{base}/{g.get('fronds')}_material.tres" if has else None), encoding="utf-8", newline="\n")
    for name, m in g["materials"].items(): (there / f"{name}_material.tres").write_text(material(name, {**(FRONDS if "fronds" in name else WOOD), **m}, base, version), encoding="utf-8", newline="\n")
    bring(folder, there, touched, ["assets/environment/ground/" + GROUND[m.get("ground", 2)][0] for m in g["materials"].values()] + g.get("needs", []))
    for name, t in g["scenes"].items():
        t = {**TREE, **t}; t["node"] = "".join(w.capitalize() for w in name.split("_")); out = {f"{name}.tscn": log_scene(t, base, version) if t["log"] else tree_scene(name, t, base, version, folder)}
        if not t["log"] and not t.get("keep_stump"): out[f"tree_{t['stump']}.tscn"] = stump_scene(t, base, version, g["node"])
        for n, body in out.items(): (scenes / n).write_text(body, encoding="utf-8", newline="\n"); print("SCENA", n)

if __name__ == "__main__": main()
