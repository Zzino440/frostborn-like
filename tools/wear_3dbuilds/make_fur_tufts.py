"""Atlante di ciuffi di pelo per le carte dei capi di pelliccia (skill asset-outfit → references/3dbuilds.md → «Pelliccia»).

    blender.exe --background --factory-startup --python tools/wear_3dbuilds/make_fur_tufts.py -- <out.png>

4 ciuffi affiancati (1024×512 RGBA, radice in alto) fatti con veri peli: curve sottili raccolte in 2-4 sotto-ciocche
che si assottigliano verso la punta, qualche pelo sparso più lungo, radici sottili e a quote diverse (il bordo in alto
della carta sfuma invece di essere dritto). Colore lungo il pelo: radice in ombra, corpo grigio-bruno, punte scure
(concept del collo `base`); i peli dietro sono più scuri (volume). Ogni ciuffo ha un tono suo (TONES).
Messo a punto con l'utente nel Blender aperto (2026-12-11), poi copiato qui.
"""
import math
import random
import sys

import bpy
from mathutils import Vector

# rampa lungo il pelo: 0 = punta (in basso), 1 = radice
RAMP = [(0.0, (0.075, 0.05, 0.035)), (0.28, (0.12, 0.085, 0.058)), (0.55, (0.2, 0.14, 0.095)),
        (0.85, (0.16, 0.112, 0.076)), (1.0, (0.1, 0.07, 0.05))]  # punte poco più scure del corpo: niente scaglie
# tono di ogni ciuffo (moltiplica R, G, B): medio, più chiaro e caldo, più scuro, medio caldo
TONES = [(1.0, 1.0, 1.0), (1.25, 1.18, 1.08), (0.78, 0.76, 0.75), (1.08, 1.0, 0.9)]
SEEDS = [60, 61, 62, 63]


def material(tone):
    m = bpy.data.materials.new("fur_strand")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.8
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    along = nt.nodes.new("ShaderNodeMapRange")  # z da -1,9 (punta) a 0 (radice)
    along.inputs["From Min"].default_value = -1.9
    along.inputs["From Max"].default_value = 0.0
    nt.links.new(sep.outputs["Z"], along.inputs["Value"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    el = ramp.color_ramp.elements
    el[0].position, el[0].color = RAMP[0][0], (*(c * t for c, t in zip(RAMP[0][1], tone)), 1)
    el[1].position, el[1].color = RAMP[-1][0], (*(c * t for c, t in zip(RAMP[-1][1], tone)), 1)
    for pos, col in RAMP[1:-1]:
        e = el.new(pos)
        e.color = (*(min(1.0, c * t) for c, t in zip(col, tone)), 1)
    nt.links.new(along.outputs["Result"], ramp.inputs[0])
    depth = nt.nodes.new("ShaderNodeMapRange")  # peli dietro (y > 0) più scuri
    depth.inputs["From Min"].default_value = 0.08
    depth.inputs["From Max"].default_value = -0.08
    depth.inputs["To Min"].default_value = 0.65
    depth.inputs["To Max"].default_value = 1.0
    nt.links.new(sep.outputs["Y"], depth.inputs["Value"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    nt.links.new(ramp.outputs["Color"], mix.inputs["A"])
    nt.links.new(depth.outputs["Result"], mix.inputs["B"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs[0], out.inputs[0])
    return m


def strand(cu, root, tip, length, wave, freq):
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(5)
    ph = random.uniform(0, 6.28)
    for k, bp in enumerate(sp.bezier_points):
        t = k / 5
        p = root.lerp(tip, t ** 1.5)
        p.x += math.sin(ph + t * freq) * wave * t
        p.z = root.z - length * t
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
        # radice sottile (il bordo in alto della carta sfuma), pieno subito dopo, punta fine
        bp.radius = (0.35 if k == 0 else 1.0) * (1.0 - 0.92 * t)


def clump(scene, cx, seed, mat):
    random.seed(seed)
    cu = bpy.data.curves.new("clump", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = 0.009
    cu.bevel_resolution = 1
    width = random.uniform(0.6, 0.75)
    length = random.uniform(1.35, 1.55)
    subs = random.randint(2, 4)
    sway = random.uniform(-0.1, 0.1)  # tutta la ciocca piegata un po' di lato
    for s in range(subs):
        sx = cx - width / 2 + width * (s + 0.5) / subs + random.uniform(-0.04, 0.04)
        tip = Vector((cx + (sx - cx) * random.uniform(0.3, 0.7) + sway + random.uniform(-0.05, 0.05), 0, 0))
        sl = length * random.uniform(0.75, 1.0)
        freq = random.uniform(3, 6)
        for _ in range(220 // subs + 40):
            x0 = sx + random.uniform(-width / subs * 0.6, width / subs * 0.6)
            edge = abs(x0 - cx) / (width / 2)
            root = Vector((x0, random.uniform(-0.08, 0.08), -random.uniform(0.0, 0.25) - 0.2 * edge ** 2))
            t = Vector((tip.x + random.uniform(-0.03, 0.03), root.y, 0))
            strand(cu, root, t, sl * random.uniform(0.55, 1.0), random.uniform(0.01, 0.07), freq)
    for _ in range(12):  # peli sparsi, dentro il riquadro del ciuffo
        x0 = cx + random.uniform(-width / 2.5, width / 2.5)
        root = Vector((x0, random.uniform(-0.05, 0.05), -random.uniform(0.0, 0.2)))
        t = Vector((max(cx - 0.4, min(cx + 0.4, x0 + random.uniform(-0.2, 0.2))), root.y, 0))
        strand(cu, root, t, length * random.uniform(0.95, 1.1), random.uniform(0.03, 0.07), random.uniform(3, 7))
    ob = bpy.data.objects.new("clump", cu)
    ob.data.materials.append(mat)
    scene.collection.objects.link(ob)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    sc = bpy.context.scene  # --factory-startup: via cubo, luce e camera di default
    for o in list(sc.objects):
        bpy.data.objects.remove(o)
    for i in range(4):
        clump(sc, i * 1.0, SEEDS[i], material(TONES[i]))
    for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = e
            break
        except TypeError:
            pass
    sc.render.resolution_x, sc.render.resolution_y = 1024, 512
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("fur_world")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (1, 1, 1, 1)
    bg.inputs[1].default_value = 0.35
    sun = bpy.data.objects.new("fur_sun", bpy.data.lights.new("fur_sun", "SUN"))
    sc.collection.objects.link(sun)
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(60), math.radians(-25), 0)
    cam = bpy.data.objects.new("fur_cam", bpy.data.cameras.new("fur_cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 4.0
    cam.location = (1.5, -5, -0.95)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print("TUFTS → %s" % out)


if __name__ == "__main__":
    main()
