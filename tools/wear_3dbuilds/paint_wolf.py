"""Outfit sopra una base, 6) materiali del signore dei lupi: cuoio nero a strati consumato, rosso scuro spento, lana nera, argento brunito, denti d'avorio, pelo di lupo.
Come paint_explorer.py: di chi è ogni pixel lo dice outfit_bake.py (`of`), orli e cuciture vengono da `hem`. In più il pelo dei gusci (`fur`), cotto dalle ciocche scolpite;
quello delle frange è nell'atlante wolf_fur_color.png (make_fur_atlas.py).
Uso, dalla radice del progetto: python tools/wear_3dbuilds/paint_wolf.py [--bozza] [capo …]   (--bozza: un quarto dei pixel, per provare i colori in un minuto)"""
from paint_explorer import *

WORK = "art/blender/items/wear/wolf"
# il nero non è mai pieno: dalla camera di gioco i pezzi si impasterebbero. La luce fredda carica il blu, quindi cuoio e lana si dipingono caldi
TINT = dict(coat="#2a2826", lapel="#2d2a28", panel="#332e2c", dark="#1e1b1a", trimdark="#181615", piping="#4c423b", plait="#3f3833", bed="#1a1716", wool="#282726", wool2="#33312f",
            red="#4a2025", red2="#58292b", redskin="#451f23", brown="#3f2a21", brown2="#2f1f19", bag="#352d29", boot="#1f1c1b", sole="#181615", glove="#211e1d", pad="#302b28",
            silver="#8f9193", silver_hi="#cfd2d6", silver_lo="#242324", ivory="#cfc0a0", ivory_lo="#64503a", cordlace="#4c372b",
            fur="#74726d", fur_hi="#a19e97", fur_lo="#363432", fur_skin="#3a3231", tan="#6a5a4c", oil="#191413", dirt="#3a322c", rust="#5e3f2e", thread="#6e5d4e", lining="#3b1a1e")
C.update({k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255 for k, v in TINT.items()})


class Epic(Rare):
    work, shade = WORK, (.58, .42, 1.2)

    def hide(self, m, tint, wear=1.4, rough=.66, scuff=.5, **k):
        """cuoio nero portato: spigoli e graffi tornano bruni, qualche sbucciatura rossiccia"""
        self.leather(m, C[tint], wear=wear, rough=rough, **k)
        i = np.nonzero(m > .004)[0]
        p = self.p[i]
        worn = step(fbm(p, 60, 3, 210), .12, .55) * step(noise(p, 6, 211) + .6 * self.edge[i], .05, .6)
        nick = step(np.abs(noise(p * np.array((1, 1, .3), np.float32), 12, 212)), .03, 0) * step(noise(p, 34, 213), .22, .5)
        self.col[i] = mix(self.col[i], C["rust"], np.clip(scuff * (.45 * worn + .8 * nick), 0, 1) * m[i])

    def silver(self, m, bright=1.):
        """argento brunito: nero negli incavi, spigoli lucidi"""
        self.gold(m, bright, "silver")

    def lines(self, m, tint="piping", rough=.74):
        """cordoncini e punti scolpiti: filo di cuoio più chiaro, ombra attorno"""
        self.halo(m, .30, 2.5)
        self.leather(m, C[tint], wear=1.3, rough=rough, grain=3.5)

    def braid(self, m, bed):
        """bordo a treccia sul suo fondo scuro: lucido in cima, nero tra un capo e l'altro"""
        self.leather(bed, C["bed"], wear=.4, rough=.80)
        self.halo(m, .35, 3.)
        self.leather(m, C["plait"], wear=1.7, rough=.62, grain=3.5)
        i = np.nonzero(m > .004)[0]
        self.col[i] *= (1 - .50 * self.low_(i))[:, None]

    def fur(self, m, piece, skin=0., bright=1., plain=False):
        """pelo del guscio: di ogni ciocca scolpita la tinta, scura alla radice e chiara in cima, coi peli fini; skin = quanto si scurisce il fondo tra le ciocche, plain = niente ciocche scolpite sopra (orecchie).
        La striscia scura della schiena è la stessa dei ciuffi del gioco (`coat_` in gen_wolf.py)"""
        i = np.nonzero(m > .004)[0]
        p, low = self.p[i], self.low_(i)
        name = np.array(self.srcs)[self.src[i]]
        light, dark = np.char.endswith(name, "_light"), np.char.endswith(name, "_dark")
        lock = np.char.startswith(name, "fur_")
        big = fbm(p, 70, 3, 220)
        hair = noise(p * np.array((1, 1, .16), np.float32), 1.9, 221) + .6 * noise(p * np.array((1, .16, 1), np.float32), 1.9, 222)
        c = np.where(light[:, None], mix(np.tile(C["fur"], (len(i), 1)), C["fur_hi"], np.full(len(i), .75)), np.where(dark[:, None], C["fur"] * .62, C["fur"])).astype(np.float32)
        c = c * (1 + .16 * big + .12 * noise(p, 16, 223) + .13 * hair)[:, None]
        if not plain:
            c = mix(c, C["fur_lo"], np.clip(.80 * step(low, .12, .85) + (1 - lock) * (.55 + skin), 0, 1))
        c = mix(c, C["fur_hi"], .10 * np.clip(self.edge[i], 0, 1) * lock)
        x, y, z = p.T
        c *= bright * (1.06 - .40 * np.exp(-(x / (34 + .05 * np.clip(1850 - z, 0, 700))) ** 2) / (1 + np.exp(-(y + 95) / 12)))[:, None]
        self.put(i, m[i], c, .95, .20 * hair)
        self.ao[i] += .55 * (1 - self.ao[i]) * m[i]                              # sopra ci stanno i ciuffi del gioco: con tutta l'ombra tra le ciocche il guscio sarebbe un buco nero
        self.deep[i] *= 1 - .7 * m[i]
        self.ts[i] = mix(self.ts[i].astype(np.float32), np.array((0, 0, 1), np.float32), .8 * m[i])   # e il rilievo delle ciocche scolpite farebbe righe chiare e blu lungo gli orli


def coat():
    q = Epic("coat")
    # giacca: cuoio nero, risvolti e striscia della chiusura di un tono più chiari, losanghe sul dorso, bordi a treccia
    m = q["coat"]
    q.hide(m, "coat")
    q.tone(m, 1 + .10 * step(q.z, 1120, 1420) - .10 * step(q.z, 880, 760))
    for piece in ("coat", "tunic"):
        k = q.of(piece, "lapels")
        d, s = q.hem(k)
        q.hide(k, "lapel", wear=1.7, rough=.62)
        q.bordered(k, d, s, 0)
    k = q.of("coat", "loz_dark", "loz_red")
    d, s = q.hem(k, 12)
    q.hide(q.of("coat", "loz_dark"), "panel", wear=1.6, rough=.64)
    q.hide(q.of("coat", "loz_red"), "redskin", wear=1.4, rough=.72, scuff=.3)
    q.col *= (1 - .35 * (q["coat"] - k) * np.exp(-np.clip(-d, 0, 60) / 3.))[:, None]
    # tunica e falde di sotto
    m = q["tunic"] - q.of("tunic", "lapels")
    q.cloth(m, "red", 5., .10)
    q.tone(m, 1 + .10 * step(q.z, 1300, 1480) - .16 * step(q.z, 940, 780))
    m = q["tails"]
    q.hide(m, "lapel", wear=1.5, rough=.68)
    for piece in ("coat", "tunic", "tails"):
        q.braid(q.of(piece, "trim"), q.of(piece, "trim_bed"))
        q.lines(q.of(piece, "seams"))
        k = q.of(piece, "red_edges")
        q.halo(k, .3, 3.)
        q.leather(k, C["red2"], wear=1.1, rough=.70, grain=3.5)
        q.silver(q.of(piece, "studs_coat"))
    k = q.of("coat", "strap")
    q.leather(k, C["brown"], wear=1.6, rough=.64, grain=4.5)
    q.silver(q.of("coat", "strap_silver"))
    # maniche di lana, spallacci a lame
    q.cloth(q["sleeves"], "wool", 5., .08)
    q.lines(q.of("sleeves", "seams"))
    m = q.of("pauldrons", "pauldrons")
    q.hide(q["pauldrons"], "panel", wear=1.6, rough=.62)
    q.tone(m, 1 + .08 * step(q.z, 1470, 1560))
    q.lines(q.of("pauldrons", "pauldron_rims"), "lapel", .58)
    q.lines(q.of("pauldrons", "seams"))
    q.silver(q.of("pauldrons", "studs_coat"))
    # mantello e pelle di lupo
    q.fur(q["mantle"], "mantle", bright=.66)                                # sotto i ciuffi il guscio è il fondo in ombra: chiaro com'è il pelo, tra un ciuffo e l'altro farebbe chiazze lisce
    q.fur(q["pelt"], "pelt", bright=.66)
    # cinturone con la fibbia del lupo, cinghia bruna, borsa
    q.leather(q["belt"], C["dark"], wear=1.5, rough=.60, grain=4.5)
    q.lines(q.of("belt", "belt_rims"), "lapel", .56)
    q.ao = np.maximum(q.ao, .45 * q["belt"])
    q.silver(q.of("belt", "belt_silver"))
    q.silver(q.of("buckle", "buckle"), .62)
    k = q.of("buckle", "wolf")
    q.halo(k, .6, 2.)
    q.silver(k, 1.22)
    q.silver(q["belt_frame"])
    q.strap("strap", 14, "brown", "brown2", 2.6, 2.4)
    q.silver(q.of("strap", "strap_silver"))
    q.silver(q["strap_frame"])
    q.hide(q["bag"], "bag", wear=1.7, rough=.68, grain=4.5)
    q.lines(q.of("bag", "bag_rim"))
    q.silver(q.of("bag", "strap_silver"))
    # punte sotto l'orlo
    q.hide(q["tabs"], "panel", wear=1.7, rough=.68)
    q.hide(q["tabs_red"], "redskin", wear=1.5, rough=.74, scuff=.3)
    q.silver(q.of("tabs", "studs_coat") + q.of("tabs_red", "studs_coat"))
    # fermagli, catene, collana di denti
    q.silver(q["clasps"], 1.08)
    q.silver(q["chains"], 1.05)
    q.twine(q["necklace"], "cordlace")
    q.ivory(q.of("teeth", "teeth"))
    q.silver(q.of("teeth", "caps"))
    q.ao = np.maximum(q.ao, .42 * (q["coat"] + q["tunic"] + q["tails"] + q["pauldrons"]))    # tra cinturone e cinghia l'ombra cotta sul nero farebbe un buco
    q.dirt(.24 * step(q.z, 900, 750) * (q["coat"] + q["tunic"] + q["tails"] + q["tabs"] + q["tabs_red"]))
    q.finish()


def trousers():
    q = Epic("trousers")
    m = q["trousers"]
    q.cloth(m, "wool", 5.5, .09)
    q.tone(m, 1 + .06 * step(q.z, 700, 950) - .12 * step(q.z, 620, 440))
    q.hide(q.of("trousers", "waist"), "coat")
    k = q.of("trousers", "thigh_panels", clean=4.)
    d, s = q.hem(k)
    q.hide(k, "panel", wear=1.6, rough=.66)
    q.bordered(k, d, s, 0)
    q.lines(q.of("trousers", "panel_rims"), "lapel", .60)
    q.leather(q.of("trousers", "panel_red"), C["redskin"], wear=1.2, rough=.74)
    q.lines(q.of("trousers", "leg_seams"))
    # ginocchiere e cinghiette
    q.hide(q["knees"], "panel", wear=1.8, rough=.62)
    q.lines(q.of("knees", "knee_rims"), "lapel", .58)
    q.lines(q.of("knees", "leg_seams"))
    q.silver(q.of("knees", "knee_studs"))
    q.strap("knee_straps", 9.5, "brown", "brown2", 2.2, 2.)
    q.silver(q["knee_frames"])
    q.dirt(.38 * step(q.z, 620, 470) * m)
    q.finish()


def boots():
    q = Epic("boots")
    m = q["boots"]
    q.hide(m, "boot", wear=1.3, rough=.60)
    q.lines(q.of("boots", "welts"), "lapel")
    q.leather(q.of("boots", "soles"), C["sole"], wear=.6, rough=.90)
    q.lines(q.of("boots", "boot_seams"))
    q.dirt(m * .45 * step(q.z, 100, 20))
    # gambale: pelo attorno, cuoio davanti con la linguetta
    m = q["shaft"]
    front, tongue = q.of("shaft", "boot_front"), q.of("shaft", "boot_tongue")
    seams, metal = q.of("shaft", "boot_seams"), q.of("shaft", "boot_silver")
    q.fur(m - front - tongue - seams - metal, "shaft", bright=.7)
    q.hide(front, "coat", wear=1.6, rough=.62)
    d, s = q.hem(tongue)
    q.hide(tongue, "panel", wear=1.7, rough=.62)
    q.bordered(tongue, d, s, 0)
    q.lines(seams)
    q.silver(metal)
    q.strap("boot_straps", 10.5, "brown", "brown2", 2.4, 2.2)
    q.silver(q["boot_frames"])
    q.dirt(.30 * step(q.z, 200, 100) * m)
    q.finish()


def gloves():
    q = Epic("gloves")
    m = q["gloves"]
    q.hide(m, "glove", wear=1.4, rough=.68, grain=4.2, scuff=.3)
    k = q.of("gloves", "glove_pads")
    d, s = q.hem(k)
    q.hide(k, "pad", wear=1.7, rough=.62, grain=4.2)
    q.bordered(k, d, s, 0)
    q.twine(q.of("gloves", "hand_lace"), "brown")
    q.silver(q["hand_plate"])
    # bracciali trapuntati, orli, cinghiette e fibbie
    q.hide(q["bracers"], "panel", wear=1.7, rough=.62, grain=4.5)
    q.lines(q.of("bracers", "bracer_rims"), "lapel", .58)
    q.leather(q.of("bracers", "bracer_straps"), C["brown"], wear=1.5, rough=.64, grain=4.2)
    q.silver(q.of("bracers", "bracer_silver"))
    q.finish()


def cap():
    q = Epic("cap")
    q.fur(q["hood"], "hood", bright=.7)
    q.cloth(q["hood_lining"], "lining", 4.5, .05)
    m = q["ears"]
    q.fur(m, "ears", plain=True, bright=.6)
    q.fur(q.of("ears", "ears_in"), "ears", plain=True, bright=1.12)
    q.ao = np.maximum(q.ao, .55 * m)
    q.finish()


if __name__ == "__main__":
    jobs = [Process(target=globals()[name]) for name in [a for a in sys.argv[1:] if a != "--bozza"] or ITEMS]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    sys.exit(any(job.exitcode for job in jobs))
