"""Due .glb dello stesso capo sono la stessa mesh? Confronta posizioni e UV faccia per faccia.
Serve dopo aver toccato una base o wear_rules.py: la ricetta di un capo approvato deve ridare lo stesso capo
(stesse UV = la sua texture vale ancora). Riga finale: `SAME ok` oppure `SAME diversi`.

    blender.exe --background --factory-startup --python tools/blender/wear_same.py -- <a.glb> <b.glb> <oggetto>
"""
import bpy, sys

a, b, name = sys.argv[sys.argv.index("--") + 1:][:3]


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    o = bpy.data.objects[name]
    m, mw, uv = o.data, o.matrix_world, o.data.uv_layers.active.data
    return len(m.polygons), [(mw @ m.vertices[l.vertex_index].co, uv[l.index].uv.copy()) for l in m.loops]


fa, la = load(a)
fb, lb = load(b)
print("SAME facce %d/%d, angoli %d/%d" % (fa, fb, len(la), len(lb)))
same = len(la) == len(lb)
if same:
    dp = max((p - q).length for (p, _), (q, _) in zip(la, lb))
    du = max((u - v).length for (_, u), (_, v) in zip(la, lb))
    print("SAME scarto massimo: posizione %.2f mm, UV %.5f" % (dp * 1000, du))
    same = dp < 0.0005 and du < 0.001
print("SAME ok" if same else "SAME diversi")
