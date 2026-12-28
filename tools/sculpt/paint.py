"""Di cosa sono fatte le figure: ogni materiale dice colore (sRGB 0–1), ruvidità, metallo e quanto arde in ogni punto. `edge` spigoli
consumati, `deep` incavi, `up` quanto guarda in su. Quelli che conoscono le misure di una figura (la sua pelle, la sua stoffa) stanno
nel suo file, in `PAINT`."""
import numpy as np

from sdf import F, V, fbm, noise, smooth


def mix(a, b, t):
    return a + (b - a) * np.asarray(t)[:, None]


def rgb(*c):
    return np.array(c, F) / 255.0


def flat(c, n):
    return np.tile(c, (n, 1)).astype(F)


def rust(p, edge, deep, up, base, bright, much=.5):
    n = len(p)
    big, small = fbm(p, .09, 1), fbm(p, .018, 5)
    red = smooth(.62 - .3 * much, .78 - .2 * much, big * .6 + small * .4 + deep * .25)
    c = mix(flat(base, n), flat(rgb(46, 43, 42), n), small * .8)
    c = mix(c, mix(flat(rgb(104, 56, 30), n), flat(rgb(142, 82, 42), n), noise(p, .007, 3)), red * .85)
    c = mix(c, flat(rgb(38, 27, 22), n), np.clip(deep * 1.2, 0, .8))
    worn = np.clip(edge * 1.5 - .15, 0, 1) * smooth(.25, .6, noise(p, .02, 8) + .15)
    c = mix(c, flat(bright, n), worn * .85)
    return c, np.clip(.62 + .28 * red - .22 * worn, .3, 1), np.clip(.75 - .75 * red, 0, 1), 0


def iron(p, *a):
    return rust(p, *a, rgb(84, 80, 78), rgb(168, 160, 150), .55)


def splint(p, *a):
    return rust(p, *a, rgb(76, 70, 66), rgb(156, 146, 134), .62)


def steel(p, *a):
    return rust(p, *a, rgb(104, 100, 98), rgb(184, 178, 170), .4)


def bronze(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(116, 88, 46), n), flat(rgb(88, 62, 36), n), fbm(p, .03, 2))
    c = mix(c, flat(rgb(84, 122, 102), n), smooth(.5, .72, fbm(p, .035, 7) + deep * .35) * .8)      # verderame
    c = mix(c, flat(rgb(36, 28, 20), n), np.clip(deep * 1.1, 0, .75))
    worn = np.clip(edge * 1.6 - .1, 0, 1)
    return mix(c, flat(rgb(204, 168, 100), n), worn * .8), np.clip(.5 - .15 * worn + .3 * deep, .3, 1), np.full(n, .7), 0


def mail(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(96, 90, 86), n), flat(rgb(112, 66, 40), n), smooth(.42, .7, fbm(p, .07, 4)) * .8)
    c = mix(c, flat(rgb(24, 20, 19), n), np.clip(deep * 1.9, 0, .92))
    return mix(c, flat(rgb(160, 150, 138), n), np.clip(edge * .8 - .1, 0, .6)), np.full(n, .6), np.full(n, .55), 0


def hide_of(a, b, light, rough=.85):
    def paint(p, edge, deep, up):
        n = len(p)
        c = mix(flat(a, n), flat(b, n), fbm(p, .04, 3))
        c = c * (.86 + .28 * noise(p, .006, 9))[:, None]
        c = mix(c, c * .3, np.clip(deep * 1.1, 0, .85))
        return mix(c, flat(light, n), np.clip(edge * 1.1 - .15, 0, .6)), np.full(n, rough), np.zeros(n), 0
    return paint


leather = hide_of(rgb(74, 52, 36), rgb(52, 36, 26), rgb(130, 98, 66))
strap = hide_of(rgb(96, 62, 38), rgb(64, 42, 28), rgb(158, 116, 74), .75)
hide = hide_of(rgb(112, 86, 60), rgb(78, 58, 42), rgb(164, 134, 98))
wool = hide_of(rgb(78, 70, 62), rgb(58, 50, 46), rgb(112, 100, 88), .95)


def fur(p, edge, deep, up):
    n = len(p)
    s = np.stack([p[:, 0], p[:, 1], p[:, 2] * .25], 1)
    strand = noise(s, .007, 5) * .6 + noise(s, .016, 2) * .4
    c = mix(flat(rgb(66, 54, 46), n), flat(rgb(146, 126, 104), n), smooth(.3, .8, strand))
    c = mix(c, flat(rgb(92, 70, 50), n), smooth(.45, .7, fbm(p, .09, 6)) * .6)
    return mix(c, flat(rgb(30, 24, 21), n), np.clip(deep * 1.3, 0, .85)), np.full(n, 1.0), np.zeros(n), 0


def eye(p, edge, deep, up):
    n = len(p)
    return flat(rgb(30, 28, 28), n), np.full(n, .4), np.zeros(n), 1


def oak(p, edge, deep, up):
    n = len(p)
    s = np.stack([p[:, 0], p[:, 1], p[:, 2] * .05], 1)
    c = mix(flat(rgb(72, 49, 32), n), flat(rgb(110, 79, 51), n), smooth(.3, .7, fbm(s, .012, 31, 3)))
    c = mix(c, flat(rgb(88, 75, 61), n), smooth(.45, .75, fbm(p, .16, 5)) * .5)                    # ingrigita
    c = mix(c, flat(rgb(56, 38, 26), n), smooth(.55, .75, fbm(s, .03, 12)) * .6)
    c = mix(c, flat(rgb(26, 18, 14), n), np.clip(deep * 1.4, 0, .9))
    c = mix(c, flat(rgb(160, 126, 84), n), np.clip(edge * 1.2 - .1, 0, .65))
    return c, np.full(n, .88), np.zeros(n), 0


def ice(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(98, 148, 178), n), flat(rgb(188, 220, 234), n), fbm(p, .03, 2))
    c = mix(c, flat(rgb(232, 244, 250), n), np.clip(edge * 1.5, 0, .9))
    return mix(c, flat(rgb(52, 92, 124), n), np.clip(deep, 0, .7)), np.full(n, .22), np.zeros(n), 0


def root(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(84, 62, 42), n), flat(rgb(58, 42, 30), n), fbm(p, .02, 2))
    c = mix(c, mix(flat(rgb(74, 92, 38), n), flat(rgb(120, 134, 62), n), noise(p, .008, 4)), smooth(-.1, .5, up + 1.2 * (fbm(p, .04, 6) - .5)))
    return mix(c, flat(rgb(26, 20, 15), n), np.clip(deep * 1.2, 0, .85)), np.full(n, .95), np.zeros(n), 0


def bone(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(196, 182, 148), n), flat(rgb(158, 138, 102), n), fbm(p, .04, 6))
    c = mix(c, flat(rgb(96, 74, 52), n), smooth(.5, .75, fbm(p, .02, 9) + deep * .3) * .7)
    c = mix(c, flat(rgb(44, 34, 28), n), np.clip(deep * 1.2, 0, .85))
    return mix(c, flat(rgb(226, 214, 184), n), np.clip(edge * 1.1 - .1, 0, .8)), np.full(n, .62), np.zeros(n), 0


def horn(p, edge, deep, up):
    """Artigli: neri alla radice, consumati in punta."""
    n = len(p)
    c = mix(flat(rgb(34, 29, 28), n), flat(rgb(64, 52, 44), n), fbm(p, .012, 4))
    c = mix(c, flat(rgb(16, 13, 13), n), np.clip(deep, 0, .7))
    return mix(c, flat(rgb(140, 120, 94), n), np.clip(edge * 1.2 - .2, 0, .75)), np.full(n, .38), np.zeros(n), 0


def rope(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(136, 112, 78), n), flat(rgb(96, 76, 54), n), fbm(p, .03, 3))
    c = mix(c, flat(rgb(40, 31, 25), n), np.clip(deep * 1.5, 0, .85))
    return mix(c, flat(rgb(186, 162, 118), n), np.clip(edge * .9 - .1, 0, .6)), np.full(n, .95), np.zeros(n), 0


def linen(p, edge, deep, up):
    """Lino da sepoltura: ingiallito, macchiato di terra e di quello che c'era dentro."""
    n = len(p)
    c = mix(flat(rgb(168, 152, 122), n), flat(rgb(128, 110, 84), n), smooth(.35, .7, fbm(p, .07, 2)))
    c = mix(c, flat(rgb(84, 62, 44), n), smooth(.52, .72, fbm(p, .045, 12)) * .75)                    # macchie
    c = mix(c, flat(rgb(74, 34, 28), n), smooth(.60, .74, fbm(p, .06, 21)) * .6)                       # sangue vecchio
    weave = .90 + .16 * (np.sin((p[:, 0] + p[:, 1]) * 1300) * np.sin(p[:, 2] * 1300) > 0)
    c = mix(c * weave[:, None], flat(rgb(34, 27, 23), n), np.clip(deep * 1.4, 0, .85))
    return mix(c, flat(rgb(204, 190, 158), n), np.clip(edge * .9 - .15, 0, .55)), np.full(n, .95), np.zeros(n), 0
