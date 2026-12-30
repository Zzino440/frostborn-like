"""Il drago di fuoco del Bastone del drago (`FireStag` con `StaffData.flies`, docs/combat.md → «Il Veggente»): una forma sola ad ali aperte, senza texture né ossa.
  blender --background --factory-startup --python tools/sculpt/fire_drake.py -- <out.glb>        (~15 s)
Metri veri, alto Z, vola verso +Y (in Godot −Z), il corpo a quota 1. Nel colore dei vertici c'è quello che serve allo shader per farlo volare:
R quanto il punto segue l'ala (0 alla spalla, 1 in punta), G niente, B quanto arde (corna, cresta, orlo delle ali)."""
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import F, V, join, limb, mesh, slope, smooth

SHOULDER = (.10, 1.06)                                              # dove gira l'ala: x, z (gli stessi numeri in fire_stag.gdshader)
#        dorso: y, z, raggio, dal naso alla coda
BACK = [(1.02, 1.02, .085), (.80, 1.10, .080), (.58, 1.12, .095), (.34, 1.04, .150), (.04, 1.00, .165), (-.26, 1.00, .125), (-.60, 1.03, .085), (-.98, 1.02, .058), (-1.36, .97, .036), (-1.70, .97, .012)]
ELBOW, WRIST = (.52, .30, 1.16), (.86, .52, 1.17)
FINGERS = [(1.42, .02, 1.14), (1.22, -.34, 1.10), (.86, -.52, 1.06), (.42, -.50, 1.02)]                 # le punte delle dita: fra l'una e l'altra la pelle rientra


def chain(q, points, k=.03):
    d = np.full(len(q), 9.0, F)
    for a, b in zip(points, points[1:]):
        d = join(d, limb(q, a[:3], b[:3], a[3], b[3]), k)
    return d


def outline():
    """Il contorno dell'ala vista dall'alto."""
    dots = [np.array(SHOULDER[:1] + (.24,)), np.array(ELBOW[:2]), np.array(WRIST[:2])]
    tips = [np.array(f[:2]) for f in FINGERS] + [np.array((.08, -.34))]
    dots.append(tips[0])
    for a, b in zip(tips, tips[1:]):
        pull = np.array((.42, .16))
        for t in (.25, .5, .75):
            c = a * (1 - t) + b * t
            dots.append(c + (pull - c) * .30 * np.sin(t * np.pi))
        dots.append(b)
    return np.array(dots)


EDGE = outline()


def inside(x, y):
    """Distanza dal contorno dell'ala (negativa dentro)."""
    d, odd = np.full(len(x), 9.0), np.zeros(len(x), bool)
    for (ax, ay), (bx, by) in zip(EDGE, np.roll(EDGE, -1, 0)):
        ex, ey = bx - ax, by - ay
        t = np.clip(((x - ax) * ex + (y - ay) * ey) / (ex * ex + ey * ey), 0, 1)
        d = np.minimum(d, np.hypot(x - ax - t * ex, y - ay - t * ey))
        odd ^= ((ay > y) != (by > y)) & (x < ex * (y - ay) / np.where(ey == 0, 1e-9, ey) + ax)
    return np.where(odd, -d, d).astype(F)


def wing(q):
    x, y, z = q.T
    sheet = np.maximum(inside(x, y), np.abs(z - 1.06 - .11 * smooth(.1, .9, x) + .05 * smooth(.2, -.6, y)) - .020)
    d = chain(q, [(.08, .22, 1.06, .075), (*ELBOW, .046), (*WRIST, .036)])
    for f in FINGERS:
        d = np.minimum(d, limb(q, WRIST if f is not FINGERS[-1] else ELBOW, f, .026, .010))
    return join(d, sheet, .012)


def drake(p):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    d = chain(p, [(0, y, z, r) for y, z, r in BACK], .05)
    d = join(d, chain(p, [(0, 1.00, 1.06, .092), (0, 1.18, 1.05, .062), (0, 1.40, 1.02, .040)]), .03)             # il muso di sopra
    d = join(d, chain(p, [(0, 1.02, .97, .062), (0, 1.17, .87, .042), (0, 1.32, .81, .020)]), .02)                # la mandibola aperta
    d = join(d, chain(q, [(.05, 1.00, 1.12, .036), (.15, .82, 1.22, .030), (.24, .60, 1.30, .022), (.26, .42, 1.42, .007)]), .02)          # le corna
    d = join(d, chain(q, [(.07, .98, 1.03, .028), (.18, .84, 1.03, .008)]), .02)
    for y, z, tall in [(.72, 1.19, .15), (.50, 1.20, .18), (.26, 1.17, .20), (.0, 1.15, .20), (-.26, 1.10, .18), (-.52, 1.09, .16), (-.80, 1.07, .13), (-1.08, 1.04, .10)]:            # la cresta
        d = join(d, limb(p, (0, y, z - .04), (0, y - tall * .8, z + tall * .75), .034, .006), .012)
    d = join(d, chain(q, [(.02, -1.52, .97, .020), (.13, -1.76, .97, .006)]), .02)                                # la punta della coda
    d = join(d, chain(q, [(.09, -.22, .94, .060), (.15, -.46, .84, .036), (.13, -.70, .82, .010)]), .03)          # le zampe, raccolte
    return join(d, wing(q), .04)


v, t = mesh(drake, (-1.50, -1.84, .72), (1.50, 1.48, 1.50), .016, 1400)
n = slope(drake, v, .012)
x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
lift = np.clip((x - SHOULDER[0]) / 1.30, 0, 1) * ((y < .62) & (y > -.62) & (z > .90) & ((x > .30) | (z < 1.2)))
rim = smooth(-.10, .0, inside(x, y)) * (x > .22) * (y < .5)
horn = smooth(1.16, 1.40, z) * (x < .30) * (y > .3)
fin = smooth(1.18, 1.32, z) * (x < .05)
hot = np.maximum.reduce([rim * .5, horn, fin * .9, smooth(1.10, 1.30, y) * .5])
color = np.stack([lift, lift * 0, hot, np.ones(len(v))], 1).astype(np.float32)
bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new("fire_drake")
me.from_pydata(v.tolist(), [], t.tolist())
me.shade_smooth()
me.normals_split_custom_set_from_vertices(n.tolist())
layer = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
layer.data.foreach_set("color", color.ravel())
me.color_attributes.active_color = layer
ob = bpy.data.objects.new("fire_drake", me)
bpy.context.scene.collection.objects.link(ob)
me.calc_loop_triangles()
print("STATS tris=%d size_m=%.2fx%.2fx%.2f" % (len(me.loop_triangles), *ob.dimensions))
bpy.ops.export_scene.gltf(filepath=os.path.abspath(sys.argv[sys.argv.index("--") + 1]), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
