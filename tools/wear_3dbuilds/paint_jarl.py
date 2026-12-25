"""Outfit sopra una base, 6) materiali dell'outfit dello jarl: acciaio lucido, oro vecchio con la patina negli incavi, granati, lana avorio, rosso scuro, cuoio bruno.
Come paint_raven.py: di chi è ogni pixel lo dice outfit_bake.py (`of`). In più l'acciaio lucido (`polished`), i granati (`garnet`) e `metals`, che trova da sé
oro, volute e granati di un pezzo dal nome delle sculture: a mano restano solo il fondo di ogni pezzo e i tessuti.
Uso, dalla radice del progetto: python tools/wear_3dbuilds/paint_jarl.py [--bozza] [capo …]   (--bozza: un quarto dei pixel, per provare i colori in un minuto)"""
from paint_raven import *

WORK = "art/blender/items/wear/jarl"
# la luce fredda del gioco carica il blu: l'acciaio si dipinge appena caldo, oro, avorio e rosso più caldi di come si vogliono vedere
TINT = dict(steel="#8b8276", steel_lo="#2b2724", steel_hi="#f1ede4", dark="#5f5b55", dark_lo="#1f1c1a", dark_hi="#d2cdc2", inner="#4a4642", inner_lo="#1b1918", inner_hi="#a29c92", scroll="#a09a8f", scroll_lo="#34302c", scroll_hi="#f7f3ea",
            gold="#ab7f3a", gold_lo="#35210d", gold_hi="#f2d694", relief="#bb8d45", relief_lo="#37220e", relief_hi="#f7dc9c", horn="#6e4a22", horn_lo="#241508", horn_hi="#cf9f58",
            garnet="#86101a", garnet_lo="#2a0408", garnet_hi="#e2564a", eye="#b5141a", eye_hi="#ff7044", mouth="#a8282c", mouth_lo="#7d1e22", pupil="#0d0605", ivory="#c9bb9b", ivory_lo="#6b5439",
            wool="#b5a07a", red="#5c151b", legs="#4a281d", bone="#cdbf9f", bone_lo="#6e5b42", braid="#b07f35", brown="#4a3022", brown2="#38241b", trimdark="#241712", boot="#4b2f20", sole="#2c211a",
            glove="#24201f", pad="#302a28", waist="#38261d", tan="#8b6850", oil="#1f1511", dirt="#3c332a", thread="#9a8461")
C.update({k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255 for k, v in TINT.items()})
GOLDS = ("cuirass_gold", "dragons", "collar_gold", "shoulder_gold", "dragon_scales", "shoulder_dragons", "back_disc", "belt_gold", "skirt_gold", "knee_gold", "shin_gold", "boot_gold", "vambraces_gold", "helmet_gold",
         "extra_crest", "extra_dome", "extra_inlay")                              # sculture d'oro
SCROLLS = ("skirt_scrolls", "knee_scrolls", "vambraces_scrolls")                  # volute d'acciaio in rilievo
GEMS = ("dragons_eyes", "collar_gems", "shoulder_gems", "dragon_eyes", "back_gems", "belt_gems", "skirt_gems", "knee_gems", "vambraces_gems", "helmet_gems", "extra_crest_eyes", "extra_dome_gems", "extra_inlay_gems")


class Jarl(Raven):
    work, size, shade = WORK, dict.fromkeys(ITEMS, 1024), (.55, .45, 1.2)

    def polished(self, m, tint="steel", bright=1., rough=.31, metal=.76):
        """acciaio lucidato: tono quasi unito, colpi di martello appena accennati, scuro solo negli incavi, spigoli chiari e graffi sottili"""
        self.burnished(m, tint, bright, .16, 1.1, rough, metal, .35)

    def garnet(self, k, bright=1.):
        """granato a cupola: rosso cupo sui fianchi, acceso in fondo dove la luce lo attraversa; il punto di luce lo fa il motore"""
        i = np.nonzero(k > .004)[0]
        low = self.low_(i)
        c = mix(np.tile(C["garnet_lo"], (len(i), 1)), C["garnet"] * bright, step(self.ts[i, 2], .35, .95) * (1 - .6 * low))
        c = mix(c, C["garnet_hi"], .30 * step(-self.nor[i, 2], .05, .75) + .16 * step(self.ts[i, 2], .93, 1.))
        self.put(i, k[i], c, .14, 0.)
        self.metal[i] *= 1 - k[i]
        self.ao[i] = np.maximum(self.ao[i], .8 * k[i])                            # piccoli e incassati: con la loro ombra sembrerebbero buchi neri

    def flesh(self, k):
        """bocca e lingua dei draghi: smalto rosso cupo, nero in gola"""
        i = np.nonzero(k > .004)[0]
        self.put(i, k[i], mix(np.tile(C["mouth"], (len(i), 1)), C["mouth_lo"], step(self.low_(i), .15, .8)), .66, 0.)
        self.metal[i] *= 1 - k[i]
        self.ao[i] = np.maximum(self.ao[i], .75 * k[i])

    def eyes(self, k, pupil):
        """occhi di granato acceso con la pupilla a fessura: sono larghi una decina di pixel, quindi niente ombra negli angoli"""
        i = np.nonzero(k + pupil > .004)[0]
        c = mix(np.tile(C["eye"], (len(i), 1)), C["eye_hi"], .55 * step(self.nor[i, 2], -.2, .7))
        self.put(i, (k + pupil)[i], mix(c, C["pupil"], pupil[i]), .22, 0.)
        self.metal[i] *= 1 - (k + pupil)[i]
        self.ao[i], self.deep[i] = np.maximum(self.ao[i], .9), self.deep[i] * .3

    def metals(self, *pieces, gold="gold", bright=1., patina=0.):
        """oro, volute e granati appoggiati su un pezzo; patina = mm di scuro largo attorno all'oro, dove il panno non arriva a lucidare"""
        for piece in pieces:
            have = lambda names: [s for s in names if s in self.srcs]
            k = self.of(piece, *have(SCROLLS))
            if k.any():
                self.halo(k, .45, 2.5)
                self.polished(k, "scroll")
            k = self.of(piece, *have(GOLDS), clean=1.)
            if k.any():
                if patina:
                    self.halo(k, .62, patina)
                self.halo(k, .50, 2.5)
                self.gold(k, bright, gold)
            k = self.of(piece, *have(GEMS))
            if k.any():
                self.halo(k, .55, 1.6)
                self.garnet(k)


def coat():
    q = Jarl("coat")
    q.ao = np.maximum(q.ao, .45 * (q["tunic"] + q["sleeves"]) + .42 * (q["cuirass"] + q["emblem"]) + .40 * q["collar"] + .50 * (q["skirt_plates"] + q["skirt_gold"]) + .45 * (q["lames"] + q["shoulder_cap"] + q["dragon_heads"]) + .62 * q["shoulder_cloth"])
    # lana d'avorio a spina di pesce; sotto le lastre è in ombra. Fascia rossa e treccia d'oro
    for piece in ("tunic", "sleeves"):
        q.cloth(q[piece], "wool", 5., .10, 15.)
    q.tone(q["tunic"], 1 - .45 * step(q.z, 760, 1000))
    q.dirt(.22 * step(q.z, 740, 690) * q["tunic"])
    k = q.of("tunic", "hem_band")
    q.halo(k, .35, 3.)
    q.cloth(k, "red", 4.)
    k = q.of("sleeves", "extra_bands")
    q.halo(k, .35, 3.)
    q.cloth(k, "red", 4.)
    end = np.abs(q.x) - 442                                                       # in alto, sotto calotta e lame, la manica è imbottitura: rossa come il panno, così un lembo che spunta nei gesti non si nota
    k = q["sleeves"] * (1 - step(end, -.6, .6))
    q.halo(k, .35, 3.)
    q.cloth(k, "red", 4.)
    q.ao = np.maximum(q.ao, .62 * k)
    q.thread_(q["sleeves"] * step(np.abs(end), 2., 1.2), "braid", 2.4)            # orlo dritto attorno al braccio, col filo delle altre fasce
    for piece in ("tunic", "sleeves"):
        q.thread_(q.of(piece, "extra_embroidery"), "braid", 2.4)
    # corazza, coi due draghi sulla loro lastra: stesso acciaio, annerito attorno all'oro
    for piece in ("cuirass", "emblem"):
        q.polished(q[piece])
        q.leather(q.of(piece, "cuirass_piping"), C["brown2"], wear=1.2, rough=.62)
    q.metals("cuirass")
    q.metals("emblem", gold="relief", patina=9.)
    # collare
    q.leather(q["collar"], C["brown"], wear=1.3, rough=.62)
    q.metals("collar")
    q.gold(q["collar_rim"])
    # spalle: panno, lame, calotta di scaglie, teste
    q.cloth(q["shoulder_cloth"], "red", 4.)
    for piece in ("lames", "shoulder_cap"):
        q.polished(q[piece], "dark", rough=.36)
    k = q.of("shoulder_cap", "dragon_scales") * (np.abs(q.x) > 271)               # sulla piega sotto le scaglie la cottura pesca una fila di pixel d'oro
    k = k * (q.soft(k, 3.) < .5)
    q.mend(k, 4.)
    q.src[k > .5] = q.srcs.index("shoulder_plates")
    q.metals("lames", "shoulder_cap")
    q.gold(q["dragon_heads"], 1.04)
    q.flesh(q.of("dragon_heads", "dragon_mouth", clean=2.) + q["dragon_tongue"])
    q.eyes(q.of("dragon_heads", "dragon_eyes"), q.of("dragon_heads", "dragon_pupils"))
    q.gold(q["dragon_horns"], 1., "horn")
    q.ivory(q["dragon_teeth"])
    q.gold(q["back_disc"])
    q.metals("back_disc")
    # cinturone e gonna di lastre
    q.leather(q["belt"], C["brown"], wear=1.3, rough=.62)
    q.ao = np.maximum(q.ao, .45 * q["belt"])
    q.gold(q["belt_gold"])
    q.metals("belt_gold")
    q.polished(q["skirt_plates"])
    q.gold(q["skirt_gold"])
    q.metals("skirt_plates", "skirt_gold")
    q.finish()


def trousers():
    q = Jarl("trousers")
    m = q["trousers"]
    q.cloth(m, "legs", 5.5, .09, 14.)
    q.tone(m, 1 + .06 * step(q.z, 700, 950) - .12 * step(q.z, 620, 440))
    k = q.of("trousers", "waist")
    d, s = q.hem(k)
    q.leather(k, C["waist"], wear=1.2, rough=.76)
    q.bordered(k, d, s, 4.)
    q.polished(q["knee_guards"])
    q.metals("knee_guards")
    q.strap("knee_straps", 10.5, "brown2", "trimdark", 2.4, 2.2)
    q.dirt(.30 * step(q.z, 620, 470) * m)
    q.finish()


def boots():
    q = Jarl("boots")
    m = q["boots"]
    q.leather(m, C["boot"], wear=1.4, rough=.60)
    under = m * step(-q.low[:, 2], .55, .75) * step(q.z, 16, 10)
    q.ao, q.deep, q.edge = q.ao + (1 - q.ao) * under, q.deep * (1 - under), q.edge * (1 - under)      # sotto, la cottura prende il fondo dello stivale, che sta dentro la suola ed è tutto in ombra
    q.ts = mix(q.ts, np.array((0, 0, 1), np.float32), under)
    q.leather(np.maximum(q.of("boots", "soles"), under), C["sole"], wear=.6, rough=.90)
    q.dirt(m * .26 * step(q.z, 110, 20))
    q.leather(q["shin_cuff"], C["brown2"], wear=1.3, rough=.66)
    for piece in ("shin_guards", "boot_plates"):
        q.polished(q[piece])
    q.metals("shin_guards", "boot_plates")
    q.dirt((q["shin_guards"] + q["boot_plates"]) * .20 * step(q.z, 170, 50))
    q.finish()


def gloves():
    q = Jarl("gloves")
    m = q["gloves"]
    q.leather(m, C["glove"], wear=1.5, rough=.68, grain=4.2)
    k = q.of("gloves", "glove_pads")
    d, s = q.hem(k)
    q.leather(k, C["pad"], wear=1.7, rough=.64, grain=4.2)
    q.bordered(k, d, s, 3., 5., 3.5, 1.5)
    q.tone(m * step(np.abs(q.x), 850, 940), .92)
    q.polished(q["vambraces"])
    q.metals("vambraces")
    q.finish()


def cap():
    q = Jarl("cap")
    m = q["helmet"]
    q.ao = np.maximum(q.ao, .45 * m)
    q.polished(m)
    q.tone(m, 1 + .06 * step(q.z, 1780, 1900))
    q.polished(q.of("helmet", "helmet_plates"), "dark", 1.12, .34)
    q.metals("helmet")
    q.ao, q.deep = np.maximum(q.ao, .74 * q["crest"]), q.deep * (1 - .4 * q["crest"])      # testina piccola e attaccata all'elmo: con tutta la sua ombra, da dietro e dall'alto era nera
    q.gold(q["crest"])
    q.metals("crest")
    q.metal = np.minimum(q.metal, .59)                                            # è tutto metallo: di più, in gioco riflette il cielo ed esce slavato
    q.finish()


if __name__ == "__main__":
    jobs = [Process(target=globals()[name]) for name in [a for a in sys.argv[1:] if a != "--bozza"] or ITEMS]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    sys.exit(any(job.exitcode for job in jobs))
