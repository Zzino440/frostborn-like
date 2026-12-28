"""Le clip dei Legati: `python tools/sculpt/bound_clips.py <modello.glb> <out.glb>`. Tempi degli impatti in IMPACT: gli stessi di `windup`
nelle loro mosse (data/enemies/enemy_bound.tres, data/crypts/moves/bound_*.tres). Maniglie in motion.py (`Body.pose`).
Due impiccati: il collo è rotto e la testa ciondola su una spalla, si raddrizza di scatto solo quando colpiscono. La catena che li lega sta
al polso SINISTRO e non è nel modello (GraveChain): quel braccio sta quasi sempre davanti al corpo, tirato in giù dal peso, così la
catena può andare da una parte o dall'altra senza passargli attraverso. Il secondo dei due è lo stesso allo specchio."""
import sys
from functools import partial

import numpy as np

import bound as g
import motion
from motion import LEADS, Body, curve, slerp, unit, write, ypr

play = partial(motion.play, leads={**LEADS, "lf": 0})                  # le due mani sulla catena arrivano insieme

IMPACT = {"cuffs": .50, "flog": .44, "snap": .95, "yank": .50, "flown": 1.0, "mow": 1.0, "whirl": 1.2, "lifted": 1.2, "flail": 1.1, "slam": 1.15}
AGAIN = {"cuffs": .46, "flog": .34}                                   # fra un impatto e il successivo della stessa clip (`every`)
SPIN = {"whirl": 1.15, "flail": .95}                                  # secondi in cui gira, dall'impatto (`every` della mossa)

HANG_L, HANG_R = (.05, -.15, -1, .9, .3, 0), (-.05, -.15, -1, -.9, .3, 0)
LOLL = (6, 25, -25)                                                   # la testa sul collo rotto
# in piedi, come esce dalla bara
STAND = dict(p=(0, 0, -.02), pr=(0, 2, 0), c=(0, 10, 0), h=(2, 26, -20), jaw=(0,), kn=(.1,), lie=(0,), fl=(.01, -.02, 0, 6, 0), fr=(-.01, .03, 0, -8, 0), bl=(0, 0), le=(.6, .8, -.2), re=(-.6, .8, -.2),
             lf=(.25, -.06, .875), lp=HANG_L, rf=(-.25, -.04, .875), rp=HANG_R, lc=(.3,), rc=(.3,))
# di guardia: curvo, il peso della catena che gli tira giù il pugno davanti al ventre, il moncone che pende dall'altro polso
HOLD = dict(STAND, p=(-.01, .02, -.065), pr=(-10, 8, 0), c=(-6, 17, -4), h=LOLL, kn=(.25,), fl=(.05, -.14, 0, 14, 0), fr=(-.06, .14, 0, -24, 0), bl=(.15, 0),
            lf=(.14, -.38, .94), lp=(-.20, -.50, -.84, .60, -.75, .28), lc=(.88,), le=(.75, .5, -.4), rf=(-.31, -.12, .90), rp=(-.12, -.32, -.94, -.9, .3, 0), rc=(.60,), re=(-.7, .7, -.1))
BACK = ("p", "pr", "c", "h", "jaw", "lf", "lp", "rf", "rp", "lc", "rc", "bl", "le", "re", "kn", "lie")


def home(*more):
    return {k: HOLD[k] for k in (*BACK, *more)}


def clasp(x, y, z, ahead=(0, -1, 0), up=(0, 0, 1), apart=.055):
    """Le due mani chiuse insieme sulla catena, il centro in (x, y, z): `ahead` dove puntano i pugni, `up` il dorso."""
    a, u = unit(np.array(ahead, float)), unit(np.array(up, float))
    side = unit(np.cross(a, u))                                       # verso la sua destra, se `ahead` è davanti
    at = np.array((x, y, z), float)
    return dict(lf=tuple(at - side * apart), lp=(*(a + .55 * side), *u), rf=tuple(at + side * apart + a * .05), rp=(*(a - .55 * side), *u), lc=(.96,), rc=(.96,), le=(.85, .35, -.45), re=(-.85, .35, -.45))


def shoulders(pose):
    """Dove finisce il petto in una posa, e com'è girato."""
    at, hips, chest = {k: np.array(v, float) for k, v in g.JOINTS.items()}, ypr(np.array(pose["pr"], float)), ypr(np.array(pose["pr"], float) + pose["c"])
    base = at["B-hips"] + pose["p"] + hips @ (at["B-spine"] - at["B-hips"]) + slerp(hips, chest, .45) @ (at["B-chest"] - at["B-spine"])
    return base - chest @ at["B-chest"], chest


def taut(way, far=.44, up=(0, 0, 1), **pose):
    """Una posa con le due mani chiuse sulla catena tesa verso `way`, a `far` metri dalle spalle: le braccia ci arrivano sempre."""
    at, chest = shoulders(pose)
    w = unit(np.array(way, float))
    return dict(pose, **clasp(*(at + chest @ np.array((0, .014, 1.425)) + w * far), w, up))


def drawn(way, far=.50, **pose):
    """Una posa col solo braccio incatenato tirato verso `way`."""
    at, chest = shoulders(pose)
    w = unit(np.array(way, float))
    return dict(pose, lf=tuple(at + chest @ np.array((.208, .014, 1.425)) + w * far), lp=(*w, .15, .1, 1), lc=(.95,), le=(.8, .4, -.3))


def together(f):
    """Le mani sulla catena restano unite anche quando il corpo si butta più lontano di dove arrivano le braccia: si tendono insieme."""
    def g(t):
        c = f(t)
        gap = np.linalg.norm(c["lf"] - c["rf"])
        if gap > .30:
            return c
        at, chest = shoulders(c)
        mine = [at + chest @ np.array((.208 * s, .014, 1.425)) for s in (1, -1)]
        mid, goal = (mine[0] + mine[1]) / 2, (c["lf"] + c["rf"]) / 2
        for k in np.linspace(0, 1, 41):                                 # quanto tornano verso le spalle, il meno possibile
            step = (mid - goal) * k
            if max(np.linalg.norm(c[h] + step - m) for h, m in zip(("lf", "rf"), mine)) < .525:
                break
        step = step * np.clip((.30 - gap) / .10, 0, 1)
        c["lf"], c["rf"] = c["lf"] + step, c["rf"] + step
        return c
    return g


def sway(long):
    """Fermo: ondeggia dal collo come chi pende ancora, la testa che va da sola; ogni tanto l'altro tira, il pugno scatta e la testa sbatte
    sull'altra spalla."""
    tug = [(0, 0), (.55, 0), (.575, 1), (.63, .35), (.70, .12), (.80, 0), (1, 0)]
    nod = [(0, (0, 0, 0)), (.56, (0, 0, 0)), (.60, (-10, -14, 12)), (.66, (-4, 6, 46)), (.70, (-6, 2, 40)), (.86, (-4, 4, 42)), (.92, (2, 9, 14)), (.97, (0, -2, -5)), (1, (0, 0, 0))]

    def f(t):
        a = t / long
        w = 2 * np.pi * a
        c = {k: np.array(v, float) for k, v in HOLD.items()}
        air = np.sin(2 * w) + .3 * np.sin(4 * w + .7)
        pull = float(curve(tug, a)[0])
        c["p"] += [.028 * np.sin(w + .4), .012 * np.sin(w - .7) - .035 * pull, -.006 * (1 - air)]
        c["pr"] += [2.5 * np.sin(w), .9 * air + 3 * pull, 3.0 * np.sin(w + .3)]
        c["c"] += [-3.0 * np.sin(w - .3) + 9 * pull, -2.6 * air + 5 * pull, -4.0 * np.sin(w + .1)]
        c["h"] += np.array([3 * np.sin(w - 1.0), 3.0 * np.sin(2 * w - .9), 5 * np.sin(w - .8)]) + curve(nod, a)
        c["lf"] += [.012 * np.sin(w - .5), -.12 * pull, .012 * np.sin(2 * w - .6) + .10 * pull]
        c["rf"] += [.012 * np.sin(w - .4), .016 * np.sin(w - 1.0), .010 * np.sin(2 * w - .8)]
        c["rc"] += .15 * np.sin(2 * w - 1.2)
        return c
    return long, f, True


def gait(base, long, pace, stance, lift, bob, lean, roll, swing, drag=0.0):
    """Un passo a `pace` m/s: chi è a terra scivola indietro a quella velocità. `roll` quanto si butta da una parte all'altra, `swing`
    quanto oscilla il braccio libero, `drag` quanto il piede striscia (i ferri alle caviglie)."""
    def step(a, s):
        a = a % 1.0
        stride = pace * long * stance
        if a < stance:
            k = a / stance
            return np.array([.015 * s, stride * (k - .5), 0, 8 * s, -12 * max(0, 1 - k / .15) + 38 * max(0, (k - .66) / .34) ** 1.5])
        k = (a - stance) / (1 - stance)
        e = k * k * (3 - 2 * k)
        return np.array([(.015 + .03 * np.sin(np.pi * k)) * s, stride * (.5 - e), lift * np.sin(np.pi * k) ** .8, (8 + 10 * np.sin(np.pi * k)) * s, 38 * (1 - k) - 12 * k ** 2 + (1 - drag) * 44 * np.sin(np.pi * min(1, k * 1.25)) * (1 - k) + drag * 14 * np.sin(np.pi * k)])

    def f(t):
        a = t / long
        w = 2 * np.pi * a
        c = {k: np.array(v, float) for k, v in base.items()}
        c["fl"], c["fr"] = step(a, 1), step(a + .5, -1)
        beat = np.cos(2 * w - 2 * np.pi * stance)                       # alto a metà appoggio
        late = np.cos(2 * w - 2 * np.pi * stance - 1.0)
        c["p"] = np.array([roll / 120 * np.sin(w + .3), .0, base["p"][2] + bob * beat - .02])
        c["pr"] = np.array([10 * np.cos(w), lean * .5, -.45 * roll * np.sin(w + .3)])
        c["c"] = np.array([-16 * np.cos(w), lean * .55 + 2.5 * np.sin(2 * w), .75 * roll * np.sin(w + .3)])
        c["h"] += [6 * np.sin(w - .6), 5 * late, 13 * np.sin(w - .9)]     # la testa sbatte da una spalla all'altra
        c["lf"] += [.03 * np.sin(w), .05 * np.cos(w), 1.4 * bob * late]
        c["rf"] += [-.03 * abs(np.sin(w)), swing * np.cos(w + .25), .16 * swing * (1 - np.cos(w + .25)) + 1.2 * bob * late]
        c["rp"] += np.array([0, .8 * swing * np.cos(w), 0, 0, 0, 0])
        c["rc"] += .15 * np.sin(2 * w)
        return c
    return long, f, True


def spin(windup, lasts, after, step_time):
    """Il perno: si carica dalla parte opposta, poi gira su sé stesso tirato all'indietro, a passetti, le braccia tese alla catena (il giro
    lo fa il gioco: qui guarda sempre dove tira). Finito, gli gira la testa: barcolla, scoperto."""
    pull = taut((0, -1, .03), .46, p=(0, .17, -.12), pr=(0, -18, 0), c=(0, -4, 0), h=(0, 8, 0), kn=(.35,), bl=(.4, .4))
    keys = [(.30, dict(HOLD, **clasp(-.10, -.46, .92, (-.2, -1, -.4)), p=(0, -.02, -.10), pr=(-14, 14, 0), c=(-10, 18, 0), h=(4, 12, 0))),
            (.62, dict(p=(-.02, .04, -.14), pr=(-34, 10, 0), c=(-30, 12, -4), h=(30, 8, 0), **clasp(-.36, -.30, 1.02, (-.8, -.6, 0)), fl=(.07, -.12, 0, 0, 0), fr=(-.07, .10, 0, -34, 0))),
            (.86, dict(p=(-.02, .06, -.15), pr=(-38, 10, 0), c=(-34, 12, -4), **clasp(-.40, -.24, 1.02, (-.85, -.5, 0)))),
            (windup - .10, taut((-.08, -1, -.05), .46, p=(0, .10, -.13), pr=(-8, -8, 0), c=(-4, 0, 0), h=(0, 6, 0))), (windup, pull)]
    n = int(round(lasts / step_time))
    for i in range(n):
        t = windup + lasts * i / n
        foot, other, s = (("fr", "fl", -1), ("fl", "fr", 1))[i % 2]
        keys += [(t, {foot: (.07 * s, .06 * s, 0, 16 * s, 0)}), (t + lasts / n * .5, {foot: (.10 * s, -.04 * s, .07, 34 * s, 20), "p": (.035 * -s, .19, -.10), "h": (0, 6, 7 * s)}), (t + lasts / n * .96, {foot: (.07 * s, .06 * s, 0, 16 * s, 0), "p": (0, .18, -.13)})]
    t = windup + lasts
    keys += [(t, dict(pull)),
             (t + .22, dict(p=(.06, .05, -.10), pr=(16, 6, 6), c=(16, 16, 6), h=(-10, 34, 24), lf=(.24, -.40, .98), lp=HOLD["lp"], lc=(.7,), rf=(-.40, -.16, 1.02), rp=(-.5, -.4, -.7, -.7, .6, .1), rc=(.2,), le=HOLD["le"], re=HOLD["re"], bl=(0, 0), fl=(.12, -.06, 0, 16, 0))),
             (t + .40, dict(fr=(-.04, .02, .05, -20, 10))), (t + .52, dict(p=(-.07, .02, -.09), pr=(-10, 10, -6), c=(-14, 20, -8), h=(14, 38, -30), fr=(-.16, -.06, 0, -26, 0), rf=(-.46, -.10, 1.08))),
             (t + .72, dict(fl=(.06, -.08, .05, 14, 10))), (t + .84, dict(p=(.03, .03, -.10), pr=(4, 12, 3), c=(4, 22, 4), h=(-6, 42, 12), fl=(.05, -.14, 0, 14, 0), rf=(-.34, -.16, .94))),
             (t + after * .84, dict(fr=(-.10, .06, .04, -24, 8))), (t + after, home("fr", "fl"))]
    return t + after, play(HOLD, sorted(keys, key=lambda k: k[0]), hits=[(windup, .5)], tense=[(.62, windup - .06), (windup, windup + lasts)])


def clips(only=None):
    out = {}
    out["stand"] = 1.0, lambda t: {k: np.array(v, float) for k, v in STAND.items()}
    out["idle"] = sway(4.6)
    out["walk"] = gait(dict(HOLD, h=(4, 24, -14)), 1.02, 1.25, .62, .055, .012, 16, 7, .10, drag=.8)
    out["run"] = gait(dict(HOLD, p=(0, 0, -.075), h=(2, 14, -12), jaw=(10,), lf=(.16, -.50, 1.06), lp=(-.15, -.85, -.35, .45, -.30, .85), rf=(-.36, .02, 1.00)), .62, 4.3, .36, .20, .034, 30, 9, .26, drag=.2)
    out["mow_run"] = gait(dict(HOLD, p=(0, 0, -.10), h=(0, 6, 0), jaw=(24,), kn=(.3,), **clasp(0, -.60, 1.10, (0, -1, .05))), .44, 8.6, .27, .24, .036, 46, 5, .0)

    # i due pugni legati insieme: di traverso, poi giù dall'alto
    out["cuffs"] = 1.85, play(HOLD, [
        (.24, dict(p=(-.03, .06, -.09), pr=(-30, 4, -4), c=(-26, 4, -6), h=(22, 6, 0), **clasp(-.42, .04, 1.40, (-.5, .55, .7), (-.6, -.7, .2)), fl=(.06, -.14, 0, 8, 0))),
        (.38, dict(p=(-.04, .08, -.10), pr=(-34, 4, -4), c=(-30, 2, -6), **clasp(-.44, .10, 1.44, (-.5, .6, .7), (-.6, -.7, .2)))),
        (.46, dict(p=(0, -.16, -.11), pr=(-8, 10, 0), c=(0, 12, 0), h=(2, 8, 0), jaw=(16,), **clasp(-.22, -.74, 1.34, (-.1, -1, 0), (0, .1, 1)), fl=(.06, -.46, .02, 8, -6))),
        (.50, dict(p=(.02, -.26, -.14), pr=(6, 12, 2), c=(16, 14, 4), h=(0, 10, 0), **clasp(.06, -.90, 1.20, (.35, -.93, -.15), (0, -.1, 1)), fl=(.06, -.52, 0, 8, 0), fr=(-.06, .14, 0, -20, 30))),
        (.58, dict(p=(.03, -.27, -.15), pr=(18, 10, 4), c=(34, 14, 6), h=(-12, 12, 4), **clasp(.42, -.56, 1.12, (.9, -.4, -.1), (.2, .1, 1)))),
        (.72, dict(p=(.02, -.22, -.10), pr=(14, 2, 0), c=(26, -4, 2), h=(-10, 2, 0), **clasp(.30, -.32, 1.64, (.3, .3, .9), (.2, -.95, .25)), fr=(-.06, .06, .04, -18, 26))),
        (.86, dict(taut((0, .12, 1), .40, (0, -1, .2), p=(.0, -.22, -.05), pr=(2, -6, 0), c=(4, -14, 0)), h=(0, -4, 0), jaw=(26,), fr=(-.06, -.08, .04, -14, 20))),
        (.92, dict(taut((0, -.75, .62), .44, (0, .6, .8), p=(.0, -.28, -.10), pr=(0, 10, 0), c=(0, 10, 0)), h=(0, 8, 0), fr=(-.06, -.16, 0, -14, 14))),
        (.96, dict(p=(.0, -.36, -.22), pr=(0, 26, 0), c=(0, 30, 0), h=(0, 26, 0), jaw=(6,), **clasp(.0, -.98, .84, (0, -.75, -.65), (0, -.65, .75)), kn=(.45,))),
        (1.04, dict(p=(.0, -.37, -.26), c=(0, 34, 0), **clasp(.0, -.88, .68, (0, -.6, -.8), (0, -.8, .6)))),
        (1.26, dict(p=(.0, -.32, -.21), h=(4, 38, -16), **clasp(.02, -.82, .72, (0, -.6, -.8), (0, -.8, .6)))),
        (1.44, dict(p=(0, -.18, -.12), pr=(-4, 14, 0), c=(-4, 20, -2), fl=(.06, -.52, 0, 8, 0), fr=(-.06, -.16, 0, -14, 10))), (1.56, dict(fl=(.05, -.30, .05, 12, 12))), (1.66, dict(fl=HOLD["fl"], fr=(-.06, .0, .04, -20, 12))),
        (1.85, home("fr"))], hits=[(.51, .6), (.97, 1.1)])

    # il moncone di catena come una frusta: diritto, rovescio, dall'alto
    def lash_at(t, side):
        """La destra a mezz'aria che arriva da destra (1) o da sinistra (−1)."""
        return [(t - .07, dict(rf=(-.52 * side + .02, -.40, 1.30), rp=(-.6 * side, -.7, .1, 0, .1, 1), pr=(-10 * side, 8, 0), c=(-14 * side, 8, 0))),
                (t, dict(rf=(-.10 * side - .04, -.62, 1.20), rp=(.35 * side, -.93, -.10, 0, -.1, 1), pr=(4 * side, 11, 0), c=(12 * side, 13, 3 * side), h=(0, 6, 0))),
                (t + .10, dict(rf=(.34 * side - .06, -.36, 1.18), rp=(.95 * side, -.2, -.1, .1, .1, 1), pr=(12 * side, 9, 0), c=(26 * side, 12, 5 * side)))]
    a, b = IMPACT["flog"], AGAIN["flog"]
    out["flog"] = 2.0, play(HOLD, sorted([
        (.22, dict(p=(-.02, .06, -.08), pr=(-28, 4, 0), c=(-26, 2, -5), h=(20, 4, 0), jaw=(8,), rf=(-.58, .16, 1.46), rp=(-.5, .6, .6, -.5, -.7, .3), rc=(.95,), re=(-.8, .3, .2), lf=(.24, -.30, 1.06), lp=(.1, -.8, -.5, .5, -.4, .7), fl=(.06, -.16, 0, 8, 0))),
        (.32, dict(rf=(-.60, .20, 1.48)))] + lash_at(a, 1) + lash_at(a + b, -1) + [
        (a, dict(p=(.0, -.10, -.09), fl=(.06, -.32, 0, 8, 0), fr=(-.06, .14, 0, -20, 22))), (a + .18, dict(fr=(-.06, -.04, .05, -16, 14))), (a + b, dict(p=(.0, -.18, -.09), fr=(-.07, -.18, 0, -12, 0))),
        (a + b + .20, dict(p=(0, -.18, -.04), pr=(-6, -2, 0), c=(-10, -8, 0), h=(0, 0, 0), jaw=(22,), rf=(-.26, -.08, 1.80), rp=(-.1, .75, .65, -.2, -.65, .75), fl=(.06, -.28, .04, 8, 16))),
        (a + 2 * b, dict(p=(0, -.27, -.16), pr=(4, 22, 0), c=(8, 24, 0), h=(0, 18, 0), rf=(-.06, -.80, .98), rp=(.05, -.85, -.55, 0, -.55, .85), fl=(.06, -.48, 0, 8, 0), fr=(-.07, -.18, 0, -12, 24))),
        (a + 2 * b + .09, dict(p=(0, -.28, -.19), c=(8, 28, 0), rf=(-.04, -.66, .72))),
        (1.44, dict(p=(0, -.20, -.14), h=(4, 30, -16), rf=(-.20, -.42, .84), rp=(-.05, -.6, -.8, -.5, -.6, .6), jaw=(4,), fl=(.06, -.48, 0, 8, 0), fr=(-.07, -.18, 0, -12, 12))),
        (1.60, dict(fl=(.05, -.28, .05, 12, 12), pr=(-4, 12, 0), c=(-2, 18, -2))), (1.72, dict(fl=HOLD["fl"], fr=(-.07, -.04, .04, -20, 12))), (2.0, home("fr"))], key=lambda k: k[0]), hits=[(a + .01, .4), (a + b + .01, .4), (a + 2 * b + .01, .8)])

    # lo strappo: si piega in avanti e la lascia andare lenta, poi tutti e due la tirano insieme
    haul = dict(taut((-.05, -1, .06), .36, p=(.0, .20, -.13), pr=(12, -14, 0), c=(12, -10, 4)), h=(-8, 2, 0), kn=(.35,), bl=(.2, .2), fl=(.06, -.20, 0, 6, -10), fr=(-.08, .34, 0, -34, 0))
    out["snap"] = 1.75, play(HOLD, [
        (.30, dict(p=(0, -.06, -.10), pr=(0, 18, 0), c=(0, 20, 0), h=(0, 4, 0), **clasp(.02, -.62, 1.00, (0, -.95, -.25)), fl=(.05, -.24, 0, 8, 0))),
        (.62, dict(p=(0, -.10, -.17), pr=(-4, 26, 0), c=(-4, 24, 0), h=(4, 0, 0), jaw=(8,), **clasp(.02, -.74, .76, (0, -.8, -.6)))),
        (.80, dict(p=(0, -.12, -.19), pr=(-4, 27, 0), **clasp(.02, -.76, .72, (0, -.8, -.6)), fr=(-.06, .14, 0, -28, 10))),
        (.90, dict(taut((0, -1, -.1), .46, p=(0, .06, -.14), pr=(8, 4, 0), c=(8, 0, 0)), h=(0, 6, 0), fr=(-.08, .30, .04, -32, 10))),
        (.95, haul), (1.02, dict(taut((-.05, -1, .06), .40, p=(.0, .23, -.15), pr=(14, -17, 0), c=(12, -11, 4)), jaw=(22,))),
        (1.22, dict(taut((-.05, -1, .06), .40, p=(.0, .21, -.14), pr=(13, -14, 0), c=(12, -10, 4)), h=(-8, 6, -6))),
        (1.38, dict(p=(0, .12, -.10), pr=(4, 2, 0), c=(4, 8, 0), h=(0, 20, -14), jaw=(4,), fl=(.06, -.20, 0, 6, 0), fr=(-.08, .34, 0, -34, 0), lf=(.08, -.34, 1.08), rf=(-.16, -.32, 1.08))),
        (1.52, dict(fr=(-.07, .22, .04, -28, 10))), (1.75, home("fr", "fl"))], hits=[(.96, 1.0)], tense=[(.62, .84), (.96, 1.22)])

    # tira l'altro: uno strattone di tutto il corpo, e finisce quasi seduto
    out["yank"] = 1.95, play(HOLD, [
        (.20, dict(p=(0, -.05, -.10), pr=(0, 18, 0), c=(0, 18, 0), h=(0, 4, 0), **clasp(.02, -.64, 1.02, (0, -.95, -.2)))),
        (.36, dict(p=(0, -.09, -.14), pr=(-6, 24, 0), c=(-6, 22, 0), **clasp(.02, -.76, .92, (0, -.9, -.4)))),
        (.42, dict(taut((0, -1, -.25), .46, p=(0, .04, -.14), pr=(4, 8, 0), c=(4, 4, 0)), h=(0, 4, 0))),
        (.50, dict(taut((-.15, -1, .10), .34, p=(.02, .20, -.13), pr=(18, -10, 4), c=(18, -10, 4)), h=(-14, 0, 0), jaw=(20,), bl=(.2, .2), fr=(-.10, .34, 0, -36, 0), kn=(.35,))),
        (.64, dict(taut((-.45, -.85, .10), .30, p=(.04, .32, -.24), pr=(30, -18, 8), c=(28, -12, 6)), h=(-24, 6, 0), fr=(-.12, .46, 0, -40, 0), fl=(.08, -.10, 0, 0, -14))),
        (1.0, dict(taut((-.40, -.85, -.10), .32, p=(.04, .34, -.28), pr=(28, -14, 6), c=(26, -8, 4)), h=(-20, 10, 0), jaw=(6,))),                               # l'altro cade
        (1.24, dict(p=(.03, .28, -.20), pr=(20, -2, 4), c=(16, 6, 2), h=(-8, 22, -10), lf=(.06, -.22, 1.02), rf=(-.24, -.16, 1.02), fl=(.08, -.10, 0, 4, 0))),
        (1.46, dict(p=(.0, .16, -.11), pr=(4, 6, 0), c=(4, 14, 0), fr=(-.12, .46, 0, -40, 0))), (1.60, dict(fr=(-.08, .28, .05, -30, 12))), (1.72, dict(fr=HOLD["fr"])),
        (1.95, home("fl"))], hits=[(.52, .6), (1.0, .5)], tense=[(.22, .44)])

    # …e chi è tirato: punta i piedi, la catena gli strappa il braccio in avanti e lo porta via; cade coi pugni addosso a chi c'è
    out["flown"] = 2.0, play(HOLD, [
        (.24, dict(drawn((-.25, -1, -.10), p=(0, .14, -.12), pr=(0, -6, 0), c=(-6, 4, 0)), h=(0, 10, 0), rf=(-.44, .02, 1.12), rp=(-.7, -.3, -.4, -.6, .6, .3), rc=(.2,), fl=(.06, -.30, 0, 6, -12), kn=(.3,))),
        (.42, dict(drawn((-.25, -1, -.05), p=(0, .12, -.14), pr=(4, -2, 0), c=(4, 4, 0)), h=(0, 4, 0))),
        (.52, dict(drawn((-.25, -1, .10), p=(0, -.20, -.02), pr=(10, 40, 0), c=(12, 14, 0)), h=(0, 10, 0), jaw=(26,), rf=(-.48, -.10, 1.20), rp=(-.6, .6, .4, -.6, -.6, .4), fl=(.05, .22, .12, 0, 64), fr=(-.07, .36, .16, 0, 70), kn=(.1,), lie=(.2,))),
        (.72, dict(drawn((-.20, -1, .35), p=(0, -.10, .10), pr=(8, 58, 6), c=(8, 4, 4)), h=(0, 24, 0), jaw=(34,), rf=(-.42, -.24, 1.62), rp=(-.2, .3, .9, -.5, -.8, .1), fl=(.08, .74, .50, 0, 96), fr=(-.10, .64, .60, 0, 104), kn=(.0,), lie=(.8,))),
        (.90, dict(taut((0, -.45, .9), .42, (0, .8, .5), p=(0, -.14, .02), pr=(0, 44, 0), c=(0, 14, 0)), h=(0, 22, 0), fl=(.10, .10, .26, 6, 40), fr=(-.12, .34, .34, -10, 60), kn=(.12,), lie=(.1,))),
        (1.0, dict(p=(0, -.14, -.36), pr=(0, 34, 0), c=(0, 32, 0), h=(0, 26, 0), jaw=(8,), **clasp(0, -.78, .46, (0, -.6, -.8), (0, -.8, .6)), kn=(.55,), lie=(0,), fl=(.10, -.30, 0, 10, 0), fr=(-.12, .30, 0, -14, 52))),
        (1.10, dict(p=(0, -.13, -.40), c=(0, 36, 0), h=(4, 40, -10), **clasp(0, -.74, .38, (0, -.5, -.85), (0, -.85, .5)))),
        (1.36, dict(p=(0, -.12, -.36), h=(4, 44, -18))),
        (1.58, dict(p=(0, -.08, -.20), pr=(-4, 20, 0), c=(-4, 24, -2), lf=(.12, -.50, .84), rf=(-.24, -.34, .82), fl=(.10, -.30, 0, 10, 0), fr=(-.12, .30, 0, -14, 34))), (1.70, dict(fr=(-.09, .20, .05, -20, 20))), (1.80, dict(fr=HOLD["fr"], fl=(.07, -.22, .04, 12, 10))),
        (2.0, home("fl"))], hits=[(1.0, 1.4)], tense=[(.24, .46)])

    # la falciata: spalla a spalla, i pugni sulla catena, un piede che raspa due volte
    out["mow"] = 1.05, play(HOLD, [
        (.26, dict(p=(0, .08, -.14), pr=(0, 16, 0), c=(0, 18, 0), h=(0, -4, 0), jaw=(10,), kn=(.35,), **clasp(0, -.54, 1.02, (0, -1, 0)), fl=(.05, -.18, 0, 8, 0))),
        (.38, dict(fr=(-.07, .34, .06, -16, 40))), (.48, dict(fr=(-.07, .10, .01, -14, 14), p=(.02, .09, -.15), h=(0, -2, 8))), (.60, dict(fr=(-.07, .38, .07, -16, 44))), (.72, dict(fr=(-.07, .12, .01, -14, 14), p=(.02, .10, -.17), h=(0, -2, -8))),
        (.86, dict(p=(0, .14, -.21), pr=(0, 26, 0), c=(0, 22, 0), h=(0, -10, 0), jaw=(20,), **clasp(0, -.50, .94, (0, -1, 0)), fr=(-.07, .34, 0, -16, 30))),
        (1.05, dict(p=(0, -.10, -.14), pr=(0, 26, 0), c=(0, 20, 0), h=(0, 4, 0), jaw=(26,), **clasp(0, -.62, 1.08, (0, -1, .05)), fl=(.04, .20, .03, 4, 50), fr=(-.05, -.16, .10, -6, 0)))], tense=[(.74, .92)])
    # frena: i talloni piantati, la catena che lo tira ancora avanti
    out["mow_end"] = 1.35, play(dict(HOLD, h=(0, 4, 0), jaw=(16,), **clasp(0, -.60, 1.08)), [
        (0, dict(taut((0, -1, -.12), .46, p=(0, .10, -.14), pr=(0, 4, 0), c=(0, 18, 0)), fl=(.06, -.30, 0, 8, -14), fr=(-.07, .10, .02, -16, 10))),
        (.12, dict(taut((0, -1, 0), .46, p=(0, .22, -.22), pr=(0, -16, 0), c=(0, 8, 0)), h=(0, 14, 0), fl=(.08, -.40, 0, 8, -20), fr=(-.10, -.04, 0, -18, -8), kn=(.4,))),
        (.34, dict(taut((0, -1, -.10), .46, p=(0, .18, -.20), pr=(0, -8, 0), c=(0, 8, 0)), h=(0, 24, 0), jaw=(6,))),
        (.52, dict(p=(0, -.04, -.12), pr=(-4, 16, 0), c=(-4, 24, 0), h=(4, 40, -14), fl=(.08, -.28, 0, 10, 0), fr=(-.10, -.04, 0, -18, 0))),                       # il contraccolpo lo butta avanti
        (.74, dict(p=(0, .0, -.10), h=(2, 34, -28), lf=(.12, -.46, .96), rf=(-.20, -.40, .92))), (.88, dict(fr=(-.08, .06, .05, -20, 12))), (1.0, dict(fr=HOLD["fr"], fl=(.07, -.22, .04, 12, 10))), (1.12, dict(fl=HOLD["fl"])),
        (1.35, {k: HOLD[k] for k in BACK})], hits=[(.06, .9)])

    # il giro: chi fa da perno, chi vola
    out["pivot"] = spin(IMPACT["whirl"], SPIN["whirl"], 1.35, .19)
    out["flail"] = spin(IMPACT["flail"], SPIN["flail"], 1.45, .19)
    AIR = dict(HOLD, **drawn((-.30, -1, -.02), p=(0, .30, .26), pr=(0, 80, 0), c=(0, -4, 0)), h=(0, 62, 0), jaw=(30,), kn=(0,), lie=(1,), bl=(0, 0), rf=(-.66, -.24, 1.22), rp=(-.85, -.35, .3, -.1, .3, .95), rc=(.15,), re=(-.6, .6, .4),
               fl=(.03, 1.40, 1.08, 0, 138), fr=(-.03, 1.42, 1.00, 0, 144))
    out["lifted"] = 1.25, play(HOLD, [
        (.34, dict(p=(0, .06, -.10), pr=(0, 6, 0), c=(-4, 12, 0), h=(0, 14, -10), lf=(.08, -.54, 1.06), lp=(0, -1, -.1, .2, -.1, .95), lc=(.95,))),
        (.70, dict(drawn((-.28, -1, -.12), p=(0, .18, -.14), pr=(0, -10, 0), c=(-4, 2, 0)), h=(0, 10, 0), rf=(-.42, .10, 1.04), rp=(-.7, -.3, -.4, -.6, .6, .3), rc=(.2,), fl=(.07, -.26, 0, 6, -14), kn=(.3,))),
        (.92, dict(drawn((-.28, -1, -.05), p=(0, .04, -.10), pr=(0, 12, 0), c=(4, 4, 0)), fl=(.07, -.10, 0, 6, 0), fr=(-.07, .16, 0, -20, 30))),
        (1.06, dict(drawn((-.28, -1, .10), p=(0, -.02, .02), pr=(0, 42, 0), c=(4, 4, 0)), h=(0, 26, 0), jaw=(20,), rf=(-.58, -.06, 1.24), fl=(.06, .44, .16, 0, 72), fr=(-.07, .58, .24, 0, 84), kn=(.1,), lie=(.5,))),
        (1.25, {k: v for k, v in AIR.items() if k in (*BACK, "fl", "fr")})], tense=[(.40, .90)])

    def flying(t):
        w = 2 * np.pi * t / .56
        c = {k: np.array(v, float) for k, v in AIR.items()}
        c["p"] += [.02 * np.sin(w), 0, .03 * np.sin(w + .6)]
        c["pr"] += [3 * np.sin(w + .4), 3 * np.sin(w), 5 * np.sin(w + .2)]
        c["c"] += [-4 * np.sin(w), 3 * np.sin(w - .6), -6 * np.sin(w)]
        c["h"] += [5 * np.sin(w - .8), 7 * np.sin(w - .5), 12 * np.sin(w - .6)]
        c["rf"] += [.05 * np.sin(w - .4), .10 * np.cos(w - .4), .12 * np.sin(w - .4)]
        c["fl"] += [.05 * np.sin(w - .8), 0, .13 * np.sin(w - 1.0), 0, 0]
        c["fr"] += [.05 * np.sin(w - .6), 0, .13 * np.sin(w + 1.4), 0, 0]
        c["rc"] += .1 * np.sin(2 * w)
        return c
    out["flier"] = .56, flying, True
    # lasciato andare: cade di petto, striscia, si rialza un pezzo alla volta
    out["flier_end"] = 2.0, play(AIR, [
        (.0, {}), (.14, dict(p=(0, .16, -.20), pr=(0, 70, 0), h=(0, 40, 0), rf=(-.48, -.44, .66), rp=(-.4, -.7, -.6, -.3, -.6, .7), lf=(.18, -.70, .62), lp=(.1, -.9, -.4, .1, -.4, .9), lc=(.3,), fl=(.06, 1.18, .44, 0, 128), fr=(-.06, 1.20, .36, 0, 134))),
        (.24, dict(p=(0, .06, -.70), pr=(0, 78, 0), c=(0, 0, 0), h=(0, 52, 0), jaw=(8,), rf=(-.44, -.62, .12), rp=(-.3, -.95, 0, -.1, 0, 1), rc=(.1,), lf=(.26, -.72, .12), lp=(.1, -.99, 0, 0, 0, 1), lc=(.2,), fl=(.10, 1.17, .05, 10, 146), fr=(-.10, 1.19, .05, -14, 148), kn=(.1,))),
        (.34, dict(p=(0, .03, -.73), h=(8, 66, 10))),
        (.62, dict(p=(0, .04, -.71), pr=(0, 74, 0), c=(0, -4, 0), h=(6, 60, 14), fl=(.10, 1.15, .05, 10, 140), fr=(-.10, 1.18, .05, -14, 146), lie=(1,))),
        (.92, dict(p=(0, .14, -.52), pr=(0, 62, 0), c=(0, 8, 0), h=(-4, 50, -14), rf=(-.36, -.46, .13), lf=(.30, -.46, .13), fl=(.12, .14, 0, 8, 46), fr=(-.12, .56, .04, -6, 74), kn=(.6,), lie=(.1,), bl=(.6, .6))),
        (1.20, dict(p=(0, .06, -.36), pr=(0, 40, 0), c=(0, 24, 0), h=(0, 44, -22), rf=(-.30, -.36, .50), rp=(-.05, -.6, -.8, -.6, -.5, .5), rc=(.5,), lf=(.20, -.42, .62), lp=(-.1, -.55, -.8, .6, -.6, .4), lc=(.8,), fl=(.10, -.10, 0, 10, 10), fr=(-.10, .30, 0, -12, 50), lie=(0,), bl=(.2, .2))),
        (1.50, dict(p=(0, .04, -.16), pr=(-6, 18, 0), c=(-4, 22, -2), h=(4, 34, -28), fl=(.07, -.14, 0, 14, 0), fr=(-.10, .28, 0, -18, 30))), (1.64, dict(fr=(-.08, .20, .05, -22, 16))), (1.76, dict(fr=HOLD["fr"])),
        (2.0, home("fl"))], hits=[(.24, 1.1)])

    # rimasto solo: si butta la catena in spalla e sbatte il corpo dell'altro giù davanti a sé
    out["slam"] = 2.35, play(HOLD, [
        (.28, dict(p=(.04, .06, -.14), pr=(38, 16, 0), c=(32, 18, 4), h=(20, 14, 0), **clasp(.38, -.16, .74, (.8, -.2, -.6), (.3, -.6, .6)), fl=(.10, -.10, 0, 30, 0), fr=(-.06, .16, 0, 10, 0))),
        (.62, dict(p=(.05, .10, -.17), pr=(46, 16, 0), c=(38, 18, 4), h=(26, 12, 0), jaw=(8,), **clasp(.42, .02, .72, (.7, .4, -.6), (.4, -.6, .6)))),
        (.86, dict(p=(.02, .04, -.05), pr=(24, -4, 0), c=(18, -12, 0), h=(6, -2, 0), jaw=(26,), **clasp(.18, .04, 1.70, (.1, .9, .4), (0, -.4, .9)), fr=(-.07, .20, 0, -6, 10))),
        (1.0, dict(taut((0, -.05, 1), .42, (0, -1, .1), p=(0, -.06, .0), pr=(4, -4, 0), c=(2, -10, 0)), h=(0, 0, 0), fl=(.08, -.22, .04, 12, 0))),
        (1.10, dict(p=(0, -.18, -.12), pr=(0, 18, 0), c=(0, 16, 0), h=(0, 10, 0), **clasp(0, -.74, 1.50, (0, -.9, .4), (0, .4, .9)), fl=(.08, -.40, .02, 10, -6))),
        (1.15, dict(p=(0, -.24, -.24), pr=(0, 32, 0), c=(0, 30, 0), h=(0, 20, 0), jaw=(6,), kn=(.5,), **clasp(0, -.82, .66, (0, -.8, -.6), (0, -.6, .8)), fl=(.08, -.46, 0, 10, 0), fr=(-.07, .20, 0, -12, 30))),
        (1.24, dict(p=(0, -.25, -.29), c=(0, 34, 0), h=(0, 34, 0), **clasp(0, -.76, .48, (0, -.6, -.8), (0, -.8, .6)))),
        (1.56, dict(p=(0, -.24, -.26), c=(0, 28, 0), h=(6, 46, -18))), (1.76, dict(c=(0, 34, 0), h=(2, 42, -22))),
        (1.92, dict(p=(0, -.12, -.16), pr=(-4, 16, 0), c=(-4, 22, -2), lf=(.10, -.48, .82), rf=(-.24, -.36, .82), fl=(.08, -.46, 0, 10, 0), fr=(-.07, .20, 0, -12, 16))), (2.04, dict(fl=(.06, -.28, .05, 12, 14))), (2.16, dict(fl=HOLD["fl"])),
        (2.35, home("fr"))], hits=[(1.16, 1.6)], tense=[(.40, .74)])

    # l'altro è caduto: si raccoglie sulla catena, poi la testa va su di colpo e urla nel sacco
    out["grief"] = 1.9, play(HOLD, [
        (.22, dict(p=(0, .03, -.10), pr=(0, 12, 0), c=(0, 24, 0), h=(0, 40, -8), lf=(.10, -.40, .98))),
        (.52, dict(p=(0, .02, -.24), pr=(0, 20, 0), c=(0, 38, 0), h=(0, 56, 0), kn=(.5,), bl=(.8, .8), **clasp(0, -.36, 1.00, (0, -.7, .7), (0, .7, .7)))),
        (.70, dict(p=(0, .02, -.27), c=(0, 40, 0), h=(0, 60, 0))),
        (.80, dict(p=(0, -.02, -.03), pr=(0, -6, 0), c=(0, -22, 0), h=(0, -40, 0), jaw=(48,), kn=(.2,), bl=(-.2, -.2), lf=(.66, -.10, 1.44), lp=(.7, .1, .7, .3, .9, -.2), lc=(1,), le=(.6, .4, -.7), rf=(-.68, -.06, 1.40), rp=(-.7, .1, .7, -.3, .9, -.2), rc=(.8,), re=(-.6, .4, -.7), fl=(.12, -.10, 0, 20, 0), fr=(-.13, .10, 0, -26, 0))),
        (1.02, dict(p=(0, -.02, -.02), c=(0, -27, 0), h=(8, -46, 8), lf=(.68, -.04, 1.52), rf=(-.70, .0, 1.48))), (1.18, dict(h=(-8, -44, -8), jaw=(50,))), (1.34, dict(c=(0, -24, 0), h=(4, -40, 4), jaw=(40,))),
        (1.56, dict(p=(0, .03, -.12), pr=(-6, 10, 0), c=(-4, 20, 0), h=(0, 6, 0), jaw=(14,), lf=(.18, -.44, 1.06), lp=HOLD["lp"], rf=(-.38, -.20, 1.00), rp=HOLD["rp"], bl=(.3, .2), fl=(.12, -.10, 0, 20, 0), fr=(-.13, .10, 0, -26, 0))),
        (1.68, dict(fl=(.08, -.13, .04, 16, 10))), (1.78, dict(fl=HOLD["fl"], fr=(-.09, .12, .03, -25, 8))), (1.9, home("fr"))], hits=[(.82, .8)], tense=[(.50, .74), (.82, 1.36)])

    # cade: le ginocchia cedono, la catena gli porta avanti il braccio, e resta a faccia in giù col pugno teso
    DOWN = dict(p=(0, -.02, -.825), pr=(0, 87, 0), c=(0, 1, 0), h=(16, 80, 0), jaw=(0,), kn=(.1,), lie=(1,), bl=(0, 0), lf=(.13, -1.03, .075), lp=(0, -1, 0, .35, 0, .95), lc=(.55,), le=(.9, .1, .1), rf=(-.46, -.20, .075), rp=(-.55, -.80, 0, -.2, .1, 1), rc=(.35,), re=(-1, 0, .1),
                fl=(.07, 1.10, .05, 18, 148), fr=(-.10, 1.12, .05, -24, 146))
    out["death"] = 1.9, play(HOLD, [
        (.12, dict(p=(-.02, .10, -.05), pr=(10, -10, 4), c=(12, -8, 6), h=(-14, -18, 20), jaw=(30,), rf=(-.52, .06, 1.14), rp=(-.6, .2, .6, -.5, .8, .1), rc=(.1,), lf=(.28, -.40, 1.10), lc=(.3,))),
        (.42, dict(p=(.02, .06, -.22), pr=(-4, 8, -4), c=(-6, 18, -6), h=(8, 40, -30), jaw=(10,), rf=(-.36, -.06, .84), rp=HOLD["rp"], lf=(.12, -.58, .90), lp=(0, -.9, -.4, .3, -.35, .9), kn=(.5,), fr=(-.08, .20, 0, -20, 30))),
        (.66, dict(p=(.02, -.02, -.52), pr=(-2, 30, -2), c=(-4, 26, -2), h=(4, 56, -16), lf=(.10, -.84, .66), rf=(-.34, -.36, .52), fl=(.08, .10, 0, 10, 52), fr=(-.09, .30, 0, -16, 64), kn=(.6,), lie=(0,))),
        (.88, dict(p=(.01, -.04, -.76), pr=(0, 76, 0), c=(0, 8, 0), h=(8, 72, 0), lf=(.12, -1.04, .20), lp=(0, -1, -.1, .3, -.1, .95), rf=(-.44, -.34, .16), rp=(-.4, -.9, 0, -.2, .1, 1), re=(-1, 0, .1), fl=(.07, .92, .04, 14, 116), fr=(-.09, .98, .04, -20, 118), lie=(.8,))),
        (.96, dict(DOWN)), (1.04, dict(p=(0, -.02, -.79), h=(16, 70, 0), pr=(0, 84, 0))), (1.16, dict(p=(0, -.02, -.825), pr=(0, 87, 0), h=(16, 82, 0))),
        (1.46, dict(lc=(.55,), rf=(-.46, -.20, .075))), (1.54, dict(lc=(.95,), rf=(-.44, -.23, .10))), (1.66, dict(lc=(.45,), rf=(-.46, -.20, .075))), (1.9, {k: DOWN[k] for k in (*BACK, "fl", "fr")})], hits=[(.02, .8), (.95, 1.0)])

    # l'altro lo rivuole in piedi: due strattoni al polso, poi lo tira su come un sacco; la testa torna dritta con uno schiocco
    out["revive"] = 2.1, play(DOWN, [
        (0, dict(DOWN)), (.14, dict(lf=(.13, -1.03, .075))), (.20, dict(lf=(.12, -1.04, .20), p=(0, -.04, -.81), h=(16, 72, 0))), (.32, dict(lf=(.13, -1.03, .075), p=(0, -.02, -.825), h=(16, 82, 0))),
        (.44, dict(lf=(.12, -1.04, .28), p=(0, -.07, -.78), pr=(0, 82, 0), h=(10, 66, 0), lc=(.95,), fl=(.07, 1.04, .05, 18, 140), fr=(-.10, 1.06, .05, -24, 140), lie=(1,))),
        (.74, dict(p=(0, -.08, -.52), pr=(4, 52, 6), c=(6, 14, 8), h=(-6, 64, -20), lf=(.10, -.78, 1.10), lp=(0, -.5, .85, .2, .85, .4), le=(.8, .3, .2), rf=(-.36, -.34, .34), rp=(-.05, -.3, -.95, -.9, .3, 0), re=HOLD["re"], fl=(.09, .30, .03, 10, 66), fr=(-.09, .46, .04, -16, 74), kn=(.5,), lie=(.2,))),
        (1.06, dict(p=(.03, -.06, -.16), pr=(6, 14, 8), c=(8, 6, 12), h=(-4, 44, -30), lf=(.13, -.50, 1.72), lp=(0, -.2, .98, .2, .95, .15), rf=(-.32, -.10, .80), fl=(.07, -.06, .01, 12, 24), fr=(-.08, .10, .02, -20, 32), kn=(.2,), lie=(0,))),
        (1.26, dict(p=(.02, -.03, -.10), h=(-2, 40, -34), lf=(.14, -.46, 1.76), fl=(.07, -.10, 0, 12, 4), fr=(-.08, .12, 0, -22, 10))),
        (1.40, dict(p=(0, .02, -.07), c=(0, 4, 2), h=(0, -6, 4), jaw=(24,), lf=(.15, -.44, 1.30), lp=HOLD["lp"], le=HOLD["le"])), (1.48, dict(h=(0, -9, 0))),
        (1.70, dict(h=(2, 0, -2), jaw=(8,), fl=(.07, -.10, 0, 12, 0), fr=(-.08, .12, 0, -22, 0))), (1.84, dict(fl=HOLD["fl"])),
        (2.1, home("fr"))], hits=[(.20, .4), (.44, .5), (1.40, .5)], tense=[(1.06, 1.36)])

    # usciti dalle bare: guarda il ferro al polso, strattona, dall'altra parte rispondono, e il collo si raddrizza con uno schiocco
    out["wake"] = 2.2, play(STAND, [
        (.34, dict(p=(-.01, .01, -.05), pr=(-4, 6, 0), c=(-4, 16, -2), h=(4, 34, -30), lf=(.16, -.42, 1.12), lp=(-.3, -.5, .7, .3, -.8, -.5), lc=(.55,), le=(.75, .5, -.4), fl=(.05, -.14, 0, 14, 0))),
        (.62, dict(h=(12, 38, -34), lf=(.15, -.44, 1.16))),
        (.72, dict(p=(0, .08, -.08), pr=(4, -2, 0), c=(8, 4, 0), h=(4, 24, -16), lf=(.10, -.26, 1.22), lp=(0, -.9, .4, .3, .4, .9), lc=(1,))),                      # tira
        (.86, dict(lf=(.12, -.30, 1.16))),
        (1.06, dict(p=(0, -.09, -.07), pr=(-8, 14, 0), c=(-10, 16, 0), h=(-6, 4, 30), lf=(.12, -.62, 1.14), lp=(0, -1, 0, .2, 0, 1))),                               # e l'altro risponde
        (1.24, dict(p=(0, .0, -.07), pr=(-6, 8, 0), c=(-4, 14, 0), h=(-4, 30, 36), lf=(.13, -.46, 1.04))),
        (1.40, dict(h=(-4, 34, 40), bl=(.4, .4))), (1.46, dict(h=(0, -8, -6), jaw=(26,), bl=(0, 0), p=(0, .0, -.05), c=(-4, 4, 0))), (1.52, dict(h=(0, -4, 2))), (1.74, dict(h=(2, -2, 0), jaw=(18,), fr=(-.03, .06, .03, -14, 8))),
        (1.88, dict(fr=HOLD["fr"], jaw=(4,))), (2.2, home("fl"))], hits=[(.74, .5), (1.06, .6), (1.46, .7)], tense=[(1.26, 1.44)])
    return {k: (v[0], together(v[1]), *v[2:]) for k, v in out.items() if only is None or k in only}


if __name__ == "__main__":
    write(sys.argv[1], sys.argv[2], Body(g), clips())
