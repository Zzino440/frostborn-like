"""Dà peso e carattere alle clip di fermo, camminata e corsa dei pacchetti "Human …" sullo scheletro del PG (ossa B-…).

Prima versione (2026-12-09): braccia, falcata e busto quasi solo ridotti; il risultato era legnoso. Dal 2026-12-22 la falcata è
quella intera, le braccia oscillano quasi del tutto (coi gomiti chiusi: larghi «volavano») e si aggiunge il peso: bacino che
scende all'appoggio, sale nel volo e si sposta sulla gamba che regge, petto che gira contro il bacino, testa ferma in avanti.
La clip originale non si tocca: si lavora su una copia `<nome>_naturale`.

Senza aprire Blender (rifà le azioni, le salva nel .blend e le esporta dove le leggono bake_locomotion.gd e bake_idle.gd):

    blender.exe --background art/blender/characters/char_body_base_male_loco_v10.blend \
        --python tools/blender/naturalize_locomotion.py -- run walk idle

Tutte le misure sono nello spazio del mondo: il PG guarda -Y, +X è la sua sinistra. Valori di RUN e WALK:
- arms: quanto resta dell'oscillazione (1 = originale) di spalle, braccia e mani attorno alla loro posa media;
- elbows_in_deg: gradi di cui il braccio ruota verso il fianco; arms_forward_deg: tutto il braccio più avanti (spalle rilassate);
  hands_out_deg: avambraccio in fuori dal gomito, come in un braccio che pende: la mano passa davanti alla coscia senza entrarci
  ((sinistra, destra) se diversi);
- SHOULDERS: clavicole avanti e giù rispetto ai pacchetti, uguali in tutte le clip di base e mai nei colpi. Quasi nulle: 10° avanti
  e 3° giù (fino al 2026-12-22) facevano le spalle a bottiglia; il braccio tiene il suo orientamento;
- lean_deg: busto più in avanti (+) o più dritto (-) dell'originale; hips_yaw, chest_yaw: quanto girano bacino e petto (1 = originale);
- head_keep: quanto resta dei movimenti della testa attorno al suo verso medio; head_pitch_deg: sguardo più basso (+);
- hips_drop, hips_bob: bacino più basso (m) e quanto resta del suo rimbalzo; sway: spostamento (m) sulla gamba che regge;
  hips_roll_deg: il fianco della gamba in aria cede; chest_roll_deg: le spalle compensano;
- flight, land: (m) corpo intero più in alto a metà volo e bacino più in basso subito dopo l'appoggio;
- stride: lunghezza della falcata. Con PLAYBACK di tools/godot/bake_locomotion.gd decide a che velocità la clip non scivola:
  la corsa deve dare la velocità del PG (player.gd `speed`, 3,2 m/s), la camminata 2,22 (la usano anche nemici e gente).
Le gambe si ricalcolano con l'IK sugli appoggi dei piedi, quindi il passo non scivola.
"""
import math
import sys
import tempfile
import zipfile

import bpy
from bpy_extras import anim_utils
from mathutils import Matrix, Quaternion

SHOULDERS = dict(forward_deg=3, down_deg=0)
RUN = dict(arms={"B-shoulder": 0.9, "B-upperArm": 0.78, "B-forearm": 0.9, "B-hand": 0.8},
           elbows_in_deg=12, hands_out_deg=0, arms_forward_deg=9, lean_deg=-3, hips_yaw=1.0, chest_yaw=1.5, head_keep=0.4, head_pitch_deg=0,
           hips_drop=0.012, hips_bob=1.0, sway=0.012, hips_roll_deg=4, chest_roll_deg=2, flight=0.035, land=0.02, stride=1.0)
WALK = dict(arms={"B-shoulder": 1.0, "B-upperArm": 1.0, "B-forearm": 1.0, "B-hand": 0.9},
            elbows_in_deg=6, hands_out_deg=(11, 12.5), arms_forward_deg=6, lean_deg=1.5, hips_yaw=1.7, chest_yaw=1.6, head_keep=0.5, head_pitch_deg=-1,
            hips_drop=0.0, hips_bob=2.3, sway=0.025, hips_roll_deg=4.5, chest_roll_deg=3, flight=0.0, land=0.0, stride=1.06)
## Fermo in contrapposto: il peso su una gamba quasi dritta, l'altra morbida; il bacino scende dalla parte libera, le spalle rispondono
## al contrario e le braccia pendono. `weight` in stand_relaxed dice dove sta il peso (+1 destra, -1 sinistra).
IDLE = dict(feet_shift=(0.01, -0.02), feet_x=0.8, feet_y=0.85, toe_out_deg=(8, 0), hips_shift=0.045, hips_y=0.016, hips_roll_deg=4.5, chest_roll_deg=1.5,
            reach=0.997, breath=0.5, drift=1.0, hips_pitch_deg=-2, chest_pitch_deg=-3, neck_pitch_deg=-2, head_pitch_deg=-5,
            elbows_in_deg=(10, 10), arms_forward_deg=(10, 22), hands_down_deg=(17, 12), hands_out_deg=(10, 12), palms_back_deg=(26, 9))
LOOP = 2   ## giri della clip del pacchetto in un giro del fermo: due respiri diversi, fra cui il peso e la testa vagano appena

PACK = "HUMAN PACK/Human Crafting Animations.zip"
IDLES = "Animations/Male/Idles/HumanM@%s.fbx"
OUT = "playground/sandbox/anim_candidates/"
LEGS = ("B-thigh.L", "B-shin.L", "B-foot.L", "B-thigh.R", "B-shin.R", "B-foot.R")
FEET = ("B-foot.L", "B-foot.R")


def rot(deg, axis):
    return Matrix.Rotation(math.radians(deg), 3, axis)


class Rig:
    """Lo scheletro della scena con le sue pose nel mondo, fotogramma per fotogramma."""

    def __init__(self, action_name, armature="Armature", loops=1):
        self.arm = bpy.data.objects[armature]
        self.world = self.arm.matrix_world.copy()
        self.inv = self.world.inverted()
        old = bpy.data.actions.get(action_name + "_naturale")
        if old:
            bpy.data.actions.remove(old)
        self.act = bpy.data.actions[action_name].copy()
        self.act.name = action_name + "_naturale"
        self.act.use_fake_user = True
        self.arm.animation_data.action = self.act
        self.arm.animation_data.action_slot = self.act.slots[0]
        self.f0, self.f1 = (int(f) for f in self.act.frame_range)
        if loops > 1:
            cycle = self.f1 - self.f0
            for fc in self.curves():
                keys = [tuple(k.co) for k in fc.keyframe_points]
                for n in range(1, loops):
                    for x, y in keys[1:]:
                        fc.keyframe_points.insert(x + cycle * n, y, options={"FAST"})
                fc.update()
            self.f1 += cycle * (loops - 1)
        self.frames = range(self.f0, self.f1 + 1)

    def curves(self):
        return anim_utils.action_get_channelbag_for_slot(self.act, self.act.slots[0]).fcurves

    def get(self, bone):
        return self.world @ self.arm.pose.bones[bone].matrix

    def record(self, bones):
        out = {}
        for f in self.frames:
            bpy.context.scene.frame_set(f)
            out[f] = {n: self.get(n).copy() for n in bones}
        return out

    def turn(self, bone, basis, f, at=None):
        """Mette l'osso con questo orientamento nel mondo, dove l'ha portato il genitore (o nel punto `at`)."""
        m = basis.to_4x4()
        m.translation = at if at is not None else self.get(bone).translation
        pb = self.arm.pose.bones[bone]
        pb.matrix = self.inv @ m
        pb.keyframe_insert("rotation_quaternion", frame=f)
        if at is not None:
            pb.keyframe_insert("location", frame=f)
        bpy.context.view_layer.update()

    def shoulder(self, sign):
        return rot(-sign * SHOULDERS["forward_deg"], "Z") @ rot(sign * SHOULDERS["down_deg"], "Y")

    def arms(self, f, elbows_in_deg, hands_out_deg, forward_deg):
        pair = lambda v: v if isinstance(v, tuple) else (v, v)
        for side, sign, elbow, hand in zip((".L", ".R"), (1, -1), pair(elbows_in_deg), pair(hands_out_deg)):
            upper = self.get("B-upperArm" + side).to_3x3()
            self.turn("B-shoulder" + side, self.shoulder(sign) @ self.get("B-shoulder" + side).to_3x3(), f)
            self.turn("B-upperArm" + side, rot(-forward_deg, "X") @ rot(sign * elbow, "Y") @ upper, f)
            self.turn("B-forearm" + side, rot(-sign * hand, "Y") @ self.get("B-forearm" + side).to_3x3(), f)

    def plant(self, feet):
        """Gambe con l'IK sui piedi voluti ({fotogramma: {osso: matrice}}), poi cotte. Restituisce lo scarto massimo."""
        scene, pose = bpy.context.scene, self.arm.pose.bones
        targets = {}
        for n in FEET:
            empty = bpy.data.objects.new("IK_" + n, None)
            scene.collection.objects.link(empty)
            for f in self.frames:
                empty.matrix_world = feet[f][n]
                for path in ("location", "rotation_euler", "scale"):
                    empty.keyframe_insert(path, frame=f)
            targets[n] = empty
        for side in (".L", ".R"):
            ik = pose["B-shin" + side].constraints.new("IK")
            ik.target, ik.chain_count, ik.use_stretch = targets["B-foot" + side], 2, False
            pose["B-foot" + side].constraints.new("COPY_ROTATION").target = targets["B-foot" + side]
        slip = 0.0
        for f in self.frames:
            scene.frame_set(f)
            slip = max([slip] + [(self.get(n).translation - feet[f][n].translation).length for n in FEET])
        bpy.ops.object.select_all(action="DESELECT")
        self.arm.hide_set(False)
        self.arm.select_set(True)
        bpy.context.view_layer.objects.active = self.arm
        bpy.ops.object.mode_set(mode="POSE")
        bpy.ops.pose.select_all(action="DESELECT")
        for n in LEGS:
            pose[n].select = True
        bpy.ops.nla.bake(frame_start=self.f0, frame_end=self.f1, only_selected=True, visual_keying=True, clear_constraints=True, use_current_action=True, bake_types={"POSE"})
        bpy.ops.object.mode_set(mode="OBJECT")
        for empty in targets.values():
            bpy.data.objects.remove(empty, do_unlink=True)
        print("NATURALE %s: fotogrammi %d-%d, scarto massimo dei piedi %.4f m" % (self.act.name, self.f0, self.f1, slip))


def yaw_of(m):
    side = m.to_3x3().col[0]
    return math.degrees(math.atan2(side.y, side.x))


def mean_basis(matrices):
    total = Quaternion((0, 0, 0, 0))
    first = matrices[0].to_quaternion()
    for m in matrices:
        q = m.to_quaternion()
        total += q if q.dot(first) >= 0 else -q
    return total.normalized()


def naturalize(action_name, arms, elbows_in_deg, hands_out_deg, arms_forward_deg, lean_deg, hips_yaw, chest_yaw, head_keep, head_pitch_deg,
               hips_drop, hips_bob, sway, hips_roll_deg, chest_roll_deg, flight, land, stride):
    rig = Rig(action_name)

    # 1) Oscillazione delle braccia attorno alla posa media
    for fc in rig.curves():
        if not fc.data_path.endswith("rotation_quaternion"):
            continue
        bone = fc.data_path.split('"')[1]
        keep = next((v for p, v in arms.items() if bone.startswith(p + ".")), None)
        if keep is None:
            continue
        mean = sum(k.co[1] for k in fc.keyframe_points) / len(fc.keyframe_points)
        for k in fc.keyframe_points:
            delta = (mean - k.co[1]) * (1.0 - keep)
            k.co[1] += delta
            k.handle_left[1] += delta
            k.handle_right[1] += delta
        fc.update()

    # 2) Tempi del passo: a metà appoggio il piede è a terra sotto il bacino
    rec = rig.record(FEET + ("B-hips", "B-spine", "B-chest", "B-head"))
    cycle = rig.f1 - rig.f0
    under = {n: min(rig.frames, key=lambda f: abs(rec[f][n].translation.y - rec[f]["B-hips"].translation.y) + 5 * rec[f][n].translation.z) for n in FEET}
    left_at = (under["B-foot.L"] + under["B-foot.R"] - cycle / 2 * (1 if under["B-foot.R"] > under["B-foot.L"] else -1)) / 2
    mean_z = sum(rec[f]["B-hips"].translation.z for f in rig.frames) / len(rig.frames)
    yaw0 = {n: sum(yaw_of(rec[f][n]) for f in rig.frames[:-1]) / cycle for n in ("B-hips", "B-chest")}
    head = mean_basis([rec[f]["B-head"] for f in rig.frames[:-1]])
    scale = rec[rig.f0]["B-head"].to_scale().x

    for f in rig.frames:
        bpy.context.scene.frame_set(f)
        side = math.cos(2 * math.pi * (f - left_at) / cycle)            # +1 a metà appoggio sinistro, -1 sul destro
        step = 2 * math.pi * (f - left_at) / (cycle / 2)                 # un giro per passo, 0 a metà appoggio
        up = max(-math.cos(step), 0.0) ** 1.5 * flight                   # a metà volo
        down = max(math.cos(step + 0.6), 0.0) ** 1.5 * land              # poco prima di metà appoggio: il peso arriva
        m = rec[f]["B-hips"]
        turn_h = (hips_yaw - 1.0) * (yaw_of(m) - yaw0["B-hips"])
        turn_c = (chest_yaw - 1.0) * (yaw_of(rec[f]["B-chest"]) - yaw0["B-chest"])
        at = m.translation.copy()
        at.x += sway * side
        at.z = mean_z - hips_drop + (at.z - mean_z) * hips_bob + up - down
        rig.turn("B-hips", rot(turn_h, "Z") @ rot(hips_roll_deg * side, "Y") @ rot(lean_deg * 0.2, "X") @ m.to_3x3(), f, at)
        rig.turn("B-spine", rot((turn_h + turn_c) / 2, "Z") @ rot((hips_roll_deg - chest_roll_deg) / 2 * side, "Y") @ rot(lean_deg * 0.6, "X") @ rec[f]["B-spine"].to_3x3(), f)
        rig.turn("B-chest", rot(turn_c, "Z") @ rot(-chest_roll_deg * side, "Y") @ rot(lean_deg, "X") @ rec[f]["B-chest"].to_3x3(), f)
        rig.turn("B-head", rot(head_pitch_deg, "X") @ (head.slerp(rec[f]["B-head"].to_quaternion(), head_keep)).to_matrix() * scale, f)
        rig.arms(f, elbows_in_deg, hands_out_deg, arms_forward_deg)
        for n in FEET:
            foot = rec[f][n]
            foot.translation.y = m.translation.y + (foot.translation.y - m.translation.y) * stride
            foot.translation.z += up
    rig.plant(rec)
    return rig.act


def ease(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def stand_relaxed(action_name, weight, loops, feet_shift, feet_x, feet_y, toe_out_deg, hips_shift, hips_y, hips_roll_deg, chest_roll_deg, reach, breath, drift,
                  hips_pitch_deg, chest_pitch_deg, neck_pitch_deg, head_pitch_deg, elbows_in_deg, arms_forward_deg, hands_down_deg, hands_out_deg,
                  palms_back_deg):
    """Fermo di un uomo a riposo, uguale per la clip di base e le sue variazioni. weight(fotogramma) = dove sta il peso.
    feet_x, feet_y: quanto resta della distanza fra i piedi; feet_shift: tutto il corpo spostato (m), perché i colpi partano dal loro posto; toe_out_deg: punte più in fuori (sinistra, destra);
    breath: quanto resta dell'ondeggiare delle clip di guardia (i giri interi: loops > 0); drift: peso e testa che vagano (1 = 5 mm, 2 gradi);
    arms_forward_deg: braccio più avanti, a piombo dalla spalla; hands_down_deg: gomito più disteso; palms_back_deg: palmo che dalla coscia gira indietro."""
    rig = Rig(action_name, loops=max(loops, 1))
    trunk = ("B-hips", "B-spine", "B-chest", "B-neck", "B-head")
    arms = tuple(b + s for b in ("B-shoulder", "B-upperArm", "B-forearm", "B-hand") for s in (".L", ".R"))
    rec = rig.record(LEGS + trunk + arms)
    first = rec[rig.f0]
    leg = sum((first[a + ".L"].translation - first[b + ".L"].translation).length for a, b in (("B-thigh", "B-shin"), ("B-shin", "B-foot")))
    cycle = rig.f1 - rig.f0
    calm = {n: mean_basis([rec[f][n] for f in rig.frames[:-1]]) for n in trunk + arms}
    scale = {n: first[n].to_scale().x for n in trunk + arms}
    mean_y = sum(rec[f]["B-hips"].translation.y for f in rig.frames[:-1]) / cycle

    def soft(n, f):
        """L'orientamento della clip, col suo ondeggiare smorzato attorno alla posa media (solo nelle clip in loop)."""
        q = rec[f][n].to_quaternion()
        return ((calm[n].slerp(q, breath)) if loops else q).to_matrix() * scale[n]

    for f in rig.frames:
        bpy.context.scene.frame_set(f)
        w = weight(f)
        turn = 2 * math.pi * (f - rig.f0) / cycle
        sway, look = (drift * math.sin(turn + 0.7), drift * math.sin(2 * turn + 2.1) * 0.4 + drift * math.sin(turn + 2.6)) if loops else (0.0, 0.0)
        m = rec[f]["B-hips"]
        for n in FEET:
            foot = rec[f][n]
            out = toe_out_deg[0] if n.endswith("L") else -toe_out_deg[1]
            at = foot.translation.copy()
            foot = rot(out, "Z").to_4x4() @ foot
            at.x = at.x * feet_x + feet_shift[0]
            at.y = at.y * feet_y + feet_shift[1]
            foot.translation = at
            rec[f][n] = foot
        at = m.translation.copy()
        at.x = at.x * 0.5 + feet_shift[0] - hips_shift * w + 0.005 * sway
        at.y = hips_y + (at.y - mean_y) * (breath if loops else 1.0) * 0.5
        bend = rot(hips_roll_deg * w + 0.4 * sway, "Y") @ rot(hips_pitch_deg, "X")
        # l'altezza la decide la gamba più tesa: quella che regge
        tops = []
        for s in (".L", ".R"):
            joint = bend @ (rec[f]["B-thigh" + s].translation - m.translation)
            foot = rec[f]["B-foot" + s].translation
            flat = ((at + joint).xy - foot.xy).length
            tops.append(foot.z + math.sqrt(max((leg * reach) ** 2 - flat ** 2, 0.0)) - joint.z)
        k = 200.0   # minimo morbido: niente scatti quando il peso cambia gamba
        at.z = -math.log(sum(math.exp(-k * (t - tops[0])) for t in tops)) / k + tops[0]
        rig.turn("B-hips", bend @ soft("B-hips", f), f, at)
        counter = -chest_roll_deg * w - 0.4 * sway
        for bone, part, roll in (("B-spine", 0.5, (hips_roll_deg * w + counter) / 2), ("B-chest", 1.0, counter)):
            rig.turn(bone, rot(roll, "Y") @ rot(chest_pitch_deg * part, "X") @ soft(bone, f), f)
        rig.turn("B-neck", rot(1.0 * look, "Z") @ rot(neck_pitch_deg, "X") @ soft("B-neck", f), f)
        rig.turn("B-head", rot(2.0 * look, "Z") @ rot(-0.8 * w + 0.5 * sway, "Y") @ rot(head_pitch_deg + 0.6 * look, "X") @ soft("B-head", f), f)
        for i, (side, sign) in enumerate(((".L", 1), (".R", -1))):
            rig.turn("B-shoulder" + side, rot(counter, "Y") @ rig.shoulder(sign) @ soft("B-shoulder" + side, f), f)
            upper = rot(-arms_forward_deg[i], "X") @ rot(sign * elbows_in_deg[i], "Y")
            rig.turn("B-upperArm" + side, upper @ soft("B-upperArm" + side, f), f)
            fore = rot(-sign * hands_out_deg[i], "Y") @ rot(hands_down_deg[i], "X") @ upper @ soft("B-forearm" + side, f)
            axis = fore.col[1].normalized()
            fore = Matrix.Rotation(math.radians(sign * palms_back_deg[i]), 3, axis) @ fore
            rig.turn("B-forearm" + side, fore, f)
    rig.plant(rec)
    return rig.act


def load_action(fbx_path, name, armature="Armature"):
    """Carica l'animazione di un .fbx del pacchetto come azione `name` sullo scheletro della scena."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=fbx_path)
    new = [o for o in bpy.data.objects if o not in before]
    act = next(o for o in new if o.type == "ARMATURE").animation_data.action
    act.name = name
    act.use_fake_user = True
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    return act


def from_pack(name, path=IDLES):
    """L'azione originale: quella già nel .blend, altrimenti dallo zip del pacchetto."""
    if name not in bpy.data.actions:
        with tempfile.TemporaryDirectory() as folder, zipfile.ZipFile(PACK) as pack:
            load_action(pack.extract(path % name, folder), name)
    return name


def export_action(action, out, mesh="char_body_base_male_game", armature="Armature"):
    """Esporta scheletro + azione in un .glb (con una mesh, perché il glTF abbia lo skin e Godot crei lo Skeleton3D)."""
    arm = bpy.data.objects[armature]
    arm.animation_data.action = action
    arm.animation_data.action_slot = action.slots[0]
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = int(action.frame_range[0]), int(action.frame_range[1])
    bpy.ops.object.select_all(action="DESELECT")
    for o in (arm, bpy.data.objects[mesh]):
        o.hide_set(False)
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=True, export_skins=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_force_sampling=True, export_materials="NONE")
    print("ESPORTATA %s -> %s" % (action.name, out))


if "--" in sys.argv:
    bpy.context.scene.render.fps = 30
    for which in sys.argv[sys.argv.index("--") + 1:]:
        if which == "run":
            export_action(naturalize("Run01", **RUN), OUT + "locomotion/humanpack_run01.glb")
        elif which == "walk":
            export_action(naturalize("Walk01", **WALK), OUT + "locomotion/humanpack_walk01.glb")
        elif which == "idle":
            # l'originale, ginocchia piegate: fermo di draugr e signori dei tumuli (bake_locomotion.gd, idle01_guard)
            export_action(bpy.data.actions["Idle01"], OUT + "locomotion/humanpack_idle01_guard.glb")
            right, left = lambda f: 1.0, lambda f: -1.0
            for name, out, weight, loops in (
                    ("Idle01", "locomotion/humanpack_idle01", right, LOOP), ("Idle01_Break01", "idle/humanpack_idle01_break01", right, 0),
                    # il peso passa sulla sinistra prima che il piede destro si stacchi, e torna quando è di nuovo a terra
                    ("Idle01-Idle02", "idle/humanpack_idle01_to_idle02", lambda f: 1.0 - 2.0 * ease(1, 9, f), 0),
                    ("Idle02", "idle/humanpack_idle02", left, 1),
                    ("Idle02-Idle01", "idle/humanpack_idle02_to_idle01", lambda f: 2.0 * ease(12, 24, f) - 1.0, 0)):
                export_action(stand_relaxed(from_pack(name), weight, loops, **IDLE), OUT + out + ".glb")
    bpy.ops.wm.save_mainfile()
