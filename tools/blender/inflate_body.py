"""Manichino gonfiato: il corpo v07 spinto in fuori lungo le normali di quanto è spesso il capo, zona per zona, poi
render davanti/dietro/lato con body_views.py (stessa camera e scala). Klein veste una sagoma già spessa giusta anche in
profondità (skill asset-outfit → references/outfit-intero.md).

  blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/inflate_body.py -- \
      <cartella> cap=1.2 scarf=1.5 torso=2.0 sleeve=0.8 forearm=0 glove=0.4 hips=1.2 trousers=0.6 boots=1.2 [--no-arms]

Spessori in cm. Zone: cap (testa sopra la fronte), scarf (collo), torso (busto fino alla spalla), sleeve (braccio fino
alla fine della manica corta), forearm (tra manica e guanto), glove (dal guanto in fuori), hips (vita → orlo),
trousers (orlo → taglio delle braghe), boots (sotto il taglio).
"""
import os
import sys

import bpy
from mathutils import Vector

PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"
args = sys.argv[sys.argv.index("--") + 1:]
t = {k: float(v) / 100 for k, v in (a.split("=") for a in args if "=" in a)}
NS = {"__name__": "wear_rules"}
exec(open(os.path.join(PROJECT, "tools", "blender", "wear_rules.py"), encoding="utf-8").read(), NS)
L = NS["lines"]()
arm = bpy.data.objects["Armature"]
arm.data.pose_position = "REST"
h = lambda n: arm.matrix_world @ arm.data.bones[n].head_local
neck, head = h("B-neck").z, h("B-head").z
brow = head + 0.09  # sopra la fronte: la calotta
body = bpy.data.objects["char_body_base_male_v07_game"]
mw = body.matrix_world
inv = mw.inverted()
me = body.data
count = {}
for v in me.vertices:
    p = mw @ v.co
    ax = abs(p.x)
    if ax > L["shoulder"]:  # braccio
        z = "glove" if ax > L["forearm"] else "forearm" if ax > L["short_sleeve"] else "sleeve"
    elif p.z > brow:
        z = "cap"
    elif p.z > head:
        z = None  # viso e nuca scoperti sotto la calotta
    elif p.z > neck:
        z = "scarf"
    elif p.z > L["waist"]:
        z = "torso"
    elif p.z > L["hem"]:
        z = "hips"
    elif p.z > L["leg_cut"]:
        z = "trousers"
    else:
        z = "boots"
    d = t.get(z, 0.0) if z else 0.0
    if d:
        n = (mw.to_3x3() @ v.normal).normalized()
        v.co = inv @ (p + n * d)
    count[z] = count.get(z, 0) + 1
me.update()
print("INFLATE", {k: f"{t.get(k, 0) * 100:.1f}cm/{c}v" for k, c in count.items() if k})
sys.argv = [sys.argv[0], "--", args[0]] + [a for a in args if a == "--no-arms"]
exec(open(os.path.join(PROJECT, "tools", "blender", "body_views.py"), encoding="utf-8").read(), {"__name__": "__main__"})
