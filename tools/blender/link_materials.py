"""Collega i materiali di un modello fatto da script ai .tres del progetto: scrive il suo .glb.import, che l'import di Godot poi completa.
I nomi sono quelli dati nel .glb (make_king_mounds.py, make_crypt_mouths.py…). Se il .glb.import c'è già non lo tocca: per rifarlo si toglie.

Uso: python3 tools/blender/link_materials.py [--tangents] <modello.glb> <nome>=<materiale.tres> [...]
"""
import os
import sys

args = [a for a in sys.argv[1:] if not a.startswith("--")]
model, links = args[0], dict(a.split("=", 1) for a in args[1:])
if os.path.exists(model + ".import"):
    sys.exit(model + ".import c'è già")
for path in links.values():
    if not os.path.exists(path):
        sys.exit("manca " + path)
materials = ",\n".join('"%s": {\n"use_external/enabled": true,\n"use_external/fallback_path": "res://%s",\n"use_external/path": "res://%s"\n}' % (name, path, path)
                       for name, path in sorted(links.items()))
open(model + ".import", "w", newline="\n").write(f"""[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="res://{model}"

[params]

nodes/root_type=""
nodes/root_name=""
nodes/root_script=null
mesh_library/use_node_names_as_mesh_names=false
array_mesh/deduplicate_surfaces=true
nodes/apply_root_scale=true
nodes/root_scale=1.0
nodes/import_as_skeleton_bones=false
nodes/use_name_suffixes=true
nodes/use_node_type_suffixes=true
meshes/ensure_tangents={"true" if "--tangents" in sys.argv else "false"}
meshes/generate_lods=false
meshes/create_shadow_meshes=true
meshes/light_baking=0
meshes/lightmap_texel_size=0.2
meshes/force_disable_compression=false
skins/use_named_skins=true
animation/import=false
animation/fps=30
animation/trimming=false
animation/remove_immutable_tracks=true
animation/import_rest_as_RESET=false
import_script/path=""
materials/extract=0
materials/extract_format=0
materials/extract_path=""
_subresources={{
"materials": {{
{materials}
}}
}}
gltf/naming_version=2
gltf/embedded_image_handling=1
gltf/texture_map_mode=1
""")
print(model, "→", ", ".join(links.values()))
