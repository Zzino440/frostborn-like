"""Mesh e texture (build.py) → .glb con ossa e pesi: `python tools/sculpt/rig.py <cartella di lavoro> <out.glb>` (modulo bpy, o Blender
headless con `--`). Ossa coi nomi dei pacchetti Human (humanpack_bone_map.tres) e le proporzioni della figura, più `Door` (al polso
sinistro) e `Bar` (al destro). Pesi dalla posizione, pezzo per pezzo: niente da dipingere a mano."""
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

import gatekeeper as g

work, out = (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])[:2]
data = np.load(work + "/mesh.npz", allow_pickle=True)
J = {k: np.array(v, float) for k, v in g.JOINTS.items()}
MIDDLE = ("B-root", "B-hips", "B-spine", "B-chest", "B-neck", "B-head", "B-jaw")
PARENT = {"B-hips": "B-root", "B-spine": "B-hips", "B-chest": "B-spine", "B-neck": "B-chest", "B-head": "B-neck", "B-jaw": "B-head", "B-shoulder": "B-chest", "B-upperArm": "B-shoulder", "B-forearm": "B-upperArm",
          "B-hand": "B-forearm", "B-thigh": "B-hips", "B-shin": "B-thigh", "B-foot": "B-shin", "B-toe": "B-foot"}
NEXT = {"B-hips": "B-spine", "B-spine": "B-chest", "B-chest": "B-neck", "B-neck": "B-head", "B-shoulder": "B-upperArm", "B-upperArm": "B-forearm", "B-forearm": "B-hand", "B-thigh": "B-shin", "B-shin": "B-foot", "B-foot": "B-toe"}
for finger in g.FINGERS:
    for i in (1, 2, 3):
        PARENT[f"B-{finger}0{i}"] = "B-hand" if i == 1 else f"B-{finger}0{i - 1}"
        if i < 3:
            NEXT[f"B-{finger}0{i}"] = f"B-{finger}0{i + 1}"


def ramp(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --- pesi: {osso: valori} per i vertici di un pezzo ---------------------------------------------------------------------------------------

def spine(v):
    z = v[:, 2]
    a, b, c = ramp(.93, 1.04, z), ramp(1.08, 1.24, z), ramp(1.46, 1.56, z)
    return {"B-hips": 1 - a, "B-spine": a * (1 - b), "B-chest": b * (1 - c), "B-neck": c}


def torso(v):
    w = spine(v)
    arm = ramp(.19, .30, np.abs(v[:, 0])) * ramp(1.24, 1.38, v[:, 2]) * .35
    w = {k: x * (1 - arm) for k, x in w.items()}
    w["B-shoulder.L"], w["B-shoulder.R"] = arm * (v[:, 0] > 0), arm * (v[:, 0] < 0)
    return w


def skirt(v):
    down = ramp(.90, .55, v[:, 2])
    left = ramp(-.10, .10, v[:, 0])
    leg = down * .72
    knee = ramp(.60, .42, v[:, 2]) * .35
    a = np.arctan2(v[:, 0], -v[:, 1])
    strip = ramp(.62, .40, np.minimum(np.abs(a), np.pi - np.abs(a))) * ramp(.94, .74, v[:, 2])      # le strisce di stoffa
    front = v[:, 1] < 0
    leg = leg * (1 - strip)
    return {"ClothF": strip * front, "ClothB": strip * ~front, "B-hips": (1 - strip) - leg, "B-thigh.L": leg * left * (1 - knee), "B-thigh.R": leg * (1 - left) * (1 - knee), "B-shin.L": leg * left * knee, "B-shin.R": leg * (1 - left) * knee}


def pelt(v):
    arm = ramp(.13, .26, np.abs(v[:, 0])) * ramp(1.2, 1.36, v[:, 2]) * .55
    return {"B-chest": 1 - arm, "B-shoulder.L": arm * (v[:, 0] > 0), "B-shoulder.R": arm * (v[:, 0] < 0)}


def head(v):
    low = ramp(1.60, 1.50, v[:, 2]) * ramp(-.12, -.04, v[:, 1])       # il fondo della cotta resta sulle spalle
    tip = ramp(1.52, 1.36, v[:, 2]) * ramp(-.12, -.18, v[:, 1])
    chest = low * .6
    return {"B-head": 1 - chest - tip, "B-chest": chest, "Beard": tip}


def arm(v):
    x = v[:, 0]
    a, b, c = ramp(.20, .32, x), ramp(.49, .60, x), ramp(.79, .85, x)
    w = {"B-shoulder.L": 1 - a, "B-upperArm.L": a * (1 - b), "B-forearm.L": b * (1 - c)}
    names, dist = [], []
    for finger, q in g.FINGERS.items():
        for i in range(3):
            p0, p1 = np.array(q[i]), np.array(q[i + 1])
            t = np.clip((v - p0) @ (p1 - p0) / ((p1 - p0) @ (p1 - p0)), 0, 1)
            names.append(f"B-{finger}0{i + 1}.L")
            dist.append(np.linalg.norm(v - p0 - t[:, None] * (p1 - p0), axis=1))
    palm = np.linalg.norm((v - np.array([.905, .008, 1.376])) / np.array([.07, .055, .03]), axis=1) - 1
    near = np.stack(dist + [np.maximum(palm, 0) * .04 + .004], 1)
    pull = np.maximum(1.0 / np.maximum(near, .003) ** 4, 0)
    pull /= pull.sum(1, keepdims=True)
    for i, n in enumerate(names + ["B-hand.L"]):
        w[n] = c * pull[:, i]
    return w


def leg(v):
    z = v[:, 2]
    a, b, c = ramp(.93, .82, z), ramp(.54, .42, z), ramp(.16, .08, z)
    toe = ramp(-.12, -.17, v[:, 1]) * c
    return {"B-hips": 1 - a, "B-thigh.L": a * (1 - b), "B-shin.L": b * (1 - c), "B-foot.L": c - toe, "B-toe.L": toe}


def shoulder(side):
    def f(v):
        w = .30 + .40 * ramp(.24, .42, np.abs(v[:, 0]))
        return {"B-shoulder." + side: 1 - w, "B-upperArm." + side: w}
    return f


def whole(bone):
    return lambda v: {bone: np.ones(len(v))}


WEIGHTS = {"torso": torso, "skirt": skirt, "pelt": pelt, "head": head, "arm": arm, "leg": leg, "shoulder_r": shoulder("R"), "shoulder_l": shoulder("L"), "bar": whole("Bar"),
           "ice_torso": pelt, "ice_head": whole("B-head"), "ice_door": whole("Door"), "roots_torso": torso, "roots_head": whole("B-head"), "roots_door": whole("Door"), **{f"door_{i}": whole("Door") for i in range(6)}}
MIRRORED = ("arm", "leg")
OBJECTS = {"Body": ["torso", "skirt", "pelt", "head", "arm", "leg", "shoulder_r", "shoulder_l"], "Beam": ["bar"], **{f"Door{i}": [f"door_{i}"] for i in range(6)},
           "IceBody": ["ice_torso", "ice_head"], "IceDoor": ["ice_door"], "RootsBody": ["roots_torso", "roots_head"], "RootsDoor": ["roots_door"]}

# --- la porta e la sbarra in posa a T: la porta davanti al polso sinistro, la sbarra nel pugno destro, in avanti -------------------------------
FIST = np.array(J["B-hand"]) + np.array([.10, -.008, -.03])
DOOR_AT = Vector((J["B-hand"][0] - .02, -.16, J["B-hand"][2]))
BAR_AT = Vector((-FIST[0], FIST[1], FIST[2]))
BAR_TURN = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))                      # il suo +z (la testa) va in avanti (−y)


def placed(name, v, n):
    if name.startswith(("door", "ice_door", "roots_door")):
        return v + np.array(DOOR_AT), n
    if name == "bar":
        r = np.array(BAR_TURN)
        return v @ r.T + np.array(BAR_AT), n @ r.T
    return v, n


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
bone("Door", DOOR_AT, DOOR_AT + Vector((0, 0, .3)), "B-hand.L")
bone("Bar", BAR_AT, BAR_AT + BAR_TURN @ Vector((0, 0, .3)), "B-hand.R")
for name, (at, tip, up) in g.HANGING.items():
    bone(name, at, tip, up)
bpy.ops.object.mode_set(mode="OBJECT")


def look(atlas):
    m = bpy.data.materials.new("gatekeeper_" + atlas)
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
    if atlas != "growth":
        tree.links.new(image("glow", False).outputs[0], shade.inputs["Emission Color"])
        shade.inputs["Emission Strength"].default_value = 1.0
    return m


looks = {a: look(a) for a in ("body", "door", "growth")}
count = {}
for obj, parts in OBJECTS.items():
    vs, ns, uvs, ts, ws = [], [], [], [], []
    base = 0
    for name in parts:
        v0, n0, uv, t = data[name + "/v"], data[name + "/n"], data[name + "/uv"], data[name + "/t"]
        v, n = placed(name, v0, n0)
        w = WEIGHTS[name](v0)
        for flip in (False, True) if name in MIRRORED else (False,):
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
