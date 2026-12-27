"""Le clip del Portachiusa: `python tools/sculpt/gatekeeper_clips.py <modello.glb> <out.glb>`. Tempi degli impatti in IMPACT: gli stessi
di `windup` in data/crypts/gatekeeper/. Maniglie: p bacino (scarto), pr/c/h angoli di bacino, petto (sul bacino) e testa (nel mondo),
fl/fr piedi (scarto x y z, gira, alza il tallone), b/bd sbarra (pugno destro, verso della testa), d/dr porta, lw mano sinistra
(sulla porta, sulla sbarra), ls dove sulla sbarra, lf/lp mano sinistra libera (dove, dita+dorso), r* la destra."""
import sys

import numpy as np

import gatekeeper as g
from motion import Body, curve, unit, write

IMPACT = {"shove": .62, "swing": .74, "plant": 1.0, "charge": .9, "smash": 1.0, "sweep": .85, "hew": .66}

DOOR = dict(p=(0, .03, -.075), pr=(-20, 5, 0), c=(-6, 10, 0), h=(4, 9, 0), jaw=(0,), kn=(.12,), fl=(.05, -.17, 0, 6, 0), fr=(-.07, .20, 0, -34, 0),
            b=(-.45, -.10, .99), bd=(-.42, -.32, .85), br=(0,), d=(.15, -.42, .79), dr=(-6, -7, 1), lw=(1, 0), ls=(-.3,), lf=(.4, -.2, 1.0), lp=(0, -1, 0, 1, 0, 0), lc=(1,), le=(.8, .35, -.75),
            rw=(1,), rf=(-.4, -.2, 1.0), rp=(0, -1, 0, -1, 0, 0), rc=(1,), re=(-.75, .6, -.6), flip=(0,))
FURY = dict(DOOR, p=(0, .02, -.055), pr=(-8, 6, 0), c=(-8, 12, 0), h=(2, 8, 0), fl=(.06, -.15, 0, 10, 0), fr=(-.08, .19, 0, -28, 0),
            b=(-.16, -.37, 1.04), bd=(-.38, -.22, .90), d=(.7, .4, .8), dr=(0, 0, 0), lw=(0, 1), ls=(-.31,), lf=(.45, -.15, .95), le=(.8, .4, -.6))


LEADS = {"p": .055, "pr": .045, "c": .02, "h": -.035, "dr": -.02, "lf": -.03}     # il bacino parte prima, il petto lo segue, la testa e quello che è in mano arrivano dopo


def drift(t, seed, size):
    """Un tremolio lento e mai uguale: nessuno sta fermo come una statua."""
    a = seed * 1.7
    return size * (.5 * np.sin(t * 2.1 + a) + .3 * np.sin(t * 3.7 + 2.3 * a) + .2 * np.sin(t * 7.3 + 4.1 * a))


def play(base, keys, hits=(), tense=()):
    """`keys` [(tempo, {maniglia: valore})]; una maniglia non detta resta sull'ultima detta, e in fondo si torna alla posa di base.
    `hits` [(tempo, forza)]: il contraccolpo che risale il corpo. `tense` [(da, a)]: lo sforzo che lo fa tremare."""
    lanes = {k: [] for k in base}
    for t, change in keys:
        for k, v in change.items():
            lanes[k].append((t, np.array(v, float)))
    for k in lanes:
        if not lanes[k] or lanes[k][0][0] > 0:
            lanes[k].insert(0, (0.0, np.array(base[k], float)))
    end = max(k[0] for k in keys)

    def f(t):
        edge = min(1.0, t / .12, (end - t) / .12) if end > t > 0 else 0.0                       # all'inizio e in fondo combacia col fermo
        c = {k: np.array(curve(v, t + LEADS.get(k, 0) * edge)) for k, v in lanes.items()}
        c["c"] = c["c"] + np.array([drift(t, 1, 1.6), drift(t, 2, 1.3), drift(t, 3, 1.2)]) * edge
        c["h"] = c["h"] + np.array([drift(t, 4, 2.2), drift(t, 5, 1.8), drift(t, 6, 2.2)]) * edge
        c["bd"] = c["bd"] + np.array([drift(t, 7, .03), drift(t, 8, .03), 0]) * edge
        c["dr"] = c["dr"] + np.array([drift(t, 9, 1.2), drift(t, 10, .8), drift(t, 11, 1.0)]) * edge * min(1, max(0, (c["d"][2] - .70) / .05))
        for a, b in tense:
            k = min(1, max(0, (t - a) / .1)) * min(1, max(0, (b - t) / .06))
            shake = np.sin(t * 95) * k
            c["c"] = c["c"] + np.array([.5, .4, .6]) * shake
            c["bd"] = c["bd"] + np.array([.008, 0, .010]) * shake
        for at, hard in hits:
            u = t - at
            if u > 0:
                w = hard * np.exp(-u * 8.5) * np.sin(u * 30) * edge
                c["p"] = c["p"] + np.array([0, .010, -.020]) * w
                c["c"] = c["c"] + np.array([1.5, 4.0, 1.0]) * w
                late = hard * np.exp(-max(0, u - .05) * 7) * np.sin(max(0, u - .05) * 24) * edge
                c["h"] = c["h"] + np.array([1.0, 8.0, 2.5]) * late
        # il peso va sul piede che resta a terra
        c["p"] = c["p"] + np.array([.035 * (min(1, c["fr"][2] / .06) - min(1, c["fl"][2] / .06)), 0, 0])
        return c
    return f


def idle(base, long=5.2):
    """Due respiri, il peso che passa da una gamba all'altra, un'occhiata."""
    def f(t):
        a = t / long * 2 * np.pi
        c = {k: np.array(v, float) for k, v in base.items()}
        breath = np.sin(2 * a) + .25 * np.sin(4 * a + .6)
        late = np.sin(2 * a - .55) + .25 * np.sin(4 * a - .2)
        shift = np.sin(a + .4) + .3 * np.sin(2 * a + 1.9)
        c["p"] += [.022 * shift, .008 * np.sin(a - .8), -.008 * (1 - breath) - .006 * shift ** 2]
        c["pr"] += [2.0 * np.sin(a - .3), .8 * breath, 1.6 * shift]
        c["c"] += [-2.4 * np.sin(a - .7), -2.4 * breath, -2.2 * np.sin(a + .1)]
        c["h"] += [6 * np.sin(a - 1.1) + 3 * np.sin(3 * a), 1.6 * late, 2.5 * np.sin(a - .9)]
        c["b"] += [.008 * np.sin(a - .5), .006 * late, .016 * late]
        c["bd"] += [.04 * np.sin(a - .9), .045 * np.sin(2 * a - .9), 0]
        c["d"] += [.010 * np.sin(a - .4), .006 * late, .012 * late]
        c["dr"] += [1.8 * np.sin(a - .8), 1.3 * late, 1.2 * np.sin(a - .6)]
        c["lf"] += [0, 0, .012 * late]
        return c
    return long, f, True


def gait(base, long, stride, lift, bob, sway, lean, stance=.62, drag=0.0, turn=8, run=False):
    """Passi pesanti: il piede a terra scivola indietro alla velocità giusta (stride / stance / long m/s), poi torna avanti."""
    def foot(a, s):
        a = a % 1.0
        if a < stance:
            k = a / stance
            y = -stride * (.5 - k)
            tip = -14 * max(0, 1 - k / .14) + 30 * max(0, (k - .72) / .28) ** 1.6
            return np.array([.02 * s, y, 0, 6 * s, tip])
        k = (a - stance) / (1 - stance)
        e = k * k * (3 - 2 * k)
        return np.array([.02 * s + .02 * s * np.sin(np.pi * k), stride * (.5 - e), lift * np.sin(np.pi * k) ** .8, 6 * s, 30 * (1 - k) ** 1.5 * (1 - .0) - 14 * k ** 2 + (38 if run else 16) * np.sin(np.pi * min(1, k * 1.3)) * (1 - k)])

    def f(t):
        c = {k: np.array(v, float) for k, v in base.items()}
        a = t / long
        w = 2 * np.pi * a
        c["fl"], c["fr"] = foot(a, 1), foot(a + .5, -1)
        beat = np.cos(2 * w - 4 * np.pi * stance * .5)                                              # alto a metà appoggio
        c["p"] = np.array([sway * np.sin(w + .3), .02, -.055 + bob * beat]) + [0, 0, base["p"][2] * .5]
        c["pr"] = np.array([turn * np.cos(w) + base["pr"][0] * .35, lean * .5, -3.0 * np.sin(w + .3)])
        c["c"] = np.array([-turn * 1.3 * np.cos(w) + base["c"][0] * .5, lean * .5 + base["c"][1] * .4 - 1.5 * np.sin(2 * w), 3.5 * np.sin(w + .3)])
        c["h"] = np.array([0, base["h"][1] + 2 * np.sin(2 * w), 1.5 * np.sin(w)])
        lag = np.cos(2 * w - 4 * np.pi * stance * .5 - .9)
        c["b"] = c["b"] + [.02 * np.sin(w), -.03 * np.cos(w), 1.3 * bob * lag - .02]
        c["bd"] = c["bd"] + [.05 * np.sin(w), .06 * np.cos(w), 0]
        c["d"] = c["d"] + [.012 * np.sin(w), -.02, 1.2 * bob * lag + .02]
        c["dr"] = c["dr"] + [2.5 * np.cos(w), 2 * np.sin(2 * w - .8), 2.0 * np.sin(w - .4)]
        # irregolare: un passo non è mai uguale all'altro, e chi pesa barcolla un poco
        c["c"] = c["c"] + [.8 * np.sin(w + 1.1), 1.0 * np.sin(w + 2.0), 1.4 * np.sin(2 * w + .7)]
        c["h"] = c["h"] + [2.0 * np.sin(w - .8), -1.2 * np.cos(2 * w - .6), 0]
        return c
    return long, f, True


def clips():
    out = {}
    out["idle"] = idle(DOOR)
    out["walk"] = gait(DOOR, 1.20, .62, .10, .020, .035, 8)
    out["run"] = gait(dict(DOOR, d=(.13, -.45, .805), dr=(-6, -4, 0)), .84, .98, .15, .030, .028, 16, stance=.50, run=True)
    out["fury_idle"] = idle(FURY, 3.8)
    out["fury_walk"] = gait(FURY, 1.08, .66, .11, .022, .035, 12)
    out["fury_run"] = gait(FURY, .72, 1.12, .19, .038, .025, 24, stance=.44, run=True)

    # spinta: si raccoglie dietro la porta e la butta avanti con tutto il corpo
    out["shove"] = 1.5, play(DOOR, [
        (.34, dict(p=(-.02, .13, -.15), pr=(-30, 10, 0), c=(-12, 16, 0), h=(6, 12, 0), d=(.14, -.31, .805), dr=(-14, -12, 2), b=(-.50, .02, 1.02), bd=(-.45, .05, .85), fl=(.05, -.17, 0, 6, 0))),
        (.44, dict(p=(-.02, .14, -.15), d=(.14, -.3, .805), fl=(.05, -.20, .02, 6, -4))),
        (.54, dict(fl=(.05, -.40, .07, 4, -14))),
        (.62, dict(p=(.02, -.24, -.17), pr=(-4, 18, 0), c=(4, 20, 0), h=(2, 6, 0), d=(.1, -.9, .905), dr=(0, 9, -2), b=(-.52, .05, 1.0), bd=(-.55, .45, .70), fl=(.05, -.50, 0, 4, 0), fr=(-.07, .20, 0, -34, 24))),
        (.72, dict(p=(.02, -.27, -.18), c=(5, 24, 0), d=(.1, -.93, .875), dr=(0, 13, -3))),
        (.95, dict(p=(.02, -.24, -.17), pr=(-4, 16, 0), d=(.11, -.86, .855), dr=(0, 6, 0), fl=(.05, -.50, 0, 4, 0), fr=(-.07, .16, 0, -34, 22))),
        (1.18, dict(fl=(.05, -.32, .06, 5, 6), fr=(-.07, .20, 0, -34, 0))),
        (1.36, dict(fl=DOOR["fl"])),
        (1.5, {k: DOOR[k] for k in ("p", "pr", "c", "h", "d", "dr", "b", "bd")})], hits=[(.62, .7)])

    # apre la porta di lato e gira la sbarra da fuori: mentre colpisce è scoperto
    out["swing"] = 1.75, play(DOOR, [
        (.22, dict(p=(-.03, .08, -.12), pr=(-30, 6, 0), d=(.18, -.4, .805))),
        (.50, dict(p=(-.05, .12, -.13), pr=(-40, 4, -4), c=(-30, 2, -4), h=(-2, 8, 0), b=(-.52, .36, 1.34), bd=(-.30, .62, .72), d=(.24, -.4, .825), dr=(4, -6, 4), re=(-.9, .2, -.1))),
        (.60, dict(b=(-.55, .36, 1.38), bd=(-.42, .72, .55), c=(-33, 1, -4), fl=(.09, -.24, .03, 8, 0))),
        (.68, dict(p=(.0, -.05, -.14), b=(-.58, -.14, 1.22), bd=(-.93, -.12, .12), pr=(-16, 9, 0), c=(-6, 10, 0), d=(.4, -.32, .835), dr=(26, -4, 5))),
        (.74, dict(p=(.02, -.12, -.15), b=(-.30, -.46, 1.10), bd=(-.42, -.90, -.06), pr=(4, 12, 3), c=(12, 16, 3), h=(2, 10, 0), d=(.5, -.24, .845), dr=(44, -3, 6), fl=(.09, -.34, 0, 10, 0), fr=(-.07, .20, 0, -30, 14))),
        (.82, dict(b=(.02, -.50, 1.02), bd=(.60, -.78, -.12), pr=(16, 12, 4), c=(24, 17, 4), d=(.55, -.16, .855), dr=(58, -2, 6), re=(-.75, .3, -.6))),
        (.98, dict(p=(.03, -.12, -.15), b=(.15, -.42, 1.00), bd=(.93, -.30, .0), pr=(20, 11, 4), c=(28, 16, 4), h=(8, 10, 0), d=(.56, -.14, .845), dr=(62, -2, 5), fr=(-.07, .20, 0, -30, 18))),
        (1.24, dict(b=(-.10, -.45, 1.00), bd=(.30, -.70, .50), pr=(4, 9, 0), c=(8, 14, 0), fl=(.09, -.34, 0, 10, 0), d=(.42, -.3, .825), dr=(34, -4, 2))),
        (1.42, dict(fl=(.07, -.26, .05, 8, 5), fr=(-.07, .20, 0, -34, 6))),
        (1.56, dict(fl=DOOR["fl"], b=(-.42, -.18, .99), bd=(-.35, -.45, .82))),
        (1.75, {k: DOOR[k] for k in ("p", "pr", "c", "h", "d", "dr", "b", "bd", "fr", "re")})], hits=[(.76, .5)], tense=[(.40, .62)])

    # alza la porta e la pianta: la terra si apre davanti
    out["plant"] = 2.2, play(DOOR, [
        (.30, dict(p=(-.02, .08, -.20), pr=(-24, 14, 0), c=(-8, 20, 0), h=(4, 16, 0), d=(.14, -.38, .705), dr=(-6, -4, 0), b=(-.48, .02, .98), bd=(-.55, .10, .80))),
        (.72, dict(p=(.0, .05, .015), pr=(-14, -8, 0), c=(-6, -12, 0), h=(0, 2, 0), d=(.12, -.4, 1.32), dr=(-4, -14, 0), b=(-.56, .10, 1.05), bd=(-.70, .35, .62), fr=(-.07, .20, 0, -34, 0), fl=(.05, -.17, .0, 6, 0))),
        (.86, dict(p=(.0, .03, .02), d=(.12, -.4, 1.38), dr=(-4, -16, 0), fl=(.05, -.24, .13, 6, -8), fr=(-.07, .20, 0, -34, 10))),
        (1.0, dict(p=(.02, -.20, -.26), pr=(-6, 24, 0), c=(-2, 24, 0), h=(2, 8, 0), d=(.1, -.62, .677), dr=(0, 3, 0), b=(-.55, -.05, .82), bd=(-.75, .20, .62), fl=(.05, -.40, 0, 6, 0), fr=(-.07, .20, 0, -34, 26))),
        (1.10, dict(p=(.02, -.22, -.30), c=(-2, 28, 0), h=(2, 14, 0), d=(.1, -.62, .673), dr=(0, 5, 0))),
        (1.45, dict(p=(.02, -.20, -.27), c=(-2, 24, 0), h=(2, 4, 0), d=(.1, -.62, .673), dr=(0, 3, 0), b=(-.55, -.02, .84), fl=(.05, -.40, 0, 6, 0), fr=(-.07, .20, 0, -34, 24))),
        (1.72, dict(p=(.0, -.08, -.14), d=(.12, -.52, .745), dr=(-3, -5, 1))),
        (1.86, dict(fl=(.05, -.28, .06, 6, 6), fr=(-.07, .20, 0, -34, 4))),
        (2.02, dict(fl=DOOR["fl"])),
        (2.2, {k: DOOR[k] for k in ("p", "pr", "c", "h", "d", "dr", "b", "bd", "fr")})], hits=[(1.0, 1.5)], tense=[(.45, .88)])

    # carica: si rannicchia dietro la porta, raspa col piede, e parte
    crouch = dict(p=(0, .06, -.23), pr=(-22, 20, 0), c=(-4, 22, 0), h=(4, 6, 0), d=(.1, -.52, .735), dr=(0, -14, 0), b=(-.50, .14, 1.02), bd=(-.35, .88, .30))
    out["charge"] = .95, play(DOOR, [
        (.30, dict(crouch, fr=(-.07, .24, 0, -20, 20))),
        (.42, dict(fr=(-.07, .16, .07, -20, 24))), (.56, dict(fr=(-.07, .42, .0, -20, 34), p=(0, .10, -.25))),
        (.66, dict(fr=(-.07, .20, .07, -20, 24))), (.80, dict(fr=(-.07, .46, 0, -20, 36), p=(0, .13, -.27), d=(.1, -.48, .725), dr=(0, -17, 0))),
        (.95, dict(p=(0, .04, -.26), d=(.1, -.56, .745), dr=(0, -10, 0)))], tense=[(.5, .95)])
    out["charge_run"] = gait(dict(DOOR, p=(0, 0, -.22), h=(2, 4, 0), d=(.08, -.62, .765), dr=(0, -9, 0), b=(-.50, .14, 1.02), bd=(-.35, .88, .30)), .46, 1.15, .16, .030, .02, 44, stance=.42, turn=12, run=True)
    # contro un muro: rimbalza, la porta gli scappa di lato, testa che gira
    out["crash"] = 2.3, play(dict(DOOR, **crouch), [
        (.0, dict(p=(0, -.18, -.18), c=(0, 26, 0), d=(.06, -.55, .825), dr=(0, 8, 0), fl=(.05, -.35, 0, 0, 0), fr=(-.07, .25, 0, -20, 30))),
        (.12, dict(p=(.0, .10, -.12), pr=(-10, -12, 6), c=(6, -20, 6), h=(-10, -20, 14), d=(.3, -.36, .905), dr=(24, -16, 12), b=(-.62, .20, 1.20), bd=(-.80, .20, .50))),
        (.30, dict(p=(.04, .28, -.16), fl=(.08, .02, .05, 10, 0), pr=(4, -8, 8))),
        (.48, dict(fl=(.10, .18, 0, 14, 0), fr=(-.09, .30, .05, -30, 10), p=(-.02, .34, -.22), pr=(-10, 6, -6), c=(6, 18, -6), h=(14, 28, -14), d=(.46, -.1, .765), dr=(40, -4, 16), b=(-.55, .10, .84), bd=(-.75, -.45, -.25))),
        (.66, dict(fr=(-.12, .52, 0, -34, 0))),
        (1.0, dict(p=(.02, .33, -.25), pr=(-6, 10, 4), c=(2, 24, 4), h=(-16, 30, 12), d=(.45, -.08, .745), dr=(42, -3, 14))),
        (1.35, dict(p=(-.02, .32, -.24), pr=(-10, 9, -3), h=(16, 26, -12))),
        (1.6, dict(h=(-8, 16, 6), p=(0, .26, -.20), fl=(.10, .18, 0, 14, 0), fr=(-.12, .52, 0, -34, 0), d=(.4, -.16, .785), dr=(30, -5, 6))),
        (1.8, dict(fl=(.07, .0, .06, 10, 0))), (1.95, dict(fl=DOOR["fl"])), (2.08, dict(fr=(-.09, .34, .05, -34, 0))),
        (2.3, {k: DOOR[k] for k in ("p", "pr", "c", "h", "d", "dr", "b", "bd", "fr")})], hits=[(.02, 1.6)])

    # la porta va in pezzi: barcolla, guarda la mano vuota, poi afferra la sbarra a due mani e urla
    out["break"] = 2.1, play(dict(DOOR, lw=(0, 0), lf=(.12, -.52, 1.10)), [
        (.0, dict(lc=(.9,), lp=(-.6, -.8, 0, 0, -.3, 1))),
        (.12, dict(p=(.02, .16, -.10), pr=(6, -10, 4), c=(20, -16, 6), h=(16, -12, 6), lf=(.78, .05, 1.52), lp=(.8, -.3, .5, -.2, .2, 1), lc=(.15,), b=(-.60, .06, 1.10), bd=(-.80, .15, .55))),
        (.34, dict(p=(.03, .26, -.16), fl=(.10, .06, .05, 14, 0), lf=(.70, .10, 1.10))),
        (.48, dict(fl=(.12, .12, 0, 18, 0), p=(.02, .24, -.20), pr=(0, 8, 2), c=(10, 18, 2), h=(28, 26, 4), lf=(.42, -.36, 1.10), lp=(.1, -.7, .6, .6, .5, .5), lc=(.25,), b=(-.52, .04, .92), bd=(-.70, -.45, .30))),
        (.92, dict(p=(.02, .23, -.20), h=(24, 24, 3), lf=(.40, -.38, 1.12), lc=(.55,), lw=(0, 0))),
        (1.12, dict(lw=(0, 1), ls=(-.31,), lc=(1,), b=(-.14, -.40, .98), bd=(-.55, -.15, .80), h=(4, 14, 0), pr=(-6, 12, 0), c=(-4, 20, 0), p=(0, .14, -.22))),
        (1.32, dict(p=(0, .02, .0), pr=(-4, -8, 0), c=(-2, -20, 0), h=(0, -24, 0), jaw=(24,), b=(-.20, -.38, 1.24), bd=(-.80, -.20, .55), fl=(.12, .10, 0, 18, 0))),
        (1.72, dict(p=(0, .02, .0), c=(-2, -22, 0), h=(0, -26, 3), b=(-.20, -.38, 1.26), jaw=(20,))),
        (1.88, dict(fl=(.10, -.08, .07, 14, 0), jaw=(0,))),
        (2.1, {k: FURY[k] for k in ("p", "pr", "c", "h", "b", "bd", "fl", "fr", "re", "le")})], hits=[(.04, 1.5)], tense=[(1.3, 1.75)])

    # schianto a due mani dall'alto
    out["smash"] = 2.15, play(FURY, [
        (.30, dict(p=(0, .10, -.16), pr=(-16, 6, 0), c=(-16, 6, 0), b=(-.30, -.10, 1.05), bd=(-.55, .10, .83))),
        (.70, dict(p=(0, .07, .02), pr=(-6, -10, 0), c=(-4, -18, 0), h=(0, -4, 0), b=(-.10, -.10, 1.84), bd=(-.12, .80, .58), re=(-.9, -.3, .1), le=(.9, -.3, .1), jaw=(16,))),
        (.86, dict(p=(0, .05, .03), c=(-4, -22, 0), b=(-.10, -.05, 1.86), bd=(-.08, .93, .28), fl=(.09, -.28, .15, 10, -8), fr=(-.12, .19, 0, -30, 14))),
        (.94, dict(b=(-.06, -.50, 1.50), bd=(-.02, -.55, .83), p=(0, -.12, -.14), pr=(0, 14, 0), c=(0, 10, 0), h=(0, 6, 0))),
        (1.0, dict(p=(0, -.26, -.30), pr=(0, 30, 0), c=(0, 30, 0), h=(0, 14, 0), b=(-.04, -.80, .60), bd=(0, -.90, -.43), fl=(.09, -.50, 0, 8, 0), fr=(-.12, .19, 0, -30, 32), re=(-.9, .3, -.2), le=(.9, .3, -.2))),
        (1.10, dict(p=(0, -.28, -.33), c=(0, 34, 0), h=(0, 20, 0), b=(-.04, -.80, .565), bd=(0, -.905, -.42), jaw=(0,))),
        (1.50, dict(p=(0, -.26, -.31), pr=(0, 28, 0), c=(0, 31, 0), h=(0, 6, 0), b=(-.04, -.80, .575), bd=(0, -.905, -.42), fl=(.09, -.50, 0, 8, 0), fr=(-.12, .19, 0, -30, 30))),
        (1.76, dict(p=(0, -.12, -.18), pr=(-4, 18, 0), c=(-4, 22, 0), b=(-.10, -.55, .85), bd=(-.12, -.75, .45))),
        (1.86, dict(fl=(.09, -.30, .06, 10, 5), fr=(-.12, .19, 0, -30, 4))), (1.98, dict(fl=FURY["fl"])),
        (2.15, {k: FURY[k] for k in ("p", "pr", "c", "h", "b", "bd", "fr", "re", "le")})], hits=[(1.0, 1.6)], tense=[(.55, .9)])

    # giro largo: la sbarra passa tutt'attorno davanti a lui
    out["sweep"] = 1.95, play(FURY, [
        (.30, dict(p=(-.04, .06, -.18), pr=(-26, 8, 0), c=(-30, 10, 0), h=(-4, 10, 0), b=(-.38, -.10, 1.06), bd=(-.72, .45, .45), re=(-.9, .5, .0))),
        (.62, dict(p=(-.06, .08, -.22), pr=(-40, 8, -3), c=(-44, 8, -3), h=(-10, 10, 0), b=(-.46, .08, 1.10), bd=(-.42, .90, .10), le=(.4, -.2, -.9))),
        (.70, dict(b=(-.47, .09, 1.10), bd=(-.36, .93, .08), fl=(.12, -.24, .05, 20, 0))),
        (.78, dict(b=(-.50, -.16, 1.04), bd=(-.95, .10, .0), pr=(-16, 11, 0), c=(-14, 14, 0), p=(-.01, -.04, -.22))),
        (.85, dict(p=(.02, -.11, -.23), b=(-.26, -.48, .98), bd=(-.42, -.90, -.06), pr=(6, 14, 3), c=(10, 18, 3), h=(4, 10, 0), fl=(.14, -.34, 0, 26, 0), fr=(-.12, .19, 0, -20, 20), le=(.8, .3, -.6))),
        (.93, dict(b=(.06, -.52, .96), bd=(.62, -.78, -.06), pr=(24, 13, 4), c=(26, 17, 4))),
        (1.02, dict(b=(.30, -.36, .98), bd=(.98, -.05, .02), pr=(38, 11, 4), c=(38, 14, 4), h=(16, 10, 0), re=(-.5, -.4, -.7), le=(.9, .6, .0))),
        (1.16, dict(p=(.05, -.10, -.21), b=(.36, -.22, 1.04), bd=(.86, .46, .16), pr=(42, 10, 4), c=(42, 12, 4), h=(20, 10, 0), fr=(-.12, .19, 0, -10, 30))),
        (1.46, dict(b=(.12, -.40, 1.06), bd=(.45, -.40, .75), pr=(16, 10, 0), c=(12, 15, 0), h=(6, 10, 0), p=(.02, -.04, -.16), fl=(.14, -.34, 0, 26, 0), fr=(-.12, .19, 0, -24, 10), re=(-.75, .4, -.6))),
        (1.62, dict(fl=(.10, -.22, .06, 16, 0), fr=(-.12, .19, 0, -30, 0))), (1.76, dict(fl=FURY["fl"])),
        (1.95, {k: FURY[k] for k in ("p", "pr", "c", "h", "b", "bd", "re", "le")})], hits=[(.88, .5)], tense=[(.45, .7)])

    # fendente in diagonale, svelto
    out["hew"] = 1.4, play(FURY, [
        (.36, dict(p=(-.03, .07, -.12), pr=(-22, 2, 0), c=(-26, -4, -4), h=(-2, 4, 0), b=(-.36, .02, 1.50), bd=(-.42, .62, .66), re=(-.9, .3, .1), le=(.7, -.6, -.3))),
        (.50, dict(b=(-.37, .05, 1.54), bd=(-.38, .78, .50), fl=(.09, -.22, .05, 12, 0))),
        (.60, dict(b=(-.24, -.42, 1.34), bd=(-.42, -.62, .66), pr=(-4, 12, 0), c=(-2, 14, 0), p=(.0, -.08, -.16))),
        (.66, dict(p=(.02, -.16, -.20), pr=(8, 18, 2), c=(12, 22, 3), h=(2, 10, 0), b=(-.06, -.62, 1.02), bd=(-.02, -.98, -.18), fl=(.10, -.36, 0, 14, 0), fr=(-.12, .19, 0, -26, 18), le=(.8, .4, -.5))),
        (.76, dict(b=(.12, -.54, .80), bd=(.45, -.70, -.55), pr=(16, 19, 3), c=(20, 24, 4))),
        (.90, dict(p=(.02, -.15, -.20), b=(.18, -.46, .80), bd=(.62, -.45, -.60), pr=(18, 18, 3), c=(22, 23, 4), h=(8, 10, 0), fl=(.10, -.36, 0, 14, 0), fr=(-.12, .19, 0, -26, 16), re=(-.75, .4, -.6))),
        (1.12, dict(b=(-.02, -.44, 1.0), bd=(.10, -.55, .75))), (1.16, dict(fl=(.09, -.24, .05, 12, 0), fr=(-.12, .19, 0, -30, 0))), (1.28, dict(fl=FURY["fl"])),
        (1.4, {k: FURY[k] for k in ("p", "pr", "c", "h", "b", "bd", "re", "le")})], hits=[(.67, .8)])

    # dal sarcofago: si volta a prendere le sue cose, tira fuori la porta e la pianta davanti a sé
    out["draw"] = 2.2, play(dict(FURY, p=(0, .02, -.04), pr=(0, 2, 0), c=(0, 4, 0), h=(0, 2, 0), fl=(.03, -.03, 0, 6, 0), fr=(-.03, .03, 0, -6, 0), lw=(0, 0), rw=(0,), rc=(.4,), lc=(.4,), lf=(.34, .0, .84), rf=(-.34, .0, .84), lp=(0, -.2, -1, 1, 0, 0),
                                 rp=(0, -.2, -1, -1, 0, 0), b=(-.38, .66, 1.0), bd=(-.14, -.46, -.877), d=(.60, .70, .705), dr=(14, 20, -4)), [
        (.34, dict(pr=(10, 6, 0), c=(20, 4, 4), h=(44, 12, 4), p=(.01, .14, -.09), lf=(.62, .56, 1.0), rf=(-.38, .54, 1.0), lp=(-.4, .8, -.4, .8, .2, .4), rp=(.2, .9, -.4, -.8, .2, .4), lc=(.2,), rc=(.2,), fr=(-.05, .20, 0, -20, 4))),
        (.46, dict(lw=(0, 0), rw=(0,))), (.52, dict(lc=(1,), rc=(1,))),
        (.56, dict(lw=(1, 0), rw=(1,), p=(.01, .18, -.12), d=(.60, .70, .705), dr=(14, 20, -4), b=(-.38, .66, 1.0), bd=(-.14, -.46, -.877))),
        (.80, dict(p=(.02, .10, -.10), pr=(8, 0, 0), c=(16, -10, 8), d=(.62, .32, 1.03), dr=(30, 26, -4), b=(-.60, .30, 1.10), bd=(-.55, -.55, -.62), h=(30, 6, 4))),
        (.94, dict(b=(-.66, .08, 1.12), bd=(-.95, -.25, .05))),
        (1.02, dict(d=(.52, -.24, 1.24), dr=(24, -6, 2), pr=(-2, -6, 0), c=(0, -12, 0), h=(4, 0, 0), p=(.0, .05, .0), b=(-.62, .02, 1.12), bd=(-.85, .05, .50), fl=(.05, -.17, .12, 6, -6), fr=(-.05, .12, 0, -20, 4))),
        (1.20, dict(p=(.02, -.06, -.22), pr=(-10, 18, 0), c=(-4, 22, 0), h=(4, 12, 0), d=(.13, -.56, .68), dr=(0, 2, 0), b=(-.56, -.02, .90), bd=(-.75, .05, .62), fl=(.05, -.28, 0, 6, 0), fr=(-.07, .20, 0, -34, 14))),
        (1.30, dict(p=(.02, -.06, -.25), c=(-4, 26, 0), h=(4, 18, 0), d=(.13, -.56, .675))),
        (1.66, dict(p=(.02, -.04, -.20), pr=(-10, 12, 0), c=(-4, 16, 0), h=(3, 2, 0), d=(.13, -.55, .677), dr=(0, 1, 0), fl=(.05, -.28, 0, 6, 0))),
        (1.84, dict(fl=(.05, -.22, .04, 6, 0))), (1.96, dict(fl=DOOR["fl"])),
        (2.2, {k: DOOR[k] for k in ("p", "pr", "c", "h", "d", "dr", "b", "bd", "fr", "le", "re")})], hits=[(1.2, 1.4)], tense=[(.56, .95)])

    # fine della carica a vuoto: punta i piedi, si butta indietro col peso, la porta gli viene addosso
    out["brake"] = 1.0, play(dict(DOOR, **crouch), [
        (.0, dict(fl=(.05, -.40, .04, 0, 0), fr=(-.07, .30, 0, -20, 30))),
        (.10, dict(p=(0, .06, -.24), pr=(-24, 2, 0), c=(-6, 4, 0), fl=(.07, -.46, 0, 4, -22), d=(.12, -.56, .775), dr=(-4, -10, 0))),
        (.24, dict(p=(0, .16, -.23), pr=(-26, -4, 0), c=(-8, 8, 0), h=(6, 16, 0), fl=(.07, -.44, 0, 4, -10), fr=(-.08, .28, 0, -30, 12), d=(.14, -.40, .775), dr=(-8, -17, 0), b=(-.52, .0, 1.02), bd=(-.55, .25, .75))),
        (.52, dict(p=(.0, .02, -.14), pr=(-20, 9, 0), c=(-6, 14, 0), h=(4, 8, 0), d=(.15, -.44, .765), dr=(-5, -5, 1))),
        (.68, dict(fl=(.06, -.30, .05, 6, 4))), (.82, dict(fl=DOOR["fl"])),
        (1.0, {k: DOOR[k] for k in ("p", "pr", "c", "h", "d", "dr", "b", "bd", "fr")})], hits=[(.10, .8)])

    # cade: in ginocchio sulla sbarra, poi la testa va giù e lui con lei
    def fall(base):
        return 2.3, play(base, [
            (.10, dict(p=(0, .06, -.10), c=(6, -10, 4), h=(8, -16, 6))), (.24, dict(b=(-.34, -.42, 1.0), bd=(-.85, -.45, .05))),
            (.42, dict(p=(.0, .02, -.42), pr=(-4, 6, 2), c=(2, 14, 2), h=(4, 20, 4), fl=(.08, .10, 0, 10, 42), fr=(-.10, .22, 0, -10, 46), b=(-.24, -.52, .72), bd=(-.10, .15, -.98), kn=(.05,))),
            (.60, dict(p=(.0, -.04, -.50), pr=(-2, 8, 0), c=(0, 18, 2), b=(-.24, -.55, .60), bd=(-.12, -.10, -.98))),
            (1.05, dict(p=(.0, -.05, -.50), pr=(0, 10, 3), c=(2, 26, 4), h=(4, 44, 8), fl=(.08, .10, 0, 10, 46), fr=(-.10, .22, 0, -10, 48))),
            (1.45, dict(p=(.04, -.22, -.62), pr=(4, 46, 8), c=(4, 26, 8), h=(10, 70, 12), b=(-.34, -.66, .30), bd=(-.55, -.80, -.12))),
            (1.75, dict(p=(.05, -.34, -.74), pr=(6, 80, 10), c=(6, 14, 8), h=(24, 92, 10), b=(-.42, -.80, .12), bd=(-.70, -.70, -.02), fl=(.08, .16, .05, 10, 74), fr=(-.10, .28, .05, -10, 74))),
            (2.3, dict(p=(.05, -.35, -.75)))] + ([(.3, dict(lf=(.45, -.30, .60), lp=(0, -.7, -.7, 1, 0, 0), lc=(.4,))), (1.75, dict(lf=(.46, -.92, .10), lp=(.2, -1, 0, 0, 0, 1)))]), hits=[(.62, .8), (1.8, .9)])
    dead = dict(FURY, lw=(0, 0), lf=(.05, -.32, .80), ls=(-.31,))
    out["death"] = fall(dead)
    return out


def body():
    return Body(g.JOINTS, PARENT, g.FINGERS, (.10, -.008, -.03), PROPS, g.DOOR_GRIP, g.HANGING)


PARENT = {"B-root": None, "B-hips": "B-root", "B-spine": "B-hips", "B-chest": "B-spine", "B-neck": "B-chest", "B-head": "B-neck", "B-jaw": "B-head", "B-shoulder": "B-chest", "B-upperArm": "B-shoulder", "B-forearm": "B-upperArm",
          "B-hand": "B-forearm", "B-thigh": "B-hips", "B-shin": "B-thigh", "B-foot": "B-shin", "B-toe": "B-foot", **{f"B-{n}0{i}": "B-hand" if i == 1 else f"B-{n}0{i - 1}" for n in g.FINGERS for i in (1, 2, 3)}}
_w = np.array(g.JOINTS["B-hand"])
PROPS = {"Door": ((_w[0] - .02, -.16, _w[2]), "B-hand.L"), "Bar": ((-_w[0] - .10, _w[1] - .008, _w[2] - .03), "B-hand.R")}

if __name__ == "__main__":
    write(sys.argv[1], sys.argv[2], body(), clips())
