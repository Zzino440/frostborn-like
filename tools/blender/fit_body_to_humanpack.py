"""Adatta un corpo MPFB2 allo scheletro dei pacchetti "Human …" (manichino Models/HumanM_Model.fbx) e lo lega a quello scheletro.

Da lanciare dentro Blender (dal vivo o in background) con la scena che contiene:
- `Armature`: lo scheletro del manichino (ossa B-…), a riposo in T;
- un corpo MPFB2 appena creato (HumanService.create_human) con il rig "game_engine" e i pesi importati.

    exec(open("tools/blender/fit_body_to_humanpack.py").read()); fit("char_body_mpfb", "char_body_base_male")

Cosa fa: mette in posa il rig MPFB perché ogni giuntura (anche, ginocchia, caviglie, spalle, gomiti, polsi, nocche, collo, testa)
cada su quella del manichino — le animazioni dei pacchetti sono fatte per quelle proporzioni —, congela la posa nella mesh,
toglie la geometria di servizio di MPFB e passa i pesi alle ossa B-… con lo stesso nome anatomico. La forma del corpo
(muscoli, peso…) resta quella scelta in MPFB: si può cambiare lì e rilanciare.
"""
import bpy
from mathutils import Matrix, Vector

SIDES = (("_l", ".L"), ("_r", ".R"))
FINGERS = (("index", "indexFinger"), ("middle", "middleFinger"), ("ring", "ringFinger"), ("pinky", "pinky"), ("thumb", "thumb"))
HEAD_SCALE = 1.0          # testa: 1 = proporzione umana di MPFB
LIMB_GIRTH = 1.0          # spessore di braccia e gambe rispetto a MPFB


def bone_map():
    """Osso MPFB (rig game_engine) → osso del manichino che ne riceve i pesi."""
    m = {"pelvis": "B-hips", "spine_01": "B-spine", "spine_02": "B-spine", "spine_03": "B-chest", "neck_01": "B-neck", "head": "B-head"}
    for a, b in SIDES:
        m.update({"clavicle" + a: "B-shoulder" + b, "upperarm" + a: "B-upperArm" + b, "lowerarm" + a: "B-forearm" + b, "hand" + a: "B-hand" + b,
                  "thigh" + a: "B-thigh" + b, "calf" + a: "B-shin" + b, "foot" + a: "B-foot" + b, "ball" + a: "B-toe" + b})
        for f, g in FINGERS:
            for i in "123":
                m["%s_0%s%s" % (f, i, a)] = "B-%s0%s%s" % (g, i, b)
    return m


def proportions_from_body(target, rig, height, knee_out=0.0):
    """Porta le lunghezze dello scheletro del manichino a quelle del corpo MPFB (proporzioni umane), scalate fino a
    `height` m. Il manichino ha avambracci corti (-26%), stinchi corti (-14%), collo corto, mani e piedi grandi:
    docs/character.md → "Proporzioni umane, v07". Le direzioni delle ossa (posa a T, rollio) restano quelle del
    manichino, cambiano solo le distanze tra le giunture; anche `B-handProp` segue la mano. Si lancia una volta, prima
    di fit(), sullo scheletro originale. Restituisce (scala della mano, scala dell'altezza del bacino).
    `knee_out` (m): ginocchia e piedi spostati in fuori per lato, l'anca resta (v09: 0,015, gambe più distanti perché
    le braghe non si tocchino in corsa; i target MPFB come leg-valgus non bastano, fit() rimette le giunture qui).
    Le clip muovono le ossa con rotazioni; le posizioni (bacino, B-handProp) Godot le moltiplica per motion_scale
    (altezza del bacino): per questo BodyProfile.hand_scale = scala della mano / scala del bacino."""
    dg = bpy.context.evaluated_depsgraph_get()
    body = next(c for c in rig.children if c.type == "MESH")
    ev = body.evaluated_get(dg)
    mesh = ev.to_mesh()
    zs = [(body.matrix_world @ v.co).z for v in mesh.vertices]
    ev.to_mesh_clear()
    to_t = target.matrix_world.inverted() @ rig.matrix_world
    unit = (to_t.to_3x3() @ Vector((0, 0, 1))).length            # metri MPFB → unità dello scheletro
    k = height / (max(zs) - min(zs))
    J = lambda n: to_t @ rig.data.bones[n].head_local * k        # giuntura MPFB, già alla nuova altezza
    jl = lambda a, b: (J(b) - J(a)).length
    bones = target.data.edit_bones
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.mode_set(mode="EDIT")
    T = {e.name: (e.head.copy(), e.tail.copy()) for e in bones}
    tl = lambda a, b: (T[b][0] - T[a][0]).length
    hipz = lambda P: (P("thigh_l").z + P("thigh_r").z) / 2 if P is J else (T["B-thigh.L"][0].z + T["B-thigh.R"][0].z) / 2
    s_trunk = (J("neck_01").z - hipz(J)) / (T["B-neck"][0].z - hipz(None))
    f = {"B-spine": s_trunk, "B-chest": s_trunk, "B-neck": s_trunk, "B-shoulder.L": s_trunk, "B-shoulder.R": s_trunk,
         "B-head": jl("neck_01", "head") / tl("B-neck", "B-head")}
    s_hand = 1.0
    for a, b in SIDES:
        f["B-upperArm" + b] = jl("upperarm_l", "upperarm_r") / tl("B-upperArm.L", "B-upperArm.R")
        f["B-forearm" + b] = jl("upperarm" + a, "lowerarm" + a) / tl("B-upperArm" + b, "B-forearm" + b)
        f["B-hand" + b] = jl("lowerarm" + a, "hand" + a) / tl("B-forearm" + b, "B-hand" + b)
        s_hand = jl("hand" + a, "middle_01" + a) / tl("B-hand" + b, "B-middleFinger01" + b)
        f["B-handProp" + b] = s_hand
        for m, g in FINGERS:
            f["B-%s01%s" % (g, b)] = s_hand
            for i in (2, 3):
                f["B-%s0%d%s" % (g, i, b)] = jl("%s_0%d%s" % (m, i - 1, a), "%s_0%d%s" % (m, i, a)) / tl("B-%s0%d%s" % (g, i - 1, b), "B-%s0%d%s" % (g, i, b))
        f["B-thigh" + b] = jl("thigh_l", "thigh_r") / tl("B-thigh.L", "B-thigh.R")
        f["B-shin" + b] = jl("thigh" + a, "calf" + a) / tl("B-thigh" + b, "B-shin" + b)
        f["B-foot" + b] = jl("calf" + a, "foot" + a) / tl("B-shin" + b, "B-foot" + b)
        f["B-toe" + b] = jl("foot" + a, "ball" + a) / tl("B-foot" + b, "B-toe" + b)
    WIDTH = {"B-thigh.L", "B-thigh.R", "B-upperArm.L", "B-upperArm.R"}
    BALL = {"B-toe.L": "ball_l", "B-toe.R": "ball_r"}
    new = {}
    def place(e, head):
        child = next((c for c in e.children if c.name in f), None)
        ft = f[child.name] if child else f.get(e.name, 1.0)
        new[e.name] = (head, head + (T[e.name][1] - T[e.name][0]) * ft)
        for c in e.children:
            offset = T[c.name][0] - T[e.name][0]
            if c.name in WIDTH:                                   # anche e spalle: cambia solo la larghezza
                offset.x *= f[c.name]
            elif c.name in BALL:                                  # pianta del piede: quella MPFB (il manichino punta in giù)
                offset = J(BALL[c.name]) - J(BALL[c.name].replace("ball", "foot"))
            else:
                offset *= f.get(c.name, 1.0)
            place(c, head + offset)
    for root in [e for e in bones if e.parent is None]:
        place(root, T[root.name][0].copy())
    ankle = (J("foot_l").z + J("foot_r").z) / 2 - min(zs) * k * unit   # caviglie all'altezza di quelle MPFB (da terra)
    lift = Vector((0, 0, ankle - (new["B-foot.L"][0].z + new["B-foot.R"][0].z) / 2))
    for e in bones:
        e.use_connect = False
    for e in bones:
        up = lift if e.parent else Vector()                       # la radice resta a terra
        e.head, e.tail = new[e.name][0] + up, new[e.name][1] + up
    if knee_out:
        inv = target.matrix_world.inverted().to_3x3()
        for side, sign in ((".L", 1), (".R", -1)):
            d = inv @ Vector((sign * knee_out, 0, 0))
            shin = bones["B-shin" + side]
            for e in [shin] + list(shin.children_recursive):
                e.head, e.tail = e.head + d, e.tail + d
            bones["B-thigh" + side].tail += d
    hips = new["B-hips"][0].z + lift.z
    bpy.ops.object.mode_set(mode="OBJECT")
    for n in sorted(f):
        if n.endswith(".L"):
            continue
        print("PROP %-20s ×%.3f" % (n, f[n]))
    hips_ratio = hips / T["B-hips"][0].z
    print("PROP altezza %.3f m (k %.3f), bacino ×%.3f, mano ×%.3f → BodyProfile.hand_scale %.3f" % (height, k, hips_ratio, s_hand, s_hand / hips_ratio))
    return s_hand, hips_ratio


def fit(body_name, out_name, target_name="Armature"):
    body = bpy.data.objects[body_name]
    rig = body.parent
    target = bpy.data.objects[target_name]
    for obj in (body, rig):
        obj.location = (0, 0, 0)
    bpy.context.view_layer.update()
    to_rig = rig.matrix_world.inverted() @ target.matrix_world
    th = lambda n: to_rig @ target.data.bones[n].head_local      # giunture del manichino, nello spazio del rig MPFB
    tt = lambda n: to_rig @ target.data.bones[n].tail_local
    rest = {b.name: (b.head_local.copy(), b.tail_local.copy(), b.matrix_local.copy()) for b in rig.data.bones}
    h0 = lambda n: rest[n][0]

    # Busto: stiramento uniforme tra l'altezza delle anche e la base del collo
    hip0 = (h0("thigh_l") + h0("thigh_r")) / 2
    hip1 = (th("B-thigh.L") + th("B-thigh.R")) / 2
    s_torso = (th("B-neck").z - hip1.z) / (h0("neck_01").z - hip0.z)
    torso = lambda p: Vector((p.x, p.y + hip1.y - hip0.y, hip1.z + (p.z - hip0.z) * s_torso))

    plan = {}   # osso → (testa, direzione o None, scala (x, y, z) negli assi dell'osso; y None = dalla lunghezza)
    for n in ("pelvis", "spine_01", "spine_02", "spine_03"):
        plan[n] = (torso(h0(n)), None, (1, s_torso, 1))
    plan["neck_01"] = (th("B-neck"), th("B-head") - th("B-neck"), (1, None, 1))
    plan["head"] = (th("B-head"), None, (HEAD_SCALE,) * 3)
    for a, b in SIDES:
        plan["clavicle" + a] = (torso(h0("clavicle" + a)), th("B-upperArm" + b) - torso(h0("clavicle" + a)), (1, None, 1))
        for mp, src, nxt in (("upperarm", "B-upperArm", "B-forearm"), ("lowerarm", "B-forearm", "B-hand"), ("thigh", "B-thigh", "B-shin"), ("calf", "B-shin", "B-foot")):
            plan[mp + a] = (th(src + b), th(nxt + b) - th(src + b), (LIMB_GIRTH, None, LIMB_GIRTH))
        # Mano: grande come quella del manichino (le prese degli oggetti nelle clip sono fatte per quella)
        s_hand = (th("B-middleFinger01" + b) - th("B-hand" + b)).length / (h0("middle_01" + a) - h0("hand" + a)).length
        plan["hand" + a] = (th("B-hand" + b), th("B-middleFinger01" + b) - th("B-hand" + b), (s_hand,) * 3)
        for f, g in FINGERS:
            for i in (1, 2, 3):
                src = "B-%s0%d%s" % (g, i, b)
                plan["%s_0%d%s" % (f, i, a)] = (th(src), tt(src) - th(src), (s_hand, None, s_hand))
        s_foot = (th("B-toe" + b) - th("B-foot" + b)).length / (h0("ball" + a) - h0("foot" + a)).length
        plan["foot" + a] = (th("B-foot" + b), th("B-toe" + b) - th("B-foot" + b), (s_foot,) * 3)
        plan["ball" + a] = (th("B-toe" + b), tt("B-toe" + b) - th("B-toe" + b), (s_foot,) * 3)

    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    rots = {}
    for bone in rig.data.bones:                       # dai genitori ai figli
        if bone.name not in plan:
            continue
        head, direction, scale = plan[bone.name]
        r_head, r_tail, r_mat = rest[bone.name]
        r_dir = r_tail - r_head
        if bone.name.startswith("hand"):                      # l'osso `hand` di MPFB è corto e storto: si orienta polso → nocca del medio
            r_dir = rest["middle_01" + bone.name[-2:]][0] - r_head
        # Parte dalla rotazione del genitore (il palmo segue l'avambraccio, le dita la mano) e corregge solo la direzione
        rot = rots.get(bone.parent.name, Matrix.Identity(3)) if bone.parent and direction else Matrix.Identity(3)
        if direction:
            rot = (rot @ r_dir).rotation_difference(direction).to_matrix() @ rot
        rots[bone.name] = rot
        sy = scale[1] if scale[1] is not None else direction.length / r_dir.length
        m = (rot @ r_mat.to_3x3() @ Matrix.Diagonal((scale[0], sy, scale[2]))).to_4x4()
        m.translation = head
        rig.pose.bones[bone.name].matrix = m
        bpy.context.view_layer.update()
    bpy.ops.object.mode_set(mode="OBJECT")

    # Congela forma (shape key di MPFB) e posa nella mesh
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    if body.data.shape_keys:
        bpy.ops.object.shape_key_add(from_mix=True)
        mix = body.data.shape_keys.key_blocks[-1]
        coords = [v.co.copy() for v in mix.data]
        bpy.ops.object.shape_key_remove(all=True)
        for v, co in zip(body.data.vertices, coords):
            v.co = co
    for mod in list(body.modifiers):
        if mod.type == "MASK":
            body.modifiers.remove(mod)
    bpy.ops.object.modifier_apply(modifier=next(m.name for m in body.modifiers if m.type == "ARMATURE"))
    world = body.matrix_world.copy()
    body.parent = None
    body.matrix_world = world
    bpy.data.objects.remove(rig, do_unlink=True)

    # Via la geometria di servizio di MPFB: resta solo il gruppo "body"
    group = body.vertex_groups["body"].index
    keep = {v.index for v in body.data.vertices if any(g.group == group for g in v.groups)}
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep], context="VERTS")
    bm.to_mesh(body.data)
    bm.free()

    # Pesi: dalle ossa MPFB a quelle del manichino
    mapping = bone_map()
    for old, new in mapping.items():
        src = body.vertex_groups.get(old)
        if src is None:
            continue
        dst = body.vertex_groups.get(new) or body.vertex_groups.new(name=new)
        for v in body.data.vertices:
            for g in v.groups:
                if g.group == src.index and g.weight > 0:
                    dst.add([v.index], g.weight, "ADD")
        body.vertex_groups.remove(src)
    for g in list(body.vertex_groups):
        if not g.name.startswith("B-"):
            body.vertex_groups.remove(g)
    body.name = out_name
    body.data.name = out_name
    body.parent = target
    body.matrix_parent_inverse = target.matrix_world.inverted()
    body.modifiers.new("Armature", "ARMATURE").object = target
    print("FIT %s: %d vertici, %d triangoli, alto %.3f m, busto ×%.3f" % (out_name, len(body.data.vertices), sum(len(p.vertices) - 2 for p in body.data.polygons), body.dimensions.z, s_torso))
    return body

