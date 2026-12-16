"""Capo Meshy fatto da viste disegnate sul corpo bloccato (docs/meshy.md, «concept bloccato»): solo spostamento e
scala uniforme presi dalle immagini, pesi copiati dalla pelle, pelle che buca spinta fuori. Niente ricerca per pezzi.

  blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/meshy_fit_simple.py -- \
      <meshy.glb> <front.png> <side.png> <body_views.txt> <out.glb> --name wear_mail_huscarl [--tris 8000] [--slot chest|legs]

--slot legs (braghe): niente collarino, orlo, maniche, spallacci e gonna; si tolgono i tappi alla vita e alle caviglie.
--slot feet (stivali): Meshy fa UNO stivale dalle viste del paio. Si gira con la punta verso -y, si scala uniforme
    dall'altezza (suola a terra, cima a FEET_TOP sopra la linea leg_cut), si mette sul piede destro e si specchia sul
    sinistro; via le pareti interne (normale opposta alla pelle). Le immagini servono solo come argomenti.

<front.png>/<side.png> le viste mandate a Meshy (fondo uniforme, stessa camera dei render del corpo): l'ingombro del
capo in pixel, con scala e centro di body_views.txt, dà la sua misura in metri sul corpo.
"""
import argparse, math, os, re, sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

BODY = "char_body_base_male_v09_game"
PUSH = 0.012   # distanza minima dalla pelle dopo la spinta (m)
SKIN_FIX_R, SKIN_FIX_GAP = 0.035, 0.008  # stivali: dove la pelle buca in mezzo ai triangoli, raggio della sfumatura e
# distanza lasciata (m; con 4 mm in corsa la pelle usciva ancora di 12 mm)
HIGH_TRIS = 500000
COLLAR_UP = 0.03     # collarino: al più 3 cm sopra la base del collo (B-neck)
SLEEVE_MAX = 0.03    # maniche: al più 3 cm dalla pelle (Meshy le gonfiava fino a 13)
PAULDRON_R = 0.16    # spallaccio: entro 16 cm dalla testa dell'omero, sopra di essa…
PAULDRON_OFF = 0.025 # …e staccato dalla pelle più di 2,5 cm (la manica di maglia aderisce, la piastra no)
PAULDRON_GROW_OFF = 0.012  # dal nucleo il pezzo si allarga ai vertici staccati dalla pelle più di 1,2 cm
PAULDRON_ARM = 0.65  # quota del braccio nel pezzo rigido (il resto alla spalla): a 0,5 col braccio giù restava ad ala
SKIRT_PUSH = 0.02    # gonna: 2 cm dalle cosce (in corsa la coscia avanza dentro la gonna)
SKIRT_LEG = 0.15     # gonna: quota della coscia propria…
SKIRT_MIX = 0.15     # …e della media delle due cosce; il resto al bacino
FEET_TOP = 0.012     # stivali: cima 1,2 cm sopra leg_cut (finestra 0..2 cm delle regole; stivali base v04: 0,447)
FEET_TOP_MAX = 0.018  # stivali: dopo la spinta la cima non supera leg_cut + 1,8 cm
RIM_DROP = 0.07      # stivali: vertici dell'anello dell'apertura portati in piano fin da 7 cm sotto la cima
FEET_FLOOR = -0.003  # stivali: suola alla quota più bassa del piede
INNER_GAP = 0.04     # stivali: parete interna = il raggio dalla faccia ritrova lo stivale oltre 4 cm
FOOT_K = 1.08       # stivali: sotto la caviglia si allarga al più così (la punta non si allunga)
SHAFT_FROM, SHAFT_FULL = 0.03, 0.08  # stivali: sopra la caviglia il gambale passa dai pesi della pelle allo stinco
ANKLE_FROM, ANKLE_LEN, ANKLE_LEN_BACK = -0.012, 0.15, 0.06  # stivali: piede → stinco sfumato (smoothstep) da 1,2 cm sotto la caviglia per 15 cm
LIP_BAND, LIP_R = 0.05, 0.85  # stivali: labbro interno in cima tolto (fascia in m, quota del raggio tipico)
TOE_KEEP = 0.5      # stivali: quota di B-toe rimasta sulla punta (il resto al piede: cuoio, non dita)
RING_BINS = 48       # stivali: spicchi attorno allo stinco per trovare dove il gambale è un anello intero
CAP_DEPTH = 0.05     # stivali: il tappo sta appena sotto il taglio in cima (più giù ci sono i gradini della fascia)
CAP_R = 0.85        # stivali: tappo = faccia orizzontale entro l'85% del raggio esterno del gambale
HOLE_SIDES = 40      # stivali: buchi chiusi fino a tanti lati (sotto la cima: l'apertura resta aperta)
FAR = 0.006          # stivali: faccia del voxel più lontana di così dalla versione alta pulita = parete interna
INNER_GAP_RAY = 0.03  # mesh da gioco: la parete interna ritrova il capo oltre 3 cm lungo la normale (si toglie)
INNER_ISLAND = 40     # isole di etichetta più piccole prendono quella attorno
VOXEL = 0.004        # stivali: voxel remesh della mesh da gioco (piastre fuse col cuoio prima di ridurre)

p = argparse.ArgumentParser()
for k in ("glb", "front", "side", "views", "out"):
    p.add_argument(k)
p.add_argument("--name", required=True)
p.add_argument("--tris", type=int, default=5000)
p.add_argument("--tex", type=int, default=1024)
p.add_argument("--slot", choices=("chest", "legs", "feet"), default="chest")
p.add_argument("--game-mesh", help="mesh da gioco già fatta da Meshy (remesh_model dello stesso task): si usa al posto "
               "della riduzione; <meshy.glb> resta la versione alta per le cotture")
p.add_argument("--sleeve-max", type=float, default=SLEEVE_MAX, help="maniche avvicinate al braccio fino a questa distanza dalla pelle; 0 = niente (maniche imbottite larghe: tunica `seidr`, tirate facevano punte al polso)")
p.add_argument("--skirt-leg", type=float, default=SKIRT_LEG, help="gonna: quota della coscia propria (tunica `seidr` lunga e imbottita: 0.5, sennò la coscia buca il davanti da fermo e in corsa)")
p.add_argument("--skirt-push", type=float, default=SKIRT_PUSH, help="gonna: distanza minima dalle cosce (`seidr`: 0.04)")
p.add_argument("--cuff-tube", action="store_true", help="manica rifatta dal gomito al polso: cono regolare e polsino a fascia con orlo (maniche larghe di Meshy, tunica `seidr`)")
p.add_argument("--keep-high", action="store_true", help="tiene la versione alta nel .blend (nascosta, non esportata)")
p.add_argument("--smooth", default="0.4,4", help="levigatura dopo la riduzione: forza,passate (0,0 = niente)")
a = p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def extent(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    px = (np.array(im.pixels[:], np.float32).reshape(h, w, 4)[::-1, :, :3] * 255).astype(int)  # Blender: righe dal basso
    bg = px[5:20, 5:20].reshape(-1, 3).mean(0)
    ys, xs = np.where(np.abs(px - bg).sum(2) > 40)
    return xs.min(), xs.max(), ys.min(), ys.max()


txt = open(a.views, encoding="utf-8").read()
mpp = float(re.search(r"([\d.]+) mm/px", txt).group(1)) / 1000
cen = [float(v) for v in re.search(r"centro inquadratura[^:]*: \(([^)]*)\)", txt).group(1).split(",")]
fx0, fx1, fy0, fy1 = extent(a.front)
sx0, sx1, _, _ = extent(a.side)
half = 512
# vista davanti: x immagine = +x mondo; vista di lato (da +x): x immagine = +y mondo
target_w = (fx1 - fx0) * mpp
target_top = cen[2] + (half - fy0) * mpp
target_cx = cen[0] + ((fx0 + fx1) / 2 - half) * mpp
target_cy = cen[1] + ((sx0 + sx1) / 2 - half) * mpp

body = bpy.data.objects[BODY]
arm = bpy.data.objects["Armature"]
arm.data.pose_position = "REST"
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=a.glb)
high = next(o for o in bpy.data.objects if o not in before and o.type == "MESH")
for o in [o for o in bpy.data.objects if o not in before and o is not high]:
    bpy.data.objects.remove(o)
mw = high.matrix_world.copy(); high.parent = None; high.data.transform(mw); high.matrix_world.identity()
for ca in list(high.data.color_attributes):
    high.data.color_attributes.remove(ca)
vs = np.array([v.co[:] for v in high.data.vertices])
lo, hi = vs.min(0), vs.max(0)
if a.slot != "feet":
    s = target_w / (hi[0] - lo[0])
    c = (lo + hi) / 2
    off = np.array([target_cx, target_cy, target_top]) - np.array([c[0] * s, c[1] * s, hi[2] * s])
    high.data.vertices.foreach_set("co", (vs * s + off).astype(np.float32).ravel())
    high.data.update()
    if a.game_mesh:  # stesso task Meshy, stesso sistema di riferimento: stessa scala e spostamento dell'alta
        before2 = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=a.game_mesh)
        game = next(o for o in bpy.data.objects if o not in before2 and o.type == "MESH")
        for o in [o for o in bpy.data.objects if o not in before2 and o is not game]:
            bpy.data.objects.remove(o)
        gm = game.matrix_world.copy(); game.parent = None; game.data.transform(gm); game.matrix_world.identity()
        for ca in list(game.data.color_attributes):
            game.data.color_attributes.remove(ca)
        gv = np.array([v.co[:] for v in game.data.vertices])
        print("SIMPLE mesh da gioco Meshy: %d facce, ingombro %s contro alta %s" % (
            len(game.data.polygons), np.round(gv.max(0) - gv.min(0), 3), np.round(hi - lo, 3)))
        game.data.vertices.foreach_set("co", (gv * s + off).astype(np.float32).ravel()); game.data.update()
        # i vertici divisi alle cuciture UV di Meshy si saldano: sennò la spinta fuori dalla pelle apre le cuciture
        bm = bmesh.new(); bm.from_mesh(game.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        # parete interna: il remesh di un capo spesso (tunica imbottita `seidr`) è un guscio a due pareti; quella
        # interna, spinta fuori dalla pelle, attraversa l'esterna (strappi, colori a schegge). Interna = faccia il cui
        # raggio lungo la normale ritrova il capo oltre INNER_GAP_RAY, dal davanti (la parete di fronte attraverso la
        # cavità del corpo); l'esterna guarda fuori e non trova niente. Il corpo non serve: i test rispetto alla pelle
        # (verso, posizione, coppie di pareti) toglievano pezzi d'esterna dove il braccio sporge dalla manica. Poi le
        # isole di meno di INNER_ISLAND facce prendono l'etichetta che hanno attorno (niente buchi a macchia)
        bm.faces.ensure_lookup_table()
        gt = BVHTree.FromBMesh(bm)
        lab = {}
        for f in bm.faces:
            c, n = f.calc_center_median(), f.normal
            h = gt.ray_cast(c + n * 0.001, n, 0.6)
            lab[f] = h[0] is not None and h[3] > INNER_GAP_RAY and h[1].dot(n) < 0
        for _ in range(3):
            seen, flips = set(), []
            for f0 in bm.faces:
                if f0 in seen:
                    continue
                isl, st = [f0], [f0]; seen.add(f0)
                while st:
                    f = st.pop()
                    for e in f.edges:
                        for g in e.link_faces:
                            if g not in seen and lab[g] == lab[f0]:
                                seen.add(g); st.append(g); isl.append(g)
                if len(isl) < INNER_ISLAND:
                    flips += isl
            if not flips:
                break
            for f in flips:
                lab[f] = not lab[f]
        inner = [f for f in bm.faces if lab[f]]
        bmesh.ops.delete(bm, geom=inner, context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        print("SIMPLE parete interna tolta: %d facce" % len(inner))
        bm.to_mesh(game.data); bm.free()
else:
    RULES0 = {"__name__": "wear_rules"}
    exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "wear_rules.py"), encoding="utf-8").read(), RULES0)
    top_z = RULES0["lines"]()["leg_cut"] + FEET_TOP
    # punta: l'asse orizzontale più lungo; verso = da dove sta la gamba (fetta alta) a dove sporge il piede (fetta bassa)
    h = hi[2] - lo[2]
    ax = 0 if hi[0] - lo[0] > hi[1] - lo[1] else 1
    bot = vs[vs[:, 2] < lo[2] + 0.15 * h].mean(0); top = vs[vs[:, 2] > hi[2] - 0.15 * h].mean(0)
    sign = np.sign(bot[ax] - top[ax])
    toe = np.zeros(3); toe[ax] = sign
    ang = np.arctan2(-1.0, 0.0) - np.arctan2(toe[1], toe[0])  # gira la punta su -y
    R = np.array([[np.cos(ang), -np.sin(ang), 0], [np.sin(ang), np.cos(ang), 0], [0, 0, 1]])
    vs = vs @ R.T
    lo, hi = vs.min(0), vs.max(0)
    # scala dalla vista di lato (lunghezza e altezza dello stivale disegnato), suola a terra; poi solo il gambale
    # (sopra la caviglia) si accorcia fino alla cima voluta: lo stivale disegnato arriva più su della finestra
    sx0, sx1, sy0, sy1 = extent(a.side)
    s = ((sx1 - sx0) * mpp / (hi[1] - lo[1]) + (sy1 - sy0) * mpp / (hi[2] - lo[2])) / 2
    vs = (vs - [0, 0, lo[2]]) * s + [0, 0, FEET_FLOOR]
    ank = RULES0["lines"]()["ankle"] + 0.03
    k = (top_z - ank) / (vs[:, 2].max() - ank)
    up = vs[:, 2] > ank
    vs[up, 2] = ank + (vs[up, 2] - ank) * k
    print("SIMPLE stivale: gambale accorciato x%.3f fino a %.3f" % (k, top_z))
    # gambale sull'asse dello stinco destro alla quota della cima
    shin_h, shin_t = (np.array(arm.matrix_world @ getattr(arm.data.bones["B-shin.R"], k)) for k in ("head_local", "tail_local"))
    tc = vs[vs[:, 2] > top_z - 0.06].mean(0)
    u = (tc[2] - shin_t[2]) / (shin_h[2] - shin_t[2])
    axis = shin_t + (shin_h - shin_t) * u
    vs[:, :2] += axis[:2] - tc[:2]
    high.data.vertices.foreach_set("co", vs.astype(np.float32).ravel())
    high.data.update()
    left = high.copy(); left.data = high.data.copy(); bpy.context.scene.collection.objects.link(left)
    lv = vs * [-1, 1, 1]
    left.data.vertices.foreach_set("co", lv.astype(np.float32).ravel()); left.data.flip_normals(); left.data.update()
    bpy.ops.object.select_all(action="DESELECT"); left.select_set(True); high.select_set(True)
    bpy.context.view_layer.objects.active = high; bpy.ops.object.join()
    off = axis[:2] - tc[:2]
    print("SIMPLE stivale: punta da asse %d (%+d) a -y, lungo %.3f largo %.3f alto %.3f" % (
        ax, sign, *(vs.max(0) - vs.min(0))))


def decimate(o, n):
    m = o.modifiers.new("d", "DECIMATE")
    m.ratio = min(1.0, n / max(1, len(o.data.polygons)))
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)


decimate(high, HIGH_TRIS)  # versione alta per il bake: basta mezzo milione di triangoli


def drop_inner(o):
    """Pareti interne di Meshy (dentro il gambale): il raggio lungo la normale ritrova lo stivale oltre INNER_GAP,
    cioè la parete di fronte attraverso la gamba (le sporgenze di piastre e rivetti stanno più vicine)."""
    bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
    t0 = BVHTree.FromBMesh(bm)
    inner = []
    for f in bm.faces:
        c = f.calc_center_median()
        hit = t0.ray_cast(c + f.normal * 0.001, f.normal, 0.3)
        if hit[0] is not None and hit[3] > INNER_GAP and hit[0].x * c.x > 0:  # colpo sull'altro stivale: faccia esterna
            inner.append(f)
    bmesh.ops.delete(bm, geom=inner, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data); bm.free()
    print("SIMPLE pareti interne tolte da %s: %d facce" % (o.name, len(inner)))


low_src = None
if a.slot == "feet":
    # mesh da gioco: Meshy fa piastre e rivetti come isole a parete doppia sottile, che la riduzione a pochi triangoli
    # strappa; un voxel remesh le fonde col cuoio in una superficie sola (il rilievo fine torna con la normal map)
    low_src = high.copy(); low_src.data = high.data.copy(); bpy.context.scene.collection.objects.link(low_src)
    drop_inner(high)
    # lo stivale di Meshy in scala è più stretto della gamba: la spinta fuori dalla pelle lo gonfiava a forma di
    # gamba e cancellava le piastre. Si allarga invece attorno all'asse dello stinco, a fette di quota: in ogni fetta
    # il fattore che porta il 90% della superficie esterna ad almeno PUSH dalla pelle (sotto la caviglia al più FOOT_K)
    body0 = bpy.data.objects[BODY]
    t0 = BVHTree.FromPolygons([body0.matrix_world @ v.co for v in body0.data.vertices], [tuple(pl.vertices) for pl in body0.data.polygons])
    hv = np.array([v.co[:] for v in high.data.vertices])
    sides = {}
    for side in "LR":
        bh = np.array(arm.matrix_world @ arm.data.bones["B-shin." + side].head_local)
        bt = np.array(arm.matrix_world @ arm.data.bones["B-shin." + side].tail_local)
        sides[side] = (bh, bt)

    def axis_at(side, z):
        bh, bt = sides[side]
        u = np.clip((z - bt[2]) / (bh[2] - bt[2]), -1, 2)
        return (bt + (bh - bt) * u[:, None])[:, :2]

    zs = np.arange(FEET_FLOOR, hv[:, 2].max() + 0.02, 0.02)
    ks = np.ones(len(zs))
    ank_z = RULES0["lines"]()["ankle"]
    for i, z in enumerate(zs):
        m = np.abs(hv[:, 2] - z) < 0.015
        if m.sum() < 20:
            continue
        need = []
        sl = hv[m]
        rr = np.array([np.hypot(*(v[:2] - axis_at("L" if v[0] > 0 else "R", np.array([v[2]]))[0])) for v in sl])
        for v, r in zip(sl, rr):
            if r < 0.6 * rr.max():  # il tappo dentro il gambale (vicino all'asse) gonfiava il fattore in cima
                continue
            loc, nor, _, d = t0.find_nearest(Vector(v), 0.1)
            if loc is None:
                continue
            out = (Vector(v) - loc).dot(nor)
            need.append((r + PUSH - out) / r)
        if need:
            ks[i] = max(1.0, np.percentile(need, 90))
        if z < ank_z + 0.03:
            ks[i] = min(ks[i], FOOT_K)
    ks = np.convolve(np.pad(ks, 2, mode="edge"), np.ones(5) / 5, mode="valid")  # niente gradini tra le fette

    def widen(o):
        vv = np.array([v.co[:] for v in o.data.vertices])
        k = np.interp(vv[:, 2], zs, ks)
        for side, msk in (("L", vv[:, 0] > 0), ("R", vv[:, 0] <= 0)):
            c = axis_at(side, vv[msk, 2])
            vv[msk, :2] = c + (vv[msk, :2] - c) * k[msk, None]
        o.data.vertices.foreach_set("co", vv.astype(np.float32).ravel()); o.data.update()

    widen(high); widen(low_src)
    print("SIMPLE stivali allargati attorno allo stinco: fattore %.2f..%.2f" % (ks.min(), ks.max()))
    print("SIMPLE fattore per quota: " + " ".join("%.2f:%.2f" % (z, k) for z, k in zip(zs, ks)))
    # voxel remesh sul solido chiuso di Meshy, prima del taglio in cima (su una mesh aperta il remesh viene a pezzi)
    rm = low_src.modifiers.new("vr", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = VOXEL; rm.adaptivity = 0.0
    bpy.context.view_layer.objects.active = low_src
    bpy.ops.object.modifier_apply(modifier=rm.name)
    # cima in piano: il bordo di Meshy è frastagliato (tacche fino a 6 cm sotto la cima: lì, sopra il taglio delle
    # braghe, restava un buco). Si taglia alla quota più alta dove il gambale è un anello intero (RING_BINS spicchi
    # attorno all'asse dello stinco, quasi tutti pieni) e si riallunga il gambale fino alla cima voluta
    hv = np.array([v.co[:] for v in high.data.vertices])
    z_ring = top_z
    for side, msk in (("L", hv[:, 0] > 0), ("R", hv[:, 0] <= 0)):
        sv = hv[msk]
        for zc in np.arange(sv[:, 2].max(), ank_z, -0.005):
            sl = sv[np.abs(sv[:, 2] - zc) < 0.005]
            c = axis_at(side, sl[:, 2])
            ang = np.arctan2(sl[:, 1] - c[:, 1], sl[:, 0] - c[:, 0])
            if len(np.unique(((ang + np.pi) / (2 * np.pi) * RING_BINS).astype(int) % RING_BINS)) == RING_BINS:
                z_ring = min(z_ring, zc)
                break
    for o in (high, low_src):
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z_ring),
                               plane_no=(0, 0, 1), clear_outer=True)
        k = (top_z - (ank_z + 0.03)) / (z_ring - (ank_z + 0.03))
        for v in bm.verts:
            if v.co.z > ank_z + 0.03:
                v.co.z = ank_z + 0.03 + (v.co.z - ank_z - 0.03) * k
        bm.to_mesh(o.data); bm.free()
    print("SIMPLE cima in piano: tagliata a %.3f, riportata a %.3f" % (z_ring, top_z))
    # tappo di Meshy dentro il gambale (la vista disegnata aveva l'apertura «chiusa e scura»): facce orizzontali nel
    # gambale, negli ultimi CAP_DEPTH sotto la cima, più vicine all'asse dello stinco di CAP_R del raggio esterno
    # (solo sulla versione alta: sulla mesh da gioco il tappo cade col passo «lontano dalla versione alta pulita»,
    # mentre tolto qui si portava via pezzi di parete vicino alla cima)
    for o in (high,):
        bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
        vv = np.array([v.co[:] for v in bm.verts])
        cap = []
        for f in bm.faces:
            c = f.calc_center_median()
            if abs(f.normal.z) < 0.6 or c.z < top_z - CAP_DEPTH:
                continue
            side = "L" if c.x > 0 else "R"
            ax = axis_at(side, np.array([c.z]))[0]
            sl = vv[(np.abs(vv[:, 2] - c.z) < 0.01) & (np.sign(vv[:, 0]) == np.sign(c.x))]
            rmax = np.hypot(sl[:, 0] - ax[0], sl[:, 1] - ax[1]).max()
            if np.hypot(c.x - ax[0], c.y - ax[1]) < CAP_R * rmax:
                cap.append(f)
        bmesh.ops.delete(bm, geom=cap, context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(o.data); bm.free()
        print("SIMPLE tappo dentro il gambale tolto da %s: %d facce" % (o.name, len(cap)))
    # pareti interne della mesh da gioco: le facce lontane dalla versione alta già pulita (col raggio, sul voxel, il
    # labbro della cima guarda in su e dentro e si perdeva a tacche)
    tf = BVHTree.FromPolygons([v.co for v in high.data.vertices], [tuple(pl.vertices) for pl in high.data.polygons])
    bm = bmesh.new(); bm.from_mesh(low_src.data)
    far = [f for f in bm.faces if (lambda r: r[0] is None)(tf.find_nearest(f.calc_center_median(), FAR))]
    bmesh.ops.delete(bm, geom=far, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(low_src.data); bm.free()
    print("SIMPLE pareti interne tolte dal voxel: %d facce" % len(far))
if low_src is not None:
    obj = low_src
elif a.game_mesh:
    obj = game
else:
    obj = high.copy(); obj.data = high.data.copy(); bpy.context.scene.collection.objects.link(obj)
# riduzione a scalini (un salto unico da 500 k a 6 k lasciava punte e triangoli rotti), poi via i triangoli
# degeneri e una levigatura che conserva il volume: il dettaglio fine torna con la normal map
for n in (60000, 15000, a.tris):
    decimate(obj, n)
    print("SIMPLE riduzione: %d facce" % len(obj.data.polygons))
bm = bmesh.new(); bm.from_mesh(obj.data)
bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.002)
if a.slot == "feet":  # buchetti lasciati da remesh, pareti interne e riduzione; non l'apertura in cima (va lasciata)
    zt = max(v.co.z for v in bm.verts)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary and max(v.co.z for v in e.verts) < zt - 0.03],
                         sides=HOLE_SIDES)
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.to_mesh(obj.data); bm.free()
sm_f, sm_n = a.smooth.split(",")
if float(sm_f) > 0 and int(sm_n) > 0:  # la levigatura ammorbidisce anche i bordi delle piastre (sagoma molle)
    sm = obj.modifiers.new("ls", "LAPLACIANSMOOTH")
    sm.lambda_factor = float(sm_f); sm.iterations = int(sm_n); sm.use_volume_preserve = True; sm.use_normalized = True
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=sm.name)
if a.slot == "feet":
    # labbro interno in cima: dopo la riduzione restavano schegge dentro l'apertura (risvolto «sfilacciato», `seidr`).
    # Negli ultimi LIP_BAND si tolgono le facce più vicine all'asse dello stinco di LIP_R del raggio tipico (75°
    # percentile) di quella fascia: resta la parete esterna del risvolto
    bm = bmesh.new(); bm.from_mesh(obj.data)
    zmax = max(v.co.z for v in bm.verts)
    band = []
    for f in bm.faces:
        c = f.calc_center_median()
        if c.z > zmax - LIP_BAND:
            side = "L" if c.x > 0 else "R"
            ax = axis_at(side, np.array([c.z]))[0]
            band.append((f, side, np.hypot(c.x - ax[0], c.y - ax[1])))
    lip = []
    for side in "LR":
        rs = np.array([r for f, sd, r in band if sd == side])
        if len(rs):
            lip += [f for f, sd, r in band if sd == side and r < LIP_R * np.percentile(rs, 75)]
    bmesh.ops.delete(bm, geom=lip, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # il taglio apre anche qualche buchetto nel risvolto (davanti, dove è più piatto): si chiudono tutti i bordi
    # tranne l'apertura (l'anello più lungo di ogni stivale)
    rings, seen = [], set()
    for e0 in bm.edges:
        if not e0.is_boundary or e0 in seen:
            continue
        rg, st = [], [e0]; seen.add(e0)
        while st:
            e = st.pop(); rg.append(e)
            for v in e.verts:
                for e2 in v.link_edges:
                    if e2.is_boundary and e2 not in seen:
                        seen.add(e2); st.append(e2)
        rings.append(rg)
    keep = set()
    for sgn in (1, -1):
        side = [rg for rg in rings if rg[0].verts[0].co.x * sgn > 0]
        if side:
            keep.add(id(max(side, key=len)))
    holes = [e for rg in rings if id(rg) not in keep for e in rg]
    nf = bmesh.ops.holes_fill(bm, edges=holes, sides=0)["faces"]
    bmesh.ops.triangulate(bm, faces=nf)
    bm.to_mesh(obj.data); bm.free()
    print("SIMPLE labbro interno in cima tolto: %d facce, %d buchetti chiusi" % (len(lip), len(rings) - len(keep)))
    # bordo in cima in piano: riduzione e levigatura abbassano qualche vertice del bordo (tacche sotto il taglio delle
    # braghe); i vertici di bordo negli ultimi 6 cm si portano alla quota della cima
    bm = bmesh.new(); bm.from_mesh(obj.data)
    zmax = max(v.co.z for v in bm.verts)
    # solo l'anello di bordo più lungo di ogni stivale (l'apertura): i bordi dei buchetti vicini non si toccano
    loops, seen = [], set()
    for v0 in bm.verts:
        if not v0.is_boundary or v0 in seen:
            continue
        lp, st = [], [v0]; seen.add(v0)
        while st:
            v = st.pop(); lp.append(v)
            for e in v.link_edges:
                w = e.other_vert(v)
                if e.is_boundary and w not in seen:
                    seen.add(w); st.append(w)
        loops.append(lp)
    rim = []
    for sgn in (1, -1):
        side = [lp for lp in loops if lp[0].co.x * sgn > 0]
        if side:
            rim += [v for v in max(side, key=len) if v.co.z > zmax - RIM_DROP]
    for v in rim:
        v.co.z = zmax
    bm.to_mesh(obj.data); bm.free()
    print("SIMPLE bordo in cima in piano a %.3f: %d vertici" % (zmax, len(rim)))
print("SIMPLE scala %.3f spostamento %s larghezza %.3f cima %.3f" % (s, np.round(off, 3), target_w, target_top))

# pelle che buca: vertici del capo dentro il corpo (o a meno di PUSH) spinti fuori lungo la normale della pelle
bw = [body.matrix_world @ v.co for v in body.data.vertices]
tree = BVHTree.FromPolygons(bw, [tuple(pl.vertices) for pl in body.data.polygons])
moved = 0
neck_z = (arm.matrix_world @ arm.data.bones["B-neck"].head_local).z
# stivali: sotto la caviglia il piede del corpo è spento (hides feet): spingere lì deformava la scarpa a bozzi
# (stivali `seidr`: fino a 3 cm dalla forma di Meshy)
# Solo davanti alla caviglia: dietro, il tallone non spinto lasciava uscire la pelle del polpaccio (macchia chiara)
ank = arm.matrix_world @ arm.data.bones["B-foot.L"].head_local
nopush_z = ank.z if a.slot == "feet" else -1.0
for v in obj.data.vertices:
    if v.co.z < nopush_z and v.co.y < ank.y:
        continue
    loc, nor, _, d = tree.find_nearest(v.co, 0.08)
    if loc is None:
        continue
    out = (v.co - loc).dot(nor)
    if out < PUSH:
        v.co = loc + nor * PUSH
        moved += 1
if a.slot == "feet":
    # pelle che buca in mezzo ai triangoli (dietro la caviglia i triangoli larghi passano dentro il polpaccio anche
    # con i vertici fuori): dalla pelle sopra la caviglia, raggio verso l'interno come wear_check; se colpisce lo
    # stivale dal lato esterno, lo stivale lì esce lungo la normale della pelle, sfumato su SKIN_FIX_R (spostare solo
    # i vertici della faccia lasciava uno scalino sul tallone)
    from mathutils.kdtree import KDTree
    fixed = 0
    for _ in range(10):
        bt = BVHTree.FromPolygons([v.co for v in obj.data.vertices], [tuple(pl.vertices) for pl in obj.data.polygons])
        kd = KDTree(len(obj.data.vertices))
        for v in obj.data.vertices:
            kd.insert(v.co, v.index)
        kd.balance()
        disp = {}
        hits = 0
        for bv in body.data.vertices:
            p = body.matrix_world @ bv.co
            if p.z < ank.z or p.z > top_z:
                continue
            n = (body.matrix_world.to_3x3() @ bv.normal).normalized()
            hit, hn, fi, d = bt.ray_cast(p - n * 0.0005, -n, 0.05)
            if hit is not None and hn.dot(n) > 0 and d > 0.002:
                for co, i, r in kd.find_range(hit, SKIN_FIX_R):
                    w = 1 - r / SKIN_FIX_R
                    w = w * w * (3 - 2 * w)
                    dv = n * (d + SKIN_FIX_GAP) * w
                    if i not in disp or dv.length > disp[i].length:
                        disp[i] = dv
                hits += 1
        for i, dv in disp.items():
            obj.data.vertices[i].co += dv
        fixed += hits
        if not hits:
            break
    print("SIMPLE pelle in mezzo ai triangoli: %d correzioni" % fixed)
# collarino: non sale oltre COLLAR_UP sopra la base del collo (Meshy lo portava al mento e il collo lo bucava);
# la parte sopra si porta a quell'altezza, poi si leviga e si rispinge fuori dalla pelle (spinta = punte)
neck_xy = (arm.matrix_world @ arm.data.bones["B-neck"].head_local).xy
cap_z = neck_z + COLLAR_UP
for v in obj.data.vertices:
    if a.slot == "chest" and v.co.z > cap_z and (v.co.xy - neck_xy).length < 0.13:
        v.co.z = cap_z
bm = bmesh.new(); bm.from_mesh(obj.data); bm.verts.ensure_lookup_table()
collar = [v for v in bm.verts if v.co.z > neck_z - 0.06] if a.slot == "chest" else []
for _ in range(4):
    bmesh.ops.smooth_vert(bm, verts=collar, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for v in collar:
        loc, nor, _, d = tree.find_nearest(v.co, 0.08)
        if loc is not None and (v.co - loc).dot(nor) < PUSH:
            v.co = loc + nor * PUSH
            v.co.z = min(v.co.z, cap_z)  # la spinta lungo la normale della gola lo rialzava
bm.to_mesh(obj.data); bm.free()
print("SIMPLE vertici spinti fuori dalla pelle: %d su %d" % (moved, len(obj.data.vertices)))
if a.slot == "feet":  # la spinta alza il bordo in cima oltre la finestra delle regole (leg_cut .. +2 cm)
    RULES1 = {"__name__": "wear_rules"}
    exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "wear_rules.py"), encoding="utf-8").read(), RULES1)
    zlim = RULES1["lines"]()["leg_cut"] + FEET_TOP_MAX
    for v in obj.data.vertices:  # e la spinta abbassa la suola sotto il piede (fino a -1 cm)
        v.co.z = min(max(v.co.z, FEET_FLOOR), zlim)

# orlo: il capo non scende sotto la linea dell'orlo (wear_rules.HEM, sopra le ginocchia): la parte sotto l'anca si
# accorcia in proporzione (niente taglio netto: il retro di Meshy è più lungo del davanti)
RULES = {"__name__": "wear_rules"}
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "wear_rules.py"), encoding="utf-8").read(), RULES)
hem_line = RULES["lines"]()["hem"] + 0.005
hip_line = (arm.matrix_world @ arm.data.bones["B-thigh.L"].head_local).z
zlow = min(v.co.z for v in obj.data.vertices)
if a.slot == "chest" and zlow < hem_line:
    k = (hip_line - hem_line) / (hip_line - zlow)
    for v in obj.data.vertices:
        if v.co.z < hip_line:
            v.co.z = hip_line - (hip_line - v.co.z) * k
    print("SIMPLE gonna accorciata: orlo da %.3f a %.3f" % (zlow, hem_line))
if a.slot == "legs":
    # braghe: nascondono lo stinco, quindi arrivano alla caviglia (la vista di Meshy si ferma ~3 cm sopra);
    # la parte sotto il ginocchio si allunga in proporzione
    lines = RULES["lines"]()
    knee, ankle = (arm.matrix_world @ arm.data.bones["B-shin.L"].head_local).z, lines["ankle"] - 0.006
    if zlow > ankle:
        k = (knee - ankle) / (knee - zlow)
        for v in obj.data.vertices:
            if v.co.z < knee:
                v.co.z = knee - (knee - v.co.z) * k
        print("SIMPLE braghe allungate: orlo da %.3f a %.3f" % (zlow, ankle))
for v in obj.data.vertices:  # gonna (anche accorciata) più staccata dalle cosce
    loc, nor, _, d = tree.find_nearest(v.co, 0.08)
    if a.slot == "chest" and loc is not None and v.co.z < hip_line and (v.co - loc).dot(nor) < a.skirt_push:
        v.co = loc + nor * a.skirt_push

# Meshy fa un pieno chiuso: un «pavimento» sotto la gonna, tappi ai polsi e al collo. Si tolgono le facce che chiudono
# le aperture: rivolte giù tra orlo e anca vicino alle gambe, rivolte verso la mano oltre il polso, in su dentro il collo
bm = bmesh.new(); bm.from_mesh(obj.data); bm.faces.ensure_lookup_table()
zmin = min(v.co.z for v in bm.verts)
hipz = (arm.matrix_world @ arm.data.bones["B-thigh.L"].head_local).z
neck = arm.matrix_world @ arm.data.bones["B-neck"].head_local
wrist = abs((arm.matrix_world @ arm.data.bones["B-hand.L"].head_local).x)
caps = []
zmax = max(v.co.z for v in bm.verts)
for f in bm.faces:
    c = f.calc_center_median(); n = f.normal
    skin = tree.find_nearest(c)[3]
    if a.slot == "feet":
        continue
    if a.slot == "legs":
        # braghe: tappo della vita (in su, in cima) e delle caviglie (in giù, in fondo), dentro il capo
        if (n.z > 0.7 and c.z > zmax - 0.04) or (n.z < -0.7 and c.z < zmin + 0.04):
            caps.append(f)
        continue
    if n.z < -0.7 and zmin - 0.01 < c.z < hipz and skin < 0.03:  # fino all'orlo: sopra 3 cm restava un orlo doppio
        caps.append(f)                       # pavimento della gonna (attraversato dalle cosce)
    elif abs(n.x) > 0.7 and abs(c.x) > wrist - 0.06 and n.x * c.x > 0:
        caps.append(f)                       # tappo del polsino
    elif n.z > 0.7 and c.z > neck.z - 0.04 and (c.xy - neck.xy).length < 0.08:
        caps.append(f)                       # tappo del collo
bmesh.ops.delete(bm, geom=caps, context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(obj.data); bm.free()
print("SIMPLE tappi tolti: %d facce" % len(caps))

# maniche di maglia: aderenti al braccio (al più SLEEVE_MAX dalla pelle). Gli spallacci no: tirarli strappava la
# giunzione spalla/manica. La spinta si attenua nei 4 cm oltre SLEEVE_MAX, poi i vertici mossi si levigano
sh_x = abs((arm.matrix_world @ arm.data.bones["B-upperArm.L"].head_local).x)
heads = [arm.matrix_world @ arm.data.bones["B-upperArm." + k].head_local for k in "LR"]
pulled = set()
for v in obj.data.vertices:
    if a.slot in ("legs", "feet") or abs(v.co.x) < sh_x + 0.12:
        continue
    loc, nor, _, d = tree.find_nearest(v.co)
    if any((v.co - h).length < PAULDRON_R and v.co.z > h.z - 0.02 for h in heads) and d > PAULDRON_OFF:
        continue
    if a.sleeve_max > 0 and d > a.sleeve_max:
        nd = a.sleeve_max + min(d - a.sleeve_max, 0.04) * 0.25
        v.co = loc + (v.co - loc).normalized() * nd
        pulled.add(v.index)
bm = bmesh.new(); bm.from_mesh(obj.data); bm.verts.ensure_lookup_table()
ring = {e.other_vert(bm.verts[i]).index for i in pulled for e in bm.verts[i].link_edges} | pulled
for _ in range(3):
    bmesh.ops.smooth_vert(bm, verts=[bm.verts[i] for i in ring], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
bm.to_mesh(obj.data); bm.free()
pulled = len(pulled)
print("SIMPLE maniche avvicinate al braccio: %d vertici" % pulled)

# --cuff-tube: la fine della manica di Meshy (larga, svasata, a punte) non si aggiusta a pezzi. Si taglia a TUBE_LEN dal
# fondo e si rifà: cono regolare (sezione che passa dalla forma della manica a un cerchio) fino a un polsino a fascia
# di TUBE_CUFF, con orlo ripiegato verso il polso e un tratto dentro, così guardandoci dentro si vede stoffa
TUBE_LEN, TUBE_CUFF, TUBE_SEG = 0.25, 0.065, 8
tube_x = 0.0
if a.cuff_tube:
    def _circ(vals, it):
        n = len(vals)
        for _ in range(it):
            vals = [(vals[i - 1] + 2 * vals[i] + vals[(i + 1) % n]) / 4 for i in range(n)]
        return vals
    bm = bmesh.new(); bm.from_mesh(obj.data)
    x_end = max(abs(v.co.x) for v in bm.verts)
    tube_x = x_end - TUBE_LEN
    for sign, k in ((1, "L"), (-1, "R")):
        A = arm.matrix_world @ arm.data.bones["B-forearm." + k].head_local
        B = arm.matrix_world @ arm.data.bones["B-hand." + k].head_local
        d = (B - A).normalized(); u = d.cross(Vector((0, 0, 1))).normalized(); w = d.cross(u).normalized()
        P0 = A + d * ((tube_x * sign - A.x) / d.x)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=P0, plane_no=d, clear_outer=True)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        loop = [v for v in bm.verts if v.is_boundary and abs((v.co - P0).dot(d)) < 0.002 and (v.co - P0).length < 0.15]
        ang = lambda p: math.atan2((p - P0).dot(w), (p - P0).dot(u))
        loop.sort(key=lambda v: ang(v.co)); angs = [ang(v.co) for v in loop]
        r0 = _circ([((v.co - P0) - d * (v.co - P0).dot(d)).length for v in loop], 4)
        rj = sum(r0) / len(r0)
        send = (x_end * sign - P0.x) / d.x

        def skin(s):  # raggio massimo della pelle attorno all'asse del braccio
            c = P0 + d * s; m = 0.0
            for i in range(24):
                dv = u * math.cos(2 * math.pi * i / 24) + w * math.sin(2 * math.pi * i / 24)
                h = tree.ray_cast(c + dv * 0.15, -dv, 0.15)
                if h[0] is not None:
                    m = max(m, (h[0] - c).length)
            return m

        sc = send - TUBE_CUFF
        rc = max(skin(sc + TUBE_CUFF * t / 4) for t in range(5)) + 0.024

        def ring(s, rad):
            c = P0 + d * s
            return [bm.verts.new(c + (u * math.cos(t) + w * math.sin(t)) * rad(i)) for i, t in enumerate(angs)]

        rings = [loop]
        for t in range(1, TUBE_SEG + 1):
            s = sc * t / TUBE_SEG
            rs = max(rj + (rc - 0.008 - rj) * s / sc, skin(s) + 0.015)
            q = min(1.0, s / 0.10); q = q * q * (3 - 2 * q)
            rings.append(ring(s, lambda i: r0[i] * (1 - q) + rs * q))
        rings.append(ring(sc + 0.004, lambda i: rc))                       # gradino della fascia
        rings.append(ring(send, lambda i: rc))                             # fondo della fascia
        rings.append(ring(send + 0.003, lambda i: skin(send) + 0.010))     # orlo ripiegato
        rings.append(ring(send - 0.035, lambda i: skin(send - 0.035) + 0.007))  # dentro
        for ra, rb in zip(rings[:-1], rings[1:]):
            for i in range(len(loop)):
                j = (i + 1) % len(loop)
                bm.faces.new((ra[i], ra[j], rb[j], rb[i]))
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(obj.data); bm.free()
    print("SIMPLE manica rifatta dal gomito (|x| > %.3f): polsino a fascia" % tube_x)

# pesi copiati dalla pelle (Data Transfer, faccia più vicina)
obj.name = obj.data.name = a.name
for g in body.vertex_groups:
    obj.vertex_groups.new(name=g.name)
dt = obj.modifiers.new("dt", "DATA_TRANSFER")
dt.object = body
dt.use_vert_data = True
dt.data_types_verts = {"VGROUP_WEIGHTS"}
dt.vert_mapping = "POLYINTERP_NEAREST"
dt.layers_vgroup_select_src = "ALL"
dt.layers_vgroup_select_dst = "NAME"
bpy.ops.object.modifier_apply(modifier=dt.name)
# pesi corretti per due cose che la pelle non sa fare
G = {g.name: g for g in obj.vertex_groups}
bpos = lambda n: arm.matrix_world @ arm.data.bones[n].head_local


def weights(v):
    return {obj.vertex_groups[g.group].name: g.weight for g in v.groups if g.weight > 0}


def set_weights(v, w):
    tot = sum(w.values())
    for g in list(v.groups):
        obj.vertex_groups[g.group].remove([v.index])
    for n, x in w.items():
        if x > 1e-4:
            G[n].add([v.index], x / tot, "REPLACE")


# 1. spallacci rigidi: il pezzo che sta sopra la spalla, staccato dalla pelle, si muove in blocco (metà spalla,
#    metà braccio) invece di stirarsi coi pesi della pelle
pauldron = 0
for side in (("L", "R") if a.slot == "chest" else ()):
    sh = bpos("B-upperArm." + side)
    sgn = 1.0 if sh.x > 0 else -1.0  # verso il centro al più 3 cm oltre la testa dell'omero
    arm_w = {"B-upperArm." + side: PAULDRON_ARM, "B-shoulder." + side: 1 - PAULDRON_ARM}
    core = set()
    for v in obj.data.vertices:
        d = v.co - sh
        loc, _, _, dist = tree.find_nearest(v.co, 1.0)
        if d.length < PAULDRON_R and v.co.z > sh.z - 0.02 and dist > PAULDRON_OFF and d.x * sgn > -0.03:
            core.add(v.index)
    # il pezzo intero: dal nucleo si allarga sulla mesh finché si resta staccati dalla pelle e vicino alla spalla
    # (prima il bordo dello spallaccio restava coi pesi della pelle: col braccio giù il pezzo si piegava ad ala)
    bm = bmesh.new(); bm.from_mesh(obj.data); bm.verts.ensure_lookup_table()
    full, front = set(core), list(core)
    while front:
        nxt = []
        for i in front:
            for e in bm.verts[i].link_edges:
                j = e.other_vert(bm.verts[i]).index
                if j in full:
                    continue
                co = obj.data.vertices[j].co; d = co - sh
                if d.length < PAULDRON_R * 1.25 and co.z > sh.z - 0.06 and d.x * sgn > -0.03 \
                        and tree.find_nearest(co, 1.0)[3] > PAULDRON_GROW_OFF:
                    full.add(j); nxt.append(j)
        front = nxt
    # bordo sfumato di 2 anelli verso i pesi della pelle, senza scalino
    rings, prev = [], set(full)
    for _ in range(2):
        r = {e.other_vert(bm.verts[i]).index for i in prev for e in bm.verts[i].link_edges} - full - set().union(*rings)
        rings.append(r); prev = r
    bm.free()
    for i in full:
        set_weights(obj.data.vertices[i], arm_w); pauldron += 1
    for k, r in enumerate(rings):
        t = (2 - k) / 3.0
        for i in r:
            w = weights(obj.data.vertices[i])
            nw = {n: x * (1 - t) for n, x in w.items()}
            for n, x in arm_w.items():
                nw[n] = nw.get(n, 0) + x * t
            set_weights(obj.data.vertices[i], nw)
# 2. gonna: sotto l'anca le cosce pesano poco e uguali, il resto va al bacino (sennò si apre tra le gambe)
hip_z = bpos("B-thigh.L").z
skirt = 0
for v in obj.data.vertices:
    if a.slot == "chest" and v.co.z < hip_z:
        w = weights(v)
        t = w.get("B-thigh.L", 0) + w.get("B-thigh.R", 0)
        if t == 0:
            continue
        k = min(1.0, (hip_z - v.co.z) / 0.25)  # sfuma dal bacino all'orlo
        wl = a.skirt_leg * w.get("B-thigh.L", 0) + SKIRT_MIX * t / 2
        wr = a.skirt_leg * w.get("B-thigh.R", 0) + SKIRT_MIX * t / 2
        nw = {n: x for n, x in w.items() if not n.startswith(("B-thigh", "B-shin", "B-foot"))}
        nw["B-thigh.L"] = (1 - k) * w.get("B-thigh.L", 0) + k * wl
        nw["B-thigh.R"] = (1 - k) * w.get("B-thigh.R", 0) + k * wr
        nw["B-hips"] = nw.get("B-hips", 0) + (t - nw["B-thigh.L"] - nw["B-thigh.R"])
        set_weights(v, nw)
        skirt += 1
print("SIMPLE spallacci rigidi: %d vertici, gonna sul bacino: %d vertici" % (pauldron, skirt))
# 3. stivali: il gambale è rigido sullo stinco (coi pesi della pelle la cima veniva tirata dalla coscia e si
#    accartocciava dietro il ginocchio); sfuma coi pesi della pelle tra SHAFT_FROM e SHAFT_FULL sopra la caviglia
shaft = 0
if a.slot == "feet":
    ank_z = RULES["lines"]()["ankle"]
    ank_y = (arm.matrix_world @ arm.data.bones["B-foot.L"].head_local).y
    for v in obj.data.vertices:
        t = (v.co.z - ank_z - SHAFT_FROM) / (SHAFT_FULL - SHAFT_FROM)
        if t <= 0:
            continue
        t = min(1.0, t)
        bone = "B-shin." + ("L" if v.co.x > 0 else "R")
        w = {n: x * (1 - t) for n, x in weights(v).items()}
        w[bone] = w.get(bone, 0) + t
        set_weights(v, w)
        shaft += 1
    print("SIMPLE gambale rigido sullo stinco: %d vertici" % shaft)
    # caviglia e punta (stivali `seidr`, provato dal vivo): dalla pelle il piede passava allo stinco in 3 cm e nella
    # spinta della corsa il davanti si accartocciava; la punta tutta sulle dita si affilava come un piede nudo
    ank_n = toe_n = 0
    for v in obj.data.vertices:
        s = "L" if v.co.x > 0 else "R"
        w = weights(v)
        wt = w.get("B-toe." + s, 0)
        if wt > 0.01:
            w["B-toe." + s] = wt * TOE_KEEP
            w["B-foot." + s] = w.get("B-foot." + s, 0) + wt * (1 - TOE_KEEP)
            set_weights(v, w); toe_n += 1
            continue
        # dietro la caviglia la pelle segue lo stinco (83% a 5 cm sopra): lì la sfumatura è corta, sennò in corsa il
        # retro dello stivale segue il piede e il polpaccio lo buca
        back = min(1.0, max(0.0, (v.co.y - ank_y) / 0.04))
        t = (v.co.z - ank_z - ANKLE_FROM) / (ANKLE_LEN + (ANKLE_LEN_BACK - ANKLE_LEN) * back)
        if t < -0.1 or t > 1.1:
            continue
        t = min(1.0, max(0.0, t)); k = t * t * (3 - 2 * t)
        set_weights(v, {"B-shin." + s: k, "B-foot." + s: 1 - k}); ank_n += 1
    print("SIMPLE caviglia sfumata su %d vertici, punta su %d" % (ank_n, toe_n))

if a.cuff_tube:  # il polsino segue l'avambraccio: coi pesi della mano si storceva col polso
    HANDB = ("B-hand", "B-thumb", "B-index", "B-middle", "B-ring", "B-pinky", "B-handProp")
    for v in obj.data.vertices:
        if abs(v.co.x) > tube_x:
            k = "L" if v.co.x > 0 else "R"
            w = {}
            for n, x in weights(v).items():
                n = "B-forearm." + k if n.startswith(HANDB) else n
                w[n] = w.get(n, 0) + x
            set_weights(v, w)

obj.parent = arm
obj.matrix_parent_inverse = arm.matrix_world.inverted()
obj.modifiers.new("Armature", "ARMATURE").object = arm
# UV, normali cotte dalla versione alta (GPU), colore base su immagine (poi UltraTex)
obj.data.materials.clear()
bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True); bpy.context.view_layer.objects.active = obj
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.mesh.faces_shade_smooth()
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.01); bpy.ops.uv.pack_islands(margin=0.004)
bpy.ops.object.mode_set(mode="OBJECT")
if a.slot == "feet":  # due isole (gli stivali): il verso si sistema su ognuna
    bm = bmesh.new(); bm.from_mesh(obj.data); bm.faces.ensure_lookup_table()
    seen = set(); flipped = 0
    for f0 in bm.faces:
        if f0.index in seen:
            continue
        isl, stack = [], [f0]; seen.add(f0.index)
        while stack:
            f = stack.pop(); isl.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index); stack.append(g)
        outn = sum((f.calc_center_median() - tree.find_nearest(f.calc_center_median())[0]).dot(f.normal) > 0 for f in isl)
        if outn < len(isl) / 2:
            bmesh.ops.reverse_faces(bm, faces=isl); flipped += 1
    bm.to_mesh(obj.data); bm.free()
    print("SIMPLE stivali: isole girate %d" % flipped)
# su una mesh aperta (braghe: vita e caviglie) normals_make_consistent può girarle tutte verso dentro (v03: 84 facce
# fuori su 2.766, icona marrone, luce invertita): si misura il verso rispetto alla pelle e, se serve, si girano
out = sum((pl.center - tree.find_nearest(pl.center)[0]).dot(pl.normal) > 0 for pl in obj.data.polygons)
if out < len(obj.data.polygons) / 2:
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.flip_normals(); bpy.ops.object.mode_set(mode="OBJECT")
print("SIMPLE normali verso fuori: %d su %d%s" % (out, len(obj.data.polygons), ", girate" if out < len(obj.data.polygons) / 2 else ""))
sc = bpy.context.scene; sc.render.engine = "CYCLES"
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try:
        prefs.compute_device_type = kind; prefs.get_devices()
        if any(d.type == kind for d in prefs.devices):
            for d in prefs.devices: d.use = d.type == kind
            sc.cycles.device = "GPU"; break
    except TypeError:
        pass
sc.cycles.samples = 1
nimg = bpy.data.images.new(a.name + "_normal", a.tex, a.tex); nimg.colorspace_settings.name = "Non-Color"
nimg.generated_color = (0.5, 0.5, 1, 1)
cimg = bpy.data.images.new(a.name + "_color", a.tex, a.tex); cimg.generated_color = (0.3, 0.3, 0.31, 1)
mat = bpy.data.materials.new(a.name); mat.use_nodes = True; nt = mat.node_tree
# mesh da gioco senza parete interna: dentro polsini, collo e orlo si vedrebbe il vuoto (Godot non disegna il retro
# delle facce). A due lati il retro della stoffa fa da fodera (glTF doubleSided, resta anche dopo UltraTex e taglio)
mat.use_backface_culling = not a.game_mesh
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Metallic"].default_value = 0.5; bsdf.inputs["Roughness"].default_value = 0.5
ct = nt.nodes.new("ShaderNodeTexImage"); ct.image = cimg; nt.links.new(ct.outputs["Color"], bsdf.inputs["Base Color"])
nt_ = nt.nodes.new("ShaderNodeTexImage"); nt_.image = nimg; nt.nodes.active = nt_
obj.data.materials.append(mat)
high.select_set(True); obj.select_set(True); bpy.context.view_layer.objects.active = obj
b = sc.render.bake; b.use_selected_to_active = True; b.use_cage = False
b.cage_extrusion = 0.04; b.max_ray_distance = 0.12; b.margin = 4  # le maniche avvicinate stanno fino a 10 cm dentro l'alta
arm.data.pose_position = "REST"
bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
# AO dalla versione alta (fessure tra piastre, sotto cintura e rivetti): Godot Mobile non ha SSAO, senza questa il
# canale R dell'ORM restava 1 e il capo usciva piatto. Corto raggio: solo il rilievo del capo, non il corpo
aoimg = bpy.data.images.new(a.name + "_ao", a.tex, a.tex); aoimg.colorspace_settings.name = "Non-Color"
aoimg.generated_color = (1, 1, 1, 1)
nt_.image = aoimg
if sc.world is None:
    sc.world = bpy.data.worlds.new("ao")
sc.world.light_settings.distance = 0.06
# l'AO vede tutta la scena: i corpi del .blend (anche le versioni vecchie, più grosse) uscivano dalle maniche e le
# oscuravano a chiazze. Nel render restano solo capo e versione alta
for o in bpy.data.objects:
    if o.type == "MESH" and o not in (obj, high):
        o.hide_render = True
sc.cycles.samples = 64
bpy.ops.object.bake(type="AO")
# dove la mesh da gioco si è staccata dalla versione alta (maniche avvicinate al braccio, fino a ~10 cm) il raggio
# trova l'alta dal lato sbagliato e l'AO esce nera a chiazze. Seconda cottura della mesh da gioco su sé stessa: dove
# l'AO dall'alta è molto più scura di questa, vale questa
ao_hi = np.array(aoimg.pixels[:], np.float32)
b.use_selected_to_active = False; high.select_set(False)
bpy.ops.object.bake(type="AO")
ao_self = np.array(aoimg.pixels[:], np.float32)
bad = ao_hi < ao_self - 0.35
aoimg.pixels[:] = np.where(bad, ao_self, ao_hi)
print("SIMPLE AO: %.1f%% dei canali dalla mesh da gioco (alta staccata)" % (100 * bad.mean()))
# --cuff-tube: oltre il taglio l'alta ha ancora il polsino svasato e le sue pieghe sul tubo nuovo erano strappi.
# Si cuoce |x| di ogni pixel (emissione della posizione) e lì normali piatte e AO della mesh da gioco, sfumando su 5 cm
# (tagliare l'alta lasciava puntini sul bordo del taglio)
if a.cuff_tube:
    ximg = bpy.data.images.new(a.name + "_x", a.tex, a.tex, float_buffer=True); ximg.colorspace_settings.name = "Non-Color"
    nt_.image = ximg
    geo = nt.nodes.new("ShaderNodeNewGeometry"); sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ab = nt.nodes.new("ShaderNodeMath"); ab.operation = "ABSOLUTE"; em = nt.nodes.new("ShaderNodeEmission")
    out_n = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"); old = out_n.inputs["Surface"].links[0].from_socket
    nt.links.new(geo.outputs["Position"], sep.inputs[0]); nt.links.new(sep.outputs["X"], ab.inputs[0])
    nt.links.new(ab.outputs[0], em.inputs["Color"]); nt.links.new(em.outputs[0], out_n.inputs["Surface"])
    b.use_selected_to_active = False; high.select_set(False); sc.cycles.samples = 1
    bpy.ops.object.bake(type="EMIT")
    nt.links.new(old, out_n.inputs["Surface"])
    for n in (geo, sep, ab, em):
        nt.nodes.remove(n)
    xs = np.array(ximg.pixels[:], np.float32).reshape(-1, 4)[:, :1]
    t = np.clip((xs - (tube_x - 0.03)) / 0.05, 0, 1); t = t * t * (3 - 2 * t)
    npx = np.array(nimg.pixels[:], np.float32).reshape(-1, 4)
    npx[:, :3] = npx[:, :3] * (1 - t) + np.array([0.5, 0.5, 1.0], np.float32) * t
    nimg.pixels[:] = npx.ravel()
    apx = np.array(aoimg.pixels[:], np.float32).reshape(-1, 4); spx = ao_self.reshape(-1, 4)
    apx[:, :3] = apx[:, :3] * (1 - t) + spx[:, :3] * t
    aoimg.pixels[:] = apx.ravel()
    bpy.data.images.remove(ximg)
    print("SIMPLE manica rifatta: normali piatte e AO propria su %.1f%% dei pixel" % (100 * (t > 0.5).mean()))
b.use_selected_to_active = True; high.select_set(True)
nt_.image = nimg
out_dir = os.path.dirname(a.out)
for im, stem in ((nimg, "_normal.png"), (cimg, "_color.png"), (aoimg, "_ao.png")):
    im.filepath_raw = os.path.join(out_dir, a.name + stem); im.file_format = "PNG"; im.save()
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(nt_.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
th = BVHTree.FromPolygons([v.co for v in high.data.vertices], [tuple(pl.vertices) for pl in high.data.polygons])
dev = np.array([(th.find_nearest(v.co, 1.0)[3] or 0) for v in obj.data.vertices]) * 1000
print("SIMPLE scostamento dalla versione alta: medio %.1f mm, 95%% %.1f mm, massimo %.1f mm"
      % (dev.mean(), np.percentile(dev, 95), dev.max()))
if a.keep_high:  # resta nel .blend (nascosta, non esportata) per cotture e confronti dal vivo
    high.name = a.name + "_alta"; high.hide_set(True); high.hide_render = True
else:
    bpy.data.objects.remove(high)
print("SIMPLE normali cotte dalla versione alta su", sc.cycles.device)
print("SIMPLE %s: %d triangoli" % (a.name, sum(len(pl.vertices) - 2 for pl in obj.data.polygons)))
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True); obj.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", use_selection=True, export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.splitext(a.out)[0] + ".blend", copy=True)
print("SIMPLE ->", a.out)
