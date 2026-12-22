"""Arco, freccia e scudo tondo dei nemici: forme semplici fatte da script, un materiale solo coi colori nei vertici.
Coordinate di Godot (x, y su, z verso chi guarda): arco lungo Y che tira verso +Z, freccia con la punta verso -Z, scudo
con la faccia verso +Z e il manico nell'origine.
  blender --background --factory-startup --python tools/blender/make_enemy_props.py -- <cartella del progetto>
"""
import bpy, math, random, sys

root = sys.argv[sys.argv.index("--") + 1]
WOOD, DARK, LEATHER, STRING = (0.36, 0.22, 0.12), (0.22, 0.13, 0.07), (0.16, 0.09, 0.06), (0.72, 0.66, 0.54)
IRON, RIM, RED = (0.34, 0.36, 0.38), (0.20, 0.21, 0.23), (0.34, 0.09, 0.07)


class Mesh:
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def add(self, points, faces, color):
        base = len(self.v)
        self.v += points
        self.f += [tuple(base + i for i in face) for face in faces]
        self.c += [color] * len(points)

    def tube(self, path, sizes, colors, sides=4, turn=math.pi / 4):
        """Anelli lungo `path` (nel piano YZ), larghi `sizes` = (x, z)."""
        rings = []
        for i, p in enumerate(path):
            a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
            d = [b[k] - a[k] for k in range(3)]
            n = math.sqrt(sum(x * x for x in d)) or 1.0
            d = [x / n for x in d]
            side = (0.0, -d[2], d[1])
            ring = []
            for s in range(sides):
                t = turn + math.tau * s / sides
                x, w = math.cos(t) * sizes[i][0], math.sin(t) * sizes[i][1]
                ring.append((p[0] + x, p[1] + side[1] * w, p[2] + side[2] * w))
            rings.append(ring)
        for i in range(len(rings) - 1):
            pts = rings[i] + rings[i + 1]
            faces = [(s, (s + 1) % sides, sides + (s + 1) % sides, sides + s) for s in range(sides)]
            self.add(pts, faces, colors[i])
        self.add(rings[0], [tuple(range(sides))], colors[0])
        self.add(rings[-1], [tuple(reversed(range(sides)))], colors[-1])

    def save(self, name, path):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        me = bpy.data.meshes.new(name)
        me.from_pydata([(x, -z, y) for x, y, z in self.v], [], self.f)
        me.validate()
        attr = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.c):
            attr.data[i].color = (*c, 1.0)
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        color = mat.node_tree.nodes.new("ShaderNodeVertexColor")
        color.layer_name = "Color"
        mat.node_tree.links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.75
        me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE")
        print("SALVATO", path, "triangoli", sum(len(p.vertices) - 2 for p in me.polygons))


# Arco lungo 1,5 m, punte appena rivolte in avanti
bow = Mesh()
n = 18
path, sizes, colors = [], [], []
for i in range(n + 1):
    t = i / n * 2 - 1
    path.append((0.0, 0.74 * t, -0.24 * t * t + 0.10 * abs(t) ** 7))
    k = 1 - abs(t)
    sizes.append((0.016 + 0.014 * k, 0.018 + 0.016 * k))
    colors.append(LEATHER if abs(t) < 0.12 else DARK if abs(t) > 0.86 or 0.40 < abs(t) < 0.46 else WOOD)
bow.tube(path, sizes, colors)
bow.tube([path[0], path[-1]], [(0.006, 0.006)] * 2, [STRING] * 2)
bow.save("weapon_bow_base", root + "/assets/items/weapons/bow/weapon_bow_base_model_v01.glb")

# Freccia: punta verso -Z
arrow = Mesh()
def ring(r, z, sides=5):
    return [(math.cos(math.tau * s / sides) * r, math.sin(math.tau * s / sides) * r, z) for s in range(sides)]
def loft(a, b, color):
    s = len(a)
    arrow.add(a + b, [(i, (i + 1) % s, s + (i + 1) % s, s + i) for i in range(s)], color)
loft(ring(0.012, 0.42), ring(0.012, -0.40), WOOD)
loft(ring(0.034, -0.38), ring(0.001, -0.54), IRON)
arrow.add(ring(0.034, -0.38), [tuple(range(5))], IRON)
for k in range(3):
    a = math.tau * k / 3 + 0.5
    c, s = math.cos(a), math.sin(a)
    arrow.add([(c * 0.01, s * 0.01, 0.20), (c * 0.055, s * 0.055, 0.30), (c * 0.055, s * 0.055, 0.42), (c * 0.01, s * 0.01, 0.40)],
              [(0, 1, 2, 3), (3, 2, 1, 0)], (0.62, 0.60, 0.55))
arrow.save("weapon_arrow_base", root + "/assets/items/weapons/bow/weapon_arrow_base_model_v01.glb")

# Scudo tondo di assi, bordo di ferro e umbone
shield = Mesh()
random.seed(4)
R, planks = 0.44, 7
for i in range(planks):
    x0, x1 = -R + 2 * R * i / planks, -R + 2 * R * (i + 1) / planks
    tone = random.uniform(0.8, 1.15)
    paint = RED if i % 2 == 0 else (0.42, 0.36, 0.27)
    color = tuple(min(c * tone, 1.0) for c in paint)
    rows = 6
    pts, faces = [], []
    for side, z0 in ((0, 0.10), (1, 0.075)):
        for r in range(rows + 1):
            for x in (x0 + 0.003, x1 - 0.003):
                h = math.sqrt(max(R * R - x * x, 0.0))
                y = -h + 2 * h * r / rows
                pts.append((x, y, z0 - 0.35 * (x * x + y * y)))
    s = (rows + 1) * 2
    for r in range(rows):
        a = r * 2
        faces += [(a, a + 1, a + 3, a + 2), (s + a, s + a + 2, s + a + 3, s + a + 1)]
    shield.add(pts, faces, color)
seg = 28
for r0, r1, z0, z1, col in ((R + 0.012, R - 0.035, 0.035, 0.052, RIM), (R + 0.012, R - 0.035, -0.01, 0.0, RIM), (R + 0.012, R + 0.012, 0.035, -0.01, RIM)):
    pts, faces = [], []
    for i in range(seg):
        t = math.tau * i / seg
        pts += [(math.cos(t) * r0, math.sin(t) * r0, z0), (math.cos(t) * r1, math.sin(t) * r1, z1)]
        j = (i + 1) % seg
        faces.append((2 * i, 2 * i + 1, 2 * j + 1, 2 * j))
    shield.add(pts, faces, col)
seg = 14
prev = None
for k in range(4):
    a = math.pi / 2 * k / 3
    rr, z = 0.12 * math.cos(a) if k else 0.13, 0.095 + 0.075 * math.sin(a)
    ringp = [(math.cos(math.tau * i / seg) * rr, math.sin(math.tau * i / seg) * rr, z) for i in range(seg)]
    if prev:
        shield.add(prev + ringp, [(i, (i + 1) % seg, seg + (i + 1) % seg, seg + i) for i in range(seg)], IRON)
    prev = ringp
for i in range(8):   # chiodi sul bordo
    t = math.tau * (i + 0.5) / 8
    cx, cy = math.cos(t) * (R - 0.02), math.sin(t) * (R - 0.02)
    q = 0.016
    shield.add([(cx - q, cy - q, 0.055), (cx + q, cy - q, 0.055), (cx + q, cy + q, 0.055), (cx - q, cy + q, 0.055), (cx, cy, 0.072)],
               [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], (0.5, 0.5, 0.5))
shield.save("weapon_shield_round", root + "/assets/items/weapons/shield/weapon_shield_round_model_v01.glb")
