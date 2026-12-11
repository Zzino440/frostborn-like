"""Quote dei vestiti sul corpo aperto: le quote fisse di make_wear / fit_wear / bake_wear (e i --top, --hem… dei
comandi) sono scritte sul corpo di riferimento v04, quello su cui sono state tarate; Z() e X() le portano sullo stesso
punto anatomico del corpo nella scena, per tratti lineari tra le giunture (docs/character.md → "Proporzioni umane, v07").

    marks = {"__name__": "body_marks"}; exec(open(".../body_marks.py").read(), marks)
    Z, X = marks["mapper"](bpy.data.objects["char_body_base_male_v07_game"])

Z: altezza da terra (caviglia, ginocchio, anca, bacino, schiena, petto, collo, testa, cima). X: distanza dal centro
lungo il braccio in T (spalla, gomito, polso, nocche, punta delle dita). Spessori e distanze dalla pelle non si
convertono, né le quote di pochi mm da terra (suola, pavimento).
"""
import bpy

# Corpo v04 (char_body_base_male_v04_game, misurato il 2026-12-11)
REF_Z = (0.0, 0.1284, 0.5145, 0.9253, 0.9797, 1.0632, 1.2636, 1.5337, 1.6071, 1.7557)
REF_X = (0.0, 0.2001, 0.4336, 0.6292, 0.7737, 0.9042)
Z_BONES = ("B-foot.L", "B-shin.L", "B-thigh.L", "B-hips", "B-spine", "B-chest", "B-neck", "B-head")
X_BONES = ("B-upperArm.L", "B-forearm.L", "B-hand.L", "B-middleFinger01.L")


def _piecewise(src, dst):
    def f(v):
        i = 1
        while i < len(src) - 1 and v > src[i]:
            i += 1
        a, b = src[i - 1], src[i]  # oltre gli estremi continua l'ultimo tratto
        return dst[i - 1] + (v - a) * (dst[i] - dst[i - 1]) / (b - a)
    return f


def mapper(body, armature_name="Armature"):
    arm = bpy.data.objects[armature_name]
    head = lambda n: arm.matrix_world @ arm.data.bones[n].head_local
    verts = [body.matrix_world @ v.co for v in body.data.vertices]
    zs = (0.0,) + tuple(head(n).z for n in Z_BONES) + (max(p.z for p in verts),)
    xs = (0.0,) + tuple(head(n).x for n in X_BONES) + (max(p.x for p in verts),)
    z, x = _piecewise(REF_Z, zs), _piecewise(REF_X, xs)
    Z = lambda v: round(z(v), 4)
    X = lambda v: round(x(abs(v)), 4) * (1 if v >= 0 else -1)
    return Z, X
