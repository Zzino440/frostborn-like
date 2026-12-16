"""Prepara un capo per UltraTex: mesh senza texture in metri e workflow con mesh, concept e camera frontale.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/ultratex_prep_mesh.py -- <capo.glb> <oggetto> <out.glb> <workflow.json> <concept.png>

<capo.glb>     il capo da gioco (es. assets/items/wear/base/wear_tunic_base_male_model_v05.glb): serve la sua mesh con le UV
<oggetto>      nome dell'oggetto mesh da dipingere (es. wear_tunic_base); gli altri (collo, sfere di servizio) si tolgono
<out.glb>      in Z:/Comfy-Desktop/ComfyUI-Shared/input/3d/ con un nome NUOVO a ogni prova (ComfyUI tiene in cache per nome)
<workflow.json> comfy/workflows/ultratex_texture_mesh.json: riscritto con mesh, concept e camera
<concept.png>  nome del concept già caricato in ComfyUI con upload_file
Stampa "CENTER" e "SIZE" (metri, glTF Y-up).
"""
import bpy, json, math, os, sys

src, name, dst, wf_path, concept = sys.argv[sys.argv.index("--") + 1:][:5]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)

obj = bpy.data.objects[name]
for o in list(bpy.data.objects):
    if o is not obj:
        bpy.data.objects.remove(o)
for mod in list(obj.modifiers):
    obj.modifiers.remove(mod)
mw = obj.matrix_world.copy()
obj.parent = None
obj.data.transform(mw)  # lo scheletro ha scala 0,01: senza questo la mesh esce in centimetri
obj.matrix_world.identity()
obj.data.materials.clear()

vs = [v.co for v in obj.data.vertices]
lo = [min(v[i] for v in vs) for i in range(3)]
hi = [max(v[i] for v in vs) for i in range(3)]
c = [(a + b) / 2 for a, b in zip(lo, hi)]
center = (c[0], c[2], -c[1])  # Blender Z-up -> glTF Y-up
half = [(b - a) / 2 for a, b in zip(lo, hi)]
dist = math.sqrt(sum(h * h for h in half)) / math.tan(math.radians(20)) * 1.04
print("CENTER", center)
print("SIZE", [b - a for a, b in zip(lo, hi)])
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_materials="NONE",
                          export_skins=False, export_animations=False)

# camera frontale da +Z (davanti del PG) sul centro del capo: senza, Create Camera Orbit non ha camere
cam = {"position": {"x": center[0], "y": center[1], "z": center[2] + dist},
       "target": {"x": center[0], "y": center[1], "z": center[2]},
       "up": {"x": 0, "y": 1, "z": 0}, "fov": 40.0, "zoom": 1.0, "cameraType": "perspective"}
stem = os.path.splitext(os.path.basename(dst))[0]
wf = json.load(open(wf_path, encoding="utf-8"))
for n in wf["nodes"]:
    if n["type"] == "Load3DAdvanced":
        n["widgets_values"] = ["3d/" + os.path.basename(dst), {"camera_info": cam}, 1024, 1024]
    elif n["type"] == "LoadImage":
        n["widgets_values"] = [concept, "image"]
    elif n["type"] == "SaveGLB":
        n["widgets_values"][0] = f"ultratex/{stem}"
    elif n["type"] == "SaveImageAdvanced":
        kind = n["widgets_values"][0].rsplit("_", 1)[-1]  # albedo / roughness / metallic
        n["widgets_values"][0] = f"ultratex/{stem}_{kind}"
json.dump(wf, open(wf_path, "w", encoding="utf-8"), indent=1)
print("WORKFLOW", wf_path)
