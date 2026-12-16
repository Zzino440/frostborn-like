# Outfit intero da Tripo (multi-vista davanti + dietro): sul corpo e diviso nei 5 capi.
# Headless:
#   blender art/blender/characters/char_body_base_male_v09.blend --background --python tools/blender/tripo_outfit.py -- \
#       <tripo.fbx> <ghost_front.png> <ghost_side.png> <body_views.txt> <out_dir>
#   -> <out_dir>/tripo_outfit_groups.blend con tripo_head/chest/legs/feet/hands, righe PLACE, GROUP, SHIFT_Y, SNAP e
#      render tripo_outfit_groups.png (davanti, lato, dietro, un colore per capo).
# Nel Blender dell'utente via MCP (dopo i ritocchi di forma), per ogni capo:
#   exec(open(r"<progetto>/tools/blender/tripo_outfit.py", encoding="utf-8").read())
#   export_wear("tripo_chest", "wear_tunic_<outfit>", r"<out_dir>/check")
#   -> <out_dir>/check/wear_tunic_<outfit>.glb con i pesi copiati dalla pelle, per wear_check.py e finish_wear.py.
import bpy, sys, re, os
import numpy as np
from mathutils import Matrix, Vector

BODY = "char_body_base_male_v09_game"


def export_wear(src_name, wear_id, out_dir):
    """Copia del capo coi pesi della pelle (forma invariata), sullo scheletro, esportata in <out_dir>/<wear_id>.glb."""
    body = bpy.data.objects[BODY]; arm = bpy.data.objects["Armature"]
    old = bpy.data.objects.get(wear_id + "_chk")
    if old: bpy.data.objects.remove(old)
    src = bpy.data.objects[src_name]
    o = src.copy(); o.data = src.data.copy(); o.name = o.data.name = wear_id + "_chk"
    o.vertex_groups.clear(); o.modifiers.clear()
    bpy.context.scene.collection.objects.link(o)
    for vg in body.vertex_groups: o.vertex_groups.new(name=vg.name)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    dt = o.modifiers.new("dt", "DATA_TRANSFER"); dt.object = body; dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}; dt.vert_mapping = "POLYINTERP_NEAREST"
    dt.layers_vgroup_select_src = "ALL"; dt.layers_vgroup_select_dst = "NAME"
    bpy.ops.object.modifier_apply(modifier=dt.name)
    used = {x.group for v in o.data.vertices for x in v.groups if x.weight > 0}
    for vg in [vg for vg in o.vertex_groups if vg.index not in used]: o.vertex_groups.remove(vg)
    hid = arm.hide_get(); arm.hide_set(False)
    mw = o.matrix_world.copy(); o.parent = arm; o.matrix_parent_inverse = arm.matrix_world.inverted(); o.matrix_world = mw
    o.modifiers.new("Armature", "ARMATURE").object = arm
    bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = os.path.join(out_dir, wear_id + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False)
    o.hide_set(True); arm.hide_set(hid)
    return path


def snap_axis(groups):
    """Avanti-dietro di ogni capo sulla sua parte del corpo (senza vista di lato non si ricava dalle viste): spostamento
    rigido lungo y, forma invariata. Calotta sulla cima della testa, torso sul busto, guanti sull'avambraccio e stivali
    sullo stinco (per lato). Righe SNAP con lo spostamento."""
    arm = bpy.data.objects["Armature"]
    hd = lambda n: arm.matrix_world @ arm.data.bones[n].head_local
    wv = lambda o: np.array([o.matrix_world @ p.co for p in o.data.vertices])
    body = wv(bpy.data.objects[BODY])
    top = body[:, 2].max()
    elbow, wrist = abs(hd("B-forearm.L").x), abs(hd("B-hand.L").x)
    waist, chest = hd("B-spine").z + 0.05, hd("B-chest").z
    knee = hd("B-shin.L").z
    sides = (("", lambda v: np.ones(len(v), bool)),)
    limb = (("L", lambda v: v[:, 0] > 0), ("R", lambda v: v[:, 0] < 0))
    zone = {"head": (sides, lambda v: v[:, 2] > top - 0.08),
            "chest": (sides, lambda v: (v[:, 2] > waist) & (v[:, 2] < chest) & (np.abs(v[:, 0]) < 0.12)),
            "hands": (limb, lambda v: (np.abs(v[:, 0]) > elbow + 0.6 * (wrist - elbow)) & (np.abs(v[:, 0]) < wrist)),
            "feet": (limb, lambda v: (v[:, 2] > 0.18) & (v[:, 2] < knee - 0.1))}

    def ycen(v):
        return (v[:, 1].min() + v[:, 1].max()) / 2 if len(v) > 20 else None

    for g, (parts, band) in zone.items():
        if not groups.get(g): continue
        o = bpy.data.objects["tripo_" + g]
        v = wv(o)
        for side, sel in parts:
            yb, yg = ycen(body[band(body) & sel(body)]), ycen(v[band(v) & sel(v)])
            if yb is None or yg is None:
                print(f"SNAP {g}{side} nessun punto nella fascia: lasciato com'è"); continue
            dy = yb - yg
            m = sel(v)
            co = np.array([p.co[:] for p in o.data.vertices])
            co[m, 1] += dy / o.matrix_world.to_scale().y
            o.data.vertices.foreach_set("co", co.astype(np.float32).ravel()); o.data.update()
            v = wv(o)
            print(f"SNAP {g}{side} {dy * 100:+.1f} cm")
            if g == "feet":  # suola sulla pianta del piede (raider: stivali 8 cm sotto il pavimento)
                fb = body[(body[:, 2] < knee - 0.1) & sel(body)]
                dz = fb[:, 2].min() - v[m, 2].min()
                co = np.array([p.co[:] for p in o.data.vertices])
                co[m, 2] += dz / o.matrix_world.to_scale().z
                o.data.vertices.foreach_set("co", co.astype(np.float32).ravel()); o.data.update()
                v = wv(o)
                print(f"SNAP {g}{side} in altezza {dz * 100:+.1f} cm")


def extent(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    px = (np.array(im.pixels[:], np.float32).reshape(h, w, 4)[::-1, :, :3] * 255).astype(int)
    bg = px[5:20, 5:20].reshape(-1, 3).mean(0)
    ys, xs = np.where(np.abs(px - bg).sum(2) > 40)
    return xs.min(), xs.max(), ys.min(), ys.max()


def main(src, front, side, views, out):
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
    before = set(bpy.data.objects)
    glb = src.lower().endswith(".glb")
    if glb:  # GLB dalla web app di Tripo: tanti oggetti, davanti già verso -y
        bpy.ops.import_scene.gltf(filepath=src)
    else:
        bpy.ops.import_scene.fbx(filepath=src)
    meshes = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    for o in meshes:
        mw = o.matrix_world.copy(); o.parent = None; o.data.transform(mw); o.matrix_world.identity()
    for o in [o for o in bpy.data.objects if o not in before and o.type != "MESH"]:
        bpy.data.objects.remove(o)
    obj = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes: o.select_set(True)
        bpy.context.view_layer.objects.active = obj; bpy.ops.object.join()
    if not glb:
        obj.data.transform(Matrix.Rotation(-1.5707963, 4, "Z"))  # FBX di Tripo: davanti verso +x -> davanti verso -y
    me = obj.data
    vs = np.array([v.co[:] for v in me.vertices])
    lo, hi = vs.min(0), vs.max(0)
    s = target_w / (hi[0] - lo[0])
    c = (lo + hi) / 2
    placed = vs * s + (target - np.array([c[0] * s, c[1] * s, hi[2] * s]))
    me.vertices.foreach_set("co", placed.astype(np.float32).ravel()); me.update()
    print(f"PLACE scala={s:.4f} ingombro_m={np.round(placed.max(0) - placed.min(0), 3)} "
          f"z {placed[:, 2].min():.3f}-{placed[:, 2].max():.3f}")

    # isole -> 5 capi
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True); bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="LOOSE"); bpy.ops.object.mode_set(mode="OBJECT")
    isl = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]

    def head(n): return arm.matrix_world @ arm.data.bones[n].head_local
    knee = head("B-shin.L").z; hip = head("B-thigh.L").z; neck = head("B-neck").z; elbow = abs(head("B-forearm.L").x)
    info = []
    for o in isl:
        v = np.array([o.matrix_world @ p.co for p in o.data.vertices])
        info.append((o, v.min(0), v.max(0), v.mean(0), len(o.data.polygons)))
    top = max(info, key=lambda i: i[2][2])
    top = top[0] if top[3][2] > neck else None  # outfit senza copricapo (runekeeper base): il più alto è il torso
    tunic = max(info, key=lambda i: i[4] if i[0] is not top else 0)[0]
    hem = min(p.co.z for p in tunic.data.vertices)
    groups = {k: [] for k in ("head", "chest", "legs", "feet", "hands")}
    for o, mn, mx, mean, f in info:
        if o is top or (mn[2] > neck - 0.02 and abs(mean[0]) < 0.2): g = "head"  # rivetti dello spallaccio: torso
        elif o is tunic: g = "chest"
        elif abs(mean[0]) > elbow: g = "hands"
        elif mx[2] < knee + 0.02: g = "feet"
        # braghe = pezzi che scendono fin sotto il ginocchio; camicia sotto il corpetto, cintura e corda (raider) vanno
        # nel torso anche se stanno sotto l'orlo del pezzo più grande
        elif mean[2] < hem + 0.03 and mx[2] < hip + 0.25 and mn[2] < hem and mn[2] < knee + 0.1: g = "legs"
        else: g = "chest"
        groups[g].append(o)
    col = {"head": (0.75, 0.15, 0.15, 1), "chest": (0.25, 0.35, 0.7, 1), "legs": (0.35, 0.35, 0.35, 1),
           "feet": (0.5, 0.3, 0.15, 1), "hands": (0.9, 0.7, 0.2, 1)}
    for g, objs in groups.items():
        if not objs:
            print(f"GROUP {g:5s} vuoto"); continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1: bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = o.data.name = "tripo_" + g
        o.color = col[g]
        q = sum(len(p.vertices) == 4 for p in o.data.polygons); t = sum(len(p.vertices) == 3 for p in o.data.polygons)
        v = np.array([o.matrix_world @ p.co for p in o.data.vertices])
        print(f"GROUP {g:5s} isole={len(objs):3d} tris_gioco={2 * q + t:6d} z {v[:, 2].min():.3f}-{v[:, 2].max():.3f}")

    # avanti-dietro: con le sole viste davanti/dietro non si ricava; centro delle braghe sul centro delle cosce
    def ycen(o, z0, z1):
        v = np.array([o.matrix_world @ p.co for p in o.data.vertices]); v = v[(v[:, 2] > z0) & (v[:, 2] < z1)]
        return (v[:, 1].min() + v[:, 1].max()) / 2
    dy = ycen(bpy.data.objects[BODY], knee + 0.08, hip - 0.08) - ycen(bpy.data.objects["tripo_legs"], knee + 0.08, hip - 0.08)
    for g in groups:
        if groups[g]: bpy.data.objects["tripo_" + g].data.transform(Matrix.Translation((0, dy, 0)))
    print(f"SHIFT_Y {dy * 100:.1f} cm")
    snap_axis(groups)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "tripo_outfit_groups.blend"))

    # render di controllo: davanti, lato, dietro
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "OBJECT"; sc.display.shading.show_cavity = True
    sc.render.resolution_x, sc.render.resolution_y = 600, 1000
    bpy.data.objects[BODY].color = (0.8, 0.72, 0.65, 1)
    for o in bpy.data.objects:  # nel blend restano i corpi vecchi: solo il corpo e i capi
        if o.type == "MESH": o.hide_render = not (o.name == BODY or o.name.startswith("tripo_"))
    b = bpy.data.objects[BODY]
    if not b.visible_get():
        b.hide_set(False); b.hide_viewport = False
        if not b.visible_get(): sc.collection.objects.link(b)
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
    out_im.pixels.foreach_set(sheet.ravel()); out_im.filepath_raw = os.path.join(out, "tripo_outfit_groups.png")
    out_im.file_format = "PNG"; out_im.save()
    for p in shots: os.remove(p)


if "--" in sys.argv:
    main(*sys.argv[sys.argv.index("--") + 1:][:5])
