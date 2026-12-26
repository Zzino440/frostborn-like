"""Suoni dei galdr (docs/progression.md → «Galdr»): il suono della cosa chiamata.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_galdr_sounds.py
Uscita: assets/third_party/freesound/galdr/.
Il grido che li lancia (`song_cast`), `song_shout` e `song_learn` stanno in build_voice_sounds.py. Fino al 2026-12-26 sotto ognuno c'era
un canto di gola (732443): all'utente sembrava un verso strano. `song_<nome>` parte quando l'effetto scatta.
"""
from sound_kit import *

OUT = FS / "galdr"
L = lambda x, db=-20.0: level(x, db)


def out(group, i, x, lufs, note, **kw):
    f = OUT / (f"{group}_{i:02d}.ogg" if i else f"{group}.ogg")
    save(x, f, lufs, note, **kw)


sub = lambda d=1.2: fade(rec(856174, 0.5, d), 0.01, d * 0.7)
stone = lambda a, d=0.5, st=0.0: fade(rec(567701, a, d, st), 0.002, 0.2)

p = [(L(fade(rec(683179, 0.0, 1.6, -1), 0.004, 0.8)), 0.0, 2), (L(fade(rec(539972, 0.0, 0.76, -2), 0.004, 0.4)), 0.0, 1), (L(fade(rec(563138, 2.0, 1.4, -2), 0.05, 0.9)), 0.05, -3),
     (L(fade(own("third_party/freesound/forge/forge_fire_loop.ogg", 6.0, 1.3), 0.3, 0.8)), 0.5, -12)]
out("song_flame", 0, room(place(p, 1.9), "pietra", -14), -15.5, "vampa: scoppio di fuoco e fiamma che corre", squeeze=True, tail=40)

p = [(L(fade(rec(222521, 0.6, 1.9, -1), 0.03, 0.7)), 0.0, 1), (L(fade(own("third_party/freesound/tree_fall_timber.ogg", 0.0, 1.2, -3), 0.02, 0.5)), 0.1, -2),
     (L(fade(own("third_party/freesound/debris_wood_10.ogg", 0.0, 0.8, -4), 0.005, 0.4)), 0.25, -3), (L(fade(own("third_party/freesound/debris_wood_14.ogg", 0.0, 0.8, -5), 0.005, 0.4)), 0.7, -5),
     (L(fade(rec(719865, 0.6, 2.0), 0.1, 1.0)), 0.0, 0)]
out("song_roots", 0, room(place(p, 2.1), "bosco", -14), -16, "radici: terra che si spacca, legno che si torce", squeeze=True, tail=40)

p = [(L(stone(t0, 0.45, -4)), t, g) for t0, t, g in ((1.54, 0.0, 0), (4.09, 0.10, -1), (12.37, 0.19, 0), (15.83, 0.30, 1), (10.84, 0.42, 3))]
p += [(L(fade(rec(738784, 8.05, 0.9, -4), 0.05, 0.4)), 0.0, -1), (L(fade(rec(59159, 0.2, 2.4, -5), 0.02, 1.6)), 0.42, -6), (L(sub(0.9)), 0.42, 0)]
out("song_stoneskin", 0, room(place(p, 2.0), "pietra", -12), -16.5, "pelle di pietra: lastre che si chiudono addosso, risonanza bassa", squeeze=True, tail=38, end=0.7)

howl = fade(own("third_party/freesound/wolf/wolf_howl_01.ogg", 0.0, 2.3, 1.5), 0.15, 0.9)
p = [(L(howl), 0.1, 0), (L(fade(rec(852822, 30.0, 2.6, 2), 0.7, 1.2)), 0.0, -8), (L(fade(rec(767407, 5.0, 0.6, -6), 0.1, 0.3)), 0.0, -7)]
out("song_wolf", 0, room(place(p, 2.5), "sala", -5), -17, "fratello lupo: ululato che arriva dalla nebbia", tail=36)

# scelti a orecchio dall'utente il 2026-12-25: il fulmine vero da solo (la voce sotto lo copriva), il pronto come un respiro
out("song_lightning", 0, fade(rec(840628, 0.62, 3.2, 0, af="highpass=f=35,lowpass=f=11000"), 0.001, 1.6), -15.5, "fulmine vicino, schianto e coda", passes=3, end=0.25)

out("song_ready", 0, fade(rec(717167, 0.05, 1.1, -4, af="highpass=f=150,lowpass=f=5000"), 0.15, 0.3), -24, "il galdr è di nuovo pronto: un respiro", passes=3, end=0.25)

licence(OUT, "tools/audio/build_galdr_sounds.py e build_voice_sounds.py")
