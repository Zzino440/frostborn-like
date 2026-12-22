"""Suoni dei galdr (docs/progression.md → «Galdr»): una voce bassa di gola, poi il suono della cosa chiamata.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_galdr_sounds.py
Uscita: assets/third_party/freesound/galdr/ e randomizer in game/systems/galdr/sounds/.
Sotto ogni galdr c'è la stessa voce (canto di gola 732443), ogni volta su una nota sua: si riconosce la famiglia a occhi chiusi.
`song_cast` accompagna il gesto (0,6 s); `song_<nome>` parte quando l'effetto scatta.
"""
from sound_kit import *

OUT = FS / "galdr"
RES = "game/systems/galdr/sounds"
names: dict[str, list[str]] = {}
KARG = 732443
L = lambda x, db=-20.0: level(x, db)


def out(group, i, x, lufs, note, **kw):
    f = OUT / (f"{group}_{i:02d}.ogg" if i else f"{group}.ogg")
    save(x, f, lufs, note, **kw)
    names.setdefault(group, []).append(f.relative_to(ROOT).as_posix())


voice = lambda a, d, st=-2.0, i=0.05, o=0.4: fade(rec(KARG, a, d, st, af="highpass=f=60"), i, o)
sub = lambda d=1.2: fade(rec(856174, 0.5, d), 0.01, d * 0.7)
boom = lambda st=-2.0: fade(rec(373935, 0.0, 2.2, st), 0.001, 1.3)
stone = lambda a, d=0.5, st=0.0: fade(rec(567701, a, d, st), 0.002, 0.2)

for i, (a, st) in enumerate(((1.2, -1), (4.6, -3))):
    p = [(L(fade(rec(850702, (0.30, 4.30)[i], 0.35, 0), 0.06, 0.1)), 0.0, -8), (L(curve(voice(a, 0.62, st, 0.09, 0.22), [(0, -8), (0.3, 0), (0.6, -4)])), 0.08, 0),
         (L(fade(rec(445981, 0.1, 0.5, st), 0.08, 0.2)), 0.1, -9)]
    out("song_cast", i + 1, room(place(p, 0.75), "pietra", -12), -18, "fiato e voce di gola che si accende, 0,6 s", tail=40)

p = [(L(fade(rec(683179, 0.0, 1.6, -1), 0.004, 0.8)), 0.0, 2), (L(fade(rec(539972, 0.0, 0.76, -2), 0.004, 0.4)), 0.0, 1), (L(fade(rec(563138, 2.0, 1.4, -2), 0.05, 0.9)), 0.05, -3),
     (L(voice(2.0, 1.1, 0)), 0.0, -9), (L(fade(own("third_party/freesound/forge/forge_fire_loop.ogg", 6.0, 1.3), 0.3, 0.8)), 0.5, -12)]
out("song_flame", 0, room(place(p, 1.9), "pietra", -14), -15.5, "vampa: scoppio di fuoco e fiamma che corre", squeeze=True, tail=40)

p = [(L(fade(rec(487513, 0.05, 1.3, 0), 0.006, 0.7)), 0.0, 1), (L(fade(rec(719511, 4.04, 0.95, -5), 0.006, 0.5)), 0.0, -1), (L(voice(3.0, 1.0, 1, 0.01)), 0.0, -3),
     (L(sub(1.1)), 0.02, 2), (L(fade(rec(767407, 2.80, 0.62, -7), 0.03, 0.3)), 0.03, 0), (L(boom(-3)), 0.03, -1)]
out("song_shout", 0, room(place(p, 1.6), "sala", -9), -14.5, "urlo che spinge: uomo, bestia e aria insieme", squeeze=True, tail=36)

p = [(L(fade(rec(222521, 0.6, 1.9, -1), 0.03, 0.7)), 0.0, 1), (L(fade(own("third_party/freesound/tree_fall_timber.ogg", 0.0, 1.2, -3), 0.02, 0.5)), 0.1, -2),
     (L(fade(own("third_party/freesound/debris_wood_10.ogg", 0.0, 0.8, -4), 0.005, 0.4)), 0.25, -3), (L(fade(own("third_party/freesound/debris_wood_14.ogg", 0.0, 0.8, -5), 0.005, 0.4)), 0.7, -5),
     (L(fade(rec(719865, 0.6, 2.0), 0.1, 1.0)), 0.0, 0), (L(voice(6.0, 1.3, -4)), 0.0, -7)]
out("song_roots", 0, room(place(p, 2.1), "bosco", -14), -16, "radici: terra che si spacca, legno che si torce", squeeze=True, tail=40)

p = [(L(stone(t0, 0.45, -4)), t, g) for t0, t, g in ((1.54, 0.0, 0), (4.09, 0.10, -1), (12.37, 0.19, 0), (15.83, 0.30, 1), (10.84, 0.42, 3))]
p += [(L(fade(rec(738784, 8.05, 0.9, -4), 0.05, 0.4)), 0.0, -1), (L(fade(rec(59159, 0.2, 2.4, -5), 0.02, 1.6)), 0.42, -6), (L(sub(0.9)), 0.42, 0), (L(voice(8.0, 1.0, -5)), 0.0, -6)]
out("song_stoneskin", 0, room(place(p, 2.0), "pietra", -12), -16.5, "pelle di pietra: lastre che si chiudono addosso, risonanza bassa", squeeze=True, tail=38, end=0.7)

howl = fade(own("third_party/freesound/wolf/wolf_howl_01.ogg", 0.0, 2.3, 1.5), 0.15, 0.9)
p = [(L(howl), 0.1, 0), (L(fade(rec(852822, 30.0, 2.6, 2), 0.7, 1.2)), 0.0, -8), (L(voice(5.0, 1.5, -1, 0.1, 0.8)), 0.0, -8), (L(fade(rec(767407, 5.0, 0.6, -6), 0.1, 0.3)), 0.0, -7)]
out("song_wolf", 0, room(place(p, 2.5), "sala", -5), -17, "fratello lupo: ululato che arriva dalla nebbia", tail=36)

p = [(L(fade(rec(840628, 0.5, 2.4, 0), 0.002, 1.3)), 0.0, 2), (L(voice(1.0, 0.7, 3, 0.01)), 0.0, -8), (L(sub(1.0)), 0.02, -2)]
out("song_lightning", 0, room(place(p, 2.3), "pietra", -16), -14.5, "fulmine vicino, schianto e coda", squeeze=True, tail=34)

p = [(L(fade(rec(59159, 0.1, 4.2, -4), 0.25, 2.4)), 0.0, 0), (L(fade(rec(616335, 0.1, 4.0, -7), 0.4, 2.2)), 0.35, -3), (L(voice(6.5, 2.6, -3, 0.8, 1.3)), 0.2, -1), (L(voice(10.0, 2.2, 4, 0.9, 1.1)), 0.6, -8),
     (L(fade(rec(852822, 40.0, 3.4, 0), 1.0, 1.5)), 0.0, -9), (L(fade(rec(841053, 0.22, 0.2, -3), 0.001, 0.1)), 0.02, -5), (L(boom(-5)), 1.9, 3)]
out("song_learn", 0, room(place(p, 3.6), "sala", -8), -17, "la pietra che ronza e insegna: ciotole basse, voce, un colpo di tamburo a 1,9 s", tail=36)

p = [(L(fade(rec(331047, 0.0, 0.5, -5), 0.002, 0.35)), 0.0, 0), (L(voice(3.0, 0.4, 0, 0.05, 0.25)), 0.0, -10)]
out("song_ready", 0, room(place(p, 0.55), "pietra", -14), -25, "il galdr è di nuovo pronto: un soffio e una nota", tail=40)

licence(OUT, "tools/audio/build_galdr_sounds.py")
bank(f"{RES}/song_cast.tres", names["song_cast"], 1.05, 1.5)
