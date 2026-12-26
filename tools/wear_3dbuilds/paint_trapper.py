"""Outfit sopra una base, 6) materiali dell'outfit comune del cacciatore: lana grezza, pelle conciata in casa, corda e osso. Niente metallo.
Come paint_explorer.py: di chi è ogni pixel lo dice outfit_bake.py (`of`), orli e cuciture vengono da `hem`. Il pelo ha il suo atlante (make_fur_atlas.py).
Uso, dalla radice del progetto: python tools/wear_3dbuilds/paint_trapper.py [--bozza] [capo …]"""
import json

from paint_explorer import *

WORK = "art/blender/items/wear/trapper"
ITEMS = ("coat", "trousers", "boots", "gloves", "cap")
# più calde di come si vogliono vedere: la luce fredda del gioco porta la lana neutra al celeste
TINT = dict(hide="#7a5535", yoke="#533622", patch="#5f422d", oat="#9a8257", moss="#5b5234", green="#4a5735", waist="#4a4633", wrap="#856d48", cap="#765f40", sash="#432c1e", bag="#61432c", flap="#523623",
            shoe="#4a3020", sole="#33251b", glove="#5c3f2a", palm="#46301f", cuff="#76533a", fluff="#54483c", fluff_hi="#8a7c6b", rope="#9a7d4e", rope_lo="#4a381f", yarn="#c4b186", bone="#d2c3a0", bone_lo="#7a6445",
            ivory="#c2ab7c", ivory_lo="#7a603f", tan="#b08a60", oil="#33231a", dirt="#4a3d2f", thread="#b9a67c", lining="#2c211a")
C.update({k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255 for k, v in TINT.items()})


class Poor(Rare):
    work = WORK

    def raw(self, m, tint, wear=1.5):
        """pelle conciata in casa: macchie larghe, zone schiarite e consumate, pieghe scure, chiazze ruvide"""
        self.leather(m, C[tint], wear=wear, rough=.80)
        i = np.nonzero(m > .004)[0]
        p = self.p[i]
        pale, dark = step(fbm(p, 75, 3, 210), .08, .55), step(fbm(p, 55, 3, 211), .12, .6)
        c = mix(self.col[i], self.col[i] * .55 + C["tan"] * .45, .42 * pale * m[i])
        self.col[i] = mix(c, c * .70, .55 * dark * m[i])
        self.rough[i] += .06 * pale * m[i]

    def yarn(self, m, tint="yarn"):
        """filo grosso di lana o tendine: due capi ritorti, ombra stretta attorno"""
        self.halo(m, .55, 3.)
        i = np.nonzero(m > .004)[0]
        p, low_ = self.p[i], self.low_(i)
        w = np.sin((self.s[i] + self.t[i] + .8 * noise(p, 9, 220)) * 2 * np.pi / 3.2)
        c = C[tint] * (1 + .10 * fbm(p, 30, 2, 221) + .10 * w)[:, None]
        self.put(i, m[i], mix(c, C["bone_lo"], np.clip(.55 * low_ + .22 * step(fbm(p, 26, 3, 222), .05, .6), 0, 1)), .88, .25 * w)

    def cord_(self, m):
        """corda di canapa: fibre, solchi scuri tra i trefoli, un po' di sporco"""
        self.twine(m, "rope", .26)
        i = np.nonzero(m > .004)[0]
        self.col[i] = mix(self.col[i], C["rope_lo"], np.clip(.75 * step(self.low_(i), .15, .8) + .18 * step(fbm(self.p[i], 22, 2, 230), .1, .6), 0, 1) * m[i])

    def bone(self, m):
        """osso: l'avorio, ma opaco e ingiallito; lucido sembrava metallo"""
        self.ivory(m)
        i = np.nonzero(m > .004)[0]
        self.rough[i] = np.maximum(self.rough[i], .86 * m[i])

    def coarse(self, m, tint, period=6.5, fuzz=.14):
        """lana filata a mano: trama grossa, nodini, tinta che cambia a strisce lente"""
        self.cloth(m, tint, period, fuzz)
        i = np.nonzero(m > .004)[0]
        slub = step(noise(np.stack([self.s[i] / 3, self.t[i] / 16, self.t[i] * 0], 1), 1, 240), .28, .55)
        self.col[i] *= (1 + .06 * slub * m[i] + .05 * m[i] * np.sin(self.t[i] / 9 + 2 * noise(self.p[i], 60, 241)))[:, None]
        self.h[i] += .10 * slub * m[i]

    def fluff(self, m, bright=1.):
        """sotto le frange: fondo di pelo in ombra, a ciocche lunghe"""
        i = np.nonzero(m > .004)[0]
        p = self.p[i]
        k = noise(p * np.array((1, 1, .22), np.float32), 6, 250) + .5 * noise(p * np.array((1, 1, .3), np.float32), 3, 251)
        self.put(i, m[i], bright * mix(np.tile(C["fluff"], (len(i), 1)), C["fluff_hi"], np.clip(.25 + .45 * k, 0, 1)), .95, .6 * k)

    def patched(self, piece, *src, tint, wear=1.7):
        """pezza cucita: bordo consumato, ombra fuori"""
        k = self.of(piece, *src, clean=4.)
        d, s = self.hem(k)
        self.raw(k, tint, wear)
        self.bordered(k, d, s, 0)
        self.col = mix(self.col, C["tan"], .32 * k * np.exp(-((d - 1.5) / 1.4) ** 2))
        return k, d, s


def coat():
    q = Poor("coat")
    # gilè: pelle fulva, orlo grezzo più chiaro, sprone e toppe scuri, filze grosse
    m = q["jerkin"]
    q.raw(m, "hide")
    q.tone(m, 1 + .10 * step(q.z, 1160, 1420) - .16 * step(q.z, 930, 800))
    q.dirt(m * .34 * step(q.z, 890, 800))
    q.patched("jerkin", "yoke", tint="yoke")
    q.patched("jerkin", "patches", tint="patch")
    q.yarn(q.of("jerkin", "stitches"))
    # tunica e maniche di lana d'avena, bordo tessuto verde con lo zigzag
    m = q["tunic"]
    q.coarse(m, "oat")
    k = q.of("tunic", "hem_band", "emb_hem", clean=3.)
    q.cloth(k, "green", 4.5)
    d, s = q.hem(k)
    q.bordered(k, d, s, 0)
    q.yarn(q.of("tunic", "emb_hem"))
    q.dirt(m * .30 * step(q.z, 760, 690))
    m = q["sleeves"]
    q.coarse(m, "oat")
    q.tone(m, 1.03)
    # fascia, corda, scarsella, alamari
    q.strap("sash", 41, "sash", "flap", 7, 4)
    q.ao = np.maximum(q.ao, .42 * q["sash"])
    k = q.of("sash", "rope") if "rope" in q.srcs else 0 * q["sash"]
    q.cord_(k)
    for n in ("rope", "rope_ends", "loops"):
        q.cord_(q[n])
    q.bags("bag", [(84, 100, 36)])
    for n in ("bag_toggle", "toggles"):
        q.bone(q[n])
    q.finish()


def trousers():
    q = Poor("trousers")
    m = q["trousers"]
    q.coarse(m, "moss", 6.)
    q.tone(m, 1 + .06 * step(q.z, 700, 950) - .10 * step(q.z, 620, 440))
    k = q.of("trousers", "waist")
    q.cloth(k, "waist", 4.)
    d, s = q.hem(k)
    q.bordered(k, d, s, 0)
    q.patched("trousers", "knees", tint="patch", wear=2.)
    q.yarn(q.of("trousers", "knee_stitches"))
    q.dirt(m * .40 * step(q.z, 620, 470))
    q.finish()


def boots():
    q = Poor("boots")
    m = q["boots"]
    q.raw(m, "shoe", 1.6)
    k = q.of("boots", "shaft", clean=3.)
    d, s = q.hem(k)
    q.coarse(k, "wrap", 5.5)
    q.col *= (1 - .35 * k * np.exp(-np.clip(d, 0, 60) / 5.))[:, None]
    q.col *= (1 - .35 * k * np.clip(q.deep, 0, 1))[:, None]                    # tra un giro di fascia e l'altro
    q.leather(q.of("boots", "soles"), C["sole"], wear=.8, rough=.92)
    q.dirt(m * .50 * step(q.z, 110, 15))
    k = q.of("boots", "boot_ropes")
    q.halo(k, .5, 5)
    q.cord_(k)
    q.cord_(q["boot_ropes"])
    q.fluff(q["cuffs"])
    q.finish()


def gloves():
    q = Poor("gloves")
    m = q["gloves"]
    q.raw(m, "glove", 1.5)
    q.leather(m * step(q.low[:, 2], -.35, -.6) * step(np.abs(q.x), 742, 752), C["palm"], wear=1., grain=4.2)
    q.tone(m * step(np.abs(q.x), 850, 940), .92)
    m = q["gauntlets"]
    q.raw(m, "cuff", 1.7)
    k = q.of("gauntlets", "glove_lace")
    q.halo(k, .5, 4)
    q.cord_(k)
    q.finish()


def cap():
    q = Poor("cap")
    m = q["cap"]
    q.coarse(m, "cap", 5., .16)
    q.tone(m, 1 + .10 * step(q.z, 1790, 1870))
    q.yarn(q.of("cap", "cap_stitches"))
    line = np.array([p[0] for e in json.load(open("art/wear_bases/hunter/trapper/sculpt/low.json")) if e["piece"] == "fur_cap" for p in e["line"]][:60])
    line = line[np.argsort(line[:, 1])]                                       # la fila più alta: sotto è tutto pelo, dentro e fuori
    q.fluff(m * step(q.z, np.interp(q.p[:, 1], line[:, 1], line[:, 2]) + 6, np.interp(q.p[:, 1], line[:, 1], line[:, 2]) - 4), 1.25)
    q.finish()


if __name__ == "__main__":
    jobs = [Process(target=globals()[name]) for name in [a for a in sys.argv[1:] if a != "--bozza"] or ITEMS]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    sys.exit(any(job.exitcode for job in jobs))
