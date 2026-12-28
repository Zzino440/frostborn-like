"""Mesh e texture (build.py) → .glb con ossa e pesi: `python tools/sculpt/rig.py <figura> <cartella di lavoro> <out.glb>` (modulo bpy, o
Blender headless con `--`). Lo scheletro è quello di bones.py con le proporzioni della figura, più quello che tiene in mano (`PROPS`) e
quello che pende (`HANGING`). Pesi dalla posizione, pezzo per pezzo: niente da dipingere a mano."""
import importlib
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bones import MIDDLE, NEXT, PARENT

figure, work, out = (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])[:3]
g = importlib.import_module(figure)
data = np.load(work + "/mesh.npz", allow_pickle=True)
J = {k: np.array(v, float) for k, v in g.JOINTS.items()}
# --- scena -----------------------------------------------------------------------------------------------------------------------------------

bpy.ops.wm.read_factory_settings(use_empty=True)
rig = bpy.data.objects.new("Armature", bpy.data.armatures.new("Armature"))
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")


def bone(name, head, tail, parent):
    b = rig.data.edit_bones.new(name)
    b.head, b.tail = Vector(head), Vector(tail)
    if parent:
        b.parent = rig.data.edit_bones[parent]


def tail_of(name):
    if name in NEXT:
        return J[NEXT[name]]
    for finger, q in g.FINGERS.items():
        if name == f"B-{finger}03":
            return np.array(q[3])
    return J[name] + {"B-root": (0, 0, .5), "B-head": (0, 0, .2), "B-jaw": (0, -.12, 0), "B-hand": (.1, 0, 0), "B-toe": (0, -.09, 0)}[name]


for name in MIDDLE:
    bone(name, J[name], tail_of(name), PARENT.get(name))
for side, m in ((".L", np.array([1, 1, 1])), (".R", np.array([-1, 1, 1]))):
    for name in J:
        if name not in MIDDLE:
            up = PARENT[name]
            bone(name + side, J[name] * m, np.array(tail_of(name)) * m, up if up in MIDDLE else up + side)
for name, (at, turn, up) in g.PROPS.items():
    bone(name, at, np.array(at) + turn @ (0, 0, .3), up)
for name, (at, tip, up, *_) in g.HANGING.items():
    bone(name, at, tip, up)
bpy.ops.object.mode_set(mode="OBJECT")


def look(atlas):
    m = bpy.data.materials.new(f"{figure}_{atlas}")
    m.use_nodes = True
    tree = m.node_tree
    shade = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")

    def image(kind, data=True):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(f"{work}/{atlas}_{kind}.png")
        if data:
            node.image.colorspace_settings.name = "Non-Color"
        return node
    tree.links.new(image("color", False).outputs[0], shade.inputs["Base Color"])
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(image("orm").outputs[0], split.inputs[0])
    tree.links.new(split.outputs[1], shade.inputs["Roughness"])
    tree.links.new(split.outputs[2], shade.inputs["Metallic"])
    bump = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(image("normal").outputs[0], bump.inputs["Color"])
    tree.links.new(bump.outputs[0], shade.inputs["Normal"])
    if atlas not in g.UNLIT:
        tree.links.new(image("glow", False).outputs[0], shade.inputs["Emission Color"])
        shade.inputs["Emission Strength"].default_value = 1.0
    return m


looks = {a: look(a) for a in g.ATLASES}
count = {}
for obj, parts in g.OBJECTS.items():
    vs, ns, uvs, ts, ws = [], [], [], [], []
    base = 0
    for name in parts:
        v0, n0, uv, t = data[name + "/v"], data[name + "/n"], data[name + "/uv"], data[name + "/t"]
        v, n = v0, n0
        if name in g.HELD:
            at, turn, _ = g.PROPS[g.HELD[name]]
            v, n = v0 @ turn.T + np.array(at), n0 @ turn.T
        w = g.WEIGHTS[name](v0)
        for flip in (False, True) if name in g.MIRRORED else (False,):
            m = np.array([-1, 1, 1]) if flip else np.array([1, 1, 1])
            vs.append(v * m)
            ns.append(n * m)
            uvs.append(uv)
            ts.append((t[:, ::-1] if flip else t) + base)
            ws.append((base, {k.replace(".L", ".R") if flip else k: x for k, x in w.items()}))
            base += len(v)
    v, n, uv, t = np.concatenate(vs), np.concatenate(ns), np.concatenate(uvs), np.concatenate(ts)
    n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    mesh = bpy.data.meshes.new(obj)
    mesh.from_pydata(v.tolist(), [], t.tolist())
    layer = mesh.uv_layers.new(name="UVMap")
    corner = np.empty(len(mesh.loops), int)
    mesh.loops.foreach_get("vertex_index", corner)
    flat = uv[corner].copy()
    flat[:, 1] = 1 - flat[:, 1]
    layer.data.foreach_set("uv", flat.astype(np.float32).ravel())
    mesh.shade_smooth()
    mesh.normals_split_custom_set_from_vertices(n.tolist())
    mesh.materials.append(looks[str(data[parts[0] + "/atlas"])])
    thing = bpy.data.objects.new(obj, mesh)
    bpy.context.scene.collection.objects.link(thing)
    thing.parent = rig
    thing.modifiers.new("Armature", "ARMATURE").object = rig
    for base, w in ws:
        for name, x in w.items():
            group = thing.vertex_groups.get(name) or thing.vertex_groups.new(name=name)
            for i in np.nonzero(x > .004)[0]:
                group.add([int(base + i)], float(x[i]), "REPLACE")
    count[obj] = len(t)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_skins=True, export_animations=False, export_tangents=False, export_image_format="JPEG", export_image_quality=90, export_all_influences=False,
                          export_influence_nb=4)
print("TRIS", count, "in campo", sum(x for k, x in count.items() if not k.startswith(("Ice", "Roots"))))
