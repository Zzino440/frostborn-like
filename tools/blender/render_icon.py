"""Icona inventario dal modello 3D: set fisso uguale per tutti gli oggetti (art/style-guide.md → icone).

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/render_icon.py -- <modello.glb> <icona.png> [--check <controllo.png>] [--toward <gradi>]

Set fisso: oggetto con l'asse lungo (Z di Blender = Y di Godot, come esce da finish_model.py) sulla diagonale, testa in alto
a destra, ruotato di 30° sul proprio asse per mostrare il volume; camera ortografica frontale leggermente dall'alto,
inquadratura automatica con margine; luce chiave + riempimento + controluce; sfondo trasparente, senza contorno (scelta utente); 256 px.
Usa la versione alta del modello (art/blender/.../*_hires.glb).
--toward = inclina la testa dell'oggetto verso la camera (default 0). Solo per oggetti che si riconoscono dalla faccia in testa
           (tronchetto: la sezione tonda con gli anelli, 40); attrezzi, armi e il resto restano a 0.
--turn <gradi> = gira l'oggetto sul proprio asse prima della posa, per scegliere il lato che si vede (archi, 120: corda in basso
         a destra come nei concept; a 0 si vede solo il lato della corda). Il set resta lo stesso.
--wear = vestiti (glb di asset-outfit, capo in piedi nella posa del corpo): niente diagonale, capo dritto girato di 3/4
         (WEAR_ROLL_DEG); --pair = paio separato per lato (fasce/guanti): i due pezzi in piedi, affiancati, dorso verso la camera;
         --no-rim con --pair: lascia il colore vero in cima (senza, l'ultimo cm e mezzo diventa cuoio medio).
--arms-down <gradi> = vestiti a maniche lunghe: braccia dello scheletro abbassate di tanti gradi dalla T (torso huscarl
         45: in T il capo era largo e piccolo nell'icona).
--hide-covered = vestiti: senza i pezzi `wear_part_*` (parte coperta da un altro capo; braghe seidr v03: il fondo dipinto
         come lo stivale sembrava un gambale).
--prop [gradi] = arredi della base (banco, fucina, baule): niente diagonale, oggetto dritto girato di 3/4 (default
         -35) e camera più dall'alto (PROP_PITCH_DEG), così si vede il piano.
--kit = pezzi del kit dei muri (assets/environment/buildings/wall/): materiali rifatti dai .tres di Godot
         (build_kit_textured.py), sennò escono bianchi.
--grey-fur = vestiti: pelo senza la tinta calda del suo .tres, che nel gioco serve solo a compensare il celeste delle ombre
         (outfit del lupo: grigio in gioco, marrone nell'icona).
--dark-back = vestiti: il rovescio ha il colore vero in ombra e non il cuoio. Per piume e lamine sottili, che si vedono anche
         da dietro (outfit del corvo: le penne d'acciaio dell'elmo uscivano marroni).
--check = immagine di controllo: l'icona su sfondo scuro e chiaro, a 256 e a 64 px.
"""
import math
import re
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

SIZE = 256
MARGIN = 1.12        # spazio attorno all'oggetto
DIAGONAL_DEG = 45.0  # inclinazione dell'asse lungo nell'immagine
ROLL_DEG = 30.0      # rotazione dell'oggetto sul proprio asse (3/4)
PITCH_DEG = 15.0     # camera leggermente dall'alto

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
check = args[args.index("--check") + 1] if "--check" in args else None
toward = float(args[args.index("--toward") + 1]) if "--toward" in args else 0.0
turn = float(args[args.index("--turn") + 1]) if "--turn" in args else 0.0
wear = "--wear" in args
prop = "--prop" in args
i = args.index("--prop") + 1 if prop else 0
prop_yaw = float(args[i]) if prop and i < len(args) and not args[i].startswith("--") else -35.0
PROP_PITCH_DEG = 30.0  # --prop: camera più dall'alto
pair = "--pair" in args
rim_fix = "--no-rim" not in args   # --no-rim: niente cuoio in cima (capi con orlo di metallo, es. bracciali v03)
hide_covered = "--hide-covered" in args  # via i pezzi wear_part_* (parte coperta da un altro capo, split_wear.py)
arms_down = float(args[args.index("--arms-down") + 1]) if "--arms-down" in args else 0.0
WEAR_ROLL_DEG = -25.0  # vestiti: girati di 3/4, lato sinistro del PG verso la camera
PAIR_TURN_DEG = 20.0   # --pair: ogni pezzo girato verso l'esterno
PAIR_TILT_DEG = 8.0    # --pair: cima indietro
PAIR_SPLAY_DEG = 0.0   # --pair: cime aperte verso l'esterno
PAIR_GAP = 0.095       # --pair: distanza di ogni pezzo dal centro (m)

ROOT = Path(__file__).resolve().parents[2]


def fur(mat):
    """pelo dei capi: nel glb c'è solo il nome del materiale, qui atlante, ritaglio e tinta come nel gioco (wear_3dbuilds/fur_godot.py)"""
    text = next((ROOT / "assets/items/wear").glob(f"*/{mat.name}.tres")).read_text(encoding="utf-8")      # la cartella è quella dell'outfit nel gioco, il nome quello del viewer (trapper_fur in hunter/)
    num = lambda k: [float(v) for v in re.search(k + r" = (?:Color\()?([\d., ]+)", text).group(1).split(",")]
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex, mix, clip = (nt.nodes.new("ShaderNode" + n) for n in ("TexImage", "Mix", "Math"))
    tex.image = bpy.data.images.load(str(ROOT / re.search(r'path="res://([^"]+)"', text).group(1)))
    mix.data_type, mix.blend_type, mix.inputs["Factor"].default_value = "RGBA", "MULTIPLY", 1.0
    tint = [((c + 0.055) / 1.055) ** 2.4 for c in num("albedo_color")[:3]]
    if "--grey-fur" in args:
        tint = [sum(tint) / 3] * 3
    mix.inputs[7].default_value = tint + [1.0]
    clip.operation, clip.inputs[1].default_value = "GREATER_THAN", num("alpha_scissor_threshold")[0]
    bsdf.inputs["Roughness"].default_value = num("roughness")[0]
    nt.links.new(tex.outputs["Color"], mix.inputs[6])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    if "vertex_color_use_as_albedo = true" in text and any(m.color_attributes for m in bpy.data.meshes):   # ogni ciuffo ha la sua tinta (outfit del lupo); un pelo senza tinte veniva nero
        tone, both = nt.nodes.new("ShaderNodeVertexColor"), nt.nodes.new("ShaderNodeMix")
        both.data_type, both.blend_type, both.inputs["Factor"].default_value = "RGBA", "MULTIPLY", 1.0
        nt.links.new(mix.outputs[2], both.inputs[6])
        nt.links.new(tone.outputs["Color"], both.inputs[7])
        nt.links.new(both.outputs[2], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], clip.inputs[0])
    nt.links.new(clip.outputs[0], bsdf.inputs["Alpha"])


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
if "--kit" in args:
    sys.path.append(__import__("os").path.dirname(__file__))
    import build_kit_textured
    build_kit_textured.apply(src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
if wear:  # nei glb dei vestiti ci sono anche le forme delle ossa (Cube, Icosphere): fuori dal render e dall'inquadratura
    for o in meshes:
        if not o.name.startswith("wear_") or (hide_covered and o.name.startswith("wear_part_")):
            o.hide_render = True
    meshes = [o for o in meshes if not o.hide_render]
if wear:
    # l'interno dei capi (faccia di dietro) si vede dalle aperture: lì il bake ha la pelle o colori a caso (fasce rosate
    # in cima ai guanti). Dietro = cuoio scuro in ombra
    for mat in {s.material for o in meshes for s in o.material_slots if s.material}:
        nt = mat.node_tree
        # facce dietro visibili: coi capi che escono da meshy_fit_simple (culling acceso) l'apertura degli stivali
        # `seidr` era bianca, si vedeva lo sfondo attraverso
        mat.use_backface_culling = False
        if mat.name.endswith("_fur"):
            fur(mat)
            continue
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        links = bsdf.inputs["Base Color"].links
        if not links:
            continue
        src_sock = links[0].from_socket
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        nt.links.new(geo.outputs["Backfacing"], mix.inputs["Factor"])
        nt.links.new(src_sock, mix.inputs[6])
        mix.inputs[7].default_value = (0.06, 0.04, 0.03, 1.0)
        if "--dark-back" in args:
            dark = nt.nodes.new("ShaderNodeMix")
            dark.data_type, dark.inputs["Factor"].default_value, dark.inputs[7].default_value = "RGBA", 0.65, (0.0, 0.0, 0.0, 1.0)
            nt.links.new(src_sock, dark.inputs[6])
            nt.links.new(dark.outputs[2], mix.inputs[7])
        # attributo "rim" (solo --pair): orlo in cima alla fascia, dove il bake ha preso la pelle → cuoio medio
        attr = nt.nodes.new("ShaderNodeAttribute")
        attr.attribute_name = "rim"
        rim = nt.nodes.new("ShaderNodeMix")
        rim.data_type = "RGBA"
        nt.links.new(attr.outputs["Fac"], rim.inputs["Factor"])
        nt.links.new(src_sock, rim.inputs[6])
        rim.inputs[7].default_value = (0.20, 0.11, 0.06, 1.0)
        nt.links.new(rim.outputs[2], mix.inputs[6])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
if arms_down:
    rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    for side, name in ((1, "B-upperArm.L"), (-1, "B-upperArm.R")):
        pb = rig.pose.bones[name]
        head = rig.matrix_world @ pb.head
        turn = Matrix.Translation(head) @ Matrix.Rotation(math.radians(arms_down * side), 4, "Y") @ Matrix.Translation(-head)
        pb.matrix = rig.matrix_world.inverted() @ turn @ rig.matrix_world @ pb.matrix
        bpy.context.view_layer.update()
if pair:
    # paio (fasce/guanti): ogni pezzo in un oggetto suo, messo in piedi (mano in basso) col dorso verso la camera,
    # poi i due affiancati come nel concept. Modificatori tolti: la posa è quella di riposo
    import bmesh
    from mathutils import Matrix
    src_obj = meshes[0]
    for m in list(src_obj.modifiers):
        src_obj.modifiers.remove(m)
    src_obj.parent = None
    src_obj.data.transform(src_obj.matrix_world)
    src_obj.matrix_world = Matrix()
    parts = []
    for side in (1, -1):
        o = src_obj.copy()
        o.data = src_obj.data.copy()
        bpy.context.scene.collection.objects.link(o)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.x * side < 0], context="VERTS")
        top = min(abs(v.co.x) for v in bm.verts)
        layer = bm.verts.layers.float.new("rim")
        for v in bm.verts:
            v[layer] = max(0.0, min(1.0, (top + 0.018 - abs(v.co.x)) / 0.010)) if rim_fix else 0.0
        c = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
        stand = Euler((0, 0, math.radians(-90 * side))).to_matrix() @ Euler((0, math.radians(90 * side), 0)).to_matrix()
        # poi: girato verso l'esterno (si vede il pollice), cima un po' indietro (non si vede dentro), punte un po' aperte
        pose = (Euler((0, math.radians(PAIR_SPLAY_DEG * side), 0)).to_matrix()
                @ Euler((math.radians(-PAIR_TILT_DEG), 0, 0)).to_matrix()
                @ Euler((0, 0, math.radians(PAIR_TURN_DEG * side))).to_matrix())
        m = Matrix.Translation((PAIR_GAP * side, 0, 0)) @ (pose @ stand).to_4x4()
        bm.transform(m @ Matrix.Translation(-c))
        bm.to_mesh(o.data)
        bm.free()
        parts.append(o)
    bpy.data.objects.remove(src_obj)
    meshes = parts

# Posa fissa: rollio sul proprio asse, poi asse lungo inclinato verso destra
root = bpy.data.objects.new("pose", None)
bpy.context.scene.collection.objects.link(root)
for o in bpy.context.scene.objects:
    if o.parent is None and o is not root:
        o.parent = root
if prop:
    root.rotation_euler = (0, 0, math.radians(prop_yaw))
elif wear:
    # dritto e di 3/4 (il paio di guanti meno: si leggono meglio quasi di fronte)
    root.rotation_euler = (0, 0, math.radians(WEAR_ROLL_DEG * (0.5 if pair else 1)))
else:
  root.rotation_euler = (Euler((math.radians(toward), 0, 0)).to_matrix()
                       @ Euler((0, math.radians(DIAGONAL_DEG), 0)).to_matrix()
                       @ Euler((0, 0, math.radians(ROLL_DEG + turn))).to_matrix()).to_euler()
bpy.context.view_layer.update()

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = scene.render.resolution_y = SIZE
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.5, 0.52, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.2
scene.world = world
for name, energy, rot in (("key", 6.0, (45, 0, -35)), ("fill", 2.0, (60, 0, 140)), ("rim", 4.0, (-60, 0, 20))):
    sun = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
    sun.data.energy = energy
    sun.rotation_euler = tuple(math.radians(v) for v in rot)
    scene.collection.objects.link(sun)

# Camera ortografica da -Y (fronte), inclinata di PITCH_DEG, inquadrata sui vertici proiettati
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
scene.collection.objects.link(cam)
scene.camera = cam
p = math.radians(PROP_PITCH_DEG if prop else PITCH_DEG)
fwd = Vector((0, math.cos(p), -math.sin(p)))
right = Vector((1, 0, 0))
up = right.cross(fwd)
deps = bpy.context.evaluated_depsgraph_get()
pts = []
for o in meshes:
    ev = o.evaluated_get(deps)
    pts += [ev.matrix_world @ v.co for v in ev.data.vertices]
xs = [v.dot(right) for v in pts]
ys = [v.dot(up) for v in pts]
zs = [v.dot(fwd) for v in pts]
center = right * (min(xs) + max(xs)) / 2 + up * (min(ys) + max(ys)) / 2
cam.location = center + fwd * (min(zs) - 1)
cam.rotation_euler = fwd.to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * MARGIN
cam.data.clip_end = max(zs) - min(zs) + 2

scene.render.filepath = out
bpy.ops.render.render(write_still=True)

print(f"ICON {out} {SIZE}px")

# Controllo: icona su sfondo scuro e chiaro, a 256 e 64 px (64 ingrandito senza filtro per vedere i pixel veri)
if check:
    im = bpy.data.images.load(out)
    a = np.array(im.pixels[:], np.float32).reshape(SIZE, SIZE, 4)
    a[..., :3] *= a[..., 3:4]  # premoltiplicato: la media dei bordi non scurisce
    small = a.reshape(64, SIZE // 64, 64, SIZE // 64, 4).mean((1, 3))
    small = small.repeat(SIZE // 64, 0).repeat(SIZE // 64, 1)
    tiles = []
    for bg in ((0.12, 0.12, 0.14), (0.78, 0.76, 0.72)):
        for t in (a, small):
            rgb = t[..., :3] + np.array(bg, np.float32) * (1 - t[..., 3:4])
            tiles.append(np.concatenate([rgb, np.ones((SIZE, SIZE, 1), np.float32)], 2))
    grid = np.concatenate(tiles, 1)
    img = bpy.data.images.new("check", grid.shape[1], grid.shape[0], alpha=True)
    img.pixels = grid.ravel()
    img.filepath_raw = check
    img.file_format = "PNG"
    img.save()
    print(f"CHECK {check}")
