"""Il taglio: legno fresco dipinto, cima del ceppo e fondo del tronco che cade. Tutto nel verso del taglio: +x = da dove arriva
l'accetta, z in su; lo shader (o il nodo) lo gira verso chi taglia.
  paint_cut() texture 256x256: in alto a sinistra la testa del tronco, in alto a destra la faccia dell'accetta (v 0 = in fondo alla
  tacca, .5 = verso la corteccia), sotto le fibre strappate (in verticale) · top() cima del ceppo · butt() fondo del troncone.
Ogni specie passa il raggio del suo tronco alla tacca e i colori del suo legno (chiaro, caldo, scuro, orlo)."""
import math
import numpy as np
from PIL import Image
import trunk
from trunk import rgb, step, blur, unit
YC, HALF, DEEP = .68, .12, .235            # mezzeria della tacca, mezza apertura, profondita' all'ultimo colpo (diametro .378)
R = .190
WOOD = ("bd8c55", "9c6a3a", "633d22", "2c1e15")

def paint_cut(wood=WOOD, S=512, out=256):
    r = np.random.default_rng(9); H = S // 2; img = np.zeros((S, S, 3)); N = lambda s, h, w, wrap=(True, True): (lambda q: q / q.std())(blur(r.normal(size=(h, w)), s, wrap))
    light, warm, dark, rim = map(rgb, wood)
    # testa: anelli che non sono cerchi, cuore scuro, alburno chiaro, crepe a raggiera
    y, x = np.mgrid[0:H, 0:H] / H - .5; a = np.arctan2(y, x); q = np.hypot(x + .02, y - .015) / .47 * (1 + .035 * np.sin(3 * a + 1) + .02 * np.sin(7 * a)); n = N(7, H, H) * .010 + N(2.5, H, H) * .004
    ring = .5 + .5 * np.cos((q + n) * 2 * math.pi * 8.5); ring = ring ** 2.2; c = light * step(.25, .75, q)[..., None] + warm * (1 - step(.25, .75, q))[..., None]; c = c * (1 - .42 * ring[..., None] * np.array([.7, .95, 1.0])) + dark * (.12 * ring)[..., None]
    crack = sum(np.exp(-(np.abs((a - g + math.pi) % (2 * math.pi) - math.pi) * np.maximum(q, .05) / .012) ** 2) * step(.10, .22, q) * step(e, e - .15, q) for g, e in ((.5, .95), (2.0, .7), (3.6, .9), (4.9, .6), (5.7, .85))); c = c * (1 - .55 * np.clip(crack, 0, 1))[..., None]
    c = c * (1 + .05 * N(1.2, H, H))[..., None]; bark = step(.945, .975, q); img[:H, :H] = c * (1 - bark)[..., None] + rim * bark[..., None]
    # faccia dell'accetta: tre o quattro colpi, ognuno una faccetta col suo tono e il bordo sbrecciato; la vena corre obliqua
    y, x = np.mgrid[0:H, 0:H] / H; w = x + .05 * np.sin(y * 9) + N(10, H, H) * .012; b = np.full((H, H), .96); edge = np.zeros((H, H))
    for k, e in enumerate((.0, .27, .52, .78, 1.01)): m = step(e - .012, e + .012, w); b = b * (1 - m) + m * (.90 + .20 * r.random()) ; edge = np.maximum(edge, np.exp(-((w - e) / .014) ** 2))
    vein = .5 + .5 * np.cos((y * 5.0 + x * 1.1 + N(12, H, H) * .05) * 2 * math.pi); grain = blur(r.normal(size=(H, H // 8 + 1)).repeat(8, 1)[:, :H], 1.0, (True, True)); grain /= grain.std()
    c = (light * (.62 + .38 * step(.0, .5, y))[..., None] + warm * (.38 * (1 - step(.0, .5, y)))[..., None]) * b[..., None]; c = c * (1 - .16 * vein ** 2 + .045 * grain)[..., None]; c = c * (1 - .08 * edge)[..., None] * (1 + .10 * np.sin(y * 21 + 2.2 * np.sin(x * 7) + b * 40))[..., None]
    c = c * (.58 + .42 * step(-.02, .20, y))[..., None]; bast = step(.90, .965, y + N(5, H, H) * .012); img[:H, H:] = c * (1 - bast)[..., None] + (rim * 1.25) * bast[..., None]      # in fondo alla tacca c'e' ombra, al bordo la corteccia
    # fibre strappate
    f = blur(r.normal(size=(1, S)), .9, (True, True)) + .6 * blur(r.normal(size=(1, S)), 4, (True, True)); f = f / f.std(); f = np.repeat(f, H, 0); shift = (N(26, H, S) * 5).astype(int); f = f[np.arange(H)[:, None], (np.arange(S)[None] + shift) % S]
    f = f + .45 * N(1.0, H, S) * .5; k = np.clip(.5 + .30 * f, 0, 1); c = warm[None, None] * .80 * (1 - k)[..., None] + light * 1.12 * k[..., None]; c = c * (.62 + .38 * step(1.0, .35, np.mgrid[0:H, 0:S][0] / H))[..., None]; img[H:] = c
    return Image.fromarray((img.clip(0, 1) * 255).round().astype(np.uint8)).resize((out, out), Image.BOX)

rim_up = lambda x, k=1.0: HALF * (max(x / k - R + DEEP, 0) / DEEP) ** .85      # quanto il bordo della corteccia si allontana dal fondo della tacca
torn = lambda a: .020 + .013 * math.sin(5 * a + 1.3)                        # …e quanto e' mosso dall'altra parte, dove si strappa

class Part:
    """punti, normali, uv, che cosa e' (2 = corteccia, 3 = legno tagliato), luce, peso del suolo, facce"""
    def __init__(s): s.p, s.uv, s.kind, s.light, s.soil, s.f, s.n = [], [], [], [], [], [], []
    def add(s, p, uv, kind, light, faces, soil=0.0, n=None, sky=0.0):
        """facce piatte se non si danno le normali: ogni triangolo i suoi punti, il taglio resta netto"""
        p = np.asarray(p, float); light = np.broadcast_to(light, len(p)); soil = np.broadcast_to(soil, len(p))
        if n is not None: b = len(s.p); s.p += list(p); s.n += list(n); s.uv += list(uv); s.kind += [kind] * len(p); s.light += list(light); s.soil += list(soil); s.f += [[b + i for i in t] for t in faces]; return
        for t in faces:
            b = len(s.p); q = p[list(t)]; m = unit(unit(np.cross(q[1] - q[0], q[2] - q[0])) + [0, 0, sky]); s.p += list(q); s.n += [m] * 3; s.uv += [uv[i] for i in t]; s.kind += [kind] * 3; s.light += [light[i] for i in t]; s.soil += [soil[i] for i in t]; s.f.append([b, b + 1, b + 2])

def strip(a, b, flip=False):
    """due file di indici lunghe uguali -> facce"""
    f = [t for i in range(len(a) - 1) for t in ([a[i], a[i + 1], b[i + 1]], [a[i], b[i + 1], b[i]])]; return [t[::-1] for t in f] if flip else f

def plug(P, line, up, k=1.0):
    """anello scuro nascosto appena dentro la corteccia, sotto tutto il bordo: se fra legno e corteccia resta un filo non si vede attraverso il tronco"""
    n = len(line); a = [math.atan2(q[1], q[0]) for q in line]; at = lambda r, d: [np.array([r * math.cos(t), r * math.sin(t), q[2] - up * d]) for t, q in zip(a, line)]
    pts = list(line) + at(.181 * k, .010) + at(.172 * k, .060); P.add(pts, [(.008, .008)] * len(pts), 3, .55, strip(range(n), range(n, 2 * n), up > 0) + strip(range(n, 2 * n), range(2 * n, 3 * n), up > 0))

def rough(up, seed, girth=R):
    """la rottura, uguale sopra e sotto: `up` = 1 cima del ceppo, -1 fondo del troncone; `girth` = raggio del tronco li'"""
    r = np.random.default_rng(seed); P = Part(); K = girth / R; XA = (R - DEEP) * K; rad = R * 1.025 * K; ac = math.acos(XA / rad); A = np.linspace(-ac, ac, 8); L = np.linspace(-1, 1, 8) * rad * math.sin(ac)
    # faccia dell'accetta: dal bordo della corteccia al fondo della tacca, incavata al centro
    edge = [np.array([rad * math.cos(a), rad * math.sin(a), YC - up * rim_up(R * K * math.cos(a), K)]) for a in A]; apex = [np.array([XA + (r.uniform(-.010, .014) if 0 < i < 7 else 0), y, YC + (up * r.uniform(-.006, .008) if 0 < i < 7 else 0)]) for i, y in enumerate(L)]
    mid = [(e + q) / 2 - np.array([0, 0, up * .013 * (1 - (y / rad) ** 2)]) for e, q, y in zip(edge, apex, L)]; u = lambda y: .5 + .5 * (y / rad * .5 + .5) * .985 + .005; pts = edge + mid + apex; uv = [(u(p[1]), .488) for p in edge] + [(u(p[1]), .27) for p in mid] + [(u(p[1]), .02) for p in apex]; n = len(edge)
    P.add(pts, uv, 3, [.98] * n + [.94] * n + [.74] * n, strip(range(n), range(n, 2 * n), up < 0) + strip(range(n, 2 * n), range(2 * n, 3 * n), up < 0))
    # legno strappato: una conca bassa fra il fondo della tacca e la corteccia dall'altra parte
    B = np.linspace(ac, 2 * math.pi - ac, 8)[::-1]; far = [np.array([rad * math.cos(a), rad * math.sin(a), YC + up * torn(a)]) for a in B]; inner = [(e * .52 + q * .48) + np.array([0, 0, up * r.uniform(-.018, .030)]) for e, q in zip(far, apex)]
    for i in (0, -1): far[i] = apex[i] + [-.001, 0, 0]
    pts = apex + inner + far; uv = [(.25 + p[0] / rad * .235, .25 + p[1] / rad * .235) for p in pts]; P.add(pts, uv, 3, [.70] * n + [.62] * n + [.80] * n, strip(range(n), range(n, 2 * n), up < 0) + strip(range(n, 2 * n), range(2 * n, 3 * n), up < 0))
    plug(P, edge, up, K); plug(P, far[::-1], up, K)
    # schegge: lame piatte lungo la fibra, con la punta di sbieco; alte sul filo della tacca, dove il legno ha tirato, basse verso la corteccia
    row = [(q, y) for q, m in ((.02, 10), (.24, 8), (.58, 6)) for y in np.linspace(-.90, .90, round(m * K))]
    for q, y in row:
        y = (y + r.normal(0, .06)) * rad * (1 - .06 * q); x0 = -math.sqrt(max(rad ** 2 - y ** 2, 1e-4)) + .014; x = max(XA - .004 + (x0 - XA) * min(max(q + r.normal(0, .06), 0), 1), x0)
        h = (.175 - .110 * q) * r.uniform(.35, 1.15) * (1 - .55 * abs(y / rad) ** 2.4); w = r.uniform(.011, .025); th = r.uniform(.005, .009); g = r.normal(0, .30) + .5 * y / rad; lean = np.array([r.uniform(-.20, .04), r.uniform(-.12, .12)]) * h
        d, e = np.array([math.cos(g), math.sin(g)]), np.array([-math.sin(g), math.cos(g)]); o = np.array([x, y]); base = [o + e * w, o + d * th, o - e * w, o - d * th]; s = r.choice([-1, 1]); hm = h * r.uniform(.50, .72)
        low = [np.array([*b, YC - up * .024]) for b in base]; ce = o + lean * .5; mid = [np.array([*(ce + (b - o) * k), YC + up * (hm + z)]) for b, k, z in zip(base, (.92, .85, .80, .85), (s * .020, 0, -s * .020, 0))]; tip = np.array([*(o + lean + e * w * s * r.uniform(.25, .75)), YC + up * h]); u0 = r.uniform(0, .85)
        P.add(low + [low[0]] + mid + [mid[0]] + [tip], [(u0 + i * .030, .99) for i in range(5)] + [(u0 + i * .030, .70) for i in range(5)] + [(u0 + .06, .53)], 3, [.50] * 5 + [.98] * 5 + [1.0], sky=.9 * up, faces=strip(range(5), range(5, 10), up < 0) + [([5 + i, 6 + i, 10] if up > 0 else [6 + i, 5 + i, 10]) for i in range(4)])
    return P

def top(girth=R, seed=4):
    P = rough(1, seed, girth); r = np.random.default_rng(seed + 50)
    for k in range(16):                                          # trucioli ai piedi, dalla parte del taglio
        a = r.normal(0, .62); d = .34 + .62 * r.random() ** 1.3; c = np.array([d * math.cos(a), d * math.sin(a), .020]); g = r.uniform(0, 6.28); l, w = r.uniform(.020, .046), r.uniform(.009, .019); e, f = np.array([math.cos(g), math.sin(g), 0]), np.array([-math.sin(g), math.cos(g), 0]); t = r.uniform(-.012, .016)
        pts = [c - e * l - f * w * .7, c - e * l * .2 + f * w * 1.1 + [0, 0, .012 + t], c + e * l + f * w * .2, c + e * l * .1 - f * w + [0, 0, .006]]; u0, v0 = .52 + .30 * r.random(), .10 + .25 * r.random(); P.add(pts, [(u0, v0), (u0 + .06, v0 + .06), (u0 + .12, v0), (u0 + .06, v0 - .05)], 3, .95, [[0, 3, 2], [0, 2, 1]], soil=1.0)
    return P

def butt(girth=R, seed=4):
    """fondo del tronco che cade: stessa rottura vista da sotto; il suo zero e' il piede dell'albero, come per l'albero"""
    return rough(-1, seed + 1, girth)

if __name__ == "__main__":
    paint_cut().save("cut.png"); paint_cut(S=1024, out=1024).save("cut_view.png"); print("CIMA tris", len(top().f), "TRONCONE tris", len(butt().f))
