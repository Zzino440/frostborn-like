"""Modello per l'icona dell'argento dei tumuli: bracciale intrecciato, monete battute a mano, un pezzo di lingotto. Fatto da script,
serve solo per l'icona (la scheggia runica la dipinge tools/icon_variants.py).

  blender --background --factory-startup --python tools/blender/make_barrow_loot.py -- <cartella>
  blender --background --factory-startup --python tools/blender/render_icon.py -- <cartella>/silver.glb <icona.png> --prop
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

out = Path(sys.argv[sys.argv.index("--") + 1])
random.seed(7)


def material(name, color, metallic, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = (*color, 1.0)
    node.inputs["Metallic"].default_value = metallic
    node.inputs["Roughness"].default_value = roughness
    return mat


def add(name, bm, mat, smooth=False):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    for face in mesh.polygons:
        face.use_smooth = smooth
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def tube(points, radius, sides=8):
    """Tubo lungo una spezzata; il raggio si assottiglia alle punte."""
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(points):
        ahead = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        side = ahead.cross(Vector((0, 0, 1)) if abs(ahead.z) < 0.9 else Vector((1, 0, 0))).normalized()
        up = side.cross(ahead)
        t = i / (len(points) - 1)
        r = radius * min(1.0, 0.45 + 6.0 * min(t, 1.0 - t))
        rings.append([bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * r)
                      for a in (math.tau * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    return bm


def silver():
    bright = material("silver", (0.30, 0.32, 0.36), 0.75, 0.3)
    worn = material("silver_worn", (0.15, 0.16, 0.19), 0.7, 0.45)
    # bracciale aperto, due fili intrecciati
    for strand in range(2):
        pts = []
        for i in range(150):
            t = i / 149
            a = math.radians(28) + t * math.radians(304)
            twist = t * math.tau * 9 + strand * math.pi
            r = 0.105 + math.cos(twist) * 0.0105
            pts.append(Vector((math.cos(a) * r, math.sin(a) * r, math.sin(twist) * 0.0105)))
        ring = add("ring%d" % strand, tube(pts, 0.0125), bright, True)
        ring.matrix_world = Matrix.Translation((-0.01, 0.045, 0.072)) @ Euler((math.radians(34), 0, 0)).to_matrix().to_4x4()
    # monete tagliate a mano
    for x, y, z, tilt, turn in [(0.075, -0.075, 0.006, 0, 0), (0.095, -0.045, 0.017, 8, 40), (0.055, -0.055, 0.024, -9, 100),
                                (-0.055, -0.095, 0.006, 0, 20), (-0.02, -0.105, 0.012, 14, 70), (0.125, -0.10, 0.006, 0, 65)]:
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=18, radius1=0.036, radius2=0.034, depth=0.009)
        for v in bm.verts:
            v.co.xy *= random.uniform(0.93, 1.03)
        coin = add("coin", bm, bright)
        place = Matrix.Translation((x, y, z)) @ Euler((math.radians(tilt), 0, math.radians(turn))).to_matrix().to_4x4()
        coin.matrix_world = place
        bm = bmesh.new()   # croce battuta sulla faccia
        for quarter in range(2):
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Rotation(quarter * math.pi / 2, 4, "Z") @ Matrix.Translation((0, 0, 0.005))
                                  @ Matrix.Diagonal((0.044, 0.006, 0.003, 1)))
        add("cross", bm, worn).matrix_world = place
    # pezzo di lingotto spezzato
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((0.12, 0.05, 0.036, 1)))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.007, segments=1, affect="EDGES")
    for v in bm.verts:
        if v.co.x > 0.04:
            v.co.x += random.uniform(-0.018, 0.012)
    add("bar", bm, worn).matrix_world = Matrix.Translation((-0.085, -0.045, 0.02)) @ Matrix.Rotation(math.radians(24), 4, "Z")


bpy.ops.wm.read_factory_settings(use_empty=True)
silver()
bpy.ops.export_scene.gltf(filepath=str(out / "silver.glb"), export_format="GLB")
