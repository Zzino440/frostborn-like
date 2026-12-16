"""Set colorato da Tripo: la parte di un capo coperta da un altro capo (manica sotto i bracciali, fondo delle braghe negli
stivali, cima delle braghe sotto la tunica) prende il colore del capo che la copre. Qui torna del colore del capo stesso.

  blender.exe --background --factory-startup --python tools/blender/tripo_set_fix_covered.py -- <set_colorato.glb> \
      <set_to_body.json> <cartella_uscita> [--max-dist 0.06]

Coperto = punto della texture (griglia 256) che, lungo la normale della sua faccia, trova un capo di uno strato più esterno (LAYER) entro --max-dist (m, sul corpo). Nella texture
quei punti (+4 px, allargati sul colore dipinto di bracciali e stivali: GROW_FROM) prendono la tinta dominante delle parti viste del capo, con le ombre larghe (luminanza sfocata)
dell'originale; bordo sfumato. Esce `<capo>_albedo.png` per ogni capo (anche invariato) e `<capo>_coperto.png` (maschera).
"""
import bpy, sys, json, numpy as np
from mathutils import Matrix
from mathutils.bvhtree import BVHTree
args = sys.argv[sys.argv.index("--") + 1:]
src, mpath, outdir = args[:3]
MAXD = float(args[args.index("--max-dist") + 1]) if "--max-dist" in args else 0.06
TN = {5197: "boots", 2606: "bracers", 4350: "hood", 1552: "trousers", 6038: "tunic",  # triangoli del set seidr
      5240: "boots", 2815: "cap", 16770: "coat", 5130: "gloves", 1953: "trousers",  # e del raider
      1726: "boots", 1315: "bracers", 10053: "coat", 2769: "trousers"}  # e del runekeeper
# strati: un capo è coperto solo da uno strato più esterno (sennò le pareti interne di stivali, cappuccio e bracciali,
# che guardano verso la gamba, la testa o la manica, prendevano il colore di quel che sta dentro)
LAYER = {"trousers": 0, "tunic": 1, "coat": 1, "boots": 2, "bracers": 2, "gloves": 2, "hood": 2, "cap": 2}
# bracciali e stivali: Tripo ne dipinge il colore oltre il bordo vero (fascia di cuoio al gomito della tunica). Da lì la
# zona si allarga fino a GROW px sui punti collegati di colore più vicino al loro che a quello del capo. Il cappuccio no:
# il suo rosso è anche il colore della lista e del collo della tunica.
GROW_FROM = {"boots", "bracers", "gloves"}; GROW = 48
NEAR = 0.15  # e su tutti i punti entro NEAR m da loro (fascia staccata dietro il gomito, 5-8 cm sopra il bracciale)
ID = {k: i + 1 for i, k in enumerate(TN.values())}
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
M = Matrix(json.load(open(mpath)))
objs = {}
for o in bpy.data.objects:
    if o.type != "MESH": continue
    o.data.calc_loop_triangles()
    objs[TN[len(o.data.loop_triangles)]] = o
world = {}
for k, o in objs.items():
    mw = M @ o.matrix_world
    world[k] = [mw @ v.co for v in o.data.vertices]
bvh = {k: BVHTree.FromPolygons(world[k], [tuple(p.vertices) for p in objs[k].data.polygons]) for k in objs}

def blur(a, r):
    for _ in range(3):
        for ax in (0, 1):
            c = np.cumsum(np.pad(a, [(r + 1, r) if i == ax else (0, 0) for i in range(a.ndim)], mode="edge"), axis=ax)
            a = (np.take(c, range(2 * r + 1, c.shape[ax]), axis=ax) - np.take(c, range(0, c.shape[ax] - 2 * r - 1), axis=ax)) / (2 * r + 1)
    return a

for k, o in objs.items():
    me = o.data; V = world[k]
    img = next(n for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE").image
    w, h = img.size
    px = np.array(img.pixels[:], np.float32).reshape(h, w, 4)
    # punto per punto della texture (griglia RES×RES): posizione sul capo, raggio lungo la normale della faccia.
    # Per faccia intera i triangoli lunghi a cavallo della cima degli stivali restavano a strisce.
    RES = 256
    hitm = np.zeros((RES, RES), np.float32); who = np.zeros((RES, RES), np.float32); nearw = np.zeros((RES, RES), np.float32)
    uv = me.uv_layers.active.data
    ncov = 0
    for p in me.polygons:
        P3 = [V[me.loops[i].vertex_index] for i in p.loop_indices]
        q = [np.array((uv[i].uv.x * RES, uv[i].uv.y * RES)) for i in p.loop_indices]
        n = (P3[1] - P3[0]).cross(P3[2] - P3[0]).normalized()
        for t in range(1, len(q) - 1):
            A, B, C = q[0], q[t], q[t + 1]
            x0, y0 = np.floor(np.minimum(np.minimum(A, B), C)).astype(int)
            x1, y1 = np.ceil(np.maximum(np.maximum(A, B), C)).astype(int)
            x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, RES - 1), min(y1, RES - 1)
            if x1 < x0 or y1 < y0: continue
            dd = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1])
            if abs(dd) < 1e-9: continue
            for yy in range(y0, y1 + 1):
                for xx in range(x0, x1 + 1):
                    X, Y = xx + 0.5, yy + 0.5
                    l1 = ((B[1] - C[1]) * (X - C[0]) + (C[0] - B[0]) * (Y - C[1])) / dd
                    l2 = ((C[1] - A[1]) * (X - C[0]) + (A[0] - C[0]) * (Y - C[1])) / dd
                    l3 = 1 - l1 - l2
                    if min(l1, l2, l3) < -0.05: continue
                    pos = P3[0] * l1 + P3[t] * l2 + P3[t + 1] * l3
                    hk = next((kk for kk in objs if LAYER[kk] > LAYER[k] and (bvh[kk].ray_cast(pos + n * 0.001, n, MAXD)[0] is not None or bvh[kk].ray_cast(pos - n * 0.001, -n, MAXD)[0] is not None)), None)
                    if hk:
                        hitm[yy, xx] = 1; who[yy, xx] = ID[hk]; ncov += 1
                    for kk in GROW_FROM:
                        if kk in objs and LAYER[kk] > LAYER[k] and bvh[kk].find_nearest(pos, NEAR)[0] is not None:
                            nearw[yy, xx] = ID[kk]
    big = np.kron(hitm, np.ones((h // RES, w // RES), np.float32)); bigwho = np.kron(who, np.ones((h // RES, w // RES), np.float32)); bignear = np.kron(nearw, np.ones((h // RES, w // RES), np.float32))
    mask = blur(big, 2)
    covered = ncov
    rgb = px[..., :3]
    lum = rgb @ np.array([0.3, 0.59, 0.11], np.float32)
    print(f"COVERED {k}: {covered} punti coperti (griglia {RES})")
    if covered:
        hard = mask > 0.5
        for _ in range(4):
            hard = hard | np.roll(hard, 1, 0) | np.roll(hard, -1, 0) | np.roll(hard, 1, 1) | np.roll(hard, -1, 1)
        seen = (~hard) & (lum > 0.04)
        mx, mn = rgb.max(2), rgb.min(2)
        sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
        r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
        hue = (np.degrees(np.arctan2(np.sqrt(3) * (g - b), 2 * r - g - b)) % 360) / 360
        bins = (hue * 12).astype(int) % 12
        vals = bins[seen & (sat > 0.08)]
        dom = np.bincount(vals, minlength=12).argmax()
        sel = seen & (sat > 0.08) & (bins == dom)
        own = np.median(rgb[sel], axis=0)
        def grow1(m): return m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)
        for kk in GROW_FROM:
            seed = hard & (bigwho == ID[kk])
            if seed.sum() < 50: continue
            paint = np.median(rgb[seed], axis=0)
            near = (np.linalg.norm(rgb - paint, axis=2) < np.linalg.norm(rgb - own, axis=2)) & (lum > 0.04)
            reg = seed.copy()
            for _ in range(GROW): reg = reg | (grow1(reg) & near)
            reg = reg | ((bignear == ID[kk]) & near)
            print(f"  allargato da {kk}: +{(reg & ~hard).sum()} px (colore dipinto {np.round(paint, 3)})")
            hard = hard | reg
        shade = blur(lum, 6); ref = shade[hard].mean()
        shade = np.clip(shade / max(ref, 1e-4), 0.8, 1.15)
        fill = own[None, None, :] * shade[..., None]
        soft = blur(hard.astype(np.float32), 2)
        rgb[:] = rgb * (1 - soft[..., None]) + fill * soft[..., None]
        print(f"  colore del capo {np.round(own, 3)} su {hard.mean() * 100:.1f}% della texture")
        mi = bpy.data.images.new(k + "_coperto", w, h); m4 = np.ones((h, w, 4), np.float32); m4[..., :3] = soft[..., None]
        mi.pixels[:] = m4.ravel(); mi.filepath_raw = f"{outdir}/{k}_coperto.png"; mi.file_format = "PNG"; mi.save()
    out = bpy.data.images.new(k + "_albedo", w, h); px[..., 3] = 1
    out.pixels[:] = px.ravel(); out.filepath_raw = f"{outdir}/{k}_albedo.png"; out.file_format = "PNG"; out.save()
