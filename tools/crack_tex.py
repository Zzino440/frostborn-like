"""La terra che si apre degli avvisi di colpo pesante (telegraph.gdshader, docs/combat.md → «Schianti»), da zero e senza giunte:
rosso = distanza dalla crepa più vicina, verde = dalle fessure sottili che ne partono, blu = grana (bordi rotti, crepe più larghe e più
strette). Distanze in metri diviso REACH: 0 sulla crepa, 1 lontano.
Uso: python tools/crack_tex.py assets/environment/ground/ground_cracks_v01.png [seme]"""
import sys

import numpy as np
from PIL import Image

SIZE = 512              # pixel
TILE = 6.0              # metri coperti (telegraph.gdshader → TILE)
REACH = 0.3             # metri: la distanza che vale 1
PLATES = 8              # zolle per lato
FINE = 21               # zollette per lato, da cui le fessure
LOOSE = 1.7             # quanto le zolle sono sparse a caso: 0 = una griglia, sopra 1 ce n'è di grandi e di piccole
SHUT = 0.042            # metri: quanto si può chiudere un taglio rispetto agli altri


def noise(rng, cells, octaves=4):
    """Rumore morbido che si ripete ai bordi, 0–1."""
    out = np.zeros((SIZE, SIZE))
    total = 0.0
    for o in range(octaves):
        n = cells * 2 ** o
        grid = rng.random((n, n))
        t = np.arange(SIZE) / SIZE * n
        i = t.astype(int)
        f = t - i
        f = f * f * (3 - 2 * f)
        j = (i + 1) % n
        rows = grid[i % n][:, i % n] * (1 - f) + grid[i % n][:, j] * f
        below = grid[j][:, i % n] * (1 - f) + grid[j][:, j] * f
        out += (rows * (1 - f[:, None]) + below * f[:, None]) * 0.55 ** o
        total += 0.55 ** o
    return out / total


def stretch(a, low=2, high=98):
    lo, hi = np.percentile(a, [low, high])
    return np.clip((a - lo) / (hi - lo), 0, 1)


def seams(rng, cells, bend_x, bend_y, loose, shut=0.0):
    """Metri dal confine fra una zolla e l'altra (Voronoi che si ripete), con le coordinate storte da `bend`. `shut`: ogni confine si apre a
    modo suo, da tutto a questi metri in meno (un taglio più largo, uno sottile, uno che non c'è): se no è un nido d'ape."""
    seeds = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells), indexing="xy"), -1) + 0.5 + (rng.random((cells, cells, 2)) - 0.5) * loose) / cells
    seeds = seeds.reshape(-1, 2)
    own = rng.random((len(seeds), len(seeds)))
    own = np.triu(own) + np.triu(own, 1).T                      # lo stesso da una parte e dall'altra del taglio
    own = np.clip((own - 0.22) / 0.78, 0, 1) ** 1.3 * shut
    around = np.array([[x, y] for x in (-1, 0, 1) for y in (-1, 0, 1)])
    every = (seeds[:, None] + around[None]).reshape(-1, 2)
    which = np.repeat(np.arange(len(seeds)), len(around))
    close = np.all((every > -0.3) & (every < 1.3), axis=1)
    every, which = every[close], which[close]
    t = (np.arange(SIZE) + 0.5) / SIZE
    x, y = np.meshgrid(t, t, indexing="xy")
    p = np.stack([x + bend_x, y + bend_y], -1).reshape(-1, 2)
    p = p % 1.0
    out = np.empty(len(p))
    for a in range(0, len(p), 4096):                            # poche righe alla volta: bastano le zolle lì attorno
        q = p[a:a + 4096]
        here = (every[:, 1] > q[:, 1].min() - 0.3) & (every[:, 1] < q[:, 1].max() + 0.3)
        some, whose = every[here], which[here]
        row = np.arange(len(q))
        near = np.linalg.norm(q[:, None] - some[None], axis=2).argmin(1)
        mine = some[near]
        way = some[None] - mine[:, None]
        length = np.linalg.norm(way, axis=2)
        length[row, near] = np.inf
        along = np.einsum("ijk,ijk->ij", (mine[:, None] + some[None]) / 2 - q[:, None], way) / length
        along[row, near] = np.inf
        out[a:a + 4096] = (along + own[whose[near]][:, whose] / TILE).min(1)
    return out.reshape(SIZE, SIZE) * TILE


def main(path, seed=7):
    rng = np.random.default_rng(seed)
    bend = [(noise(rng, 7, 4) - 0.5) * 0.055 for _ in range(2)]     # le crepe non corrono dritte
    shake = [(noise(rng, 40, 2) - 0.5) * 0.012 for _ in range(2)]
    main_seams = seams(rng, PLATES, bend[0] + shake[0], bend[1] + shake[1], LOOSE, SHUT)
    fine_seams = seams(rng, FINE, bend[1] + shake[1], bend[0] + shake[0], 0.95)
    grain = stretch(noise(rng, 24, 4))
    # le fessure vivono solo a chiazze e vicino alle crepe grandi: lontano si perdono
    where = stretch(noise(rng, 9, 2))
    fine = fine_seams + np.clip((main_seams - 0.16) / 0.2, 0, 1) * 0.2 + np.clip(where - 0.45, 0, 1) * 0.5
    out = np.stack([np.clip(main_seams / REACH, 0, 1), np.clip(fine / REACH, 0, 1), grain], -1)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGB").save(path, optimize=True)
    print(path, "zolle larghe circa %.2f m" % (TILE / PLATES))


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 7)
