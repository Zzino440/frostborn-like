"""Finitura di un modello TRELLIS.2 per il gioco: scala reale, origine, un solo oggetto, export .glb pulito.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/finish_model.py -- <in.glb> <out.glb> <dimensione_m> [--flip] [--grip <altezza_m> [--grip2 <altezza_m>] [--handle <diametro_m>]]

<dimensione_m> = lato più lungo dell'oggetto in metri (es. 0.7 per il piccone): il modello viene scalato in proporzione.
Se TRELLIS lo fa sdraiato (lato lungo non verticale) lo raddrizza lungo l'asse principale; --flip = testa e base invertite.
--no-upright = non raddrizzare (oggetti più larghi che alti, es. rocce: il lato lungo è orizzontale ed è giusto così).
--grip = oggetti da impugnare: aggiunge il punto "Grip" sull'asse del manico, <altezza_m> dalla sua estremità bassa
  (centro del pugno). L'asse si ricava dal 40% basso del modello (il manico), quindi va bene anche se TRELLIS lo fa inclinato.
  Assi in Godot: +Y lungo il manico verso la testa, +X verso il lato che colpisce, nel piano principale dell'oggetto
  (se il lato è al contrario, ruota Grip di 180° su Y in Blender).
  Il gioco allinea Grip al punto di presa della mano destra (docs/character.md → "Oggetti in mano").
--grip2 = oggetti da impugnare anche a due mani: aggiunge "Grip2", punto della mano sinistra sullo stesso asse e con gli
  stessi assi, <altezza_m> dall'estremità bassa. Destrorso: la sinistra sta più in basso (verso il fondo del manico),
  la destra più in alto; mani a contatto = 10-11 cm tra i due punti. Senza Grip2 l'oggetto si tiene solo a una mano.
--handle = diametro del manico impugnabile (default 0.05 = 5 cm: il pugno, che chiuso stringe 4 cm, resta appena aperto). Il manico, dalla base
  fino alla testa, viene stretto verso il suo asse se è più spesso; la testa non si tocca. Il diametro finale va in
  Grip come proprietà "handle_diameter" (extras glTF): il gioco apre la mano di conseguenza.
Origine: centro della base (il modello poggia su Y=0 in Godot). Assi glTF standard (+Y su, fronte -Z… come esce da TRELLIS).
Materiale e texture restano quelli di TRELLIS (colore, ORM, normal): l'exporter glTF li reimpacchetta.
Stampa una riga "STATS" con triangoli, dimensioni, texture.
"""
import os
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out, size_m = args[:3]
size_m = float(size_m)
grip_m = float(args[args.index("--grip") + 1]) if "--grip" in args else None
grip2_m = float(args[args.index("--grip2") + 1]) if "--grip2" in args else None
handle_d = float(args[args.index("--handle") + 1]) if "--handle" in args else 0.05

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]

# Un solo oggetto, trasformazioni applicate, senza genitori (empty dell'import)
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
if len(meshes) > 1:
    bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
for o in [o for o in bpy.context.scene.objects if o is not obj]:
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# In piedi: se il lato lungo non è verticale (TRELLIS a volte sdraia gli oggetti lunghi, es. la lancia), l'asse
# principale del modello va su Z; resta in alto l'estremità che era più alta, --flip inverte le estremità.
import numpy as np
co = np.array([v.co[:] for v in obj.data.vertices])
if "--no-upright" not in args and ((co.max(0) - co.min(0)).argmax() != 2 or "--flip" in args):
    c = co - co.mean(0)
    a = Vector(np.linalg.eigh(c.T @ c)[1][:, -1])
    a = -a if a.z < 0 else a
    a = -a if "--flip" in args else a
    obj.data.transform(a.rotation_difference(Vector((0, 0, 1))).to_matrix().to_4x4())
    obj.data.update()
    bpy.context.view_layer.update()
    print(f"UPRIGHT asse principale raddrizzato (era {a.angle(Vector((0, 0, 1))) * 57.2958:.1f} gradi dalla verticale)")

# Scala: lato più lungo = size_m
pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
k = size_m / max(hi - lo)
obj.scale = (k, k, k)
bpy.ops.object.transform_apply(scale=True)

# Origine al centro della base (Z di Blender = Y di Godot)
lo, hi = lo * k, hi * k
base = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
obj.data.transform(__import__("mathutils").Matrix.Translation(-base))
obj.location = (0, 0, 0)
obj.name = obj.data.name = os.path.splitext(os.path.basename(out))[0]

# Punto di presa: empty sull'asse del manico (Z di Blender = Y di Godot)
if grip_m is not None:
    from mathutils import Matrix
    height = (hi - lo).z
    # centro (x, y) del manico a fette di altezza, nel 40% basso del modello
    zs, xs, ys = [], [], []
    for i in range(8):
        z0, z1 = height * 0.4 * i / 8, height * 0.4 * (i + 1) / 8
        sl = [v.co for v in obj.data.vertices if z0 <= v.co.z < z1]
        if sl:
            zs.append((z0 + z1) / 2)
            xs.append((min(c.x for c in sl) + max(c.x for c in sl)) / 2)
            ys.append((min(c.y for c in sl) + max(c.y for c in sl)) / 2)
    def fit(a, b):  # retta b = m*a + q ai minimi quadrati
        n, sa, sb = len(a), sum(a), sum(b)
        m = (n * sum(i * j for i, j in zip(a, b)) - sa * sb) / (n * sum(i * i for i in a) - sa * sa)
        return m, (sb - m * sa) / n
    mx, qx = fit(zs, xs)
    my, qy = fit(zs, ys)
    axis = Vector((mx, my, 1.0)).normalized()
    side = Vector((0, 1, 0)).cross(axis).normalized()   # perpendicolare al manico nel piano X-Z di Blender
    # Manico: raggio misurato attorno alla presa; testa = prima fetta (salendo) molto più larga del manico
    p0 = Vector((qx, qy, 0.0))
    polar = []
    for v in obj.data.vertices:
        d = v.co - p0
        t_ax = d.dot(axis)
        polar.append((v, t_ax, d - axis * t_ax))
    def radius_at(t):  # raggio del manico attorno all'altezza t (80° percentile: ignora i nodi del legno)
        near = sorted(r.length for _, t_ax, r in polar if abs(t_ax - t) < 0.05)
        return near[int(len(near) * 0.8)]
    r_handle = radius_at(grip_m)
    head_t = max(t_ax for _, t_ax, _ in polar)
    t_scan = grip_m
    while t_scan < head_t:
        sl = [r.length for _, t_ax, r in polar if t_scan <= t_ax < t_scan + 0.02]
        if sl and max(sl) > 2.0 * r_handle:
            head_t = t_scan
            break
        t_scan += 0.02
    k = min(1.0, handle_d / (2 * r_handle))
    if k < 1.0:
        for v, t_ax, r in polar:
            if t_ax < head_t - 0.01:
                v.co = p0 + axis * t_ax + r * k
    final_d = 2 * r_handle * k

    for name, t in [("Grip", grip_m), ("Grip2", grip2_m)]:
        if t is None:
            continue
        grip = bpy.data.objects.new(name, None)
        grip["handle_diameter"] = round(final_d if name == "Grip" else min(2 * radius_at(t), final_d), 3)
        grip.matrix_world = Matrix.Translation(Vector((qx, qy, 0.0)) + axis * t) @ Matrix(
            (side, axis.cross(side), axis)).transposed().to_4x4()
        bpy.context.scene.collection.objects.link(grip)
        print(f"GRIP {name} manico inclinato di {axis.angle(Vector((0, 0, 1))) * 57.2958:.1f} gradi, punto {tuple(round(c, 3) for c in grip.location)}, "
              f"diametro {2 * r_handle:.3f} -> {grip['handle_diameter']:.3f} m fino a {head_t:.2f} m (testa)")

obj.data.calc_loop_triangles()
tris = len(obj.data.loop_triangles)
dims = (hi - lo)

bpy.ops.export_scene.gltf(
    filepath=out, export_format="GLB", use_selection=False,
    export_image_format="AUTO", export_yup=True, export_apply=True, export_extras=True,
)
texs = sorted({f"{im.size[0]}x{im.size[1]}" for im in bpy.data.images if im.size[0]})
print(f"STATS tris={tris} size_m={dims.x:.2f}x{dims.y:.2f}x{dims.z:.2f} "
      f"textures={len([i for i in bpy.data.images if i.size[0]])} ({', '.join(texs)}) "
      f"file_mb={os.path.getsize(out) / 1048576:.2f}" + (f" grip_m={grip_m}" if grip_m is not None else "") + (f" grip2_m={grip2_m}" if grip2_m is not None else ""))
