"""Cespuglio basso a grumi (ginepro a cumulo): pochi grumi irregolari fusi in un guscio unico, fogliame cotto in texture.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/make_bush.py -- <out.glb>
      --tex <fogliame tileabile.png> [--width 1.2] [--height 0.6] [--blobs 7] [--tris 1600] [--seed N] [--res 512]

Perché non Meshy/TRELLIS: a pochi triangoli fanno del fogliame una torta di anelli impilati (Meshy t3, 2026-12-18).
Qui i grumi sono ellissoidi deformati col rumore, fusi col remesh a voxel (niente facce interne) e ridotti a --tris.
La texture si cuoce (Cycles) su UV uniche: fogliame proiettato a cubo dalla texture tileabile, scurito nelle pieghe
(occlusione) e verso il piede. Un materiale col nome "foliage": import_vegetation.gd lo fa fremere e, sotto 1,5 m,
lo tratta da pianta bassa (si scosta al passaggio del PG). Origine al centro della base. Stampa una riga "STATS".
"""
import math
import sys

import bpy
import numpy as np
from mathutils import Vector, noise

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]


def arg(name, default=None):
    return args[args.index(name) + 1] if name in args else default


TEX = arg("--tex")
W = float(arg("--width", "1.2"))
H = float(arg("--height", "0.6"))
NB = int(arg("--blobs", "7"))
TRIS = int(arg("--tris", "1600"))
RES = int(arg("--res", "512"))
rng = np.random.default_rng(int(arg("--seed", "3")))
TILE = 0.55  # metri per ripetizione della texture del fogliame

bpy.ops.wm.read_factory_settings(use_empty=True)

# 1. Grumi: uno grande al centro, gli altri attorno e più bassi; ognuno un ellissoide bozzoluto.
blobs = []
for i in range(NB):
    if i == 0:
        c, r = Vector((0, 0, H * 0.42)), Vector((W * 0.30, W * 0.28, H * 0.55))
    else:
        a = 2 * math.pi * i / (NB - 1) + rng.uniform(-0.3, 0.3)
        d = W * rng.uniform(0.22, 0.30)
        s = rng.uniform(0.75, 1.0)
        c = Vector((math.cos(a) * d, math.sin(a) * d, H * rng.uniform(0.22, 0.34)))
        r = Vector((W * 0.22 * s, W * 0.21 * s, H * rng.uniform(0.38, 0.5)))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, location=c)
    o = bpy.context.object
    off = Vector(rng.uniform(-50, 50, 3))
    for v in o.data.vertices:
        n = v.co.normalized()
        k = 1 + 0.22 * noise.noise(n * 2.2 + off) + 0.08 * noise.noise(n * 5.0 + off * 2)
        v.co = Vector((n.x * r.x, n.y * r.y, n.z * r.z)) * k
    blobs.append(o)

for o in blobs:
    o.select_set(True)
bpy.context.view_layer.objects.active = blobs[0]
bpy.ops.object.join()
bush = bpy.context.object
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# 2. Guscio unico: remesh a voxel, piede spianato appena sotto terra, riduzione a --tris.
m = bush.modifiers.new("vox", "REMESH")
m.mode, m.voxel_size = "VOXEL", 0.02
bpy.ops.object.modifier_apply(modifier="vox")
for v in bush.data.vertices:
    if v.co.z < 0.02:
        v.co.z = -0.02
m = bush.modifiers.new("dec", "DECIMATE")
m.ratio = min(1.0, TRIS / max(1, sum(len(p.vertices) - 2 for p in bush.data.polygons)))
bpy.ops.object.modifier_apply(modifier="dec")
bpy.ops.object.shade_smooth()

# scala esatta a larghezza/altezza, origine al centro della base
bb = np.array([v.co[:] for v in bush.data.vertices])
lo, hi = bb.min(0), bb.max(0)
sx = W / max(hi[0] - lo[0], hi[1] - lo[1])
sz = H / (hi[2] - lo[2])
cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
for v in bush.data.vertices:
    v.co = Vector(((v.co.x - cx) * sx, (v.co.y - cy) * sx, (v.co.z - lo[2]) * sz - 0.02))

# 3. UV uniche e cottura.
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
bpy.ops.object.mode_set(mode="OBJECT")

img = bpy.data.images.new("plant_bush_foliage", RES, RES)
mat = bpy.data.materials.new("plant_bush_foliage")
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()
N = nt.nodes.new
coord = N("ShaderNodeTexCoord")
mapping = N("ShaderNodeMapping")
mapping.inputs["Scale"].default_value = (1 / TILE,) * 3
leaf = N("ShaderNodeTexImage")
leaf.image = bpy.data.images.load(TEX)
leaf.projection, leaf.projection_blend = "BOX", 0.3
ao = N("ShaderNodeAmbientOcclusion")
ao.inputs["Distance"].default_value = 0.25
sep = N("ShaderNodeSeparateXYZ")
foot = N("ShaderNodeMapRange")  # piede più scuro: 0,55 a terra -> 1 da metà altezza
foot.inputs["From Min"].default_value, foot.inputs["From Max"].default_value = 0.0, H * 0.5
foot.inputs["To Min"].default_value, foot.inputs["To Max"].default_value = 0.55, 1.0
occ = N("ShaderNodeMapRange")  # pieghe: occlusione 0..1 -> 0,45..1
occ.inputs["To Min"].default_value = 0.45
mul1 = N("ShaderNodeMix")
mul1.data_type, mul1.blend_type = "RGBA", "MULTIPLY"
mul1.inputs["Factor"].default_value = 1
mul2 = N("ShaderNodeMix")
mul2.data_type, mul2.blend_type = "RGBA", "MULTIPLY"
mul2.inputs["Factor"].default_value = 1
emit = N("ShaderNodeEmission")
outn = N("ShaderNodeOutputMaterial")
bake = N("ShaderNodeTexImage")
bake.image = img
L = nt.links.new
L(coord.outputs["Object"], mapping.inputs["Vector"])
L(mapping.outputs["Vector"], leaf.inputs["Vector"])
L(coord.outputs["Object"], sep.inputs["Vector"])
L(sep.outputs["Z"], foot.inputs["Value"])
L(ao.outputs["AO"], occ.inputs["Value"])
L(leaf.outputs["Color"], mul1.inputs[6])
L(occ.outputs["Result"], mul1.inputs[7])
L(mul1.outputs[2], mul2.inputs[6])
L(foot.outputs["Result"], mul2.inputs[7])
L(mul2.outputs[2], emit.inputs["Color"])
L(emit.outputs["Emission"], outn.inputs["Surface"])
nt.nodes.active = bake
bush.data.materials.append(mat)

sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 32
sc.render.bake.margin = 8
bpy.ops.object.bake(type="EMIT")

# 4. Materiale finale: solo la texture cotta.
nt.nodes.clear()
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = img
bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
bsdf.inputs["Roughness"].default_value = 0.9
outn = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
nt.links.new(bsdf.outputs["BSDF"], outn.inputs["Surface"])
img.file_format = "PNG"
img.pack()

bush.name = bush.data.name = "plant_bush"
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False)
tris = sum(len(p.vertices) - 2 for p in bush.data.polygons)
d = bush.dimensions
print(f"STATS tris={tris} size_m={d.x:.2f}x{d.y:.2f}x{d.z:.2f} tex={RES}")
