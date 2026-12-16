"""Riporta colore, ruvidità e metallo di un capo approvato (UltraTex 4K sulle sue UV) su una nuova mesh dello stesso capo
(UV diverse), con l'AO cotta dallo script di fit, e rifà i materiali per zona invece della stima di UltraTex.

  blender.exe --background --factory-startup --python tools/blender/wear_transfer.py -- \
      <nuovo.glb> <nuovo_ao.png> <vecchio.glb> <albedo4k> <rough4k> <metal4k> <out_dir> --name wear_mail_huscarl \
      [--tex 1024] [--zones] [--metal-lift 0]

--zones: ruvidità e metallo da una maschera dei materiali ricavata dal colore (maglia = dettaglio fitto grigio,
         bronzo = arancio saturo e chiaro, ruggine = arancio scuro, cuoio = quasi nero e neutro,
         piastra = il resto metallico), valori in ZONES. Senza: ruvidità e metallo di UltraTex come prima.
--ao-in-color K: moltiplica anche l'albedo per l'AO (forza K, 0..1).
--clean: stile pulito a blocchi (con --zones): un materiale per triangolo (zona più presente, poi maggioranza coi
         vicini: i confini seguono i bordi dei pezzi), colori fissi CLEAN_COL, leggera sfumatura in altezza, maglia ad anelli di misura costante (--mail-ring, m); niente ruggine né macchie.
--metal-lift L: schiarisce l'albedo delle zone metalliche verso un grigio acciaio (0..1): il metallo vive del colore
         riflesso, con l'albedo scura di UltraTex esce nero.
Esce <name>_t.glb (scheletro, pesi, normal map tenuti) e le immagini usate, più <name>_zones.png per controllo.
"""
import argparse, os, sys

import bpy
import numpy as np

p = argparse.ArgumentParser()
for k in ("new", "ao", "old", "alb", "rough", "metal", "out"):
    p.add_argument(k)
p.add_argument("--name", required=True)
p.add_argument("--tex", type=int, default=1024)
p.add_argument("--zones", action="store_true")
p.add_argument("--metal-lift", type=float, default=0.0)
p.add_argument("--ao-in-color", type=float, default=0.0)
p.add_argument("--clean", action="store_true")
p.add_argument("--mail-ring", type=float, default=0.012)
a = p.parse_args(sys.argv[sys.argv.index("--") + 1:])
os.makedirs(a.out, exist_ok=True)
BAKE = 1024  # = lato della texture finale: la copia è per pixel (Python), a 2048 diventa lenta

# (metallo, ruvidità): metallo al più 0,6 (wear_rules)
# --clean: colori fissi per materiale (numeri del file sRGB), chiari e distinti tra loro
CLEAN_COL = {"plate": (0.62, 0.63, 0.65), "mail": (0.50, 0.51, 0.53), "bronze": (0.66, 0.48, 0.24), "leather": (0.30, 0.19, 0.12)}
ZONES = {"plate": (0.6, 0.42), "mail": (0.6, 0.5), "bronze": (0.6, 0.35), "rust": (0.0, 0.9), "leather": (0.0, 0.72)}

bpy.ops.wm.read_factory_settings(use_empty=True)


def imp(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
    junk = [o for o in new if o.type == "MESH" and len(o.data.vertices) < 100]
    keep = [o for o in new if o not in junk]
    for o in junk:
        bpy.data.objects.remove(o)
    return keep


new_objs = imp(a.new)
low = next(o for o in new_objs if o.type == "MESH" and o.name.startswith(a.name))
old_all = imp(a.old)
old_objs = [o for o in old_all if o.type == "MESH"]
old_rigs = [o for o in old_all if o.type != "MESH"]  # via prima dell'export: con due scheletri la pelle si lega male

# copia per punto più vicino (non a raggi: le due mesh distano pochi mm, ma normali girate e pezzi sovrapposti
# mandavano i raggi della cottura sulla superficie sbagliata): ogni pixel delle UV nuove → punto 3D → punto più
# vicino sulla mesh vecchia → sue UV → pixel delle mappe 4K
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

keep_mats = list(low.data.materials)
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
ov, otri, ouv = [], [], []
for ob in old_objs:
    me = ob.evaluated_get(dg).to_mesh(); me.calc_loop_triangles(); uvl = me.uv_layers.active.data
    base = len(ov); ov += [ob.matrix_world @ v.co for v in me.vertices]
    for t in me.loop_triangles:
        otri.append(tuple(base + i for i in t.vertices)); ouv.append([uvl[l].uv.copy() for l in t.loops])
tree = BVHTree.FromPolygons(ov, otri)

me = low.evaluated_get(dg).to_mesh(); me.calc_loop_triangles(); uvl = me.uv_layers.active.data
lw = [low.matrix_world @ v.co for v in me.vertices]
src_uv = np.full((BAKE, BAKE, 2), np.nan, np.float32)
tri_of = np.full((BAKE, BAKE), -1, np.int32); bar = np.zeros((BAKE, BAKE, 3), np.float32)
tris = list(me.loop_triangles)
for t in tris:
    P = [lw[i] for i in t.vertices]
    U = np.array([uvl[l].uv[:] for l in t.loops]) * BAKE - 0.5
    x0, y0 = np.floor(U.min(0)).astype(int); x1, y1 = np.ceil(U.max(0)).astype(int)
    x0, y0 = max(x0 - 1, 0), max(y0 - 1, 0); x1, y1 = min(x1 + 1, BAKE - 1), min(y1 + 1, BAKE - 1)
    xs, ys = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
    q = np.stack([xs.ravel(), ys.ravel()], 1).astype(np.float64)
    (ax, ay), (bx, by), (cx, cy) = U
    den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(den) < 1e-12:
        continue
    w0 = ((by - cy) * (q[:, 0] - cx) + (cx - bx) * (q[:, 1] - cy)) / den
    w1 = ((cy - ay) * (q[:, 0] - cx) + (ax - cx) * (q[:, 1] - cy)) / den
    w2 = 1 - w0 - w1
    tol = -1.5 / max(1.0, np.abs(U.max(0) - U.min(0)).max())  # un pixel e mezzo di bordo (margine)
    inside = (w0 >= tol) & (w1 >= tol) & (w2 >= tol)
    for (px, py), a0, a1, a2 in zip(q[inside].astype(int), w0[inside], w1[inside], w2[inside]):
        if not np.isnan(src_uv[py, px, 0]) and min(a0, a1, a2) < 0:
            continue  # il pixel del margine non copre quello già dentro un triangolo
        pos = P[0] * a0 + P[1] * a1 + P[2] * a2
        loc, _, fi, _ = tree.find_nearest(pos)  # senza limite: dove la forma nuova si scosta prende il punto più vicino
        if loc is None:
            continue
        T = otri[fi]; tu = ouv[fi]
        uvp = barycentric_transform(loc, ov[T[0]], ov[T[1]], ov[T[2]], tu[0].to_3d(), tu[1].to_3d(), tu[2].to_3d())
        src_uv[py, px] = uvp.x, uvp.y
        tri_of[py, px] = t.index; bar[py, px] = a0, a1, a2
cov = ~np.isnan(src_uv[..., 0])
print("TRANSFER pixel coperti %.1f%%" % (100 * cov.mean()))


def sample(path):
    im = bpy.data.images.load(path); im.colorspace_settings.name = "Non-Color"
    w, h = im.size
    px = np.array(im.pixels[:], np.float32).reshape(h, w, 4)[..., :3]
    uv = np.nan_to_num(src_uv)
    # bilineare: col pixel più vicino i bordi di ruggine e piastre uscivano a scalini
    fx = np.clip(uv[..., 0] * w - 0.5, 0, w - 1); fy = np.clip(uv[..., 1] * h - 0.5, 0, h - 1)
    x0 = np.floor(fx).astype(int); y0 = np.floor(fy).astype(int)
    x1 = np.minimum(x0 + 1, w - 1); y1 = np.minimum(y0 + 1, h - 1)
    tx = (fx - x0)[..., None]; ty = (fy - y0)[..., None]
    out = (px[y0, x0] * (1 - tx) + px[y0, x1] * tx) * (1 - ty) + (px[y1, x0] * (1 - tx) + px[y1, x1] * tx) * ty
    out[~cov] = 0
    return out


alb = sample(a.alb)          # file sRGB letto come numeri: si riscrive uguale
rou = sample(a.rough)[..., 0]
met = sample(a.metal)[..., 0]
print("TRANSFER copiati albedo/ruvidità/metallo a", BAKE)

ao_img = bpy.data.images.load(a.ao); ao_img.colorspace_settings.name = "Non-Color"
ao_img.scale(BAKE, BAKE)
ao = np.array(ao_img.pixels[:], np.float32).reshape(BAKE, BAKE, 4)[..., 0]

if a.zones:
    mx, mn = alb.max(2), alb.min(2)
    v = mx; sat = np.where(mx > 1e-4, (mx - mn) / np.maximum(mx, 1e-4), 0)
    r, g, bl = alb[..., 0], alb[..., 1], alb[..., 2]
    orange = (r > g) & (g >= bl * 0.9) & (sat > 0.35)
    # dettaglio fitto: differenza dal colore sfocato (la maglia ha anelli chiari e buchi scuri a ~4 px)
    from numpy.lib.stride_tricks import sliding_window_view as sw
    lum = alb.mean(2)
    pad = np.pad(lum, 3, mode="edge")
    blur = sw(pad, (7, 7)).mean((2, 3))
    hf = np.abs(lum - blur)
    hfm = sw(np.pad(hf, 4, mode="edge"), (9, 9)).mean((2, 3))
    zone = np.full(lum.shape, "plate", object)
    zone[(v < 0.125) & (sat < 0.3)] = "leather"   # UltraTex dà metallo ~0,8 anche alla cintura: non lo si guarda
    zone[(hfm > 0.07) & cov] = "mail"
    zone[orange & (v >= 0.35)] = "bronze"
    zone[orange & (v < 0.35) & (sat > 0.45)] = "rust"
    met2 = np.zeros_like(met); rou2 = np.zeros_like(rou)
    col = {"plate": (90, 90, 100), "mail": (200, 200, 200), "bronze": (220, 140, 40), "rust": (150, 50, 20), "leather": (60, 35, 20)}
    prev = np.zeros(alb.shape, np.float32)
    for k, (mv, rv) in ZONES.items():
        m = zone == k
        met2[m] = mv; rou2[m] = rv
        prev[m] = np.array(col[k]) / 255.0
        print("TRANSFER zona %-7s %5.1f%%" % (k, 100 * (m & cov).sum() / cov.sum()))
    # il dettaglio di UltraTex resta come variazione di ruvidità (graffi, usura), non come valore
    rou2 = np.clip(rou2 + (rou - rou.mean()) * 0.5, 0.05, 1)
    met, rou = met2, rou2
    zi = bpy.data.images.new(a.name + "_zones", BAKE, BAKE)
    zi.pixels[:] = np.dstack([prev, np.ones(lum.shape)])[...].astype(np.float32).ravel()
    zi.filepath_raw = os.path.join(a.out, a.name + "_zones.png"); zi.file_format = "PNG"; zi.save()

if a.metal_lift > 0:
    steel = np.array([0.55, 0.56, 0.58])  # grigio acciaio in numeri del file (sRGB)
    k = (met[..., None] / 0.6) * a.metal_lift
    # alza la luminosità tenendo graffi e macchie: albedo * (steel / media) mescolato
    meanv = max(1e-3, float(alb[met > 0.3].mean())) if (met > 0.3).any() else 1.0
    alb = alb * (1 - k) + np.clip(alb / meanv * steel, 0, 1) * k
    print("TRANSFER metallo schiarito: media albedo metallo %.3f, lift %.2f" % (meanv, a.metal_lift))

if a.clean:
    # 1. una zona per triangolo, poi maggioranza coi vicini (vertici saldati per posizione: le cuciture UV dividono)
    names = ["plate", "mail", "bronze", "leather"]
    zi_px = np.zeros(zone.shape, np.int8)
    for i, k in enumerate(names):
        zi_px[zone == k] = i
    zi_px[zone == "rust"] = 0
    nt_ = len(tris)
    cnt = np.zeros((nt_, len(names)))
    ok = tri_of >= 0
    np.add.at(cnt, (tri_of[ok], zi_px[ok]), 1)
    tz = cnt.argmax(1)
    key = {}
    vk = [key.setdefault((round(v.x, 4), round(v.y, 4), round(v.z, 4)), len(key)) for v in lw]
    edges = {}
    for t in tris:
        q3 = [vk[i] for i in t.vertices]
        for e in ((q3[0], q3[1]), (q3[1], q3[2]), (q3[2], q3[0])):
            edges.setdefault(tuple(sorted(e)), []).append(t.index)
    nb = [[] for _ in range(nt_)]
    for fs in edges.values():
        for f in fs:
            nb[f] += [g for g in fs if g != f]
    area = np.array([((lw[t.vertices[1]] - lw[t.vertices[0]]).cross(lw[t.vertices[2]] - lw[t.vertices[0]])).length / 2 for t in tris])  # in metri: t.area è nelle unità locali del glb
    for _ in range(2):
        new = tz.copy()
        for f in range(nt_):
            sc = np.zeros(len(names)); sc[tz[f]] += 1.5 * area[f]
            for g in nb[f]:
                sc[tz[g]] += area[g]
            new[f] = sc.argmax()
        tz = new
    zpx = np.where(ok, tz[np.maximum(tri_of, 0)], 0)
    # 2. colore unico per zona: mediana del colore approvato sui pixel della zona (dopo il metallo schiarito)
    V = np.array([v[:] for v in lw]); TV = np.array([t.vertices[:] for t in tris])
    pos = np.einsum("hwk,hwkc->hwc", bar, V[TV[np.maximum(tri_of, 0)]])
    zmin, zmax = V[:, 2].min(), V[:, 2].max()
    grad = 0.86 + 0.14 * np.clip((pos[..., 2] - zmin) / (zmax - zmin), 0, 1)
    out_alb = np.zeros_like(alb); met = np.zeros_like(met); rou = np.zeros_like(rou)
    for i, k in enumerate(names):
        m = (zpx == i) & ok
        if not m.any():
            continue
        c = np.array(CLEAN_COL[k])  # la mediana del colore approvato dava un acciaio quasi nero e tutto uguale
        out_alb[m] = c; met[m] = ZONES[k][0]; rou[m] = ZONES[k][1]
        print("CLEAN zona %-7s %5.1f%% colore %s" % (k, 100 * m.sum() / ok.sum(), np.round(c, 3)))
    # 3. maglia: anelli sfalsati di misura costante sulla superficie (texel → metri dalla densità media delle UV)
    uv_a = sum(abs(np.cross(np.array(uvl[t.loops[1]].uv) - uvl[t.loops[0]].uv, np.array(uvl[t.loops[2]].uv) - uvl[t.loops[0]].uv)) / 2 for t in tris)
    tex_m = np.sqrt(area.sum() / uv_a) / BAKE
    per = a.mail_ring / tex_m
    yy, xx = np.mgrid[0:BAKE, 0:BAKE].astype(np.float32)
    row = np.floor(yy / (per * 0.75)); xs = xx / per + 0.5 * (row % 2)
    dx = xs - np.round(xs); dy = yy / (per * 0.75) - row - 0.5
    rr = np.sqrt(dx ** 2 + (dy * 0.75) ** 2)
    ring = np.clip(1 - np.abs(rr - 0.3) / 0.14, 0, 1)
    mm = (zpx == 1) & ok
    out_alb[mm] *= (0.72 + 0.4 * ring[mm])[:, None]
    rou[mm] = np.clip(rou[mm] + 0.15 * (1 - ring[mm]), 0, 1)
    print("CLEAN maglia: anello %.1f cm = %.1f pixel" % (a.mail_ring * 100, per))
    alb = np.clip(out_alb * grad[..., None], 0, 1)
    zv = np.array([(90, 90, 100), (200, 200, 200), (220, 140, 40), (60, 35, 20)]) / 255.0
    zi2 = bpy.data.images.new(a.name + "_zones_clean", BAKE, BAKE)
    zi2.pixels[:] = np.dstack([zv[zpx] * ok[..., None], np.ones(zpx.shape)]).astype(np.float32).ravel()
    zi2.filepath_raw = os.path.join(a.out, a.name + "_zones_clean.png"); zi2.file_format = "PNG"; zi2.save()


def save(arr, name, size, fmt="PNG", noncolor=True):
    im = bpy.data.images.new(name, BAKE, BAKE)
    if noncolor:
        im.colorspace_settings.name = "Non-Color"
    px = arr if arr.ndim == 3 else np.dstack([arr] * 3)
    im.pixels[:] = np.dstack([px, np.ones(px.shape[:2])]).astype(np.float32).ravel()
    im.scale(size, size)
    im.filepath_raw = os.path.join(a.out, name + (".png" if fmt == "PNG" else ".jpg")); im.file_format = fmt
    im.save()
    im.colorspace_settings.name = "Non-Color" if noncolor else "sRGB"
    return im


if a.ao_in_color > 0:  # Godot usa l'AO dell'ORM solo sulla luce ambiente: al sole le fessure restano chiare
    alb = alb * (1 - a.ao_in_color + a.ao_in_color * ao[..., None])
alb_img = save(np.clip(alb, 0, 1), a.name + "_albedo", a.tex, "JPEG", noncolor=True)
alb_img.colorspace_settings.name = "sRGB"
orm = np.dstack([ao, np.clip(rou, 0, 1), np.clip(met, 0, 1)])
orm_img = save(orm, a.name + "_orm", a.tex, "JPEG")

# materiale finale: normal map del fit tenuta, colore e ORM nuovi
low.data.materials.clear()
mat = keep_mats[0]; low.data.materials.append(mat); nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
for k in ("Base Color", "Roughness", "Metallic"):
    for l in list(bsdf.inputs[k].links):
        nt.links.remove(l)
ct = nt.nodes.new("ShaderNodeTexImage"); ct.image = alb_img
nt.links.new(ct.outputs[0], bsdf.inputs["Base Color"])
ot = nt.nodes.new("ShaderNodeTexImage"); ot.image = orm_img
sep = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(ot.outputs[0], sep.inputs[0])
nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"]); nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
group = bpy.data.node_groups.get("glTF Material Output")
if group is None:
    group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
gn = nt.nodes.new("ShaderNodeGroup"); gn.node_tree = group
nt.links.new(sep.outputs["Red"], gn.inputs["Occlusion"])

for ob in old_objs + old_rigs:
    bpy.data.objects.remove(ob)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.data.objects:
    if o.type == "MESH" or o is arm:
        o.select_set(True)
bpy.context.view_layer.objects.active = arm
out = os.path.join(a.out, a.name + "_t.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False)
print("TRANSFER (pixel coperti) AO media %.3f | ruvidità %.3f | metallo %.3f" % (ao[cov].mean(), rou[cov].mean(), met[cov].mean()))
print("TRANSFER ->", out)
