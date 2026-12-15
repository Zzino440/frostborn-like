# Outfit intero da Meshy (multi-vista, low-poly + diviso): sul corpo e diviso nei 5 capi.
# Diversamente da Tripo ogni parte di Meshy è un solido chiuso: la low-poly (un pezzo unico, UV + normal map) si divide
# per faccia con le etichette del diviso (testa, torso, braccia, gambe) e le linee delle «Regole dei capi».
# Headless:
#   blender art/blender/characters/char_body_base_male_v07.blend --background --python tools/blender/meshy_outfit.py -- \
#       <low.glb> <split.glb> <ghost_front.png> <ghost_side.png> <body_views.txt> <out_dir>
#   -> <out_dir>/meshy_outfit_groups.blend con tripo_head/chest/legs/feet/hands (stessi nomi di tripo_outfit.py, così
#      export_wear e il resto del flusso valgono uguali) più tripo_fill (avambraccio riempito da Meshy dove la vista era
#      vuota: da togliere), righe PLACE, LABEL, PROFILE, GROUP, SHIFT_Y, SNAP e render meshy_outfit_groups.png.
import bpy, sys, os, re
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

_argv = sys.argv; sys.argv = [a for a in sys.argv if a != "--"]
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "tripo_outfit.py"), encoding="utf-8").read())
NS = {"__name__": "wear_rules"}
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "wear_rules.py"), encoding="utf-8").read(), NS)
sys.argv = _argv


def import_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    for o in meshes:
        mw = o.matrix_world.copy(); o.parent = None; o.data.transform(mw); o.matrix_world.identity()
    for o in new:
        if o.type != "MESH": bpy.data.objects.remove(o)
    return meshes


def main(low_p, split_p, front, side, views, out):
    txt = open(views, encoding="utf-8").read()
    mpp = float(re.search(r"([\d.]+) mm/px", txt).group(1)) / 1000
    cen = [float(v) for v in re.search(r"centro inquadratura[^:]*: \(([^)]*)\)", txt).group(1).split(",")]
    half = int(re.search(r"risoluzione (\d+) px", txt).group(1)) // 2
    fx0, fx1, fy0, fy1 = extent(front)
    sx0, sx1, _, _ = extent(side)
    target_w = (fx1 - fx0) * mpp
    target = np.array([cen[0] + ((fx0 + fx1) / 2 - half) * mpp, cen[1] + ((sx0 + sx1) / 2 - half) * mpp,
                       cen[2] + (half - fy0) * mpp])
    arm = bpy.data.objects["Armature"]
    arm.data.pose_position = "REST"

    low = import_glb(low_p)
    assert len(low) == 1, "la low-poly deve essere un pezzo unico"
    low = low[0]
    parts = import_glb(split_p)
    # glTF importato: z in alto, davanti verso -y (come il corpo). Scala e posizione dalla low-poly, uguali per tutti.
    vs = np.array([v.co[:] for v in low.data.vertices])
    lo, hi = vs.min(0), vs.max(0)
    s = target_w / (hi[0] - lo[0])
    c = (lo + hi) / 2
    M = Matrix.Translation(Vector(target - np.array([c[0] * s, c[1] * s, hi[2] * s]))) @ Matrix.Scale(s, 4)
    for o in [low] + parts:
        o.data.transform(M)
    vs = np.array([v.co[:] for v in low.data.vertices])
    print(f"PLACE scala={s:.4f} ingombro_m={np.round(vs.max(0) - vs.min(0), 3)} z {vs[:, 2].min():.3f}-{vs[:, 2].max():.3f}")

    # parti del diviso -> nome
    info = []
    for o in parts:
        v = np.array([p.co[:] for p in o.data.vertices])
        info.append((o, v.min(0), v.max(0), len(o.data.polygons)))
    big = [i for i in info if i[3] > 1000]
    headp = max(big, key=lambda i: i[2][2])[0]
    legsp = min(big, key=lambda i: i[1][2])[0]
    armL = max(big, key=lambda i: i[2][0])[0]
    armR = min(big, key=lambda i: i[1][0])[0]
    torso = [i[0] for i in info if i[0] not in (headp, legsp, armL, armR)]
    names = {headp: "head", legsp: "legs", armL: "arm", armR: "arm"}
    for o in torso: names[o] = "torso"
    trees = []
    for o in parts:
        me = o.data
        trees.append((names[o], BVHTree.FromPolygons([v.co[:] for v in me.vertices], [p.vertices[:] for p in me.polygons])))

    # etichetta di ogni faccia della low-poly: parte del diviso più vicina al centro della faccia
    me = low.data
    lab = []
    for p in me.polygons:
        best = min(((t.find_nearest(p.center)[3] or 9e9), n) for n, t in trees)
        lab.append(best[1])
    lab = np.array(lab)
    print("LABEL", {n: int((lab == n).sum()) for n in ("head", "torso", "arm", "legs")})

    L = NS["lines"]()
    cent = np.array([p.center[:] for p in me.polygons])
    co = np.array([v.co[:] for v in me.vertices])

    # profili sulla versione alta (fitta): raggio attorno all'asse a passi di 5 mm, per trovare inizio del polsino e cima
    # degli stivali (salto di raggio), invece delle sole linee delle regole
    def prof(v, axis, a0, a1, step=0.005):
        out = []
        oth = [i for i in range(3) if i != axis]
        for x in np.arange(a0, a1, step):
            s_ = v[(v[:, axis] >= x) & (v[:, axis] < x + step)]
            if len(s_) < 20: continue
            cc = np.median(s_[:, oth], 0)
            out.append((x + step / 2, np.percentile(np.linalg.norm(s_[:, oth] - cc, axis=1), 95)))
        return np.array(out)
    cuts = {}
    for side_n, ob, sg in (("L", armL, 1), ("R", armR, -1)):
        v = np.array([p.co[:] for p in ob.data.vertices]); v[:, 0] *= sg
        pr = prof(v, 0, abs(L["elbow"]), abs(L["wrist"]))
        ref = np.median(pr[pr[:, 0] < abs(L["short_sleeve"]), 1])
        jump = pr[(pr[:, 0] > abs(L["short_sleeve"])) & (pr[:, 1] > ref * 1.2)]
        cuts["cuff" + side_n] = jump[0, 0] - 0.0025 if len(jump) else abs(L["forearm"])
        print(f"PROFILE braccio {side_n}: raggio manica {ref * 100:.1f} cm, polsino da |x| {cuts['cuff' + side_n]:.3f} "
              f"(regola {abs(L['forearm']) - 0.005:.3f}-{abs(L['forearm']) + 0.015:.3f})")
        print("    ", " ".join(f"{x:.3f}:{r * 100:.1f}" for x, r in pr if x > abs(L["short_sleeve"]) - 0.03 and x < abs(L["forearm"]) + 0.04))
        vl = np.array([p.co[:] for p in legsp.data.vertices]); vl = vl[np.sign(vl[:, 0]) == sg]
        pr = prof(vl, 2, 0.25, 0.65)
        print(f"PROFILE gamba {side_n} (z: raggio cm) taglio regola {L['leg_cut']:.3f}")
        print("    ", " ".join(f"{x:.3f}:{r * 100:.1f}" for x, r in pr))
    # 5 capi + fill
    ax = np.abs(cent[:, 0])
    grp = np.where(lab == "head", "head", "chest").astype(object)
    grp[lab == "legs"] = np.where(cent[lab == "legs", 2] > L["leg_cut"], "legs", "feet")
    a = lab == "arm"
    cuff = np.where(cent[:, 0] > 0, cuts["cuffL"], cuts["cuffR"])
    grp[a & (ax > cuff)] = "hands"
    grp[a & (ax <= cuff) & (ax > abs(L["short_sleeve"]))] = "fill"
    col = {"head": (0.75, 0.15, 0.15, 1), "chest": (0.25, 0.35, 0.7, 1), "legs": (0.35, 0.35, 0.35, 1),
           "feet": (0.5, 0.3, 0.15, 1), "hands": (0.9, 0.7, 0.2, 1), "fill": (0.1, 0.9, 0.3, 1)}
    groups = {}
    for g in col:
        idx = np.where(grp == g)[0]
        if not len(idx):
            print(f"GROUP {g:5s} vuoto"); continue
        o = low.copy(); o.data = low.data.copy(); bpy.context.scene.collection.objects.link(o)
        import bmesh
        bm = bmesh.new(); bm.from_mesh(o.data)
        keep = set(idx.tolist())
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
        bm.to_mesh(o.data); bm.free()
        o.name = o.data.name = "tripo_" + g; o.color = col[g]
        v = np.array([p.co[:] for p in o.data.vertices])
        print(f"GROUP {g:5s} tris={sum(len(p.vertices) - 2 for p in o.data.polygons):6d} z {v[:, 2].min():.3f}-{v[:, 2].max():.3f}")
        groups[g] = [o]
    bpy.data.objects.remove(low)
    for o in parts: bpy.data.objects.remove(o)

    def ycen(o, z0, z1):
        v = np.array([o.matrix_world @ p.co for p in o.data.vertices]); v = v[(v[:, 2] > z0) & (v[:, 2] < z1)]
        return (v[:, 1].min() + v[:, 1].max()) / 2
    hd = lambda n: arm.matrix_world @ arm.data.bones[n].head_local
    knee, hip = hd("B-shin.L").z, hd("B-thigh.L").z
    dy = ycen(bpy.data.objects[BODY], knee + 0.08, hip - 0.08) - ycen(bpy.data.objects["tripo_legs"], knee + 0.08, hip - 0.08)
    for g in groups: bpy.data.objects["tripo_" + g].data.transform(Matrix.Translation((0, dy, 0)))
    print(f"SHIFT_Y {dy * 100:.1f} cm")
    snap_axis(groups)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "meshy_outfit_groups.blend"))

    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "OBJECT"; sc.display.shading.show_cavity = True
    sc.render.resolution_x, sc.render.resolution_y = 600, 1000
    bpy.data.objects[BODY].color = (0.8, 0.72, 0.65, 1)
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name.startswith(("Cube", "Icosphere")): o.hide_render = True
    cam = bpy.data.objects.new("chk_cam", bpy.data.cameras.new("chk_cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = "ORTHO"; cam.data.ortho_scale = 2.1
    shots = []
    for nm, d in [("front", Vector((0, -1, 0))), ("side", Vector((1, 0, 0))), ("back", Vector((0, 1, 0)))]:
        cam.location = Vector((0, 0, 0.95)) + d * 6
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(out, f"_groups_{nm}.png"); sc.render.filepath = p; bpy.ops.render.render(write_still=True)
        shots.append(p)
    ims = [bpy.data.images.load(p) for p in shots]
    w, h = ims[0].size
    sheet = np.zeros((h, w * 3, 4), np.float32)
    for i, im in enumerate(ims):
        sheet[:, i * w:(i + 1) * w] = np.array(im.pixels[:], np.float32).reshape(h, w, 4)
    out_im = bpy.data.images.new("groups_sheet", w * 3, h)
    out_im.pixels.foreach_set(sheet.ravel()); out_im.filepath_raw = os.path.join(out, "meshy_outfit_groups.png")
    out_im.file_format = "PNG"; out_im.save()
    for p in shots: os.remove(p)


if "--" in sys.argv:
    main(*sys.argv[sys.argv.index("--") + 1:][:6])
