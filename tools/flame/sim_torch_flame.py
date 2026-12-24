"""Simula in 3D il fuoco di una torcia, o quello largo di un falò (`--shape pyre`), e lo cuoce in un atlante a fotogrammi (docs/dungeon.md →
«Fiamme simulate»).

Solo numpy e pillow. Uso:
  python3 tools/flame/sim_torch_flame.py --out assets/environment/barrow/barrow_flame_sheet_v01.png [--n 56] [--seed 7] [--keep sim.npz]
  python3 tools/flame/sim_torch_flame.py --from sim.npz --out ...        (rifà solo l'atlante, senza simulare)
  python3 tools/flame/sim_torch_flame.py --shape pyre --seed 12 --out assets/environment/fire/fire_pyre_sheet_v01.png   (focolare e bivacchi:
                                                                         6 × 5 fotogrammi da 170 × 204)

Cosa simula: gas con velocità, combustibile, temperatura e fuliggine su una griglia n × n × 2,25n attorno alla testa della torcia (un
solido). Il combustibile esce dalla legna a chiazze, brucia prima ai bordi dove trova l'aria, scalda e fa salire il gas; la fuliggine calda
è la luce gialla, quella fredda è il fumo. Spinta verso l'alto, vortici rinforzati, pressione risolta con la trasformata di Fourier.

Gira senza salto: tutto quello che alimenta il fuoco (chiazze, soffi) si ripete ogni LOOP secondi. Il gas resta nel riquadro meno di un
secondo, quindi dopo due giri di rodaggio il fuoco ripete sé stesso; quel poco che resta si chiude sfumando gli ultimi fotogrammi.

Poi ogni riga dell'immagine si stringe salendo (`taper`) e le punte si consumano: la torcia è lingue, non una colonna. Griglia 56: più fitta il
fuoco si arriccia e da lontano le lingue si perdono.

Atlante 1024 × 1024, 8 × 4 fotogrammi da 128 × 256, 15 al secondo, visti con l'inclinazione PITCH:
  A = calore (quanta fuliggine calda attraversa lo sguardo: lo shader ne fa il colore), B = fumo freddo,
  R, G = moto verso il fotogramma dopo, ±MOVE larghezze di fotogramma (0,5 = fermo; G verso l'alto). Il calore sta in A perché nei formati
  compressi del telefono (ETC2, ASTC) l'alfa ha i suoi bit e resta pulito.
"""
import argparse, sys, time
import numpy as np
from PIL import Image

FPS = 15.0
PITCH = np.radians(32.0)          # meno dei 50° della camera: la fiamma resta slanciata ma si vede che avvolge la testa
MOVE = 0.32
SUB = 4                           # passi di simulazione per fotogramma
F32 = np.float32
# Le due forme. TOP, WIDE, SLIM: la riga del piede nel fotogramma (0–1) e quanto si stringe da lì alla cima; FOOT: altezza del centro della legna
# nella griglia (1 = larghezza), UNDER: quanto fotogramma le sta sotto; TALL: altezza della griglia; FLAT: legna schiacciata; HIDE: quanto la
# legna copre il fuoco che ha dietro (il falò ha i ceppi veri del modello). Poi i valori di partenza della simulazione: un fuoco più grande è più
# lento per la sua misura, e la legna larga arde a chiazze, una lingua per chiazza.
SHAPES = {
    "torch": dict(COLS=8, ROWS=4, FW=128, FH=256, TOP=.83, WIDE=.66, SLIM=1.35, FOOT=.20, UNDER=.30, TALL=2.25, FLAT=.72, HIDE=1.5, WAVE=(8, 24)),
    "pyre": dict(COLS=6, ROWS=5, FW=170, FH=204, TOP=.90, WIDE=.92, SLIM=1.12, FOOT=.14, UNDER=.14, TALL=1.75, FLAT=.34, HIDE=0., WAVE=(7, 15)),
}
TUNE = {
    "torch": dict(warm=1.0, head=.19, patch=.16, burn=8., heat=1.5, cool=9., lift=26., puff=1., sway=3., curl=.7, swell=.02, gain=2.6, eat=.3, haze=110., steady=0.),
    "pyre": dict(warm=1.0, head=.27, patch=.7, burn=7., heat=1.5, cool=12., lift=22., puff=1.2, sway=1.6, curl=.9, swell=.02, gain=2.3, eat=.3, haze=70., steady=.65),
}


class Fire:
    def __init__(self, n, seed, head):
        self.n, self.nz = n, int(n * TALL) // 2 * 2
        self.h = 1.0 / n
        shape = (self.nz, n, n)
        self.vel = np.zeros((3,) + shape, F32)      # x, y (verso la camera +), z in alto
        self.fuel = np.zeros(shape, F32)
        self.temp = np.zeros(shape, F32)
        self.soot = np.zeros(shape, F32)
        z, y, x = np.meshgrid((np.arange(self.nz) + .5) * self.h, (np.arange(n) + .5) * self.h - .5, (np.arange(n) + .5) * self.h - .5, indexing="ij")
        self.x, self.y, self.z = x.astype(F32), y.astype(F32), z.astype(F32)
        # testa della torcia: un mazzo di legna, più larga che alta, un po' storta
        r = np.sqrt((x / head) ** 2 + (y / head) ** 2 + ((z - FOOT) / (head * FLAT)) ** 2)
        self.solid = np.clip((1.0 - r) * 6, 0, 1).astype(F32)
        self.shell = (np.exp(-((r - 1.12) / .17) ** 2) * np.clip((z - FOOT + .10) / .1, 0, 1) * (.5 + .7 * np.clip((z - FOOT) / head, 0, 1))).astype(F32)     # più gas in cima: la fiamma si stringe salendo
        self.sponge = np.clip((z - (self.nz * self.h - .25)) / .25, 0, 1).astype(F32) * 8
        self.floor = np.clip((.05 - z) / .05, 0, 1).astype(F32) * 8
        k = [np.fft.fftfreq(self.nz) * 2 * np.pi, np.fft.fftfreq(n) * 2 * np.pi, np.fft.rfftfreq(n) * 2 * np.pi]
        kz, ky, kx = np.meshgrid(*k, indexing="ij")
        self.kx, self.ky, self.kz = np.sin(kx).astype(F32), np.sin(ky).astype(F32), np.sin(kz).astype(F32)
        k2 = self.kx ** 2 + self.ky ** 2 + self.kz ** 2
        self.ik2 = np.where(k2 > 1e-6, 1 / np.maximum(k2, 1e-6), 0).astype(F32)
        self.soft = np.exp(-(kx ** 2 + ky ** 2 + kz ** 2) ** 2 * .01).astype(F32)     # toglie solo la scacchiera
        rng = np.random.default_rng(seed)
        # soffi e chiazze: onde con frequenze che stanno intere nel giro
        self.puffs = [(rng.uniform(-1, 1, 3) * rng.uniform(8, 34), int(rng.integers(1, 13)), rng.uniform(0, 6.28), rng.normal(size=3)) for _ in range(26)]
        self.spots = [(rng.uniform(-1, 1, 3) * rng.uniform(*WAVE), int(rng.integers(1, 9)), rng.uniform(0, 6.28)) for _ in range(12)]
        self.lean = [(k, rng.uniform(0, 6.28), rng.uniform(0, 6.28), 1 / k ** .5) for k in (1, 2, 3, 5)]

    def trace(self, points, fields):
        """Trilineare dei campi (celle, C) nei punti (z, y, x in celle); lati periodici, fondo e cima fermi."""
        n, nz = self.n, self.nz
        pz = np.clip(points[0], 0, nz - 1.001); py, px = points[1], points[2]
        iz, iy, ix = np.floor(pz).astype(np.int32), np.floor(py).astype(np.int32), np.floor(px).astype(np.int32)
        fz, fy, fx = (pz - iz).astype(F32), (py - iy).astype(F32), (px - ix).astype(F32)
        y0, x0 = (iy % n) * n, ix % n
        y1, x1 = ((iy + 1) % n) * n, (ix + 1) % n
        z0 = iz * (n * n); z1 = z0 + n * n
        out = 0
        for zz, wz in ((z0, 1 - fz), (z1, fz)):
            for yy, wy in ((y0, 1 - fy), (y1, fy)):
                w = wz * wy
                for xx, wx in ((x0, 1 - fx), (x1, fx)):
                    out = out + np.take(fields, zz + yy + xx, axis=0) * (w * wx)[:, None]
        return out

    def advect(self, dt):
        n, nz = self.n, self.nz
        fields = np.stack([*self.vel, self.fuel, self.temp, self.soot], -1).reshape(-1, 6)
        v = self.vel * (dt * n)
        g = np.meshgrid(np.arange(nz, dtype=F32), np.arange(n, dtype=F32), np.arange(n, dtype=F32), indexing="ij")
        g = [a.ravel() for a in g]
        vx, vy, vz = v[0].ravel(), v[1].ravel(), v[2].ravel()
        back = [g[0] - vz, g[1] - vy, g[2] - vx]
        a = self.trace(back, fields)
        b = self.trace([g[0] + vz, g[1] + vy, g[2] + vx], a)
        c = a + .5 * (fields - b)                                   # MacCormack: i bordi restano strappati
        spread = np.abs(c - a) > .5 * np.abs(a) + .12
        c = np.where(spread, a, c)
        c = c.reshape(nz, n, n, 6)
        self.vel = np.moveaxis(c[..., :3], -1, 0).copy()
        self.fuel, self.temp, self.soot = (np.maximum(c[..., i], 0) for i in (3, 4, 5))

    def step(self, t, dt, o):
        self.advect(dt)
        w = 2 * np.pi * t / LOOP
        near = np.exp(-((self.z - FOOT - .1) / .22) ** 2)
        # il combustibile esce a chiazze
        spots = 0
        for k, m, p in self.spots:
            spots = spots + np.sin(k[0] * self.x + k[1] * self.y + k[2] * self.z + m * w + p)
        feed = self.shell * np.clip(.62 + o.patch * spots, 0, 1.4)
        self.fuel += (1 - self.fuel) * np.clip(feed * dt * 26, 0, 1)
        burn = self.fuel * np.clip((o.burn * (1 - self.fuel) + 1.2) * dt, 0, 1)
        self.fuel -= burn
        self.temp += burn * o.heat
        self.soot += burn * 2.0
        self.temp *= np.exp(-dt * (o.cool * self.temp ** 3 + .7)).astype(F32)
        self.soot *= float(np.exp(-dt * 1.1))
        # forze: spinta, soffi alla base, correnti d'aria lente, vortici
        self.vel[2] += self.temp * (o.lift * dt)
        for k, m, p, d in self.puffs:
            wave = near * np.sin(k[0] * self.x + k[1] * self.y + k[2] * self.z - m * w + p) * (o.puff * dt)
            for i in range(3):
                self.vel[i] += wave * F32(d[i])
        hot = np.clip(self.temp, 0, 1) * np.clip((self.z - FOOT) * 2, 0, 1)
        for i, q in ((0, 1), (1, 2)):
            self.vel[i] += hot * F32(o.sway * dt * sum(a * np.sin(k * w + (p1 if q == 1 else p2)) for k, p1, p2, a in self.lean))
        d = lambda f, ax: (np.roll(f, -1, ax) - np.roll(f, 1, ax)) * .5
        vx, vy, vz = self.vel
        ox, oy, oz = d(vz, 1) - d(vy, 0), d(vx, 0) - d(vz, 2), d(vy, 2) - d(vx, 1)
        m = np.sqrt(ox * ox + oy * oy + oz * oz)
        gx, gy, gz = d(m, 2), d(m, 1), d(m, 0)
        s = o.curl * dt * self.n / 64 * np.clip(self.temp * 3, 0, 1) / np.sqrt(gx * gx + gy * gy + gz * gz + 1e-5)
        self.vel += np.stack([(gy * oz - gz * oy) * s, (gz * ox - gx * oz) * s, (gx * oy - gy * ox) * s])
        # il solido ferma, in cima e in fondo si calma
        damp = np.exp(-(self.solid * 60 + self.sponge + self.floor) * dt)
        self.vel *= damp
        self.temp *= np.exp(-(self.sponge + self.floor) * dt); self.soot *= np.exp(-self.sponge * dt * 2)
        self.fuel *= 1 - self.solid; self.temp *= 1 - self.solid
        # pressione: il gas che brucia si allarga (divergenza), il resto non si comprime
        fx, fy, fz = (np.fft.rfftn(c) * self.soft for c in self.vel)
        grow = np.fft.rfftn(burn / dt * (o.swell * self.h))
        div = 1j * (self.kx * fx + self.ky * fy + self.kz * fz) - grow
        p = -div * self.ik2
        s = (self.nz, self.n, self.n)
        self.vel = np.stack([np.fft.irfftn(fx - 1j * self.kx * p, s=s, axes=(0, 1, 2)), np.fft.irfftn(fy - 1j * self.ky * p, s=s, axes=(0, 1, 2)), np.fft.irfftn(fz - 1j * self.kz * p, s=s, axes=(0, 1, 2))]).astype(F32)
        self.fuel, self.temp, self.soot = (a.astype(F32) for a in (self.fuel, self.temp, self.soot))

    def look(self):
        """Il fuoco visto dalla camera: calore, fumo e moto per punto dell'immagine (righe dall'alto)."""
        n = self.n
        hot = self.soot * np.clip((self.temp - .22) / .26, 0, 1) * (1 + 1.5 * self.temp)
        cold = self.soot * np.clip(1 - self.temp / .2, 0, 1)
        up = self.vel[2] * np.cos(PITCH) - self.vel[1] * np.sin(PITCH)
        fields = np.stack([hot, cold, hot * self.vel[0], hot * up, self.solid], -1).reshape(-1, 5).astype(F32)
        u = (np.arange(FW) + .5) / FW - .5
        v = (FH - .5 - np.arange(FH)) / FW + FOOT - UNDER            # 0 = fondo del fotogramma
        steps = int(n * 1.0)
        s = (np.arange(steps) + .5) / steps * 1.3 - .65             # dalla camera in dentro
        V, U = np.meshgrid(v, u, indexing="ij")
        c, q = np.cos(PITCH), np.sin(PITCH)
        out = np.zeros((FH * FW, 4), F32)
        alive = np.ones(FH * FW, F32)
        for k in s:       # y verso la camera
            y = -k * c - (V - FOOT) * q
            z = FOOT + (V - FOOT) * c - k * q
            inside = ((np.abs(y) < .5) & (z > 0) & (z < self.nz * self.h)).ravel()
            got = self.trace([(z * n - .5).ravel(), ((y + .5) * n - .5).ravel(), ((U + .5) * n - .5).ravel()], fields) * inside[:, None]
            out += got[:, :4] * (alive * (1.3 / steps))[:, None]
            alive *= 1 - np.clip(got[:, 4] * HIDE, 0, 1)
        return out.reshape(FH, FW, 4)


def taper(s):
    """La colonna diventa lingua: ogni riga si stringe salendo e si allarga sulla testa (il moto di lato con lei)."""
    rise = np.clip((FH * TOP - np.arange(FH)) / (FH * (TOP - .156)), 0, 1)   # 0 al piede, 1 in cima
    k = WIDE + (SLIM - WIDE) * rise ** .8 + .45 * np.exp(-(rise / .07) ** 2)      # il piede rientra: il fuoco nasce dalla legna, non dal bordo
    x = (np.arange(FW) + .5 - FW / 2)[None] * k[:, None] + FW / 2 - .5
    lo = np.clip(np.floor(x).astype(int), 0, FW - 2); f = np.clip(x - lo, 0, 1)[..., None]
    rows = np.arange(FH)[:, None]
    out = s[rows, lo] * (1 - f) + s[rows, lo + 1] * f
    out[..., 2] /= k[:, None]
    return out, rise[:, None]


def soften(a, times):
    for _ in range(times):
        p = np.pad(a, ((1, 1), (1, 1)) + ((0, 0),) * (a.ndim - 2), mode="edge")
        a = (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:] + 2 * p[1:-1, 1:-1]) / 6
    return a


def simulate(o):
    fire, dt, shots, t0 = Fire(o.n, o.seed, o.head), 1 / FPS / SUB, [], time.time()
    total = int((o.warm + 1) * FRAMES) + o.tail
    for f in range(total):
        for k in range(SUB):
            fire.step((f + k / SUB) / FPS, dt, o)
        if f >= total - FRAMES - o.tail:
            shots.append(fire.look())
        if f % 8 == 0:
            print(f"{f}/{total} {time.time() - t0:.0f}s vmax {np.abs(fire.vel).max():.2f} T {fire.temp.max():.2f}", flush=True)
    return np.array(shots)


def sheet(shots, o):
    tail = len(shots) - FRAMES
    a, b = shots[tail:].copy(), shots[:tail]
    for i in range(tail):        # la fine del giro scivola in quello che c'era prima dell'inizio
        w = (i + 1) / (tail + 1)
        a[FRAMES - tail + i] = a[FRAMES - tail + i] * (1 - w) + b[i] * w
    print("salto prima della sfumatura:", np.abs(shots[FRAMES:] - shots[:tail])[..., 0].mean() / shots[..., 0].mean())
    power = a[..., 0].sum((1, 2))
    a[..., [0, 2, 3]] *= ((power.mean() / power) ** o.steady)[:, None, None, None]     # un fuoco largo ansima: qui respira appena
    out = np.zeros((ROWS * FH, COLS * FW, 4), np.uint8)
    v = np.linspace(1, 0, FH)[:, None]
    edge = np.clip(np.minimum(np.arange(FW) + .5, FW - .5 - np.arange(FW)) / 8, 0, 1)[None] * np.clip(np.minimum(np.arange(FH) + .5, FH - .5 - np.arange(FH)) / 10, 0, 1)[:, None]
    for i, s in enumerate(a):
        s, rise = taper(s)
        row, col = np.arange(FH)[:, None], np.abs(np.linspace(-1, 1, FW))[None]
        heat = np.clip((1 - np.exp(-soften(s[..., 0], 1) * o.gain * (1 + .5 * rise)) - o.eat * rise ** 1.5) / (1 - o.eat * rise ** 1.5) - .8 * np.clip(1 - row / (FH * .176), 0, 1), 0, 1)     # le punte più alte si consumano, non si tagliano
        dusk = np.clip(row / (FH * .3125), 0, 1) * np.clip((FH * .84 - row) / 30, 0, 1) * np.clip(1.25 * (1 - col ** 3), 0, 1)
        smoke = (1 - np.exp(-np.clip(soften(s[..., 1], 3) - .006, 0, 1) * o.haze)) * dusk         # il velo sottile che resta nel riquadro non conta
        w = soften(np.concatenate([s[..., 2:4], s[..., 0:1]], -1), 14) + np.array([0, 1.6, 1]) * 1e-3     # dove non c'è fuoco il moto è quello di chi sta vicino
        move = w[..., :2] / w[..., 2:] / FPS / MOVE
        px = np.stack([move[..., 0] * .5 + .5, move[..., 1] * .5 + .5, smoke * edge, heat * edge], -1)
        y, x = i // COLS * FH, i % COLS * FW
        out[y:y + FH, x:x + FW] = np.clip(px * 255 + .5, 0, 255).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(o.out, optimize=True)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("--out", required=True); a.add_argument("--keep"); a.add_argument("--from", dest="src"); a.add_argument("--shape", choices=SHAPES, default="torch")
    for name, v in dict(n=56, seed=7, tail=8).items(): a.add_argument("--" + name, type=int, default=v)
    for name in TUNE["torch"]: a.add_argument("--" + name, type=float)
    o = a.parse_args()
    globals().update(SHAPES[o.shape])
    FRAMES = COLS * ROWS
    LOOP = FRAMES / FPS
    for name, v in TUNE[o.shape].items():
        if getattr(o, name) is None: setattr(o, name, v)
    if o.src:
        shots = np.load(o.src)["shots"].astype(F32)
    else:
        shots = simulate(o)
        if o.keep: np.savez_compressed(o.keep, shots=shots.astype(np.float16))
    sheet(shots, o)
