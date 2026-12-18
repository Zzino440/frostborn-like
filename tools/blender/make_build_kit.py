"""Kit di costruzione in legno a tronchi orizzontali (livello 2 dei pezzi della modalità Costruisci, muri alti 1,46 m).

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/make_build_kit.py -- <cartella_out> [versione] [anteprima]

Senza `anteprima` i .glb escono senza immagini: in Godot i materiali sono quelli condivisi in
assets/environment/buildings/wall/*.tres (import con `use_external`), così le texture non si duplicano.
Con `anteprima` le immagini vanno dentro il .glb (per guardarlo in Blender).

Pezzi (stesse misure dei segnaposto in game/systems/building/pieces/):
- build_wall_wood: muro lungo X, centrato sul bordo della casella (2 m), base a y=0;
- build_wall_door_wood: varco 1,0 m a tutta altezza con stipiti e anta separata (`DoorLeaf`, origine sul cardine);
- build_wall_window_wood: finestra 0,8 m tra 0,7 e 1,2 m con telaio e davanzale;
- build_floor_wood: tavolato 2 × 2 m, piano a y=0,03.

Ogni muro ha due serie di tronchi, `LogsA<n>` e `LogsB<n>`, sfalsate di mezzo tronco: in gioco i muri lungo X
mostrano A e quelli lungo Z mostrano B (`build_wall.gd`), così agli angoli le teste si incrociano.
Il muro dritto ha WALL_VARIANTS varianti per serie (stessa forma, nodi e tinte diversi), scelte in gioco dalla posizione;
porta e finestra una sola (`LogsA0`, `LogsB0`).
I tronchi sono un po' conici (più grossi verso -X): due muri in fila si sovrappongono di 2×OVER senza
superfici coincidenti (niente sfarfallio).
"""
import math
import os
import random
import sys

import bmesh
import bpy

ASSETS = "assets/environment/buildings/wall"
R = 0.16            # raggio medio dei tronchi
TAPER = 0.012       # ± sul raggio tra le due teste
STEP = 0.285        # passo verticale (i tronchi si incastrano un po')
HALF = 1.0          # mezza casella
OVER = 0.18         # sporgenza oltre la casella
SIDES = 12
WALL_VARIANTS = 3
TOP_A = 5           # tronchi della serie A (muro alto 2R + 4 STEP = 1,46 m); la B ne ha uno in meno più la base
DOOR_W = 1.0
DOOR_H = 2 * R + (TOP_A - 1) * STEP   # varco a tutta altezza (muri bassi, come il livello 1)
WIN_W, WIN_Y0, WIN_Y1 = 0.8, 0.7, 1.2
FRAME = 0.08        # spessore di stipiti e telai
DEPTH = 2 * R + 0.02
KEEP = HALF - OVER      # oltre questa |x| il tronco è un cono esatto (zona di sovrapposizione coi vicini)
BUMP = 0.035            # ± sul raggio nei punti interni (nodi)
SAG = 0.012             # ± di curva verticale nei punti interni
CONTACT_AO = 0.5       # quanto scuriscono cima e fondo del tronco (occlusione finta nei colori dei vertici)
PLANK_TINT = (0.82, 0.8, 0.78)  # assi e telai un po' più scuri, come i tronchi


def material(name, albedo=None, normal=None, rough=None, color=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    nt.links.new(vcol.outputs["Color"], mix.inputs["B"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    mix.inputs["A"].default_value = (*(color or (1, 1, 1)), 1)
    if color:
        bsdf.inputs["Roughness"].default_value = 0.6
        bsdf.inputs["Metallic"].default_value = 0.6
    for path, kind in ((albedo, "albedo"), (normal, "normal"), (rough, "rough")):
        if not path:
            continue
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(os.path.abspath(os.path.join(ASSETS, path)))
        if kind == "albedo":
            nt.links.new(tex.outputs["Color"], mix.inputs["A"])
        elif kind == "rough":
            tex.image.colorspace_settings.name = "Non-Color"
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])
        else:
            tex.image.colorspace_settings.name = "Non-Color"
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(tex.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


MATS = {}


def mats():
    MATS["log"] = material("wood_log", "build_wall_wood_log_albedo_v01.png", "build_wall_wood_log_normal_v01.png",
                           "build_wall_wood_log_roughness_v01.png")
    MATS["end"] = material("wood_log_end", "build_wall_wood_log_end_albedo_v01.png")
    MATS["plank"] = material("wood_plank", "build_wall_wood_plank_albedo_v01.png", "build_wall_wood_plank_normal_v01.png",
                             "build_wall_wood_plank_roughness_v01.png")
    MATS["iron"] = material("iron", color=(0.06, 0.06, 0.065))


class Builder:
    """Raccoglie geometria in un bmesh con slot di materiale fissi (log, end, plank, iron)."""
    ORDER = ("log", "end", "plank", "iron")

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.col = self.bm.loops.layers.float_color.new("Col")  # lineare: le ombre restano quelle scritte

    def _face(self, verts, uvs, mat, cols=None):
        f = self.bm.faces.new([self.bm.verts.new(v) for v in verts])
        f.material_index = self.ORDER.index(mat)
        f.smooth = mat == "log"
        for i, (loop, uv) in enumerate(zip(f.loops, uvs)):
            loop[self.uv].uv = uv
            c = cols[i] if cols else (1.0, 1.0, 1.0)
            loop[self.col] = (*c, 1.0)
        return f

    def log(self, x0, x1, z, r0, r1, flat=1.0, rot=0.0, uoff=0.0, caps=(True, True), tint=(1, 1, 1), rng=None):
        """Tronco lungo X da x0 a x1, asse a quota z (Blender Z in alto), raggi r0 → r1; flat schiaccia in verticale.

        Dentro la casella (|x| < KEEP) il tronco ha qualche nodo e una leggera curva; nelle zone dove i muri vicini
        si sovrappongono resta un cono esatto, così il trucco del raggio contro lo sfarfallio regge.
        Colore dei vertici = tinta del tronco × ombra dove tocca i tronchi sopra e sotto (occlusione finta).
        """
        rng = rng or random.Random(0)
        xs = [x0] + [x for x in (-KEEP, -KEEP / 3, KEEP / 3, KEEP) if x0 < x < x1] + [x1]
        prof = []  # (x, raggio, spostamento verticale)
        for x in xs:
            r = r0 + (r1 - r0) * (x - x0) / (x1 - x0)
            inner = abs(x) < KEEP - 1e-6
            prof.append((x, r * (1 + rng.uniform(-BUMP, BUMP)) if inner else r, rng.uniform(-SAG, SAG) if inner else 0.0))
        ring = []
        for i in range(SIDES + 1):
            a = rot + 2 * math.pi * i / SIDES
            s = math.sin(a)
            shade = 1.0 - CONTACT_AO * max(0.0, abs(s) - 0.8) / 0.2  # solo la riga in cima e sotto, dove tocca
            ring.append((math.cos(a), s * flat, i / SIDES, shade))
        for k in range(len(prof) - 1):
            (xa, ra, za), (xb, rb, zb) = prof[k], prof[k + 1]
            for i in range(SIDES):
                (c0, s0, v0, h0), (c1, s1, v1, h1) = ring[i], ring[i + 1]
                pts = [(xa, c0 * ra, z + za + s0 * ra), (xa, c1 * ra, z + za + s1 * ra),
                       (xb, c1 * rb, z + zb + s1 * rb), (xb, c0 * rb, z + zb + s0 * rb)]  # normali verso fuori
                uvs = [(xa / 2 + uoff, v0), (xa / 2 + uoff, v1), (xb / 2 + uoff, v1), (xb / 2 + uoff, v0)]
                cols = [tuple(t * h for t in tint) for h in (h0, h1, h1, h0)]
                self._face(pts, uvs, "log", cols)
        for (x, r, _), on, sign in ((prof[0], caps[0], -1), (prof[-1], caps[1], 1)):
            if not on:
                continue
            pts, uvs = [], []
            for c, s, _, _ in ring[:-1]:
                pts.append((x, c * r, z + s * r))
                uvs.append((0.5 + 0.47 * c, 0.5 + 0.47 * s / flat))
            if sign < 0:
                pts.reverse(); uvs.reverse()
            self._face(pts, uvs, "end", [tint] * len(pts))

    def box(self, mn, mx, mat="plank", grain=None, tint=None):
        """Scatola allineata agli assi; UV planari a 2 m per ripetizione, venatura lungo l'asse più lungo."""
        size = [mx[i] - mn[i] for i in range(3)]
        g = grain if grain is not None else size.index(max(size))
        x = (mn[0], mx[0]); y = (mn[1], mx[1]); z = (mn[2], mx[2])
        faces = [  # (asse normale, segno, vertici)
            (0, -1, [(x[0], y[1], z[0]), (x[0], y[0], z[0]), (x[0], y[0], z[1]), (x[0], y[1], z[1])]),
            (0, 1, [(x[1], y[0], z[0]), (x[1], y[1], z[0]), (x[1], y[1], z[1]), (x[1], y[0], z[1])]),
            (1, -1, [(x[0], y[0], z[0]), (x[1], y[0], z[0]), (x[1], y[0], z[1]), (x[0], y[0], z[1])]),
            (1, 1, [(x[1], y[1], z[0]), (x[0], y[1], z[0]), (x[0], y[1], z[1]), (x[1], y[1], z[1])]),
            (2, -1, [(x[0], y[1], z[0]), (x[1], y[1], z[0]), (x[1], y[0], z[0]), (x[0], y[0], z[0])]),
            (2, 1, [(x[0], y[0], z[1]), (x[1], y[0], z[1]), (x[1], y[1], z[1]), (x[0], y[1], z[1])]),
        ]
        for axis, _, pts in faces:
            other = [i for i in range(3) if i != axis]
            ua = g if g in other else other[0]
            va = [i for i in other if i != ua][0]
            t = tint or (PLANK_TINT if mat == "plank" else (1, 1, 1))
            self._face(pts, [(p[ua] / 2, p[va] / 2) for p in pts], mat, [t] * 4)

    def object(self, name, parent=None, origin=(0, 0, 0)):
        me = bpy.data.meshes.new(name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        self.bm.to_mesh(me)
        self.bm.free()
        for key in self.ORDER:
            me.materials.append(MATS[key])
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.location = origin
        if parent:
            ob.parent = parent
        return ob


def levels(serie):
    """Quote dei tronchi (asse) della serie: A parte da R, B da R + STEP/2 con una base schiacciata sotto."""
    if serie == "A":
        return [R + k * STEP for k in range(TOP_A)]
    return [R + STEP / 2 + k * STEP for k in range(TOP_A - 1)]


def wall_top(serie):
    return levels("A")[-1] + R  # la B ha un mezzo tronco in cima che la pareggia


def wall(serie, hole=None, rng=None):
    """Una serie di tronchi; hole = (x0, x1, z0, z1) apertura: i tronchi che la toccano si spezzano ai lati."""
    b = Builder()
    rows = [(z, 1.0) for z in levels(serie)]
    if serie == "B":
        rows.insert(0, (STEP / 4, 0.45))  # base: mezzo tronco schiacciato che riempie sotto il primo
        rows.append((wall_top("A") - STEP / 4, 0.45))  # cima: idem, così le due serie finiscono alla stessa quota
    for z, flat in rows:
        k = rng.uniform(0.85, 1.05)
        tint = (k, k * rng.uniform(0.95, 1.0), k * rng.uniform(0.9, 0.98))
        r0, r1 = R + TAPER, R - TAPER
        rot, uoff = rng.randrange(SIDES) * math.tau / SIDES, rng.uniform(0, 1)  # un vertice sempre in cima e sotto
        x0, x1 = -HALF - OVER, HALF + OVER
        if hole and z - R * flat < hole[3] and z + R * flat > hole[2]:
            mid0 = r0 + (r1 - r0) * (hole[0] - x0) / (x1 - x0)
            mid1 = r0 + (r1 - r0) * (hole[1] - x0) / (x1 - x0)
            b.log(x0, hole[0], z, r0, mid0, flat, rot, uoff, tint=tint, rng=rng)
            b.log(hole[1], x1, z, mid1, r1, flat, rot, uoff, tint=tint, rng=rng)
        else:
            b.log(x0, x1, z, r0, r1, flat, rot, uoff, tint=tint, rng=rng)
    return b


def split_rows(serie, y0, y1):
    """Quote utili dell'apertura per la serie: dal tetto dell'ultimo tronco intero sotto al fondo del primo sopra."""
    rows = levels(serie)
    below = [z + R for z in rows if z + R <= y0 + 1e-6]
    above = [z - R for z in rows if z - R >= y1 - 1e-6]
    return (max(below) if below else 0.0), (min(above) if above else wall_top(serie))


def door_frame(b, serie):
    top = wall_top(serie)
    x0, x1 = -DOOR_W / 2, DOOR_W / 2
    d = DEPTH / 2
    b.box((x0 - FRAME, -d, 0), (x0, d, DOOR_H), grain=2)
    b.box((x1, -d, 0), (x1 + FRAME, d, DOOR_H), grain=2)
    if top > DOOR_H + 0.01:  # trave squadrata (solo se il varco non arriva in cima)
        b.box((x0 - FRAME - 0.15, -d, DOOR_H), (x1 + FRAME + 0.15, d, top), "log", grain=0, tint=(0.85, 0.83, 0.8))


def window_frame(b, y0, y1):
    x0, x1 = -WIN_W / 2, WIN_W / 2
    d = DEPTH / 2
    b.box((x0 - FRAME, -d, y0), (x0, d, y1), grain=2)
    b.box((x1, -d, y0), (x1 + FRAME, d, y1), grain=2)
    b.box((x0 - FRAME, -d, y1 - FRAME), (x1 + FRAME, d, y1), grain=0)
    b.box((x0 - FRAME - 0.06, -d - 0.05, y0), (x1 + FRAME + 0.06, d + 0.05, y0 + FRAME), grain=0)  # davanzale


def door_leaf(parent):
    """Anta ad assi verticali; origine sul cardine (bordo -X del varco), chiusa lungo +X."""
    b = Builder()
    w, h, t = DOOR_W - 0.02, DOOR_H - 0.03, 0.06
    n = 5
    bw = w / n
    for i in range(n):
        b.box((i * bw + 0.004, -t / 2, 0.02), ((i + 1) * bw - 0.004, t / 2, h), grain=2)
    for z in (0.35, h - 0.35):  # bandelle di ferro su entrambe le facce
        for s in (-1, 1):
            y0, y1 = (t / 2, t / 2 + 0.012) if s > 0 else (-t / 2 - 0.012, -t / 2)
            b.box((0.0, y0, z - 0.03), (w * 0.72, y1, z + 0.03), "iron")
    for s in (-1, 1):  # maniglia
        y0, y1 = (t / 2, t / 2 + 0.05) if s > 0 else (-t / 2 - 0.05, -t / 2)
        b.box((w - 0.16, y0, 0.95), (w - 0.12, y1, 1.12), "iron")
    return b.object("DoorLeaf", parent, origin=(-DOOR_W / 2 + 0.01, 0, 0))


def export(out_dir, name, version, images):
    path = os.path.join(out_dir, f"{name}_model_{version}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False, export_yup=True,
                              export_apply=True, export_image_format="AUTO" if images else "NONE",
                              **({"export_vertex_color": "ACTIVE"} if "export_vertex_color" in
                                 bpy.ops.export_scene.gltf.get_rna_type().properties else {"export_colors": True}))
    tris = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
    print(f"KIT {name}: {tris} tris → {path}")


def reset():
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    out_dir = args[0]
    version = args[1] if len(args) > 1 else "v01"
    images = "anteprima" in args[2:]
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats()

    for name, kind in (("build_wall_wood", None), ("build_wall_door_wood", "door"), ("build_wall_window_wood", "window")):
        reset()
        rng = random.Random(name)
        variants = WALL_VARIANTS if kind is None else 1
        for serie, v in [(s_, v_) for s_ in ("A", "B") for v_ in range(variants)]:
            if kind == "door":
                b = wall(serie, (-DOOR_W / 2 - FRAME, DOOR_W / 2 + FRAME, 0, DOOR_H), rng)
                door_frame(b, serie)
            elif kind == "window":
                b = wall(serie, (-WIN_W / 2 - FRAME, WIN_W / 2 + FRAME, WIN_Y0, WIN_Y1), rng)
                window_frame(b, *split_rows(serie, WIN_Y0, WIN_Y1))
            else:
                b = wall(serie, None, rng)
            b.object(f"Logs{serie}{v}")
            if kind == "door" and serie == "A":
                door_leaf(None)
        export(out_dir, name, version, images)

    reset()
    b = Builder()
    b.box((-HALF, -HALF, -0.07), (HALF, HALF, 0.03), grain=0)
    b.object("Floor")
    export(out_dir, "build_floor_wood", version, images)


if __name__ == "__main__":  # importato da make_build_kit_wattle.py per Builder e materiali
    main()
