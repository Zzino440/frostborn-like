"""Outfit sopra una base, 6) materiali dell'outfit del corvo: acciaio brunito, piume d'acciaio col filo chiaro, bronzo vecchio, lana prugna, treccia e ricami d'osso, cuoio nero.
Come paint_bulwark.py: di chi è ogni pixel lo dice outfit_bake.py (`of`). In più l'acciaio brunito (`burnished`), le piume (`plumes`: ogni penna ha il suo tono, la costa lucida e il filo chiaro)
e il bronzo (`bronze`), con la sua ombra sull'acciaio accanto.
Uso, dalla radice del progetto: python tools/wear_3dbuilds/paint_raven.py [--bozza] [capo …]   (--bozza: un quarto dei pixel, per provare i colori in un minuto)"""
from paint_bulwark import *

WORK = "art/blender/items/wear/raven"
# la luce fredda del gioco carica il blu: le piume si dipingono appena fredde, la corazza calda, il bronzo e la lana più caldi di come si vogliono vedere
TINT = dict(blade="#45464a", blade_lo="#15161a", blade_hi="#bdbcb6", steel="#5b5956", steel_lo="#211f1e", steel_hi="#cfcbc1", plate="#716b62", plate_lo="#262220", plate_hi="#d6d0c4", inner="#4a4642", inner_lo="#1b1918", inner_hi="#a29c92",
            edge="#b9b6aa", edge_lo="#5b574f", edge_hi="#efece2", copper="#6d4f37", copper_lo="#281a12", copper_hi="#b08d68", relief="#8f7052", relief_lo="#2c2117", relief_hi="#d2b48f", green="#4c5648",
            plum="#3f1520", plum2="#361f24", bone="#c2b698", bone_lo="#6d5c47", black="#211d1c", strap="#322a27", trimdark="#171413", glove="#1f1b1b", pad="#2a2424", boot="#1f1b1b", sole="#443a33",
            waist="#2f2928", tan="#66544a", oil="#181313", dirt="#372f2a", thread="#8b8070")
C.update({k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255 for k, v in TINT.items()})


class Raven(War):
    work, size, shade = WORK, dict.fromkeys(ITEMS, 1024), (.52, .48, 1.2)

    def burnished(self, m, tint="steel", bright=1., hammer=.40, worn=1., rough=.40, metal=.74, cloud=1.):
        """acciaio brunito: tono a nuvole larghe (cloud = quanto), colpi di martello appena visibili, scuro negli incavi, spigoli lucidi e graffi sottili"""
        i = np.nonzero(m > .004)[0]
        p, low = self.p[i], self.low_(i)
        side = step(np.abs(self.x[i]), 14, 74)                                    # destra e sinistra hanno gli stessi pixel: sulla linea di mezzo le macchie farebbero un disegno allo specchio
        bowl, rnd = blows(p + noise(p, 30, 400)[:, None] * 7, 24)
        big, mid = fbm(p, 110, 3, 401), fbm(p, 27, 3, 402)
        c = C[tint] * (bright * (1 + cloud * (.17 * big * side + .07 * mid + .05 * (rnd[:, 0] - .5))))[:, None]
        c = mix(c, C[tint + "_lo"], np.clip(.24 * cloud * side * step(fbm(p, 58, 3, 403), .08, .75) + .80 * step(low, .12, .80), 0, 1))
        rub = np.clip(self.edge[i] * (.85 + .8 * mid) * worn, 0, 1)
        scratch = np.maximum(nicks(p, 52, .7, 2), .55 * nicks(p, 30, .45, 3)) * step(noise(p, 64, 404), -.05, .40) * side
        c = mix(c, C[tint + "_hi"], np.clip(.80 * rub + .42 * scratch, 0, 1))
        self.put(i, m[i], c, rough + .08 * big + .26 * low - .06 * rub - .05 * scratch, hammer * bowl + .18 * noise(p, 21, 405) - .12 * scratch)
        self.metal[i] += (metal - .34 * low - self.metal[i]) * m[i]

    def rim(self, k, mm=3.):
        """filo chiaro: il taglio lucido di una lama, con l'ombra subito dentro"""
        self.halo(k, .55, mm)
        self.gold(k, 1., "edge")

    def bronze(self, piece, *srcs, bright=1., tint="copper"):
        """bronzo vecchio: tutto il pezzo, o solo certe sculture appoggiate sopra (anche come zona già pronta); patina scura con un'ombra di verde negli incavi"""
        zone = isinstance(piece, np.ndarray)
        k = piece if zone else self.of(piece, *srcs) if srcs else self[piece]
        if srcs or zone:
            self.halo(k, .50, 4.)
        self.gold(k, bright, tint)
        i = np.nonzero(k > .004)[0]
        self.col[i] = mix(self.col[i], C["green"], .30 * k[i] * step(self.low_(i), .25, .8) * step(fbm(self.p[i], 40, 2, 410), -.1, .4))

    def smooth_(self, *names):
        """bronzo tondo e sottile ridotto a pochi triangoli: la cottura ci mette ombre a chiazze, qui quasi tutte tolte"""
        m = np.maximum.reduce([self[n] for n in names])
        self.ao, self.deep = np.maximum(self.ao, .74 * m), self.deep * (1 - .6 * m)

    def mend(self, m, mm=5.):
        """rattoppo: dove la cottura ha preso la scultura sbagliata, ombra e spigoli tornano quelli dei pixel attorno e il rilievo si spiana"""
        band = step(self.soft(m, .8 * mm), .03, .15)
        for a in ("ao", "deep", "edge"):
            setattr(self, a, getattr(self, a) * (1 - band) + self.soft(getattr(self, a), mm) * band)
        self.ts = mix(self.ts, np.array((0, 0, 1), np.float32), band)

    def plumes(self, name, bright=1.):
        """penne d'acciaio: ognuna col suo tono, più scura verso la radice, costa lucida, filo chiaro tutto attorno"""
        m = self[name]
        self.burnished(m, "blade", bright, .12, .8, .47, .64)
        rnd, long = JIT[(self.isl * 37 + 23) & 511], np.ones(len(m), np.float32)
        for k in np.unique(self.isl[m > .5]):
            j = (m > .5) & (self.isl == k)
            long[j] = self.v[j].max()
        t = self.v / long
        self.tone(m, (1 + .22 * (rnd[:, 0] - .5)) * (.86 + .20 * step(t, .25, .85)))
        self.col = np.where(m[:, None] > .5, self.col * (1 + (rnd[:, 1:2] - .5) * np.array((-.06, 0, .10), np.float32)), self.col)      # qualcuna più azzurra, qualcuna più grigia
        self.col = mix(self.col, C["blade_hi"], .30 * m * np.exp(-(self.u / 1.6) ** 2) * step(t, .95, .75))
        self.rim(self.of(name, name + "_edge"))


def coat():
    q = Raven("coat")
    q.ao = np.maximum(q.ao, .42 * (q["tunic"] + q["sleeves"]) + .30 * q.of("tunic", "hem_braid") + .35 * q["cuirass"] + .40 * (q["shoulder_plumes"] + q["back_plumes"]) + .58 * q["skirt_plumes"])
    q.deep = q.deep * (1 - .5 * q["skirt_plumes"])                            # dietro usano gli stessi pixel di davanti, dove le piastre coprono le radici: senza un minimo di luce lì sono nere
    # lana prugna a spina di pesce; sotto la gonna di piume è scura, così uno spiraglio pare ombra. Treccia e ricami d'osso
    for piece in ("tunic", "sleeves"):
        q.cloth(q[piece], "plum", 5., .10, 15.)
    q.tone(q["tunic"], 1 - .62 * step(q.z, 800, 940))
    q.col = mix(q.col, C["black"], q["sleeves"] * step(-np.abs(q.x), -212, -186) * step(q.z, 1390, 1430))      # sotto gorgiera e spalle fa da cuoio: alzando le braccia non si vede prugna
    q.dirt(.24 * step(q.z, 740, 660) * q["tunic"])
    q.thread_(q.of("tunic", "hem_braid"), run=2.6)
    q.thread_(q.of("sleeves", "extra_embroidery"), run=2.2)
    # corazza calda col corvo di bronzo, gorgiera, fianchi
    q.burnished(q["cuirass"], "plate", 1., .55)
    q.bronze("cuirass", "cuirass_rims")
    q.bronze("cuirass", "raven", tint="relief")
    q.burnished(q["gorget"])
    q.rim(q.of("gorget", "gorget_edge"))
    q.bronze("gorget", "gorget_rim")
    q.burnished(q["faulds"])
    q.bronze("faulds", "fauld_rims", "extra_inlay")
    # spalle, schiena e gonna di piume
    q.leather(q["shoulder_lining"], C["black"], wear=.8, rough=.80)
    q.plumes("shoulder_plumes", 1.06)
    q.plumes("back_plumes", 1.02)
    q.plumes("skirt_plumes", 1.)
    # cinturone e tutto il bronzo
    q.strap("belt", 33.5, "black", "trimdark", 5., 0)
    q.ao = np.maximum(q.ao, .45 * q["belt"])
    q.bronze("belt", "belt_bronze")
    q.smooth_("gorget_rim", "torc", "torc_heads", "shoulder_caps", "shoulder_bars", "bar_ends")
    for piece in ("gorget_rim", "torc", "torc_heads", "shoulder_bars", "bar_ends", "belt_bronze"):
        q.bronze(piece)
    q.bronze("shoulder_caps", bright=.86)
    q.bronze("back_clasp", tint="relief")
    q.finish()


def trousers():
    q = Raven("trousers")
    m = q["trousers"]
    q.cloth(m, "plum2", 5.5, .09, 14.)
    q.tone(m, 1 + .06 * step(q.z, 700, 950) - .12 * step(q.z, 620, 440))
    k = q.of("trousers", "waist")
    d, s = q.hem(k)
    q.leather(k, C["waist"], wear=1.2, rough=.76)
    q.bordered(k, d, s, 4.)
    q.burnished(q["knee_guards"], bright=1.04)
    q.bronze("knee_guards", "knee_rims", "extra_inlay")
    q.strap("knee_straps", 10.5, "strap", "trimdark", 2.4, 2.2)
    q.dirt(.36 * step(q.z, 620, 470) * m)
    q.finish()


def boots():
    q = Raven("boots")
    m = q["boots"]
    q.leather(m, C["boot"], wear=1.5, rough=.64)
    under = m * step(-q.low[:, 2], .55, .75) * step(q.z, 16, 10)
    q.ao, q.deep, q.edge = q.ao + (1 - q.ao) * under, q.deep * (1 - under), q.edge * (1 - under)      # sotto, la cottura prende il fondo dello stivale, che sta dentro la suola ed è tutto in ombra
    q.ts = mix(q.ts, np.array((0, 0, 1), np.float32), under)
    q.leather(np.maximum(q.of("boots", "soles"), under), C["sole"], wear=.6, rough=.90)
    q.dirt(m * .30 * step(q.z, 110, 20))
    q.burnished(q["shin_guards"])
    q.bronze("shin_guards", "shin_bronze", "extra_inlay")
    q.bronze("shin_rings")
    q.plumes("shin_plumes", 1.02)
    q.burnished(q["shoe_blades"])
    q.rim(q.of("shoe_blades", "extra_shoes_edge"))
    q.dirt((q["shin_guards"] + q["shin_plumes"] + q["shoe_blades"]) * .26 * step(q.z, 190, 60))
    q.finish()


def gloves():
    q = Raven("gloves")
    m = q["gloves"]
    q.leather(m, C["glove"], wear=1.5, rough=.68, grain=4.2)
    k = q.of("gloves", "glove_pads")
    d, s = q.hem(k)
    q.leather(k, C["pad"], wear=1.7, rough=.64, grain=4.2)
    q.bordered(k, d, s, 3., 5., 3.5, 1.5)
    q.tone(m * step(np.abs(q.x), 850, 940), .92)
    k, out = q.of("vambraces", "vambraces_in"), q.of("vambraces", "vambraces")
    teeth = out * (q.soft(k, 10.) > q.soft(out, 10.))                         # tra il bordo di bronzo e l'interno spunta a dentini lo spessore della piastra: vale come interno,
    holes = out * q.of("vambraces", "vambraces_bronze", clean=5.)             # e dove buca il bordo vale come bronzo
    q.mend(np.maximum(teeth, holes))
    q.burnished(q["vambraces"])
    q.burnished(k + teeth, "inner")
    q.rim(q.of("vambraces", "vambraces_edge"), 2.5)
    q.bronze(q.of("vambraces", "vambraces_bronze") + holes)
    q.finish()


def cap():
    q = Raven("cap")
    m = q["helmet"]
    q.ao = np.maximum(q.ao, .45 * m + .66 * q["helmet_plumes"])                # le penne della nuca stanno tutte in ombra: nere sembrerebbero capelli
    q.edge = q.edge * (1 - .8 * m * step(-np.abs(q.x), -24, -12))             # la costola in mezzo: tutta spigolo, verrebbe bianca
    q.burnished(m, metal=.66)
    q.tone(m, 1 + .08 * step(q.z, 1780, 1900))
    q.bronze("helmet", "helmet_bronze", bright=1.04)
    k = q.of("helmet", "helmet_trim")
    q.halo(k, .5, 2.5)
    q.ivory(k)
    q.plumes("helmet_plumes", 1.04)
    q.bronze("crest", bright=1.08)
    q.finish()


if __name__ == "__main__":
    jobs = [Process(target=globals()[name]) for name in [a for a in sys.argv[1:] if a != "--bozza"] or ITEMS]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    sys.exit(any(job.exitcode for job in jobs))
