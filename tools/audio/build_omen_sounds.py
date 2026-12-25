"""Il re che si avvicina: i suoi segni, sentiti da lontano attraverso la pietra (docs/dungeon.md → «Il re che si avvicina»).

Uso: python tools/audio/build_omen_sounds.py [smith|hunter|frost|nameless]
Uscita: assets/third_party/freesound/omen/ e i randomizer game/world/barrow/sounds/omen_*.tres. Solo ritagli CC0 già nel progetto.
Mono: partono dal punto dove sta il re, e l'ovatta dei muri la mette il gioco con la distanza (BarrowOmen). Qui c'è solo la coda della sala.
"""
import sys

from sound_kit import *

OUT = FS / "omen"
F = "third_party/freesound/"
RES = "assets/third_party/freesound/omen/"
ONLY = sys.argv[1:]
L = lambda x, db=-20.0: level(x, db)


def far(x, wet=-4.0):
    return room(x, "sala", wet)


def out(name, k, x, lufs, note, **kw):
    save(x, OUT / f"{name}_{k:02d}.ogg", lufs, note, **kw)


def banks(name, count, pitch=1.04, volume=1.0):
    bank(f"game/world/barrow/sounds/{name}.tres", [f"{RES}{name}_{k:02d}.ogg" for k in range(1, count + 1)], pitch, volume)


def smith():
    """Un maglio sull'incudine, in fondo alla montagna: il ferro abbassato, il tonfo sotto, un po' di pietra che cade."""
    for k, (steel, st, stone) in enumerate([("01", -9, "07"), ("02", -8, "10"), ("03", -10, "17")], 1):
        x = place([(L(warm(own(F + "barrow/lid_fall.ogg", 0.0, 0.7, -6, af="lowpass=f=260"), 0.8)), 0.0, 0.0),
                   (L(own(F + f"enemies/steel_hit_{steel}.ogg", st=st)), 0.0, 1.0),
                   (L(own(F + f"debris_stone_{stone}.ogg", st=-3, af="lowpass=f=3000")), 0.22, -17.0)], 1.5)
        out("omen_hammer", k, far(x, -5.0), -17, "un maglio sull'incudine, lontano nella pietra", tail=40)
    banks("omen_hammer", 3, 1.03)


def hunter():
    """La caccia: due lupi che si rispondono, il corno, la folata che arriva dopo."""
    for k, (a, b) in enumerate([("01", "03"), ("02", "01")], 1):
        x = place([(L(own(F + f"wolf/wolf_howl_{a}.ogg", st=-2)), 0.0, 0.0), (L(own(F + f"wolf/wolf_howl_{b}.ogg", st=-4)), 1.3, -7.0)], 6.2, end=0.6)
        out("omen_howl", k, far(x), -18, "due lupi che si rispondono, in fondo al tumulo", tail=40, end=0.4)
        out("omen_horn", k, far(L(own(f"../art/sounds/war_horn_0{k}.ogg", st=-2))), -18, "il corno del re, in fondo al tumulo", tail=40, end=0.4)
        gust = own(F + f"ambience/amb_gust_gorge_0{k}.ogg", af="highpass=f=90")
        loud = np.convolve(np.abs(gust), np.ones(SR), "same")
        a0 = max(0, int(np.argmax(loud)) - int(1.6 * SR))
        out("omen_gust", k, fade(gust[a0:a0 + int(4.6 * SR)], 1.1, 2.2), -20, "la folata che passa per le stanze", tail=0, end=0.1)
    banks("omen_howl", 2)
    banks("omen_horn", 2, 1.02)
    banks("omen_gust", 2)


def frost():
    """Il ghiaccio di un lago che si spacca e geme: schiocchi in fila, poi il lamento lungo e basso."""
    crack = lambda n, st: L(own(f"../art/sounds/ice_crack_0{n}.ogg", st=st))
    groan = lambda st: L(fade(own("../art/sounds/ice_burst_01.ogg", st=st, af="lowpass=f=1100"), 0.05, 0.9))
    for k, parts in enumerate([
            [(crack(1, -4), 0.0, 0.0), (crack(3, -7), 0.42, -4.0), (groan(-13), 0.5, -2.0)],
            [(crack(2, -6), 0.0, -2.0), (crack(1, -3), 0.2, -5.0), (crack(3, -9), 0.7, 0.0), (groan(-15), 0.8, -3.0)],
            [(groan(-12), 0.0, -4.0), (crack(3, -5), 0.55, 0.0), (crack(2, -8), 0.95, -3.0)]], 1):
        out("omen_ice", k, far(place(parts, 4.2, end=0.8), -5.0), -18, "ghiaccio che si spacca e geme", tail=40, end=0.3)
    banks("omen_ice", 3)


def nameless():
    """Passi sulla pietra, uguali ai tuoi ma non tuoi."""
    for k in range(1, 7):
        out("omen_step", k, room(own(F + f"footsteps/footstep_stone_0{k}.ogg", st=-2), "cripta", -8.0), -20, "un passo dietro l'angolo", tail=36)
    banks("omen_step", 6, 1.03)


for make in (smith, hunter, frost, nameless):
    if not ONLY or make.__name__ in ONLY:
        make()
licence(OUT, "tools/audio/build_omen_sounds.py")
