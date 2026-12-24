"""Roccia viva e pietre grezze (docs/dungeon.md → «Forme naturali»): il pavimento di lastre vecchie affondate nella terra, un tappeto solo
tagliato a caselle, le pareti di grandi pietre in piedi o di roccia che affiora, i pilastri senza capitello, i massi."""
from .core import *
from .shell import apron, blunt, clip, crest, foot, inset, lean_out, masonry

SIDE = 7               # caselle per lato del tappeto: dopo 14 m ricomincia da capo
SPAN = 2.0 * SIDE
BARE, SPARSE, FULL = range(3)
KEPT = {BARE: 0.22, SPARSE: 0.5, FULL: 0.94}      # quante lastre restano (nella terra nuda solo quelle che non escono dalla casella)


# --- pavimento ---------------------------------------------------------------------------------------------------------------------------

def ripple(x, y, seed):
    """Onde larghe che dopo SPAN metri tornano uguali, fra −1 e 1 circa."""
    k = TAU / SPAN
    return (math.sin(k * (2 * x + y) + seed) + math.sin(k * (3 * y - x) + seed * 2.3) + 0.7 * math.sin(k * (5 * x + 2 * y) + seed * 0.7)
            + 0.7 * math.sin(k * (4 * y - 6 * x) + seed * 1.9) + 0.4 * math.sin(k * (9 * x + 7 * y) + seed * 3.1)) / 2.6


def ground(x, y):
    """La terra battuta: gobbe basse, mai più di due dita."""
    return -0.021 + 0.013 * ripple(x, y, 1.0) + 0.006 * ripple(y * 2, x * 2, 4.0)


def slabs():
    """Le lastre di tutto il tappeto: (contorno, centro, posto in graduatoria). Grandi e piccole a chiazze, combaciano anche oltre il bordo."""
    rng.seed(4107)
    sites = []
    apart = lambda a, b: math.hypot((a[0] - b[0] + SPAN / 2) % SPAN - SPAN / 2, (a[1] - b[1] + SPAN / 2) % SPAN - SPAN / 2)
    for _ in range(30000):
        q = (rng.uniform(0, SPAN), rng.uniform(0, SPAN))
        r = 0.4 + 0.16 * (1 + ripple(*q, 7.0)) * rng.uniform(0.5, 1.6)
        if all(apart(q, s) > (r + s[2]) * 0.92 for s in sites):
            sites.append((*q, r))
    out = []
    for k, (x, y, r) in enumerate(sites):
        poly = [(-1.7, -1.7), (1.7, -1.7), (1.7, 1.7), (-1.7, 1.7)]
        for j, (u, v, s) in enumerate(sites):
            for dx in (-SPAN, 0, SPAN):
                for dy in (-SPAN, 0, SPAN):
                    a, b = u + dx - x, v + dy - y
                    far = a * a + b * b
                    if (j == k and far < 1e-6) or far > 9:
                        continue
                    poly = clip(poly, 2 * a, 2 * b, far + r * r - s * s)
                    if len(poly) < 3:
                        break
        if len(poly) >= 3:
            out.append(([(px + x, py + y) for px, py in poly], (x, y), 0.65 * rng.random() + 0.35 * (0.5 + 0.5 * ripple(x, y, 11.0))))
    order = sorted(q[2] for q in out)
    return [(poly, c, order.index(rank) / len(order)) for poly, c, rank in out]


def flagstone(p, poly):
    """Una lastra: consumata, un filo storta, coi bordi persi nella terra."""
    c = (sum(x for x, _ in poly) / len(poly), sum(y for _, y in poly) / len(poly))
    size = math.sqrt(max(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1])) / 2, 0.01))
    if size < 0.3:
        return
    low = rng.random() < 0.18
    outline = blunt(inset(poly, 0.03 + rng.uniform(0, 0.035)), 0.13)
    p.flag(outline, rng.uniform(-0.008, 0.006) - (0.012 if low else 0.0), tint=rng.random(), light=rng.uniform(0.9, 1.0), earth=0.24 if low else rng.choice((0, 0, 0, 0.12, 0.2)),
           rim=rng.uniform(0.34, 0.66), bevel=0.035 + 0.02 * size, sag=0.008 * size, tilt=(rng.uniform(-0.015, 0.015), rng.uniform(-0.015, 0.015)), foot=-0.05)


def carpet():
    """`ground_<quante lastre>_<colonna>_<riga>`: la riga cresce verso il sud del gioco (Blender −Y). Ogni lastra sta tutta nella casella del suo
    centro e c'è o manca a seconda di quella: caselle vicine combaciano comunque siano piene. Dalla terra nuda non sporge niente: può stare
    accanto a un canale o a una griglia."""
    all_slabs = slabs()
    for level, kept in KEPT.items():
        for i in range(SIDE):
            for j in range(SIDE):
                middle = Vector((2 * i + 1, 2 * (SIDE - 1 - j) + 1))
                p = Piece(f"ground_{level}_{i}_{j}", 0.5, ground=False)
                rows = []
                n = 4
                for b in range(n + 1):
                    row = []
                    for a in range(n + 1):
                        x, y = -1 + 2 * a / n, -1 + 2 * b / n
                        row.append(Vector((x, y, ground(middle.x + x, middle.y + y))))
                    rows.append(row)
                p.grid(rows, plain(1.0, 0.3, 0.95), raw=True)
                free = []
                for poly, c, rank in all_slabs:
                    if not (0 <= c[0] - middle.x + 1 < 2 and 0 <= c[1] - middle.y + 1 < 2):
                        continue
                    state = rng.getstate()
                    rng.seed(int(c[0] * 997) * 7919 + int(c[1] * 991))      # la stessa lastra è uguale in tutte e tre le versioni
                    inside = all(abs(x - middle.x) < 0.98 and abs(y - middle.y) < 0.98 for x, y in poly)
                    if rank < kept and (inside or level != BARE):
                        flagstone(p, [(x - middle.x, y - middle.y) for x, y in poly])
                    else:
                        free.append((c[0] - middle.x, c[1] - middle.y))
                    rng.setstate(state)
                for x, y in free:                     # dove manca una lastra: schegge piatte mezze sepolte, ogni tanto un sasso
                    a, r = rng.uniform(0, TAU), rng.uniform(0.0, 0.42)
                    x, y = x + math.cos(a) * r, y + math.sin(a) * r
                    if rng.random() < 0.24:
                        s = rng.uniform(0.12, 0.3)
                        p.crag((x, y, s * 0.12), (s * 1.4, s, s * 0.7), rot=a, cuts=1, planes=6, keep=SEEN + (BACK,), earth=rng.choice((0, 0.3)))
                    for _ in range(rng.choice((0, 1, 2))):
                        s = rng.uniform(0.07, 0.18)
                        b = rng.uniform(0, TAU)
                        p.rock((x + math.cos(b) * 0.3, y + math.sin(b) * 0.3, -0.018), (s * 1.5, s, s * 0.42), cuts=0, rough=0.2, rot=rng.uniform(0, 3), keep=SEEN + (BACK,))
                p.done(sharp=1.2, shade=0.5, reach=0.16)


def drains():
    # scolo: un pozzetto quadrato con la grata di ferro, rincalzato di pietre. Sta sopra una casella di terra nuda
    p = Piece("floor_drain", 0.5, ground=False)
    p.grid([[Vector((-0.5 + i, -0.5 + j, 0.006)) for i in (0, 1)] for j in (0, 1)], plain(0.03, 0.2, 1.0), raw=True)
    a = rng.uniform(0, 1)
    end = a + TAU
    while a < end - 0.2:
        b = min(a + rng.uniform(0.5, 0.95), end)
        if end - b < 0.3:
            b = end
        turns = [a + 0.03 + (b - a - 0.06) * t for t in (0, 0.5, 1)]
        near = [(math.cos(t) * 0.45 / max(abs(math.cos(t)), abs(math.sin(t))), math.sin(t) * 0.45 / max(abs(math.cos(t)), abs(math.sin(t)))) for t in turns]
        far = rng.uniform(0.74, 0.98)
        p.flag(blunt([(math.cos(t) * far * rng.uniform(0.94, 1.06), math.sin(t) * far * rng.uniform(0.94, 1.06)) for t in turns] + near[::-1], 0.06), rng.uniform(0.022, 0.05), tint=rng.random(),
               rim=0.3, bevel=0.03, tilt=(rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03)), foot=-0.05)
        a = b
    p.done(sharp=1.0, shade=0.4, reach=0.12)
    p = Piece("floor_bars", 0.5, ground=False)
    for i in range(5):
        p.block((-0.36 + 0.18 * i, 0, 0.028), (0.05, 1.0, 0.035), bevel=0.0, jitter=0.003, tint=0.5, keep=SEEN)
    for y in (-0.25, 0.25):
        p.block((0, y, 0.034), (1.0, 0.06, 0.035), bevel=0.0, jitter=0.003, tint=0.8, keep=SEEN + (BACK,))
    p.done(shade=0)


def decks():
    # lastre tagliate sul filo della casella: ponti di pietra e pianerottoli
    for k in range(2):
        p = Piece(f"deck_{k}", 0.5, ground=False)
        sites = []
        while len(sites) < 6:
            q = (rng.uniform(-0.9, 0.9), rng.uniform(-0.9, 0.9))
            if all(math.dist(q, s) > 0.62 for s in sites):
                sites.append(q)
        for i, (x, y) in enumerate(sites):
            poly = [(-1.04, -1.04), (1.04, -1.04), (1.04, 1.04), (-1.04, 1.04)]      # oltre il filo: a pari, fra una casella e l'altra restava una riga dritta
            for j, (u, v) in enumerate(sites):
                if j != i:
                    poly = clip(poly, 2 * (u - x), 2 * (v - y), u * u + v * v - x * x - y * y)
            flagstone(p, poly)
        p.grid([[Vector((-1 + i, -1 + j, -0.03)) for i in range(3)] for j in range(3)], plain(0.95, 0.3, 0.95), raw=True)
        p.done(sharp=1.2, shade=0.5, reach=0.16)


# --- pareti ------------------------------------------------------------------------------------------------------------------------------

def scree(p, count, x=0.95, deep=0.42, size=(0.16, 0.5)):
    """Massi e schegge ai piedi: la parete non finisce con una riga."""
    for _ in range(count):
        s = rng.uniform(*size)
        d = rng.uniform(0.0, deep) * (1.0 - 0.45 * s / size[1])
        p.crag((rng.uniform(-x, x), -d, s * 0.2), (s * rng.uniform(1.0, 1.5), s, s * rng.uniform(0.7, 1.0)), rot=rng.uniform(0, 3), cuts=1, planes=6, keep=SEEN, earth=rng.choice((0, 0, 0.3)))


def backing(p, light=0.55):
    """La terra dietro le pietre: nessun buco sul nero."""
    p.grid([[Vector((x, 0.16 - (lean_out(z) if z > 2 else 0), z)) for x in (-1, 0, 1)] for z in (0.0, 0.9, 1.8, WALL_H)], plain(light, 0.3, 0.9))


def verges():
    # bordo basso verso la camera (il muro intero nasconderebbe il PG): massi di ogni misura, e terra che scende nel buio
    for k in range(3):
        p = Piece(f"verge_{k}", 0.5)
        x = -1.05
        while x < 0.9:
            w = rng.uniform(0.28, 0.9)
            h = min(w * rng.uniform(0.4, 0.7), 0.42)
            p.crag((x + w / 2, 0.2 + rng.uniform(-0.1, 0.08), h * 0.26), (w * 1.12, rng.uniform(0.44, 0.7), h), rot=rng.uniform(-0.35, 0.35), lean=(rng.uniform(-0.1, 0.1), rng.uniform(-0.12, 0.12)),
                   cuts=2 if w > 0.6 else 1, planes=9, keep=(UP, FRONT, BACK), light=0.95, earth=rng.choice((0, 0, 0.3)))
            x += w * rng.uniform(0.85, 1.05)
        apron(p, -1, 1, 0.16, 1.5, 0.2)
        for y in (0.6, 0.85, -0.16, -0.3):
            s = rng.uniform(0.12, 0.3)
            p.crag((rng.uniform(-0.85, 0.85), y + rng.uniform(-0.1, 0.1), s * 0.2 + (0.04 if y > 0 else 0.0)), (s * 1.3, s, s * 0.8), rot=rng.uniform(0, 3), cuts=1, planes=6, keep=(UP, FRONT, BACK),
                   light=1.0 if y < 0 else 0.6)
        p.done(sharp=0.62)


def spurs():
    # dove un blocco di roccia finisce verso nord la parete scende a massi, ripida quanto lo sguardo della camera: di quello che c'è dietro
    # non copre niente. `l`: il nord è a sinistra di chi la guarda, `r`: a destra
    for name, north in (("l", -1), ("r", 1)):
        for k in range(2):
            p = Piece(f"wall_spur_{name}_{k}", 0.5)
            far = lambda c: 1.0 - 0.75 * min(max((c.y - 0.55) / 0.9, 0.0), 1.0)          # alle spalle si perde nel buio della collina
            for d, y, w, h in ((0.2, 0.2, 0.75, 0.42), (0.68, 0.24, 0.85, 0.92), (1.2, 0.22, 0.9, 1.5), (1.78, 0.24, 0.95, 2.15), (0.75, 0.85, 0.9, 0.5), (1.35, 0.9, 1.0, 1.0), (1.85, 0.95, 0.95, 1.55)):
                x = north * (1.0 - d) + rng.uniform(-0.06, 0.06)
                y += rng.uniform(-0.06, 0.08)
                z = 0.0
                while z < h - 0.2:                    # uno o più massi, uno sull'altro
                    t = min(rng.uniform(0.55, 1.0), h - z)
                    p.crag((x + rng.uniform(-0.05, 0.05), y + z * 0.06, z + t / 2 - 0.03), (w * rng.uniform(0.92, 1.12), rng.uniform(0.78, 0.98), t * 1.2), rot=rng.uniform(-0.5, 0.5),
                           lean=(rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12)), cuts=2, planes=12, bite=0.3, square=0.62, keep=SEEN + (BACK,), light=far, earth=rng.choice((0, 0, 0.2)))
                    z += t
            foot(p, -1, 1)
            scree(p, 4)
            apron(p, -1, 1, 0.3, 1.6, 0.1)
            p.done(sharp=0.62, shade=0.35, reach=0.3)


def uprights():
    # ortostati: pietre alte quanto un uomo piantate in fila, e sopra il muro a secco che le chiude
    for k, row in enumerate((((-0.62, 0.94, 1.92, 0.05), (0.42, 1.2, 1.66, -0.04)), ((-0.7, 0.78, 1.6, -0.06), (0.06, 0.86, 2.06, 0.03), (0.78, 0.7, 1.74, 0.07)),
                             ((-0.4, 1.34, 1.78, 0.03), (0.68, 0.86, 2.0, -0.05)))):
        p = Piece(f"wall_upright_{k}")
        for x, w, h, lean in row:
            p.crag((x, 0.17 + rng.uniform(-0.05, 0.03), h / 2 - 0.06), (w * 1.05, rng.uniform(0.6, 0.76), h + 0.14), rot=rng.uniform(-0.08, 0.08), lean=(rng.uniform(-0.05, 0.02), lean), cuts=3, planes=11,
                 bite=0.17, square=0.74, earth=rng.choice((0, 0, 0.15)))
        masonry(p, -1, 1, 1.72, WALL_H, base=False, size=0.3)
        for a, b in zip(row, row[1:]):                # zeppe fra una pietra e l'altra
            x = (a[0] + a[1] / 2 + b[0] - b[1] / 2) / 2
            for z in (0.24, 0.62, 1.0, 1.38):
                s = rng.uniform(0.2, 0.32)
                p.crag((x + rng.uniform(-0.05, 0.05), 0.06, z), (s * 1.2, s, s), rot=rng.uniform(0, 3), cuts=1, planes=5, keep=SEEN)
        backing(p)
        foot(p, -1, 1)
        scree(p, 3, size=(0.14, 0.34))
        crest(p, -1, 1)
        p.done(sharp=0.62, shade=0.8, reach=0.4)


def outcrops():
    # la roccia della collina che affiora: bancate storte, che passano anche nella casella accanto
    for k, banks in enumerate((((-0.55, 0.5, 1.5, 1.25, 0.10), (0.62, 0.62, 1.3, 1.5, -0.08), (-0.35, 1.55, 1.35, 1.15, 0.14), (0.7, 1.9, 1.1, 1.1, 0.0), (-0.9, 2.25, 0.8, 0.8, -0.1)),
                               ((0.4, 0.42, 1.7, 1.05, -0.12), (-0.72, 0.7, 1.05, 1.6, 0.06), (0.15, 1.35, 1.5, 1.1, -0.1), (-0.6, 2.0, 1.2, 1.0, 0.1), (0.72, 2.1, 1.0, 0.95, -0.04)),
                               ((-0.2, 0.66, 1.25, 1.65, 0.02), (0.8, 0.45, 0.95, 1.15, -0.14), (-0.95, 0.4, 0.8, 1.0, 0.12), (0.45, 1.75, 1.45, 1.15, 0.08), (-0.6, 1.95, 1.3, 1.1, -0.06)))):
        p = Piece(f"wall_rock_{k}")
        for x, z, w, h, tilt in banks:
            p.crag((x, 0.26 - lean_out(z) * 0.7 + rng.uniform(-0.1, 0.06), z), (w, rng.uniform(0.8, 1.05), h), rot=rng.uniform(-0.18, 0.18), lean=(rng.uniform(-0.1, 0.1), tilt), cuts=3, planes=13, bite=0.3,
                 square=0.62, earth=rng.choice((0, 0, 0.2)))
        backing(p)
        foot(p, -1, 1)
        scree(p, 4)
        crest(p, -1, 1)
        p.done(sharp=0.62, shade=0.8, reach=0.45)


# --- pilastri ----------------------------------------------------------------------------------------------------------------------------

def fade(c, z0=1.5, z1=2.6):
    """Verso l'alto la luce dei fuochi arriva meno. Mai nero: contro il pavimento chiaro una cima nera sembra un buco."""
    return 1.0 - 0.6 * min(max((c.z - z0) / (z1 - z0), 0.0), 1.0)


def columns():
    # colonna di roccia rimasta in piedi quando hanno scavato la stanza: larga al piede, spezzata in cima
    for k in range(2):
        p = Piece(f"pillar_rock_{k}")
        a = rng.uniform(0, TAU)
        for z, w, h in ((0.32, 1.2, 0.95), (0.92, 0.94, 0.98), (1.5, 0.8, 0.92), (2.02, 0.74, 0.86), (2.42, 0.58, 0.6)):
            a += rng.uniform(0.6, 1.5)
            p.crag((rng.uniform(-0.06, 0.06), rng.uniform(-0.06, 0.06), z), (w * rng.uniform(0.94, 1.1), w * rng.uniform(0.86, 1.0), h), rot=a, lean=(rng.uniform(-0.09, 0.09), rng.uniform(-0.09, 0.09)),
                 cuts=2, planes=12, bite=0.3, square=0.6, keep=SEEN + (BACK,), light=fade)
        for i in range(5):
            b, s = i * 1.3 + rng.uniform(-0.3, 0.3), rng.uniform(0.18, 0.42)
            p.crag((math.cos(b) * 0.62, math.sin(b) * 0.62, s * 0.18), (s * 1.3, s, s * 0.85), rot=b, cuts=1, planes=6, keep=SEEN + (BACK,), earth=rng.choice((0, 0.3)))
        p.done(sharp=0.62)

    # pila di massi, come i pilastri dei tumuli veri: a secco, uno sull'altro
    for k in range(2):
        p = Piece(f"pillar_stack_{k}")
        z, i = 0.0, 0
        while z < 2.35:
            h = rng.uniform(0.34, 0.56)
            w = 1.02 - 0.42 * min(z / 2.6, 1.0) + rng.uniform(-0.05, 0.08)
            turn = rng.uniform(0, 3)
            if i % 3 == 1:                            # ogni tanto due pietre affiancate
                for s in (-1, 1):
                    p.crag((math.cos(turn) * s * w * 0.27, math.sin(turn) * s * w * 0.27, z + h / 2), (w * 0.56, w * 0.88, h * 1.12), rot=turn, cuts=1, planes=8, square=0.72, bite=0.2,
                         keep=SEEN + (BACK,), light=fade)
            else:
                p.crag((rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04), z + h / 2), (w, w * 0.92, h * 1.14), rot=turn, cuts=2, planes=10, square=0.72, bite=0.2, keep=SEEN + (BACK,), light=fade)
            z += h
            i += 1
        for i in range(4):
            b, s = i * 1.6 + rng.uniform(-0.3, 0.3), rng.uniform(0.16, 0.34)
            p.crag((math.cos(b) * 0.6, math.sin(b) * 0.6, s * 0.18), (s * 1.3, s, s * 0.85), rot=b, cuts=1, planes=6, keep=SEEN + (BACK,), earth=rng.choice((0, 0.3)))
        p.done(sharp=0.62)

    # pietra fitta: un lastrone solo, alto fino al buio, rincalzato di sassi; davanti è spianato, ci sta la fascia scolpita
    p = Piece("pillar_stone")
    p.crag((0, 0, 1.28), (0.86, 0.6, 2.86), lean=(-0.03, 0.03), cuts=3, planes=9, bite=0.14, square=0.82, tint=0.75, keep=SEEN + (BACK,), light=fade)
    for i in range(8):
        b, s = i * TAU / 8 + rng.uniform(-0.2, 0.2), rng.uniform(0.22, 0.42)
        p.crag((math.cos(b) * 0.5, math.sin(b) * 0.4, s * 0.2), (s * 1.3, s, s * 0.9), rot=b, cuts=1, planes=6, keep=SEEN + (BACK,), earth=rng.choice((0, 0.3)))
    p.done(sharp=0.62)

    # rotti: il moncone e quello che ne è caduto
    for name, height in (("pillar_broken", 0.95), ("pillar_low", 1.25)):
        p = Piece(name)
        z, i = 0.0, 0
        while z < height:
            h = rng.uniform(0.36, 0.52)
            w = 0.98 - 0.1 * z
            p.crag((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), z + h / 2), (w, w * 0.92, h * 1.14), rot=rng.uniform(0, 3), cuts=2, planes=11, square=0.68, bite=0.26, keep=SEEN + (BACK,))
            z += h
        p.crag((0.12, 0.06, z + 0.06), (0.5, 0.42, 0.3), rot=0.7, lean=(0.2, 0.1), cuts=1, planes=7, keep=SEEN + (BACK,))
        for a, r, s in ((0.4, 0.82, 0.44), (2.1, 0.76, 0.3), (4.0, 0.84, 0.5), (5.2, 0.72, 0.26)):
            p.crag((math.cos(a) * r, math.sin(a) * r, s * 0.24), (s * 1.35, s, s * 0.85), rot=a * 1.7, cuts=1, planes=7, keep=SEEN + (BACK,), earth=rng.choice((0, 0.25)))
        p.done(sharp=0.62)


def boulders():
    # massi sparsi, per rompere la riga fra pavimento e parete (origine al centro)
    for k, (s, more) in enumerate(((0.95, 4), (0.7, 5), (1.2, 3))):
        p = Piece(f"boulder_{k}")
        p.crag((0, 0, s * 0.22), (s * 1.15, s * 0.9, s * 0.82), rot=rng.uniform(0, 3), lean=(rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2)), cuts=3, planes=14, bite=0.32, keep=SEEN + (BACK,))
        for i in range(more):
            a, t = i * TAU / more + rng.uniform(-0.4, 0.4), rng.uniform(0.14, 0.36)
            r = s * 0.5 + t * 0.4
            p.crag((math.cos(a) * r, math.sin(a) * r, t * 0.16), (t * 1.3, t, t * 0.8), rot=a, cuts=1, planes=6, keep=SEEN + (BACK,), earth=rng.choice((0, 0.3)))
        p.done(sharp=0.62)


def build():
    carpet()
    drains()
    decks()
    verges()
    spurs()
    uprights()
    outcrops()
    columns()
    boulders()
