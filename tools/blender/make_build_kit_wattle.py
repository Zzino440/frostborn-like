"""Kit di costruzione di livello 1: graticcio di rami intrecciati e stuoie di paglia (docs/gameplay.md → «Livelli»).

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/make_build_kit_wattle.py -- <cartella_out> [versione] [anteprima]

Stesse regole di make_build_kit.py (da cui prende Builder e materiali): niente immagini nel .glb senza `anteprima`,
materiali condivisi in assets/environment/buildings/wall/*.tres.

Pezzi (muro lungo X centrato sul bordo, base a y=0; alti H):
- build_wall_wattle: pannello intrecciato, bacchetta in cima, paletti in mezzo e un paletto a ogni testa;
- build_wall_door_wattle: varco DOOR_W per tutta l'altezza con due paletti, anta di bacchette legate (`DoorLeaf`,
  origine sul cardine) sola nel varco;
- build_wall_window_wattle: finestra tra WIN_Y0 e WIN_Y1 con bacchette attorno;
- build_floor_wattle: stuoia di paglia 2 × 2 m.

Niente pali d'angolo: i muri si toccano e il paletto di testa copre la giunta. I paletti di testa hanno raggi tutti
diversi (serie A/B × lato −X/+X): dove due o più muri si incontrano i paletti stanno uno dentro l'altro, senza
superfici coincidenti. La serie (A lungo X, B lungo Z) e la variante le sceglie build_wall.gd (`Logs<serie><n>`).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_build_kit as K  # noqa: E402

import bpy  # noqa: E402

H = 1.5                 # altezza del muro
T = 0.07                # spessore del pannello intrecciato
RIM = 0.045             # raggio della bacchetta in cima
STAKE = 0.026           # raggio dei paletti in mezzo
END_R = {("A", -1): 0.052, ("A", 1): 0.056, ("B", -1): 0.060, ("B", 1): 0.064}  # paletti di testa, tutti diversi
TIP = 0.09              # punta dei paletti sopra il muro
SIDES = 8
VARIANTS = 3
DOOR_W = 1.0
WIN_W, WIN_Y0, WIN_Y1 = 0.7, 0.7, 1.2
WEAVE_REPEAT = 3.0      # metri per ripetizione della texture del graticcio
STICK_TINT = (0.62, 0.58, 0.55)
ROPE_TINT = (0.62, 0.55, 0.45)


class WB(K.Builder):
    ORDER = ("log", "end", "weave", "straw")

    def panel(self, x0, x1, z0, z1, tint):
        """Pannello intrecciato x0..x1, z0..z1, spesso T; texture a WEAVE_REPEAT m, solo le facce grandi e la cima."""
        y0, y1 = -T / 2, T / 2
        u = lambda x: x / WEAVE_REPEAT
        v = lambda z: z / WEAVE_REPEAT
        c = [tint] * 4
        self._face([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)],
                   [(u(x0), v(z0)), (u(x1), v(z0)), (u(x1), v(z1)), (u(x0), v(z1))], "weave", c)
        self._face([(x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)],
                   [(u(x1), v(z0)), (u(x0), v(z0)), (u(x0), v(z1)), (u(x1), v(z1))], "weave", c)
        self._face([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],
                   [(u(x0), 0), (u(x1), 0), (u(x1), T), (u(x0), T)], "weave", c)
        for x, s in ((x0, -1), (x1, 1)):  # teste (di solito dentro un paletto)
            pts = [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)]
            if s > 0:
                pts.reverse()
            self._face(pts, [(0, v(z0)), (T, v(z0)), (T, v(z1)), (0, v(z1))], "weave", c)

    def stake(self, x, y, r, h, tint, rng, tip=TIP):
        """Paletto verticale da 0 a h con punta conica; leggermente storto."""
        lean = (rng.uniform(-0.012, 0.012), rng.uniform(-0.008, 0.008))
        rot = rng.uniform(0, math.tau)
        ring = [(math.cos(rot + math.tau * i / SIDES), math.sin(rot + math.tau * i / SIDES)) for i in range(SIDES + 1)]
        top = (x + lean[0], y + lean[1], h)
        for i in range(SIDES):
            (c0, s0), (c1, s1) = ring[i], ring[i + 1]
            pts = [(x + c0 * r, y + s0 * r, 0), (x + c1 * r, y + s1 * r, 0),
                   (top[0] + c1 * r, top[1] + s1 * r, h), (top[0] + c0 * r, top[1] + s0 * r, h)]
            uvs = [(i / SIDES, 0), ((i + 1) / SIDES, 0), ((i + 1) / SIDES, h / 2), (i / SIDES, h / 2)]
            self._face(pts, uvs, "log", [tint] * 4)
            apex = (top[0], top[1], h + tip)
            self._face([(top[0] + c0 * r, top[1] + s0 * r, h), (top[0] + c1 * r, top[1] + s1 * r, h), apex],
                       [(i / SIDES, h / 2), ((i + 1) / SIDES, h / 2), ((i + 0.5) / SIDES, (h + tip) / 2)], "end",
                       [tuple(t * 0.85 for t in tint)] * 3)

    def rim(self, x0, x1, rng, z=H - RIM):
        k = rng.uniform(0.9, 1.05)
        self.log(x0, x1, z, RIM * 1.04, RIM * 0.96, 1.0, rng.uniform(0, math.tau), rng.uniform(0, 1),
                 tint=tuple(t * k for t in STICK_TINT), rng=rng)


def weave_tint(rng):
    k = rng.uniform(0.92, 1.05)
    return (k, k * rng.uniform(0.96, 1.0), k * rng.uniform(0.92, 0.98))


def stick_tint(rng):
    k = rng.uniform(0.85, 1.05)
    return tuple(t * k for t in STICK_TINT)


def wall(serie, kind, rng):
    b = WB()
    tint = weave_tint(rng)
    he = H - 2 * RIM + 0.01
    end = lambda s: (s * 1.0, END_R[(serie, s)])
    for s in (-1, 1):  # paletti di testa, più alti di poco a seconda del raggio (punte mai alla stessa quota)
        x, r = end(s)
        b.stake(x, 0, r, H + r * 0.3, stick_tint(rng), rng, tip=0.03 + r * 0.2)
    if kind == "door":
        for s in (-1, 1):
            b.panel(s * (DOOR_W / 2), s * 1.0, 0, he, tint) if s > 0 else b.panel(-1.0, -DOOR_W / 2, 0, he, tint)
            b.stake(s * (DOOR_W / 2 + 0.03), 0, 0.05, H + 0.03, stick_tint(rng), rng)
            b.rim(*(sorted((s * (DOOR_W / 2 + 0.03), s * 1.0))), rng)
    elif kind == "window":
        x0, x1 = -WIN_W / 2, WIN_W / 2
        b.panel(-1.0, x0, 0, he, tint)
        b.panel(x1, 1.0, 0, he, tint)
        b.panel(x0, x1, 0, WIN_Y0, tint)
        b.panel(x0, x1, WIN_Y1, he, tint)
        for x in (x0 - 0.02, x1 + 0.02):
            b.stake(x, 0, 0.035, H + 0.02, stick_tint(rng), rng, tip=0.06)
        sill = WB.rim  # davanzale e architrave: bacchette orizzontali
        sill(b, x0 - 0.12, x1 + 0.12, rng, z=WIN_Y0 + 0.02)
        sill(b, x0 - 0.10, x1 + 0.10, rng, z=WIN_Y1 - 0.02)
        b.rim(-1.0, 1.0, rng)
    else:
        b.panel(-1.0, 1.0, 0, he, tint)
        for x in (-0.5 + rng.uniform(-0.06, 0.06), 0.5 + rng.uniform(-0.06, 0.06)):
            b.stake(x, 0, STAKE, H + 0.03, stick_tint(rng), rng, tip=0.04)
        b.rim(-1.0, 1.0, rng)
    return b


def door_leaf(rng):
    """Anta di bacchette verticali legate da due giri di corda; origine sul cardine (−X), chiusa lungo +X."""
    b = WB()
    w, h = DOOR_W - 0.14, H - 0.12
    n = 9
    sw = w / n
    for i in range(n):
        x = (i + 0.5) * sw
        hh = h - rng.uniform(0, 0.08)
        b.stake(x, 0, sw * 0.5, hh, stick_tint(rng), rng, tip=0.05)
    for z in (0.3, h - 0.3):  # corde (cilindri schiacciati con la tinta della paglia scura)
        b.log(-0.01, w + 0.01, z, 0.028, 0.028, 0.6, 0.0, rng.uniform(0, 1), tint=ROPE_TINT, rng=random.Random(1))
    return b.object("DoorLeaf", None, origin=(-DOOR_W / 2 + 0.07, 0, 0))


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    out_dir = args[0]
    version = args[1] if len(args) > 1 else "v01"
    images = "anteprima" in args[2:]
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    K.mats()
    K.MATS["weave"] = K.material("wattle_weave", "build_wall_wattle_weave_albedo_v01.png",
                                 "build_wall_wattle_weave_normal_v01.png", "build_wall_wattle_weave_roughness_v01.png")
    K.MATS["straw"] = K.material("wattle_straw", "build_wall_wattle_straw_albedo_v01.png",
                                 "build_wall_wattle_straw_normal_v01.png", "build_wall_wattle_straw_roughness_v01.png")
    for name, kind in (("build_wall_wattle", None), ("build_wall_door_wattle", "door"),
                       ("build_wall_window_wattle", "window")):
        K.reset()
        rng = random.Random(name)
        for serie in ("A", "B"):
            for v in range(VARIANTS if kind is None else 1):
                wall(serie, kind, rng).object(f"Logs{serie}{v}")
        if kind == "door":
            door_leaf(rng)
        K.export(out_dir, name, version, images)

    K.reset()
    b = WB()
    rng = random.Random("floor")
    for i, (x0, x1) in enumerate(((-1.0, 0.0), (0.0, 1.0))):  # due stuoie con l'intreccio sfasato
        for j, (z0, z1) in enumerate(((-1.0, 0.0), (0.0, 1.0))):
            top = 0.02 + 0.004 * ((i + j) % 2)
            k = rng.uniform(0.9, 1.05)
            mn, mx = (x0 + 0.01, z0 + 0.01, -0.06), (x1 - 0.01, z1 - 0.01, top)
            b.box(mn, mx, "straw", grain=(i + j) % 2, tint=(k, k, k * 0.97))
    b.box((-1.0, -1.0, -0.08), (1.0, 1.0, 0.0), "straw", grain=0, tint=(0.55, 0.5, 0.42))  # fondo sotto le fessure
    b.object("Floor")
    K.export(out_dir, "build_floor_wattle", version, images)


main()
