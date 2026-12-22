"""Dalla forma MPFB al corpo da gioco, in Blender dal vivo, nel file art/blender/characters/char_body_base_male_v01.blend
(scena con `Armature` = scheletro dei pacchetti Human e `char_body_base_male_game` = corpo da gioco precedente, da cui
si riprendono i materiali).

    exec(open(r"tools/blender/body_to_game.py").read())
    build("v03", "v04", {"l-upperarm-muscle-incr": 0.3, ...})

1. Prende `char_body_mpfb` e il suo rig dal file `…_<da>_mpfb_grezzo.blend`, cambia i target indicati (solo volume:
   le giunture restano quelle del manichino) e salva `…_<a>_mpfb_grezzo.blend`.
2. `fit()` di fit_body_to_humanpack.py → `char_body_base_male_<a>` legato allo scheletro.
3. Copia da gioco: Decimate a GAME_TRIS triangoli prima dell'Armature, materiali `char_skin` / `char_underwear`
   (le mutande dalla faccia più vicina del corpo da gioco precedente), export glTF senza animazioni in
   assets/characters/human/body/char_body_base_male_model_<a>.glb.
Il .glb.import e il profilo si sistemano a parte (docs/character.md → "Dal corpo adattato a quello da gioco").
"""
import os

import bpy
from mathutils.bvhtree import BVHTree

PROJECT = os.environ.get("FROSTBORN_ROOT", r"Z:\Zzino\Projects\My Projects\frostborn-like")   # un worktree si indica qui
GAME_TRIS = 9800


def joint_detail_group(obj, armature):
    """Gruppo `dettaglio`: 1 entro 6 cm da gomiti, spalle e anche, a 0 entro altri 6 cm. Col Decimate invertito quelle
    zone restano piene (v09: le pieghe in posa non si spezzano), il resto paga i triangoli."""
    pts = [armature.matrix_world @ armature.data.bones[b + s].head_local
           for b in ("B-forearm", "B-upperArm", "B-thigh") for s in (".L", ".R")]
    group = obj.vertex_groups.new(name="dettaglio")
    for v in obj.data.vertices:
        d = min((obj.matrix_world @ v.co - q).length for q in pts)
        group.add([v.index], 1.0 if d < 0.06 else max(0.0, 1 - (d - 0.06) / 0.06), "REPLACE")
    return group


def build(src_version, out_version, targets, reference="char_body_base_male_game", height=None, knee_out=0.0,
          joint_detail=False, macros=None, sculpt=None):
    """`macros`: valori MPFB del corpo intero, es. {"muscle": 1.0}. `sculpt(corpo)`: ritocco della forma adattata allo
    scheletro, prima della copia da gioco (v10: i muscoli di body_muscles.py)."""
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    folder = os.path.join(PROJECT, "art", "blender", "characters")
    with bpy.data.libraries.load(os.path.join(folder, "char_body_base_male_%s_mpfb_grezzo.blend" % src_version), link=False) as (_, dst):
        dst.objects = ["char_body_mpfb", "char_body_mpfb.rig"]
    collection = bpy.data.collections.new("forma_" + out_version)
    bpy.context.scene.collection.children.link(collection)
    for obj in dst.objects:
        collection.objects.link(obj)
    body = next(o for o in dst.objects if o.type == "MESH")
    rig = body.parent
    rig.location = (0, 0, 0)
    from bl_ext.user_default.mpfb.services.locationservice import LocationService
    target_files = {f.split(".")[0]: os.path.join(d, f) for d, _, files in os.walk(LocationService.get_mpfb_data("targets"))
                    for f in files if ".target" in f}
    if macros:
        from bl_ext.user_default.mpfb.entities.objectproperties import HumanObjectProperties
        for name, value in macros.items():
            HumanObjectProperties.set_value(name, value, entity_reference=body)
        TargetService.reapply_macro_details(body)
    for name, weight in targets.items():
        if TargetService.has_target(body, name):
            TargetService.set_target_value(body, name, weight)
        else:
            TargetService.load_target(body, target_files[name], weight=weight, name=name)
    # le giunture del rig MPFB seguono la forma (collo, testa…): senza, proportions_from_body misura il rig vecchio
    # (v09: B-head 3,6 cm più in basso del corpo approvato, collo schiacciato)
    from bl_ext.user_default.mpfb.services.rigservice import RigService
    rig.data.pose_position = "POSE"
    bpy.context.view_layer.update()
    RigService.refit_existing_armature(rig, body)
    bpy.data.libraries.write(os.path.join(folder, "char_body_base_male_%s_mpfb_grezzo.blend" % out_version),
                             {body, rig, bpy.data.objects["Armature"]}, fake_user=True)

    exec(open(os.path.join(PROJECT, "tools", "blender", "fit_body_to_humanpack.py")).read(), globals())
    if height:  # proporzioni umane: lo scheletro prende le lunghezze del corpo MPFB, vedi proportions_from_body()
        proportions_from_body(bpy.data.objects["Armature"], rig, height, knee_out)
    fitted = fit(body.name, "char_body_base_male_" + out_version)
    if sculpt:
        sculpt(fitted)

    game = fitted.copy()
    game.data = fitted.data.copy()
    game.name = game.data.name = "char_body_base_male_%s_game" % out_version
    collection.objects.link(game)
    decimate = game.modifiers.new("Decimate", "DECIMATE")
    decimate.ratio = GAME_TRIS / sum(len(p.vertices) - 2 for p in game.data.polygons)
    if joint_detail:
        decimate.vertex_group = joint_detail_group(game, bpy.data.objects["Armature"]).name
        decimate.invert_vertex_group = True
        decimate.vertex_group_factor = 5.0
    bpy.context.view_layer.objects.active = game
    bpy.ops.object.select_all(action="DESELECT")
    game.select_set(True)
    while game.modifiers[0].name != "Decimate":
        bpy.ops.object.modifier_move_up(modifier="Decimate")
    bpy.ops.object.modifier_apply(modifier="Decimate")
    if "dettaglio" in game.vertex_groups:
        game.vertex_groups.remove(game.vertex_groups["dettaglio"])
    game.data.materials.clear()
    for material in ("char_skin", "char_underwear"):
        game.data.materials.append(bpy.data.materials[material])
    ref = bpy.data.objects[reference]
    tree = BVHTree.FromPolygons([v.co for v in ref.data.vertices], [p.vertices[:] for p in ref.data.polygons])
    for poly in game.data.polygons:
        poly.material_index = ref.data.polygons[tree.find_nearest(poly.center)[2]].material_index
        poly.use_smooth = True
    fitted.hide_set(True)

    out = os.path.join(PROJECT, "assets", "characters", "human", "body", "char_body_base_male_model_%s.glb" % out_version)
    split_body = {"__name__": "split_body"}
    exec(open(os.path.join(PROJECT, "tools", "blender", "split_body.py")).read(), split_body)
    split_body["export_split"](game, out)  # corpo in parti body_<regione>, per i vestiti
    print("BODY %s: %d triangoli → %s" % (out_version, sum(len(p.vertices) - 2 for p in game.data.polygons), out))
    return game
