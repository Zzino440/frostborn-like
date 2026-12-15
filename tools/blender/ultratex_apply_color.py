"""Mette il colore di UltraTex su un capo da gioco: scheletro, pesi, UV, normal map, ORM e altri oggetti restano.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/ultratex_apply_color.py -- <capo.glb> <oggetto> <colore.jpg|png> <out.glb>

<colore> l'albedo UltraTex ridotta: 512 JPEG per il gioco, 1024 PNG per la versione alta (icone). Il formato del file
         resta nel .glb (export "AUTO"): i PNG con alpha degli altri materiali (ciuffi del collo) non diventano JPEG.
--orm <roughness.png> <metallic.png> [--metal-gain G] [--rough-floor F]: per i capi di metallo (armature), una texture ORM grande come il
         colore con R = 1 (nessuna occlusione), G = F + (1 - F) × ruvidità (default F 0) e B = metallo × G (default 1) di UltraTex, collegata come in
         shade_outfit._orm. Senza, ruvidità e metallo restano quelli del capo.
--fill-hidden: facce coperte da un altro pezzo (sotto lame e fasce) col tono scuro delle parti viste: UltraTex lì lascia strisce chiare.
--normal <normal.png>: normal map pronta (tangente, OpenGL), es. quella di Tripo cotta da tripo_atlas_split.py --maps.
--normal-from-color S: normal map dal colore (luminosità come altezza, forza S, ~2), per i capi senza bake delle normali.
"""
import os, sys, tempfile

import bpy
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, name, img_path, dst = args[:4]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)

obj = bpy.data.objects[name]
bsdf = next(n for n in obj.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
tex = bsdf.inputs["Base Color"].links[0].from_node
while tex.type != "TEX_IMAGE":  # in mezzo può esserci un MIX (colori dei vertici): l'immagine è su un ingresso qualsiasi
    tex = next(i.links[0].from_node for i in tex.inputs if i.is_linked)
print("OLD", tex.image.name, tuple(tex.image.size))
tex.image = bpy.data.images.load(img_path)
print("NEW", tex.image.name, tuple(tex.image.size), tex.image.file_format)
if "--fill-hidden" in args:
    # UltraTex dipinge solo ciò che vede: sotto lame, alette e fasce sovrapposte lascia strisce chiare a caso, che si
    # intravedono dove il pezzo sopra si stacca. Le facce coperte (lungo la normale c'è un altro pezzo entro 3 cm)
    # prendono la tinta scura delle facce viste, come fossero in ombra.
    from mathutils.bvhtree import BVHTree
    mw = obj.matrix_world
    me = obj.data
    verts = [mw @ v.co for v in me.vertices]
    tree = BVHTree.FromPolygons(verts, [tuple(p.vertices) for p in me.polygons])
    rot = mw.to_3x3()
    hidden = []
    for p in me.polygons:
        n = (rot @ p.normal).normalized()
        c = sum((verts[i] for i in p.vertices), verts[0] * 0) / len(p.vertices)
        hit = tree.ray_cast(c + n * 0.0005, n, 0.03)
        if hit[0] is not None and hit[2] != p.index:
            hidden.append(p)
    w, h = tex.image.size
    uv = me.uv_layers.active.data
    mask = np.zeros((h, w), np.float32)                       # righe come i pixel di Blender (dal basso)
    for p in hidden:
        q = [np.array((uv[i].uv.x * w, uv[i].uv.y * h)) for i in p.loop_indices]
        for t in range(1, len(q) - 1):                         # triangoli a ventaglio
            a_, b_, c_ = q[0], q[t], q[t + 1]
            x0, y0 = np.floor(np.minimum(np.minimum(a_, b_), c_)).astype(int)
            x1, y1 = np.ceil(np.maximum(np.maximum(a_, b_), c_)).astype(int)
            x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, w - 1), min(y1, h - 1)
            if x1 < x0 or y1 < y0:
                continue
            X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            d = (b_[1] - c_[1]) * (a_[0] - c_[0]) + (c_[0] - b_[0]) * (a_[1] - c_[1])
            if abs(d) < 1e-9:
                continue
            l1 = ((b_[1] - c_[1]) * (X - c_[0]) + (c_[0] - b_[0]) * (Y - c_[1])) / d
            l2 = ((c_[1] - a_[1]) * (X - c_[0]) + (a_[0] - c_[0]) * (Y - c_[1])) / d
            inside = (l1 >= -0.02) & (l2 >= -0.02) & (1 - l1 - l2 >= -0.02)
            mask[y0:y1 + 1, x0:x1 + 1] = np.maximum(mask[y0:y1 + 1, x0:x1 + 1], inside)
    for _ in range(2):                                         # +2 px oltre il bordo
        mask = np.maximum.reduce([mask, np.roll(mask, 1, 0), np.roll(mask, -1, 0), np.roll(mask, 1, 1), np.roll(mask, -1, 1)])
    px = np.array(tex.image.pixels[:], np.float32).reshape(h, w, 4)
    seen = px[mask < 0.5][:, :3]
    dark = np.percentile(seen, 25, axis=0)                    # tinta scura delle parti viste
    px[..., :3] = px[..., :3] * (1 - mask[..., None]) + dark * mask[..., None]
    filled = bpy.data.images.new(tex.image.name + "_filled", w, h)
    filled.pixels[:] = px.ravel()
    filled.filepath_raw = os.path.join(tempfile.gettempdir(), os.path.basename(img_path))
    filled.file_format = "JPEG"; filled.save()
    tex.image = bpy.data.images.load(filled.filepath_raw)
    print("HIDDEN facce coperte %d su %d, riempite col tono %s" % (len(hidden), len(me.polygons), np.round(dark, 3)))
if "--orm" in args:
    i = args.index("--orm")
    gain = float(args[args.index("--metal-gain") + 1]) if "--metal-gain" in args else 1.0
    floor = float(args[args.index("--rough-floor") + 1]) if "--rough-floor" in args else 0.0
    w, h = tex.image.size
    chans = []
    for path in args[i + 1:i + 3]:
        m = bpy.data.images.load(path)
        m.scale(w, h)
        chans.append(np.array(m.pixels[:], np.float32).reshape(h, w, 4)[..., 0])
    orm = bpy.data.images.new(name + "_orm", w, h)
    orm.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), np.float32)
    px[..., 1] = floor + (1 - floor) * chans[0]
    px[..., 2] = np.clip(chans[1] * gain, 0, 1)
    orm.pixels[:] = px.ravel()
    # in JPEG come le altre mappe: impacchettata finiva PNG nel .glb (1,2 MB a 1024 contro ~0,2)
    orm.filepath_raw = os.path.join(tempfile.gettempdir(), name + "_orm.jpg")
    orm.file_format = "JPEG"
    orm.save()
    orm = bpy.data.images.load(orm.filepath_raw)
    orm.colorspace_settings.name = "Non-Color"
    orm.name = name + "_orm"
    nt = obj.data.materials[0].node_tree
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = orm
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(t.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    node = nt.nodes.new("ShaderNodeGroup")
    node.node_tree = group
    nt.links.new(sep.outputs["Red"], node.inputs["Occlusion"])
    print("ORM ruvidità %.2f metallo %.2f (×%.1f)" % (px[..., 1].mean(), px[..., 2].mean(), gain))
if "--normal-from-color" in args:
    # rilievo fine (graffi, grana, incisioni) dalla luminosità del colore: più scuro = più basso
    strength = float(args[args.index("--normal-from-color") + 1])
    w, h = tex.image.size
    lum = np.array(tex.image.pixels[:], np.float32).reshape(h, w, 4)[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32)
    for _ in range(2):   # sfocatura leggera: niente rumore che sfarfalla
        lum = (lum + np.roll(lum, 1, 0) + np.roll(lum, -1, 0) + np.roll(lum, 1, 1) + np.roll(lum, -1, 1)) / 5
    dy, dx = np.gradient(lum)
    n = np.dstack([-dx * strength * w / 256, -dy * strength * h / 256, np.ones_like(lum)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    nm = bpy.data.images.new(name + "_normal", w, h)
    nm.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), np.float32); px[..., :3] = n * 0.5 + 0.5
    nm.pixels[:] = px.ravel()
    nm.filepath_raw = os.path.join(tempfile.gettempdir(), name + "_normal.jpg"); nm.file_format = "JPEG"; nm.save()
    nm = bpy.data.images.load(nm.filepath_raw); nm.colorspace_settings.name = "Non-Color"; nm.name = name + "_normal"
    nt = obj.data.materials[0].node_tree
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = nm
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    print("NORMAL dal colore, forza %.1f" % strength)
if "--normal" in args:
    nm = bpy.data.images.load(args[args.index("--normal") + 1]); nm.colorspace_settings.name = "Non-Color"; nm.name = name + "_normal"
    nt = obj.data.materials[0].node_tree
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = nm
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    print("NORMAL", nm.filepath)
print("MODS", [m.type for m in obj.modifiers], len(obj.vertex_groups))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO")
