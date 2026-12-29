"""Il cervo di fuoco del Bastone del cervo (`FireStag`, docs/combat.md → «Il Veggente»): una forma sola nel pieno del balzo, senza texture né ossa.
  blender --background --factory-startup --python tools/sculpt/fire_stag.py -- <out.glb>        (~10 s)
Metri veri, alto Z, corre verso +Y (in Godot −Z). Nel colore dei vertici c'è quello che serve allo shader per farlo galoppare:
R quanto il punto segue la zampa (0 all'anca, 1 allo zoccolo), G che zampa è (0 davanti, 1 dietro), B quanto è verso la punta dei palchi."""
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import F, V, egg, join, limb, mesh, slope

FORE, HIND = (.24, .98), (-.42, .98)                                # dove girano le zampe: y, z (gli stessi numeri in fire_stag.gdshader)


def chain(q, points, k=.03):
    d = np.full(len(q), 9.0, F)
    for a, b in zip(points, points[1:]):
        d = join(d, limb(q, a[:3], b[:3], a[3], b[3]), k)
    return d


def stag(p):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    d = limb(p, (0, -.36, 1.05), (0, .24, 1.03), .170, .205)                                                      # il tronco, più fondo al petto
    d = join(d, egg(p, (0, -.44, 1.06), (.165, .20, .19)), .06)
    d = join(d, chain(p, [(0, .30, 1.10, .165), (0, .52, 1.34, .115), (0, .64, 1.50, .085)]), .08)               # il collo
    d = join(d, chain(p, [(0, .64, 1.53, .082), (0, .78, 1.49, .062), (0, .92, 1.42, .036)]), .03)               # la testa
    d = join(d, chain(q, [(.05, .60, 1.56, .030), (.17, .52, 1.60, .010)]), .02)                                    # orecchi
    d = join(d, chain(p, [(0, -.60, 1.14, .045), (0, -.72, 1.22, .018)]), .03)                                     # la coda
    fore = chain(q, [(.09, .24, .98, .105), (.10, .50, .82, .060), (.10, .78, .74, .034), (.10, .98, .60, .026), (.10, 1.03, .56, .030)])
    hind = chain(q, [(.09, -.42, .98, .130), (.11, -.60, .74, .068), (.11, -.88, .66, .036), (.11, -1.10, .48, .026), (.11, -1.15, .42, .030)])
    return join(join(d, fore, .05), join(hind, antlers(q), 0), .05)


def antlers(q):
    beam = [(.045, .62, 1.58, .030), (.13, .54, 1.70, .028), (.25, .46, 1.84, .026), (.31, .46, 2.02, .022), (.28, .54, 2.20, .010)]
    d = chain(q, beam)
    for tine in ([(.08, .58, 1.64, .024), (.12, .76, 1.70, .018), (.13, .84, 1.82, .007)], [(.20, .49, 1.78, .024), (.24, .66, 1.86, .017), (.25, .72, 1.98, .007)],
                 [(.31, .46, 1.98, .022), (.42, .42, 2.10, .015), (.44, .42, 2.24, .007)], [(.30, .50, 2.10, .017), (.33, .38, 2.24, .012), (.32, .34, 2.34, .006)]):
        d = join(d, chain(q, tine), .02)
    return d


v, t = mesh(stag, (-.56, -1.24, .34), (.56, 1.12, 2.40), .017, 1000)
n = slope(stag, v, .012)
y, z = v[:, 1], v[:, 2]
reach = np.where(y > 0, np.hypot(y - FORE[0], z - FORE[1]) / .90, np.hypot(y - HIND[0], z - HIND[1]) / .92)
leg = np.clip((reach - .16) / .84, 0, 1) * np.where(y > 0, z < .93, z < .90)
color = np.stack([leg, (y < 0) * 1.0, np.clip((z - 1.56) / .75, 0, 1), np.ones(len(v))], 1).astype(np.float32)

bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new("fire_stag")
me.from_pydata(v.tolist(), [], t.tolist())
me.shade_smooth()
me.normals_split_custom_set_from_vertices(n.tolist())
layer = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
layer.data.foreach_set("color", color.ravel())
me.color_attributes.active_color = layer
ob = bpy.data.objects.new("fire_stag", me)
bpy.context.scene.collection.objects.link(ob)
me.calc_loop_triangles()
print("STATS tris=%d size_m=%.2fx%.2fx%.2f" % (len(me.loop_triangles), *ob.dimensions))
bpy.ops.export_scene.gltf(filepath=os.path.abspath(sys.argv[sys.argv.index("--") + 1]), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
