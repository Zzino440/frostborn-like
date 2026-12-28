"""Zaini com'è in gioco, addosso al PG: gli stessi volumi e colori delle icone (bags.py) nella forma che chiede build.py. Questo è quello da
viaggio, `pack_base.py` il comune. `python tools/sculpt/build.py packs|pack_base <cartella> 512` (~1 min), poi `tools/blender/make_pack.py`.
Gli spallacci non ci sono: li tende sul vestito il gioco (game/player/pack_fit.gd)."""
import numpy as np

import bags
from sdf import slope


def _paint(shape, colors, rough):
    rough, metal = rough if isinstance(rough, tuple) else (rough, 0.0)

    def paint(p, _edge, _deep, _up):
        n = slope(shape, p, .005)                                    # spigoli e incavi alla misura di questo oggetto, non a quella di un corpo
        edge = np.clip((.03 + shape(p - n * .03)) / .03 * 1.6, 0, 1)
        deep = np.clip((.03 - shape(p + n * .03)) / .03 * 1.6, 0, 1)
        c = np.clip(colors(p, n, edge, deep) * 1.15, 0, 1)             # bags.py dimezza i colori per le luci dell'icona: quelle del gioco schiariscono poco meno
        c = np.where(c < .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
        return c, np.full(len(p), rough), np.full(len(p), metal), np.zeros(len(p))
    return paint


def figure(model, tris, step=(), thin=(), density=()):
    """Quello che build.py cerca in un modulo: `tris` = pezzi di `model` da tenere e quanti triangoli."""
    parts, paint = {}, {}
    for shape, colors, rough, low, high in model:
        name = shape.__name__
        if name in tris:
            parts[name] = ([(shape, name)], low, high, dict(step).get(name, .013), tris[name], "pack")
            paint[name] = _paint(shape, colors, rough)
    return dict(PARTS=parts, PAINT=paint, ATLASES={"pack": 1.0}, DENSITY=dict(density), MIRRORED=(), FINE=(), THIN=thin,
                NEAR={name: list(parts) for name in parts}, D=1.0)      # D: qui forma grossa e fine sono la stessa


globals().update(figure(
    bags.BACKPACK,
    {"sack": 260, "base": 330, "flap": 330, "pockets": 420, "lids": 280, "belts": 300, "tabs": 90, "rings": 460, "toggles": 130, "roll": 380,
     "lashes": 170, "buckles": 170},
    {"rings": .010, "buckles": .009, "toggles": .010, "tabs": .010},
    ("belts", "lashes", "tabs", "buckles", "rings"), {"sack": .8, "roll": .9}))
