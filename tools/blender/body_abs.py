"""Addominali del corpo v09: shape key `addominali` sul corpo MPFB grezzo, solchi verso l interno (6 mm a valore 1):
linea alba, tre solchi orizzontali (1,115 = ombelico, 1,18, 1,245 m) e bordi laterali. Misure in metri con il corpo
alto 1,85 m (rig scalato) e centrato in x = CX. Fatto dal vivo con l utente il 2026-12-16 (docs/character.md → «Corpo v09»):
la key resta salvata in char_body_base_male_v09_mpfb_grezzo.blend, questo script serve solo a rifarla.
Si lancia nel Blender con `char_body_mpfb` e il suo rig a riposo (pose_position REST); la MASK si spegne durante il calcolo."""
import bpy, math

CX, DEPTH = 2.0, 0.006


def G(t, c, s): return math.exp(-((t - c) ** 2) / (2 * s * s))


def win(z, a, b_, f=0.02):
    if z < a - f or z > b_ + f: return 0.0
    if z < a: return (z - (a - f)) / f
    if z > b_: return ((b_ + f) - z) / f
    return 1.0


def edge(z): return 0.08 if z > 1.10 else 0.055 + (0.08 - 0.055) * max(0, (z - 0.98)) / 0.12


b = bpy.data.objects["char_body_mpfb"]
mk = [m for m in b.modifiers if m.type == "MASK"][0]; mk.show_viewport = False; bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get(); ev = b.evaluated_get(dg); me = ev.to_mesh()
M = b.matrix_world; R = M.to_3x3(); Ri = M.inverted().to_3x3(); disp = {}
for i in range(13380):
    v = me.vertices[i]; p = M @ v.co; n = (R @ v.normal).normalized(); xr = abs(p.x - CX)
    if n.y > -0.3 or not (0.94 < p.z < 1.33) or xr > 0.13: continue
    d = G(xr, 0, 0.009) * win(p.z, 1.03, 1.29)
    for zc in (1.115, 1.18, 1.245): d += G(p.z, zc, 0.009) * win(xr, 0.0, 0.075, 0.015)
    d += G(xr, edge(p.z), 0.011) * win(p.z, 0.98, 1.29)
    d = min(d, 1.0) * DEPTH
    if d > 1e-5: disp[i] = Ri @ (-n * d)
ev.to_mesh_clear(); mk.show_viewport = True
kb = b.data.shape_keys.key_blocks
if "addominali" in kb: b.shape_key_remove(kb["addominali"])
k = b.shape_key_add(name="addominali", from_mix=False); k.slider_max = 2.0
for i, dv in disp.items(): k.data[i].co = k.data[i].co + dv
k.value = 1.0
