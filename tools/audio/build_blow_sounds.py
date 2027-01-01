"""I colpi, a strati (docs/combat.md → «Come suona un colpo»): fruscio, impatto dell'arma, chi lo prende, schianto del colpo forte;
poi quello che i nemici fanno arrivare addosso: schianti, fuoco, ghiaccio, il corno.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_blow_sounds.py [hits|bodies|crits|swings|slams|claws|bolts|bursts|strucks]
Uscita: assets/third_party/freesound/blows/ e randomizer in game/systems/combat/sounds/ (quelli dei nemici in game/world/enemies/sounds/).
Scelti a orecchio dall'utente il 2026-12-25 fra 2-3 candidati a testa: numeri e tagli qui sotto sono i suoi.
Tempi: impatti, corpi e schianti partono all'istante del colpo. I fruscii hanno il massimo a un secondo fisso (LIGHT, HEAVY…): il
gesto li fa partire perché cada 0,045 s prima dell'impatto (ActionData.swing_at, controllo in tools/audio/check_sync.py).
"""
import sys

from sound_kit import *

OUT = FS / "blows"
RES = "game/systems/combat/sounds"
ONLY = sys.argv[1:]
LIGHT, HEAVY, HEAVY_STRONG, WHIRL = 0.16, 0.31, 0.28, 0.09     # secondi del massimo di ogni fruscio
L = lambda x, db=-20.0: level(x, db)
names: dict[str, list[str]] = {}


def out(group, count, make, lufs, note, pitch=1.05, volume=1.5, res=RES, **kw):
    kw.setdefault("tail", 48)
    for i in range(count):
        f = OUT / f"{group}_{i + 1:02d}.ogg"
        save(make(i), f, lufs, note, passes=3, **kw)
        names.setdefault(group, []).append(f.relative_to(ROOT).as_posix())
    bank(f"{res}/{group}.tres", names[group], pitch, volume)


def cut(sid, a, d, st, lo, hi, i=0.002, o=0.15):
    return fade(rec(sid, a, d, st, af=f"highpass=f={lo},lowpass=f={hi}"), i, o)


# --- mattoni ----------------------------------------------------------------------------------------------------------

stab = lambda st=0.0: cut(179222, 0.10, 0.34, st, 45, 9500, 0.002, 0.16)       # coltello in un cavolo
melon = lambda st=0.0: cut(411742, 0.34, 0.30, st, 60, 9500, 0.002, 0.16)      # coltello in un melone
pull = lambda st=0.0: cut(411742, 1.66, 0.34, st, 120, 8500, 0.03, 0.12)       # e la lama che esce
swede = lambda st=0.0: cut(385966, 0.21, 0.36, st, 45, 8000, 0.002, 0.2)       # lama grande in una rapa
armor1 = lambda st=0.0: cut(568170, 0.03, 0.42, st, 45, 10000, 0.012, 0.2)     # spada su un'armatura
armor2 = lambda st=0.0: cut(568169, 0.10, 0.42, st, 60, 10000, 0.008, 0.2)
wet = lambda st=0.0: cut(411122, 0.235, 0.30, st, 80, 8000, 0.004, 0.15)       # spada nel corpo: la carne
big1 = lambda st=0.0: cut(547042, 0.0, 0.62, st, 38, 9500, 0.001, 0.3)         # spada grande che colpisce
big2 = lambda st=0.0: cut(547036, 0.0, 0.62, st, 38, 9500, 0.001, 0.3)
flesh = lambda st=0.0, d=0.34: cut(522091, 0.02, d, st, 40, 9000, 0.002, 0.18)     # carne battuta
squash = lambda st=0.0: cut(739184, 0.05, 0.38, st, 45, 8500, 0.002, 0.2)      # ascia in un'anguria
chop = lambda st=0.0: cut(536736, 0.05, 0.36, st, 55, 7500, 0.002, 0.2)        # accettata su un ceppo
crunch = lambda st=0.0, d=0.36: cut(784768, 0.03, d, st, 45, 8500, 0.001, 0.16)    # osso e carne che cedono
punch = lambda st=0.0, d=0.24: fade(rec(842508, 0.02, d, st, af="lowpass=f=5000"), 0.002, 0.14)   # il peso: sotto i 100 Hz, corto
major = lambda st=0.0: cut(399183, 0.07, 0.45, st, 45, 9500, 0.002, 0.25)
dull = lambda st=0.0: cut(653370, 0.0, 0.4, st, 45, 6500, 0.001, 0.25)         # tonfo sordo
soft = lambda st=0.0: cut(743678, 0.14, 0.34, st, 45, 7000, 0.003, 0.18)
clank = lambda st=0.0: cut(616492, 0.09, 0.36, st, 350, 9500, 0.001, 0.22)     # lama su ferro
glue = lambda x, wet_db=-17.0: room(x, "bosco", wet_db)


def bone(i, st=0.0):
    sid, a, d = ((630594, 0.0, 0.26), (630593, 0.0, 0.24), (630592, 0.0, 0.26), (392883, 0.13, 0.2), (578874, 0.19, 0.14))[i % 5]
    return cut(sid, a, d, st, 90, 9000, 0.001, 0.08)


# --- impatto di ogni arma, `i` = variante ------------------------------------------------------------------------------

def sword(i):
    s = (0.0, 1.0, -1.0, 0.5)[i]
    return glue(hit([(L((armor1, armor2)[i % 2](s)), 0, 0), (L((stab, melon)[i % 2](s + 1)), 0, -4), (L(wet(s)), 0.012, -8), (L(punch(1, 0.16)), 0, -7)], 0.42))


def seax(i):
    s = (2.0, 3.0, 1.0, 2.5)[i]
    return glue(hit([(L(melon(s)), 0, 0), (L(stab(s + 1)), 0, -3), (L(wet(s + 1)), 0.01, -9)], 0.34))


def spear(i):
    s = (0.0, -1.0, 1.0, -0.5)[i]
    return glue(hit([(L(stab(s - 1)), 0, 0), (L(swede(s + 1)), 0, -3), (L(pull(s)), 0.17, -13)], 0.46))


def axe(i):
    s = (0.0, -1.0, 0.7, -0.5)[i]
    return glue(hit([(L(squash(s - 1)), 0, 0), (L(chop(s - 3)), 0, -3), (L(bone(i, -2)), 0.02, -7), (L(punch(-1)), 0, -4)], 0.52))


def hammer(i):
    s = (0.0, -1.0, 0.7, -0.5)[i]
    return glue(hit([(L(dull(s - 4)), 0, 0), (L(soft(s - 3)), 0, -2), (L(crunch(s - 2, 0.34)), 0.012, -4), (L(punch(-3, 0.3)), 0, -2)], 0.6))


def hits():
    out("hit_sword", 4, sword, -17, "spada: lama su cuoio e carne", quiet=SHARP)
    out("hit_seax", 4, seax, -17, "seax: come la spada, più leggero e più acuto", quiet=SHARP)
    out("hit_spear", 4, spear, -17, "lancia: la punta che entra e si ritira", quiet=SHARP)
    out("hit_axe", 4, axe, -17, "ascia: polpa pesante, legno duro e osso sotto", quiet=SHARP)
    out("hit_hammer", 4, hammer, -17, "martello: niente taglio, tonfo largo e ossa", quiet=SHARP)


# --- di che cosa è fatto chi lo prende (EnemyData.body_sound): sotto l'impatto dell'arma ---------------------------------

def on_bone(i):
    return hit([(L(bone(i, -3)), 0, 0), (L(cut(637746, (0.25, 2.05, 4.2)[i], 0.3, -8, 20, 5200, 0.001, 0.1)), 0.01, -3)], 0.35)


def on_iron(i):
    blade = (clank(0), armor2(1), fade(rec(1418, 0.0, 0.22, -4, af="highpass=f=300"), 0.001, 0.12))[i]
    return hit([(L(blade), 0, 0), (L(cut(588277, (9.05, 14.02, 17.82)[i], 0.4, -3, 250, 6500, 0.001, 0.25)), 0.0, -6)], 0.45)


def on_flesh(i):
    s = (0.0, 1.0, -1.0)[i]
    return hit([(L(wet(s - 1)), 0, 0), (L(flesh(s + 1, 0.24)), 0, -4)], 0.35)


def rime(i):        # la brina del draugr che si scheggia
    return fade(rec(785104, (9.47, 12.77, 14.77)[i], 0.45, 0, af="highpass=f=500"), 0.005, 0.3)


def on_ice(i):
    return hit([(L(on_bone(i)), 0, 0), (L(rime(i)), 0.01, -2)], 0.5)


def bodies():
    for group, make, note in (("body_bone", on_bone, "osso secco"), ("body_iron", on_iron, "ferro di una corazza"), ("body_flesh", on_flesh, "carne"), ("body_ice", on_ice, "osso e brina che si scheggia")):
        out(group, 3, make, -20, f"chi prende il colpo: {note}", quiet=SHARP)


# --- colpo forte: uno strato senza arma, sopra l'impatto di quella che si ha in mano ---------------------------------------

def crit(i):
    s = (0.0, -1.0, 1.0, -0.5)[i]
    p = [(L(fx((big1, big2)[i % 2](s), "lowpass=f=6500")), 0, 0), (L(bone((3, 0, 4, 1)[i], -1)), 0.03, -2), (L(soft(s - 3)), 0, -4), (L(crunch(s - 1, 0.3)), 0.012, -6), (L(punch(-2, 0.28)), 0, -4)]
    return glue(hit(p, 0.72), -15)


def crit_dry(i):
    s = (-1.0, 1.0, -0.5)[i]
    return glue(hit([(L(major(s - 1)), 0, 0), (L(dull(s - 3)), 0, -3), (L(bone((3, 0, 1)[i])), 0.026, -3), (L(punch(-1, 0.26)), 0, -2)], 0.62), -15)


def crits():
    out("crit", 4, crit, -16, "colpo forte: l'osso che cede sotto un colpo pieno", quiet=SHARP)
    out("crit_dry", 3, crit_dry, -16, "colpo pieno su alberi e rocce: schianto secco, senza sangue", quiet=SHARP)


# --- fruscii ----------------------------------------------------------------------------------------------------------

def light(i, strong=False):
    s = (0.0, 1.5, -1.0, 0.7)[i]
    stick = rec((719637, 719636, 59992, 60004)[i], 0.0, 0.42, s + 2, af="highpass=f=130")
    if strong:
        p = [(rec((840717, 840716)[i % 2], 0.03, 0.6, s, af="highpass=f=200,lowpass=f=9000"), 0), (stick, -5)]      # la lama che si sente
    else:
        p = [(stick, 0), (rec((485259, 485252)[i % 2], 0.0, 0.5, s, af="highpass=f=220,lowpass=f=9000"), -4)]
    return hit([(fade(L(x), 0.02, 0.12), 0, g) for x, g in p], 0.5, LIGHT, 0.12)


def big(st):
    return rec(475131, 0.0, 0.6, st, af="highpass=f=90,lowpass=f=6500")


def heavy(i, strong=False):
    s = (0.0, -1.5, 1.0)[i]
    axe_air = rec(514162, 0.05, 0.4, s - 2, af="highpass=f=90")
    if strong:
        p = [(big(s - 3), 0), (rec(367182, 0.0, 0.7, s + 3, af="highpass=f=80"), -5), (axe_air, -6)]
    else:
        p = [(rec(855844, 0.0, 0.6, s - 4, af="highpass=f=90"), 0), (axe_air, -3), (big(s - 1), -5)]
    return hit([(fade(L(x), 0.05, 0.2), 0, g) for x, g in p], 0.85, HEAVY_STRONG if strong else HEAVY, 0.2)


def whirl(i):
    """Il Giro: la lama passa subito davanti (il primo che prende sta lì) e continua per tutto il giro, 0,28 s."""
    s = (0.0, -1.5, 1.0)[i]
    first = big(s - 1)
    first = fade(first[int(max(peak_time(first) - WHIRL, 0.0) * SR):], 0.03, 0.2)
    second = fade(rec(367182, 0.0, 0.7, s + 3, af="highpass=f=80"), 0.05, 0.25)
    return hit([(L(first), 0, 0), (L(second), 0.09, -2), (L(fade(big(s - 3), 0.05, 0.2)), 0.17, -3)], 0.75, WHIRL, 0.25)


def swings():
    out("swing_blade", 4, light, -20, "spada, seax e lancia nell'aria, massimo a 0,16 s", lead=None)
    out("swing_blade_strong", 4, lambda i: light(i, True), -20, "terzo colpo di spada, seax e lancia: la lama si sente, massimo a 0,16 s", lead=None)
    out("swing_heavy", 3, heavy, -20, "ascia e martello nell'aria, massimo a 0,31 s", lead=None)
    out("swing_heavy_strong", 3, lambda i: heavy(i, True), -20, "terzo colpo di ascia e martello, e il Balzo: massimo a 0,28 s", lead=None)
    out("swing_whirl", 3, whirl, -20, "il Giro: massimo a 0,09 s, poi segue la lama", lead=None)


# --- terra e roccia che prendono il colpo -------------------------------------------------------------------------------

def slam(i, rock=False):
    s = (0.0, -1.5, 1.0)[i]
    smash = cut(522099, 0.0, 0.75, s, 32, 5000, 0.001, 0.4)
    bits = lambda a: cut(567249, a, 0.8, s - 1, 250, 6500, 0.05, 0.5)
    if rock:
        p = [(L(fade(rec(513694, 0.09, 0.8, s - 3, af="highpass=f=45"), 0.002, 0.4)), 0, 0), (L(smash), 0, 0), (L(bits((0.45, 1.5, 2.3)[i])), 0.1, -7), (L(chop(-6)), 0, -8)]
    else:
        p = [(L(cut(504626, 0.34, 0.6, s - 2, 40, 6000, 0.003, 0.3)), 0, 0), (L(fade(rec(319222, 0.26, 0.5, s - 2, af="highpass=f=40"), 0.002, 0.25)), 0.004, -3), (L(smash), 0, 0),
             (L(cut((504435, 504428)[i % 2], 0.0, 0.7, s - 1, 200, 6500, 0.002, 0.4)), 0.01, -9), (L(bits((0.2, 1.1, 2.0)[i])), 0.16, -13)]
    return room(hit(p, 1.25, 0.03, 0.4), "bosco", -13)


FOES = dict(res="game/world/enemies/sounds", pitch=1.06, volume=1.0)


def slams():
    out("slam_heavy", 3, slam, -17, "schianto sulla terra: peso, zolle, qualche sasso", **FOES)
    out("slam_stone", 3, lambda i: slam(i, True), -17, "schianto sulla roccia dei tumuli, che si spacca", **FOES)


def fire(i):
    s = (0.0, -1.5, 1.0)[i]
    p = [(L(warm(cut(539972, 0.0, 0.75, s, 45, 9000, 0.001, 0.3), 0.6)), 0.0, 0), (L(cut(398448, 0.0, 0.8, s - 4, 120, 8000, 0.004, 0.4)), 0.0, -2), (L(cut(508110, 1.40, 0.9, s, 200, 8000, 0.05, 0.5)), 0.25, -8)]
    return room(place(p, 1.35, 0.4), "bosco", -14)


def ice(i, small=False):
    """La lastra di un lago che si spacca; `small` = una crepa, senza il peso sotto."""
    s = (0.0, -1.5, 1.0)[i] + (2.0 if small else 0.0)
    p = [(L(cut(719973, 0.02, 0.8, s - 2, 80, 9000)), 0, 0), (L(cut(422625, 0.16, 0.9, s - 5, 80, 6000, 0.002, 0.4)), 0, -3)]
    if not small:
        p += [(L(cut(591152, 0.0, 0.8, s - 3, 60, 8000)), 0, -3), (L(cut(504626, 0.36, 0.3, s, 45, 4000)), 0, -5)]
    return room(hit(p, 0.9 if small else 1.2, 0.03, 0.4), "bosco", -13)


def horn(i):
    """Corno di vacca vero, soffiato."""
    return room(place([(L(fade(rec(479998, 0.12, 3.6, (-7.0, -7.8)[i], af="highpass=f=80,lowpass=f=4000"), 0.05, 1.2)), 0, 0)], 4.2, 0.8), "bosco", -8)


def fist_ice(i):
    """Il pugno del draugr di brina: quello degli altri draugr, più il ghiaccio addosso."""
    return glue(hit([(L(own(f"third_party/freesound/fight/blow_fist_{i + 1:02d}.ogg")), 0, 0), (L(rime(i)), 0.01, -4)], 0.5))


def claw(i):
    """La zampata dell'orso sul PG: il peso della zampa, la carne, le unghie che strappano."""
    s = (0.0, -1.0, 1.0)[i]
    return glue(hit([(L(dull(s - 3)), 0, 0), (L(flesh(s - 2)), 0, -1), (L(pull(s - 3)), 0.03, -5), (L(wet(s - 2)), 0.012, -6), (L(punch(-2, 0.28)), 0, -3)], 0.55))


def claws():
    out("blow_claw", 3, claw, -18, "zampata dell'orso sul PG: peso, carne, unghie", quiet=SHARP, **FOES)


def bolt(i):
    """Le tre saette del Senza Nome, una ogni 0,6 s: lo schianto dell'urlo del fulmine senza la sua coda."""
    return cut(840628, 0.62, 1.3, (0.0, -1.5, 1.0)[i], 35, 11000, 0.001, 0.9)


def bolts():
    out("bolt", 3, bolt, -19, "saetta che cade vicino", end=0.25, quiet=SHARP, **FOES)


def bursts():
    out("fire_burst", 3, fire, -18, "fiammata secca che si accende", end=0.25, **FOES)
    out("ice_burst", 3, ice, -18, "lastra di lago che si spacca", end=0.25, **FOES)
    out("ice_crack", 3, lambda i: ice(i, True), -20, "una crepa nel ghiaccio", end=0.25, **FOES)
    out("blow_ice", 3, fist_ice, -18, "pugno di brina sul PG: corpo, cuoio, ghiaccio che si scheggia", quiet=SHARP, **FOES)
    out("war_horn", 2, horn, -17, "corno di vacca soffiato davvero", end=0.25, **(FOES | dict(pitch=1.02)))


# --- il colpo pesante che sposta il PG: uno strato sotto l'impatto di chi colpisce (Player.STRUCK_HARD). Fatto coi suoni già scelti
# qui e in fight/, più gravi: petto pieno, terra che trema, cuoio ----------------------------------------------------------

def struck(i):
    s = (0.0, -1.5, 1.0)[i]
    mine = lambda name, st, a=0.0, d=0.6, af="anull": own(f"third_party/freesound/{name}.ogg", a, d, st, af=af)
    chest = fade(mine(f"fight/blow_fist_{i + 1:02d}", s - 5, af="highpass=f=35,lowpass=f=3200"), 0.001, 0.2)
    ground = fade(mine(f"blows/slam_heavy_{i + 1:02d}", s - 3, af="highpass=f=32,lowpass=f=520"), 0.001, 0.4)
    hide = fade(mine(f"blows/body_flesh_{i + 1:02d}", s - 4, af="highpass=f=90,lowpass=f=4500"), 0.002, 0.18)
    return glue(hit([(L(chest), 0, 0), (L(ground), 0, 1), (L(hide), 0.012, -7)], 0.6), -18)


def strucks():
    out("struck_heavy", 3, struck, -16, "colpo pesante che sposta il PG: petto pieno e terra che trema (2026-12-31, da ascoltare)", quiet=SHARP)


for make in (hits, bodies, crits, swings, slams, claws, bolts, bursts, strucks):
    if not ONLY or make.__name__ in ONLY:
        make()
licence(OUT, "tools/audio/build_blow_sounds.py", heard=True)
