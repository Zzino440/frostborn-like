"""Le clip dello Scarno: `python tools/sculpt/gaunt_clips.py <modello.glb> <out.glb>`. Tempi degli impatti in IMPACT: gli stessi di
`windup` nelle sue mosse (data/enemies/enemy_gaunt.tres, data/crypts/moves/gaunt_*.tres). Maniglie in motion.py (`Body.pose`).
A quattro zampe: il petto pende fra le braccia, le scapole escono dalla schiena quando il braccio regge, i piedi stanno sulle punte e
le mani sugli artigli."""
import sys

import numpy as np

import gaunt as g
from motion import Body, curve, play, write

IMPACT = {"rake": .42, "bite": .56, "leap": 1.05, "leaps": 1.05, "pounce": .95, "inhale": 1.20, "frenzy": .42}
AGAIN = {"rake": .38, "frenzy": .30, "leaps": 1.10}      # fra un impatto e il successivo della stessa clip (`every`)


CLAW = .052      # quanto sporge l'artiglio dall'ultima falange


def arch(claw, curl):
    """Dal polso alla punta degli artigli, con la mano piegata in giù di `claw` e chiusa di `curl`: (quanto più avanti, quanto più in basso)."""
    k, spots = claw * .9, []
    for name in ("indexFinger", "middleFinger", "ringFinger"):
        q = np.array(g.FINGERS[name])
        x, z, a = q[0][0] - g.JOINTS["B-hand"][0], q[0][2] - g.JOINTS["B-hand"][2], 0.0
        for i, bend in enumerate((78, 88, 48)):
            a += np.radians(bend * curl)
            dx, _, dz = (q[i + 1] - q[i]) * (1 + CLAW / np.linalg.norm(q[3] - q[2]) if i == 2 else 1)
            x, z = x + dx * np.cos(a) + dz * np.sin(a), z - dx * np.sin(a) + dz * np.cos(a)
        spots.append((x * np.cos(k) + z * np.sin(k), x * np.sin(k) - z * np.cos(k)))
    return float(np.mean([s[0] for s in spots])), float(np.max([s[1] for s in spots]))


def on(x, y, z=0.0, turn=0.0, claw=.55, curl=.32):
    """Una mano sulla punta degli artigli, alti `z` da terra: dove sta il polso, quanto è girata in fuori, quanto è arcuata. → (dove, dita e dorso)"""
    a = np.radians(turn) * np.sign(x)
    ahead = np.array([np.sin(a), -np.cos(a), 0])
    k = claw * .9
    return (x, y, z + arch(claw, curl)[1]), (*(ahead * np.cos(k) - np.array([0, 0, np.sin(k)])), *(ahead * np.sin(k) + np.array([0, 0, np.cos(k)])))


def hands(left, right, curl=.32):
    return dict(lf=left[0], lp=left[1], rf=right[0], rp=right[1], lc=(curl,), rc=(curl,))


def mirror(pose):
    """La stessa posa dall'altra parte."""
    out = {}
    swap = {"fl": "fr", "fr": "fl", "lf": "rf", "rf": "lf", "lp": "rp", "rp": "lp", "lc": "rc", "rc": "lc", "le": "re", "re": "le"}
    for k, v in pose.items():
        v = np.array(v, float)
        if k in ("fl", "fr"):
            v = v * [-1, 1, 1, -1, 1]
        elif k in ("lf", "rf", "le", "re", "p"):
            v = v * [-1, 1, 1]
        elif k in ("lp", "rp"):
            v = v * [-1, 1, 1, -1, 1, 1]
        elif k in ("pr", "c", "h"):
            v = v * [-1, 1, -1]
        elif k == "bl":
            v = v[::-1]
        out[swap.get(k, k)] = v
    return out


# a quattro zampe, fermo: bacino alto dietro, petto basso, testa che guarda avanti
CROUCH = dict(p=(0, .20, -.40), pr=(0, 48, 0), c=(0, 26, 0), h=(0, 14, 0), jaw=(6,), kn=(.75,), fl=(.10, .02, 0, 24, 38), fr=(-.10, .10, 0, -24, 38), bl=(.42, .42), le=(.95, .10, -.35), re=(-.95, .10, -.35),
              **hands(on(.30, -.56, turn=14), on(-.30, -.50, turn=14)))
# in piedi, come esce dalla bara: curvo, le mani alle ginocchia
STAND = dict(p=(0, .02, -.03), pr=(0, 6, 0), c=(0, 16, 0), h=(0, 14, 0), jaw=(0,), kn=(.1,), fl=(.02, -.02, 0, 6, 0), fr=(-.02, .04, 0, -8, 0), bl=(0, 0), le=(.7, .7, -.2), re=(-.7, .7, -.2),
             lf=(.27, -.05, .72), lp=(.05, -.15, -1, .9, .3, 0), rf=(-.27, -.03, .72), rp=(-.05, -.15, -1, -.9, .3, 0), lc=(.35,), rc=(.35,))
BACK = ("p", "pr", "c", "h", "jaw", "lf", "lp", "rf", "rp", "lc", "rc", "bl", "le", "re")
LOW = dict(p=(0, .26, -.56), pr=(0, 58, 0), c=(0, 22, 0), h=(0, 4, 0), bl=(.75, .75))      # schiacciato a terra, prima di uno scatto


def breath(base, long, deep=1.0, hang=0.0, beats=2):
    """Fermo a quattro zampe: respira con la schiena, la testa scatta e si blocca, un artiglio batte sulla pietra. `hang` = sfinito."""
    looks = [(0, (0, 0, 0)), (.16, (0, 0, 0)), (.18, (15, -3, 10)), (.36, (13, -2, 9)), (.375, (-7, 4, -16)), (.47, (-7, 3, -15)), (.49, (-20, -2, -4)), (.68, (-18, 0, -5)), (.70, (4, 2, 14)), (.80, (4, 2, 13)), (.83, (0, 0, 0)), (1, (0, 0, 0))]
    taps = [(0, 0), (.52, 0), (.545, 1), (.57, 0), (.585, 1), (.61, 0), (.625, 1), (.65, 0), (1, 0)]

    def f(t):
        a = t / long
        w = 2 * np.pi * a
        c = {k: np.array(v, float) for k, v in base.items()}
        air = np.sin(beats * w) + .3 * np.sin(2 * beats * w + .7)
        late = np.sin(beats * w - .7)
        c["p"] += [.018 * np.sin(w + .5), .010 * np.sin(w), .010 * deep * air]
        c["pr"] += [2.0 * np.sin(w), 1.2 * deep * air, 2.2 * np.sin(w + .4)]
        c["c"] += [-2.0 * np.sin(w - .4), -3.0 * deep * air, -2.6 * np.sin(w + .1)]
        c["bl"] += [.13 * deep * air + .08 * np.sin(w), .13 * deep * air - .08 * np.sin(w)]
        c["h"] += np.array([3 * np.sin(w - 1), 2.4 * deep * late, 2 * np.sin(w)]) + (1 - hang) * curve(looks, a)
        c["jaw"] += 5 * deep * (.5 + .5 * late) + (0 if hang else 9) * curve(taps, a)
        tap = float(curve(taps, a)[0]) * (1 - hang)
        c["rf"] += [0, -.004 * tap, .022 * tap]
        c["rc"] += -.20 * tap
        return c
    return long, f, True


def crawl(base, long, pace, stance, when, lift, bob, flex, reach=.60, sway=0.0, turn=0.0, low=0.0, head=8.0):
    """Quattro zampe a `pace` m/s: chi è a terra scivola indietro a quella velocità, poi torna avanti. `stance` = parte del giro in cui
    toccano (piedi, mani); `when` = quando tocca ognuna (piede sinistro, destro, mano sinistra, destra). `flex` = quanto si inarca e si
    distende la schiena; `reach` = dove sta in mezzo al passo la punta delle dita, davanti a lui."""
    def step(a, height, stance):
        a = a % 1.0
        stride = pace * long * stance
        if a < stance:
            k = a / stance
            return stride * (k - .5), 0.0, k, True
        k = (a - stance) / (1 - stance)
        e = k * k * (3 - 2 * k)
        return stride * (.5 - e), height * np.sin(np.pi * k ** .8), k, False

    def f(t):
        a = t / long
        w = 2 * np.pi * a
        c = {k: np.array(v, float) for k, v in base.items()}
        fold = np.cos(w - 2 * np.pi * (when[0] + when[1]) / 2 - .5)      # 1 quando i piedi arrivano sotto: la schiena si inarca, poi si distende
        c["p"] += [sway * np.sin(w), -.06 * flex / 20 * fold, bob * np.cos(2 * w + .6) - low]
        c["pr"] += [turn * np.cos(w), -.55 * flex * fold, -4 * sway / .03 * np.sin(w) if sway else 0]
        c["c"] += [-1.6 * turn * np.cos(w), 1.1 * flex * fold, 6 * sway / .03 * np.sin(w) if sway else 0]
        c["h"] += [0, -.25 * flex * fold + head * .3 * np.sin(2 * w), 3 * np.sin(w + .8)]
        for i, (foot, s) in enumerate((("fl", 1), ("fr", -1))):
            y, z, k, down = step(a - when[i], lift, stance[0])
            tip = 22 + 34 * k ** 2 if down else 56 - 40 * k + 18 * np.sin(np.pi * k)
            c[foot] = np.array([base["fl"][0] * s, .13 + y, z, 16 * s, tip])
        for i, (hand, way, s) in enumerate((("lf", "lp", 1), ("rf", "rp", -1))):
            y, z, k, down = step(a - when[2 + i], lift * 1.15, stance[1])
            claw = .35 + .55 * k ** 2 if down else .90 - 1.0 * np.sin(np.pi * k) - .55 * k
            curl = .32 if down else .32 - .18 * np.sin(np.pi * k)
            wide = .27 + (0 if down else .05 * np.sin(np.pi * k))
            c[hand], c[way] = map(np.array, on(wide * s, y - reach + arch(claw, curl)[0], z, 10, claw, curl))
            c["bl"][i] = .25 + .55 * (np.sin(np.pi * k) if down else 0)
            c["lc" if s > 0 else "rc"] = np.array([curl])
        return c
    return long, f, True


def clips(only=None):
    out = {}
    out["idle"] = breath(CROUCH, 4.4)
    out["stand"] = 1.0, lambda t: {k: np.array(v, float) for k, v in STAND.items()}
    # striscia piano: una zampa alla volta, il busto che serpeggia
    out["walk"] = crawl(CROUCH, .66, 1.50, (.62, .60), (.0, .5, .27, .77), .10, .010, 5, sway=.030, turn=8)
    # galoppo: i piedi spingono insieme, le mani atterrano insieme
    out["run"] = crawl(dict(CROUCH, h=(0, 6, 0)), .48, 4.40, (.34, .27), (.0, .10, .50, .61), .20, .030, 20, turn=3)
    out["pounce_run"] = crawl(dict(CROUCH, h=(0, 2, 0), jaw=(26,)), .34, 9.0, (.27, .20), (.0, .07, .47, .54), .20, .030, 26, low=.05)

    # artigli: si alza sulle gambe, destra che scende di traverso, poi sinistra
    up = dict(p=(-.02, .10, -.33), pr=(-16, 26, 0), c=(-26, 6, -8), h=(6, 10, 4), jaw=(16,), bl=(.1, .1))
    wind_r = dict(rf=(-.50, .10, 1.22), rp=(-.25, .75, .75, -.35, .6, -.7), rc=(.30,), re=(-.8, .5, .2), lf=(.36, -.44, .46), lp=(.1, -.7, -.7, .1, -.7, .7), lc=(.45,))
    hit_r = dict(rf=(-.10, -.80, .74), rp=(.55, -.80, -.25, -.55, -.45, .70), rc=(.34,), re=(-.8, .1, .1))
    past_r = dict(rf=(.30, -.56, .42), rp=(.80, -.35, -.45, -.10, -.75, .6), rc=(.45,), re=(-.7, -.2, .4))
    m = mirror
    out["rake"] = 1.62, play(CROUCH, [
        (.24, dict(up, **wind_r, fl=(.12, -.06, 0, 20, 34), fr=(-.12, .14, 0, -28, 40))),
        (.30, dict(rf=(-.50, .12, 1.25))),
        (.37, dict(rf=(-.44, -.46, 1.08), rp=(-.05, -.75, .65, -.60, .45, .6), p=(0, -.02, -.35), pr=(-2, 36, 0), c=(0, 12, 2))),
        (.42, dict(hit_r, p=(.02, -.10, -.39), pr=(8, 42, 0), c=(18, 16, 8), h=(-2, 14, -4), fl=(.12, -.16, 0, 20, 30))),
        (.50, dict(past_r, p=(.03, -.12, -.40), pr=(14, 42, 0), c=(28, 18, 10), lf=(.46, -.22, .95), lp=(.2, .3, .9, .4, .7, -.4), le=(.8, .5, .2))),
        (.64, dict(m(wind_r), pr=(14, 32, 0), c=(28, 8, 8), h=(-4, 12, -4), fr=(-.12, .02, .05, -24, 34), rf=(-.10, -.52, .40), rp=(.1, -.7, -.7, -.1, -.7, .7), rc=(.45,), re=CROUCH["re"])),
        (.75, dict(lf=(.44, -.52, 1.08), lp=(.05, -.75, .65, .60, .45, .6), p=(0, -.10, -.36), pr=(4, 38, 0), c=(4, 12, -2), fr=(-.12, -.04, 0, -24, 30))),
        (.80, dict(m(hit_r), p=(-.02, -.17, -.40), pr=(-8, 44, 0), c=(-18, 18, -8), h=(4, 14, 4))),
        (.88, dict(m(past_r), pr=(-14, 44, 0), c=(-28, 20, -10), p=(-.03, -.18, -.41))),
        (1.12, dict(p=(-.01, -.04, -.42), pr=(-6, 48, 0), c=(-10, 26, -2), h=(4, 16, 4), jaw=(20,), **hands(on(.30, -.72, turn=14), on(-.30, -.66, turn=14)), le=CROUCH["le"], re=CROUCH["re"], bl=(.6, .6))),
        (1.24, dict(fl=(.12, -.16, 0, 20, 30), fr=(-.12, -.04, 0, -24, 30))),
        (1.36, dict(fl=(.11, -.06, .05, 22, 40), rf=on(-.30, -.58, .07)[0])), (1.46, dict(fl=CROUCH["fl"], fr=(-.12, .02, .04, -24, 40), rf=CROUCH["rf"], lf=on(.30, -.64, .05)[0])),
        (1.62, {k: CROUCH[k] for k in (*BACK, "fr")})], hits=[(.44, .4), (.82, .5)])

    # quattro di fila, sempre più stretti, poi resta senza fiato
    def swipe(t, s, on_y):
        """Una artigliata a tempo `t` con la destra (s = -1) o la sinistra."""
        a = (lambda d: d) if s < 0 else m
        return [(t - .05, a(dict(rf=(-.42, -.44 + on_y, 1.06), rp=(-.05, -.75, .65, -.60, .45, .6), pr=(-2, 38, 0), c=(-4, 10, 0)))), (t, a(dict(hit_r, rf=(-.06, -.80 + on_y, .74), pr=(8, 44, 0), c=(20, 18, 8), h=(-4, 12, -6)))),
                (t + .07, a(dict(past_r, rf=(.30, -.54 + on_y, .46), pr=(14, 42, 0), c=(28, 16, 8), lf=(.48, .02 + on_y, 1.14), lp=(.25, .75, .75, .35, .6, -.7), lc=(.30,), le=(.8, .5, .2)))), (t + .18, a(dict(lf=(.50, .08 + on_y, 1.20), h=(4, 10, 6))))]
    keys = [(.24, dict(up, **wind_r, jaw=(30,), fl=(.12, -.06, 0, 20, 34), fr=(-.12, .14, 0, -28, 40)))]
    for i in range(4):
        t = IMPACT["frenzy"] + AGAIN["frenzy"] * i
        keys += swipe(t, -1 if i % 2 == 0 else 1, -.07 * i)
        keys += [(t, {("fl", "fr")[i % 2]: (.12 * (1, -1)[i % 2], (-.18, -.10, -.30, -.22)[i], 0, 20 * (1, -1)[i % 2], 32), "p": (.02 * (1, -1)[i % 2], -.10 - .07 * i, -.38)}), (t + .15, {("fr", "fl")[i % 2]: (.12 * (-1, 1)[i % 2], (.02, -.18, -.10, -.26)[i], .06, 20 * (-1, 1)[i % 2], 40)})]
    keys = sorted(keys, key=lambda k: k[0])
    keys = [k for k in keys if k[0] < 1.45]
    out["frenzy"] = 3.05, play(CROUCH, keys + [
        (1.62, dict(p=(0, -.26, -.46), pr=(0, 52, 0), c=(0, 30, 0), h=(4, 40, 6), jaw=(30,), **hands(on(.34, -.92, turn=20), on(-.34, -.86, turn=20)), le=CROUCH["le"], re=CROUCH["re"], bl=(.8, .8), fl=(.12, -.30, 0, 20, 32), fr=(-.12, -.22, 0, -20, 32))),
        (1.86, dict(c=(0, 24, 0), bl=(.5, .5), h=(-3, 46, -4), jaw=(16,))), (2.10, dict(c=(0, 31, 0), bl=(.85, .85), h=(2, 40, 2), jaw=(28,))), (2.34, dict(c=(0, 24, 0), bl=(.5, .5), h=(0, 42, 0), jaw=(16,))),
        (2.48, dict(p=(0, -.20, -.44), fl=(.12, -.30, 0, 20, 32), fr=(-.12, -.22, 0, -20, 32), **hands(on(.34, -.92, turn=20), on(-.34, -.86, turn=20)))),
        (2.62, dict(fl=(.11, -.14, .06, 22, 44), rf=on(-.32, -.68, .08)[0])), (2.74, dict(fl=CROUCH["fl"], rf=CROUCH["rf"], fr=(-.11, -.06, .06, -22, 44), lf=on(.32, -.74, .08)[0])),
        (3.05, {k: CROUCH[k] for k in (*BACK, "fr")})], hits=[(IMPACT["frenzy"] + AGAIN["frenzy"] * i + .02, .4) for i in range(4)])

    # morso: si tira indietro con la testa di traverso, poi si butta avanti con mani e denti e strattona
    out["bite"] = 1.75, play(CROUCH, [
        (.32, dict(p=(0, .34, -.44), pr=(0, 40, 0), c=(0, 22, 0), h=(-10, -8, 24), jaw=(38,), bl=(.8, .8), rf=(-.34, -.36, .52), rp=(-.2, -.6, .75, -.5, .5, .5), rc=(.25,), lf=on(.32, -.46, turn=18)[0])),
        (.42, dict(p=(0, .37, -.46), h=(-10, -10, 28), lf=(.36, -.36, .50), lp=(.2, -.6, .75, .5, .5, .5), lc=(.25,), fl=(.11, .0, 0, 20, 44), fr=(-.11, .12, 0, -20, 50))),
        (.52, dict(p=(0, -.10, -.34), pr=(0, 46, 0), c=(0, 10, 0), h=(-4, 2, 14), jaw=(42,), rf=(-.24, -.86, .92), rp=(.35, -.90, .1, -.55, -.1, .8), lf=(.24, -.88, .90), lp=(-.35, -.90, .1, .55, -.1, .8), fl=(.11, -.30, .06, 16, 20))),
        (.56, dict(p=(0, -.22, -.34), pr=(0, 52, 0), c=(0, 8, 0), h=(0, 10, 6), jaw=(4,), rf=(-.14, -.90, .82), lf=(.14, -.92, .80), rc=(.6,), lc=(.6,), fl=(.11, -.36, 0, 16, 26), fr=(-.11, .12, 0, -20, 60), bl=(-.1, -.1))),
        (.66, dict(h=(-26, 16, -18), c=(-10, 12, -6), jaw=(2,))), (.76, dict(h=(26, 14, 18), c=(10, 12, 6))), (.86, dict(h=(-22, 18, -14), c=(-8, 14, -4))), (.96, dict(h=(12, 10, 8), c=(4, 14, 2), jaw=(4,), rf=(-.14, -.86, .76), lf=(.14, -.88, .74))),
        (1.10, dict(p=(0, -.10, -.36), pr=(0, 44, 0), c=(0, 16, 0), h=(0, -14, 0), jaw=(20,), rc=(.3,), lc=(.3,))),                                        # la testa all'indietro: manda giù
        (1.26, dict(p=(0, -.02, -.42), h=(0, -8, 6), jaw=(4,), **hands(on(.30, -.72, turn=14), on(-.30, -.64, turn=14)), bl=(.5, .5), fl=(.11, -.36, 0, 16, 30), fr=(-.11, .12, 0, -20, 44))),
        (1.44, dict(fl=(.10, -.16, .06, 20, 44))), (1.56, dict(fl=CROUCH["fl"], lf=on(.30, -.64, .06)[0])),
        (1.75, {k: CROUCH[k] for k in (*BACK, "fr")})], hits=[(.57, .9)])

    # salto: si schiaccia e trema, scatta (il volo dura mezzo secondo e l'altezza ce la mette il gioco), cade a quattro zampe
    AIR = dict(p=(0, -.04, -.18), pr=(0, 36, 0), c=(0, -8, 0), h=(0, 14, 0), jaw=(34,), kn=(.55,), bl=(-.1, -.1), fl=(.12, .34, .30, 10, 60), fr=(-.12, .40, .34, -10, 60), rf=(-.52, -.30, 1.34), rp=(-.35, -.35, .85, -.5, .8, .2), lf=(.52, -.26, 1.38), lp=(.35, -.35, .85, .5, .8, .2),
               rc=(.18,), lc=(.18,), re=(-.8, .4, .1), le=(.8, .4, .1))
    FALL = dict(p=(0, -.06, -.22), pr=(0, 62, 0), c=(0, 10, 0), h=(0, 24, 0), fl=(.14, .10, .24, 16, 30), fr=(-.14, .16, .26, -16, 30), rf=(-.30, -.72, .64), rp=(-.1, -.70, -.70, -.1, -.7, .7), lf=(.30, -.74, .62), lp=(.1, -.70, -.70, .1, -.7, .7), re=CROUCH["re"], le=CROUCH["le"])
    LAND = dict(p=(0, .10, -.60), pr=(0, 58, 0), c=(0, 24, 0), h=(0, 2, 0), jaw=(10,), kn=(.95,), bl=(.95, .95), fl=(.16, -.02, 0, 30, 40), fr=(-.16, .04, 0, -30, 40), **hands(on(.40, -.62, turn=24, claw=.30), on(-.40, -.60, turn=24, claw=.30), .16), le=CROUCH["le"], re=CROUCH["re"])

    def coil(t):
        return (t, dict(LOW, kn=(.9,), fl=(.14, .02, 0, 26, 44), fr=(-.14, .08, 0, -26, 44), jaw=(4,), **hands(on(.34, -.50, turn=20), on(-.34, -.46, turn=20)), le=CROUCH["le"], re=CROUCH["re"]))

    def jump(t):
        """Dal momento in cui lascia terra (mezzo secondo prima di cadere) alla caduta, al tempo `t`."""
        return [(t - .53, dict(p=(0, .22, -.58))), (t - .46, dict(p=(0, -.06, -.04), pr=(0, 26, 0), c=(0, -4, 0), h=(0, 0, 0), jaw=(20,), kn=(.3,), fl=(.10, .16, .02, 12, 70), fr=(-.10, .22, .04, -12, 70), rf=(-.36, -.62, 1.0), rp=(-.1, -.4, .9, -.6, .8, .2), lf=(.36, -.64, 1.02), lp=(.1, -.4, .9, .6, .8, .2), bl=(0, 0))),
                (t - .26, dict(AIR)), (t - .08, dict(FALL)), (t, dict(LAND)), (t + .09, dict(p=(0, .12, -.63), h=(0, 14, 0), c=(0, 27, 0)))]
    at = IMPACT["leap"]
    out["leap"] = 1.95, play(CROUCH, [coil(.28), (.44, dict(p=(0, .28, -.58), pr=(0, 60, 0)))] + jump(at) + [
        (at + .34, dict(p=(0, .14, -.54), h=(0, 6, 0), bl=(.6, .6), jaw=(16,), **hands(on(.40, -.62, turn=24, claw=.30), on(-.40, -.60, turn=24, claw=.30), .16), fl=LAND["fl"], fr=LAND["fr"])),
        (at + .50, dict(rf=on(-.34, -.54, .08)[0], fl=(.12, .0, .05, 26, 46))), (at + .62, dict(rf=CROUCH["rf"], rp=CROUCH["rp"], fl=CROUCH["fl"], lf=on(.34, -.58, .07)[0], fr=(-.12, .07, .05, -26, 46))),
        (1.95, {k: CROUCH[k] for k in (*BACK, "fr", "kn")})], hits=[(at, 1.5)], tense=[(.22, .52)])
    # tre di fila, poi è sfinito: la testa penzola, i fianchi pompano
    each, keys, hits, tense = AGAIN["leaps"], [coil(.28), (.44, dict(p=(0, .28, -.58), pr=(0, 60, 0)))], [], [(.22, .52)]
    for i in range(3):
        t = at + each * i
        keys += jump(t)
        hits.append((t, 1.5))
        if i < 2:
            keys += [(t + .24, dict(p=(0, .14, -.54), h=(0, 0, 0), jaw=(24,))), coil(t + .40), (t + .52, dict(p=(0, .26, -.58)))]
            tense.append((t + .32, t + .56))
    t = at + each * 2
    spent = dict(p=(0, .14, -.52), pr=(0, 50, 0), c=(0, 28, 0), h=(3, 46, 5), jaw=(26,), bl=(.8, .8), kn=(.9,), fl=LAND["fl"], fr=LAND["fr"], **hands(on(.36, -.60, turn=22), on(-.36, -.56, turn=22)))
    keys += [(t + .36, spent)]
    for k in range(4):
        keys += [(t + .60 + .42 * k, dict(c=(0, 22, 0), bl=(.45, .45), h=(-3 + 2 * k, 52, -4), jaw=(14,), p=(0, .14, -.50))), (t + .81 + .42 * k, dict(c=(0, 30, 0), bl=(.9, .9), h=(3 - k, 45, 4), jaw=(28,), p=(0, .14, -.53)))]
    keys += [(t + 2.10, dict(fl=LAND["fl"], fr=LAND["fr"], **hands(on(.36, -.60, turn=22), on(-.36, -.56, turn=22)))), (t + 2.20, dict(rf=on(-.33, -.53, .07)[0], fl=(.12, .0, .05, 26, 46))),
             (t + 2.32, dict(rf=CROUCH["rf"], fl=CROUCH["fl"], lf=on(.33, -.58, .07)[0], fr=(-.12, .07, .05, -26, 46))), (t + 2.6, {k: CROUCH[k] for k in (*BACK, "fr", "kn")})]
    out["leaps"] = t + 2.6, play(CROUCH, sorted(keys, key=lambda k: k[0]), hits=hits, tense=tense)

    # si schiaccia, muove i fianchi come un gatto, e parte
    out["pounce"] = .95, play(CROUCH, [
        (.26, dict(LOW, kn=(1.0,), jaw=(10,), fl=(.13, .06, 0, 24, 44), fr=(-.13, .12, 0, -24, 46), **hands(on(.33, -.50, turn=18), on(-.33, -.46, turn=18)))),
        (.40, dict(p=(.05, .28, -.56), pr=(-5, 58, 7), c=(6, 22, -8))), (.52, dict(p=(-.05, .29, -.57), pr=(5, 59, -7), c=(-6, 22, 8))), (.63, dict(p=(.05, .30, -.57), pr=(-5, 59, 7), c=(6, 22, -8), jaw=(24,))),
        (.78, dict(p=(0, .33, -.58), pr=(0, 60, 0), c=(0, 20, 0), h=(0, 0, 0), jaw=(30,))),
        (.95, dict(p=(0, .0, -.40), pr=(0, 44, 0), c=(0, 14, 0), h=(0, 2, 0), kn=(.6,), fl=(.11, .30, .02, 16, 68), fr=(-.11, .36, .04, -16, 68), rf=(-.28, -.86, .30), rp=(-.1, -.95, .1, -.1, .1, 1), lf=(.28, -.88, .32), lp=(.1, -.95, .1, .1, .1, 1), bl=(0, 0)))], tense=[(.62, .84)])
    # finita la corsa: pianta le mani, il sedere gli gira di lato, gli artigli raspano la pietra
    out["skid"] = 1.25, play(dict(CROUCH, p=(0, .02, -.44), h=(0, 4, 0), jaw=(26,)), [
        (.0, dict(hands(on(.32, -.76, turn=10), on(-.32, -.72, turn=10)))),
        (.12, dict(p=(.10, -.04, -.50), pr=(-20, 46, 8), c=(16, 28, -4), h=(8, 8, 0), bl=(.95, .95), fl=(.20, -.10, 0, 10, 30), fr=(-.02, -.02, 0, -34, 34), **hands(on(.36, -.70, turn=18, claw=.9), on(-.30, -.66, turn=18, claw=.9), .5))),
        (.34, dict(p=(.14, .02, -.50), pr=(-28, 48, 10), c=(24, 26, -6), h=(6, 12, 2), jaw=(16,), fl=(.24, -.04, 0, 0, 34), fr=(.02, .06, 0, -40, 36))),
        (.60, dict(p=(.10, .10, -.46), pr=(-18, 48, 5), c=(14, 26, -3), h=(4, 14, 0), bl=(.5, .5), **hands(on(.36, -.66, turn=18), on(-.30, -.60, turn=18)))),
        (.74, dict(fr=(-.06, .08, .06, -30, 44))), (.86, dict(fr=CROUCH["fr"], fl=(.17, -.02, .05, 14, 44), rf=on(-.30, -.54, .06)[0])), (.98, dict(fl=CROUCH["fl"], rf=CROUCH["rf"], lf=on(.33, -.60, .06)[0])),
        (1.25, {k: CROUCH[k] for k in BACK})], hits=[(.05, .9)])
    # via di lato, raso terra
    side = dict(p=(.16, .20, -.50), pr=(0, 48, -20), c=(0, 24, -8), h=(-10, 10, 14), jaw=(18,), kn=(.6,), fl=(.34, -.04, .10, 30, 40), fr=(.04, .14, .12, 0, 60), lf=(.58, -.44, .26), lp=(.6, -.6, -.5, .3, -.4, .85), lc=(.1,), rf=(-.06, -.48, .22), rp=(.3, -.7, -.65, .2, -.6, .75), rc=(.35,))
    hop = [(.10, dict(LOW, p=(-.08, .24, -.56), pr=(0, 54, 12), jaw=(8,))), (.24, side),
           (.40, dict(p=(.06, .18, -.56), pr=(0, 54, 8), c=(0, 26, 4), h=(6, 6, -6), kn=(.95,), bl=(.9, .9), fl=(.20, .0, 0, 28, 40), fr=(-.08, .08, 0, -28, 42), **hands(on(.42, -.56, turn=22), on(-.26, -.52, turn=16)))),
           (.56, dict(p=(.02, .20, -.46), fl=(.14, .01, 0, 26, 40), fr=(-.10, .09, 0, -26, 40))), (.75, {k: CROUCH[k] for k in (*BACK, "fl", "fr", "kn")})]
    out["hop_l"] = .75, play(CROUCH, hop)
    out["hop_r"] = .75, play(CROUCH, [(t, m(k)) for t, k in hop])

    # aspira: si rizza a braccia aperte, la mascella si sgancia, tutto trema; poi ingoia
    out["inhale"] = 2.35, play(CROUCH, [
        (.30, dict(p=(0, .16, -.42), pr=(0, 34, 0), c=(0, 10, 0), h=(0, 6, 0), jaw=(16,), bl=(0, 0), rf=(-.52, -.44, .62), rp=(-.4, -.6, .5, -.4, .5, .8), rc=(.2,), lf=(.52, -.46, .62), lp=(.4, -.6, .5, .4, .5, .8), lc=(.2,), fl=(.13, -.06, 0, 24, 30), fr=(-.13, .10, 0, -24, 34))),
        (.58, dict(p=(0, .10, -.33), pr=(0, 22, 0), c=(0, -4, 0), h=(0, 2, 0), jaw=(40,), rf=(-.74, -.10, .96), rp=(-.7, -.45, .5, -.5, .7, .3), re=(-.6, .5, -.6), lf=(.74, -.12, .98), lp=(.7, -.45, .5, .5, .7, .3), le=(.6, .5, -.6), rc=(.42,), lc=(.42,))),
        (.90, dict(p=(0, .08, -.31), c=(0, -10, 0), h=(0, 4, 5), jaw=(47,))),
        (1.12, dict(p=(0, .07, -.30), c=(0, -13, 0), h=(0, 6, -5), jaw=(50,), rf=(-.76, -.04, 1.02), lf=(.76, -.06, 1.04))),
        (1.20, dict(p=(0, .12, -.35), pr=(0, 24, 0), c=(0, 12, 0), h=(0, -26, 0), jaw=(2,), rf=(-.42, -.46, .92), rp=(.2, -.6, .75, -.5, .5, .5), lf=(.42, -.48, .94), lp=(-.2, -.6, .75, .5, .5, .5), rc=(.7,), lc=(.7,))),
        (1.36, dict(h=(0, -34, 0), c=(0, 2, 0))), (1.50, dict(h=(4, -26, 6), c=(0, 8, 0), jaw=(8,))), (1.62, dict(h=(-3, -30, -4), c=(0, 0, 0), jaw=(2,))),
        (1.92, dict(p=(0, .14, -.42), pr=(0, 44, 0), c=(0, 22, 0), h=(0, 8, 0), jaw=(10,), **hands(on(.30, -.58, turn=14), on(-.30, -.52, turn=14)), le=CROUCH["le"], re=CROUCH["re"], fl=(.13, -.06, 0, 24, 34), fr=(-.13, .10, 0, -24, 36), bl=(.5, .5))),
        (2.08, dict(fl=(.11, -.01, .04, 24, 44))), (2.20, dict(fl=CROUCH["fl"])),
        (2.35, {k: CROUCH[k] for k in (*BACK, "fr")})], hits=[(1.22, .8)], tense=[(.45, .85), (.80, 1.18)])

    # cambia: si raggomitola, poi si rizza e urla al soffitto, le braccia spalancate
    out["shriek"] = 2.2, play(CROUCH, [
        (.30, dict(p=(0, .16, -.58), pr=(0, 54, 0), c=(0, 40, 0), h=(0, 62, 0), jaw=(0,), bl=(1.0, 1.0), kn=(.9,), **hands(on(.24, -.40, turn=4), on(-.24, -.36, turn=4), .6))),
        (.44, dict(p=(0, .16, -.60), c=(0, 42, 0))),
        (.58, dict(p=(0, .02, -.16), pr=(0, 8, 0), c=(0, -22, 0), h=(0, -34, 0), jaw=(46,), bl=(-.2, -.2), kn=(.5,), fl=(.14, -.10, 0, 26, 12), fr=(-.14, .12, 0, -26, 16), rf=(-.72, .10, 1.12), rp=(-.75, .1, .6, -.3, .9, -.1), lf=(.72, .08, 1.14), lp=(.75, .1, .6, .3, .9, -.1), rc=(.35,), lc=(.35,), re=(-.6, .4, -.7), le=(.6, .4, -.7))),
        (.90, dict(p=(0, .0, -.15), c=(0, -28, 0), h=(8, -40, 10), rf=(-.76, .16, 1.18), lf=(.76, .14, 1.20))), (1.10, dict(h=(-8, -42, -10), jaw=(50,))), (1.32, dict(p=(0, .0, -.16), c=(0, -26, 0), h=(4, -38, 6), jaw=(42,))),
        (1.52, dict(p=(0, .02, -.32), pr=(0, 36, 0), c=(0, 12, 0), h=(0, 4, 0), jaw=(20,), rf=(-.40, -.62, .50), rp=(-.1, -.7, -.7, -.1, -.7, .7), lf=(.40, -.64, .52), lp=(.1, -.7, -.7, .1, -.7, .7), re=CROUCH["re"], le=CROUCH["le"])),
        (1.66, dict(p=(0, .10, -.54), pr=(0, 56, 0), c=(0, 28, 0), h=(0, 12, 0), jaw=(8,), bl=(.95, .95), kn=(.9,), fl=(.14, -.06, 0, 26, 36), fr=(-.14, .12, 0, -26, 38), **hands(on(.36, -.64, turn=20), on(-.36, -.60, turn=20)))),
        (1.86, dict(p=(0, .16, -.46), h=(0, 6, 0))), (1.98, dict(fl=(.12, .0, .04, 24, 44))), (2.08, dict(fl=CROUCH["fl"])),
        (2.2, {k: CROUCH[k] for k in (*BACK, "fr", "kn")})], hits=[(1.66, 1.3)], tense=[(.32, .5), (.62, 1.36)])

    # dal sarcofago: sta dritto, la testa si piega di lato, le ossa scrocchiano, e cade in avanti sulle mani
    out["drop"] = 2.15, play(STAND, [
        (.22, dict(h=(0, 16, 26))), (.30, dict(h=(4, 14, 30))), (.42, dict(h=(-6, 12, -34), c=(0, 10, -6))), (.60, dict(h=(-6, 12, -36), c=(0, 8, -8))),
        (.76, dict(p=(0, -.04, -.02), pr=(0, -8, 0), c=(0, -26, 0), h=(0, -44, 0), jaw=(30,), bl=(.9, .9), rf=(-.56, .22, .98), rp=(-.5, .3, -.8, -.6, .7, .3), lf=(.56, .20, .98), lp=(.5, .3, -.8, .6, .7, .3), rc=(.1,), lc=(.1,), re=(-.8, .3, .2), le=(.8, .3, .2))),
        (.92, dict(p=(0, -.05, -.03), c=(0, -30, 0), h=(4, -48, 6))),
        (1.06, dict(p=(0, .02, -.16), pr=(0, 30, 0), c=(0, 10, 0), h=(0, 0, 0), jaw=(20,), kn=(.5,), rf=(-.36, -.62, .74), rp=(-.1, -.7, -.7, -.1, -.7, .7), lf=(.36, -.64, .76), lp=(.1, -.7, -.7, .1, -.7, .7), fl=(.08, -.02, 0, 16, 14), fr=(-.08, .06, 0, -16, 18))),
        (1.18, dict(p=(0, .14, -.52), pr=(0, 56, 0), c=(0, 28, 0), h=(0, 30, 0), jaw=(4,), kn=(.9,), bl=(1.0, 1.0), re=CROUCH["re"], le=CROUCH["le"], **hands(on(.38, -.62, turn=22), on(-.38, -.58, turn=22)), fl=(.12, .0, 0, 24, 38), fr=(-.12, .08, 0, -24, 38))),
        (1.28, dict(p=(0, .15, -.55), h=(0, 34, 0))), (1.44, dict(h=(0, -4, 0), jaw=(32,), p=(0, .18, -.48), bl=(.6, .6))), (1.74, dict(h=(6, -6, 12), jaw=(36,))),
        (1.86, dict(fl=(.11, .01, .03, 24, 42), rf=on(-.33, -.54, .06)[0])), (1.96, dict(fl=CROUCH["fl"], rf=CROUCH["rf"], jaw=(10,), lf=on(.33, -.58, .06)[0])),
        (2.15, {k: CROUCH[k] for k in (*BACK, "fr", "kn")})], hits=[(1.18, 1.5)], tense=[(.62, .96), (1.44, 1.72)])

    # muore: si rizza, cade sulla schiena e si richiude come un ragno
    out["death"] = 2.4, play(CROUCH, [
        (.10, dict(p=(0, .26, -.34), pr=(0, 22, 0), c=(6, -8, 4), h=(10, -26, 8), jaw=(40,), rf=(-.50, -.30, .84), rp=(-.4, -.4, .8, -.4, .8, .3), lf=(.46, -.34, .92), lp=(.4, -.4, .8, .4, .8, .3), rc=(.1,), lc=(.1,), bl=(0, 0))),
        (.46, dict(p=(.02, .30, -.26), pr=(6, 4, 4), c=(4, -20, 6), h=(-10, -30, -10), rf=(-.62, -.02, 1.02), lf=(.62, -.06, 1.10), fl=(.12, .04, 0, 24, 20), fr=(-.12, .16, 0, -24, 24))),
        (.74, dict(p=(.04, .46, -.52), pr=(8, -30, 6), c=(4, -14, 6), h=(-6, -56, -6), rf=(-.58, .34, .84), lf=(.60, .30, .92), fl=(.14, .02, .02, 24, 10), fr=(-.14, .14, .03, -24, 14))),
        (.94, dict(p=(.05, .56, -.82), pr=(10, -88, 6), c=(4, -2, 6), h=(0, -98, 0), jaw=(30,), rf=(-.60, .92, .50), rp=(-.3, -.3, .9, -.5, .8, .1), lf=(.64, .88, .56), lp=(.3, -.3, .9, .5, .8, .1), fl=(.16, .06, .22, 20, -20), fr=(-.16, .16, .26, -20, -20), kn=(.5,))),
        (1.04, dict(p=(.05, .58, -.80), pr=(10, -96, 6), c=(4, 8, 4), h=(4, -80, 6))),                                                                        # il colpo a terra lo fa rimbalzare
        (1.30, dict(p=(.05, .58, -.82), pr=(10, -94, 8), c=(4, 6, 4), h=(6, -84, 10), rf=(-.42, .98, .66), lf=(.46, .94, .70), fl=(.17, .06, .50, 16, -10), fr=(-.17, .16, .56, -16, -10), rc=(.5,), lc=(.5,), jaw=(22,))),
        (1.62, dict(pr=(10, -100, 10), c=(4, 20, 4), h=(12, -70, 18), rf=(-.10, .98, .50), rp=(.6, -.2, -.5, -.3, .1, .9), lf=(.16, .94, .52), lp=(-.6, -.2, -.5, .3, .1, .9), rc=(.95,), lc=(.95,), fl=(.12, .34, .52, 10, 10), fr=(-.10, .42, .56, -10, 10), kn=(.35,), jaw=(14,), re=(-.8, .2, .4), le=(.8, .2, .4))),
        (1.80, dict(rf=(-.20, 1.0, .58), lf=(.26, .94, .60), fl=(.14, .28, .52, 10, 10), rc=(.7,), lc=(.7,))),                                              # un ultimo spasmo
        (2.05, dict(pr=(10, -102, 10), c=(4, 26, 4), rf=(-.07, .98, .47), lf=(.13, .92, .49), rc=(1,), lc=(1,), fl=(.11, .37, .47, 10, 14), fr=(-.09, .45, .50, -10, 14), h=(20, -68, 28), jaw=(18,))),
        (2.4, dict(c=(4, 26, 4)))], hits=[(.02, 1.0), (.95, 1.2)])
    return {k: v for k, v in out.items() if only is None or k in only}


if __name__ == "__main__":
    write(sys.argv[1], sys.argv[2], Body(g), clips())
