#!/usr/bin/env python3
"""Disegna i 24 segni del Fuþark antico (assets/ui/runes/rune_<id>.svg): tratti bianchi dello stesso peso con le estremità
tagliate di sbieco, come da uno scalpello. Le forme sono quelle storiche (blocco Runic di Unicode, 16A0-16DF), senza i piedini
aggiunti in epoca moderna. Il caso è seminato dal nome: rilanciato, dà gli stessi file.

    python3 tools/ui/make_rune_glyphs.py
"""
import math
import pathlib
import random

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets/ui/runes"
WEIGHT = 11.5
TOP, BOTTOM, MID = 14, 114, 64

# Ogni segno è un elenco di tratti (x1, y1, x2, y2) su una tela 128x128.
GLYPHS = {
    "fehu": [(44, BOTTOM, 44, TOP), (44, 50, 88, 14), (44, 78, 88, 42)],
    "uruz": [(38, BOTTOM, 38, TOP), (38, 18, 88, 50), (88, 46, 88, BOTTOM)],
    "thurisaz": [(44, BOTTOM, 44, TOP), (44, 34, 84, 64), (84, 64, 44, 94)],
    "ansuz": [(44, BOTTOM, 44, TOP), (44, 16, 88, 50), (44, 46, 88, 80)],
    "raidho": [(40, BOTTOM, 40, TOP), (40, 16, 82, 38), (82, 38, 46, 64), (50, 60, 88, BOTTOM)],
    "kenaz": [(86, 24, 44, 64), (44, 64, 86, 104)],
    "gebo": [(26, 18, 102, 110), (102, 18, 26, 110)],
    "wunjo": [(44, BOTTOM, 44, TOP), (44, 16, 84, 42), (84, 42, 44, 68)],
    "hagalaz": [(36, BOTTOM, 36, TOP), (92, BOTTOM, 92, TOP), (36, 48, 92, 80)],
    "naudiz": [(64, BOTTOM, 64, TOP), (40, 46, 88, 78)],
    "isa": [(64, BOTTOM, 64, TOP)],
    "jera": [(66, 20, 36, 48), (36, 48, 66, 76), (62, 52, 92, 80), (92, 80, 62, 108)],
    "eihwaz": [(64, BOTTOM, 64, TOP), (64, 16, 92, 44), (64, 112, 36, 84)],
    "perthro": [(38, BOTTOM, 38, TOP), (38, 16, 64, 44), (64, 44, 92, 16), (38, 112, 64, 84), (64, 84, 92, 112)],
    "algiz": [(64, BOTTOM, 64, TOP), (64, 64, 30, 20), (64, 64, 98, 20)],
    "sowilo": [(86, 14, 44, 40), (44, 40, 84, 64), (84, 64, 44, 88), (44, 88, 86, 114)],
    "tiwaz": [(64, BOTTOM, 64, TOP), (64, 16, 32, 50), (64, 16, 96, 50)],
    "berkano": [(40, BOTTOM, 40, TOP), (40, 16, 86, 40), (86, 40, 42, 64), (42, 64, 86, 88), (86, 88, 40, 112)],
    "ehwaz": [(34, BOTTOM, 34, TOP), (94, BOTTOM, 94, TOP), (34, 16, 64, 46), (64, 46, 94, 16)],
    "mannaz": [(34, BOTTOM, 34, TOP), (94, BOTTOM, 94, TOP), (34, 16, 94, 62), (94, 16, 34, 62)],
    "laguz": [(48, BOTTOM, 48, TOP), (48, 16, 88, 50)],
    "ingwaz": [(64, 22, 102, 64), (102, 64, 64, 106), (64, 106, 26, 64), (26, 64, 64, 22)],
    "dagaz": [(28, BOTTOM, 28, TOP), (100, BOTTOM, 100, TOP), (28, 16, 100, 112), (100, 16, 28, 112)],
    "othala": [(64, 14, 34, 48), (64, 14, 94, 48), (34, 48, 98, 114), (94, 48, 30, 114)],
}


def stroke(rng: random.Random, x1: float, y1: float, x2: float, y2: float) -> str:
    """Un tratto come poligono: larghezza appena irregolare, punte tagliate di sbieco."""
    length = math.hypot(x2 - x1, y2 - y1)
    dx, dy = (x2 - x1) / length, (y2 - y1) / length
    nx, ny = -dy, dx
    half = WEIGHT / 2
    cut = lambda: rng.uniform(1.0, 4.0) * rng.choice((-1, 1))
    a, b = cut(), cut()
    side = lambda: half + rng.uniform(-0.7, 0.7)
    points = []
    for along, off in (
        (-1.5 + a / 2, half * 0.86), (length * 0.32, side()), (length * 0.7, side()), (length + 1.5 + b / 2, half * 0.86),
        (length + 1.5 - b / 2, -half * 0.86), (length * 0.64, -side()), (length * 0.28, -side()), (-1.5 - a / 2, -half * 0.86),
    ):
        points.append((x1 + dx * along + nx * off, y1 + dy * along + ny * off))
    return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in points) + "z"


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, strokes in GLYPHS.items():
        rng = random.Random(name)
        path = "".join(stroke(rng, *s) for s in strokes)
        (OUT / f"rune_{name}.svg").write_text(
            '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">'
            f'<path fill="#f2f2ee" d="{path}"/></svg>\n', encoding="utf-8")
    print(f"{len(GLYPHS)} segni in {OUT}")


if __name__ == "__main__":
    main()
