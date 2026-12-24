"""Suoni del progresso e dell'interfaccia: focolare, re caduto, titolo, monete, pagine.
Livello, rune, scoperte, obiettivi e sigilli dal 2026-12-24 stanno in build_feast_sounds.py, ognuno col suo strumento.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_progress_sounds.py
Uscita: assets/third_party/freesound/progress/ e randomizer in game/ui/sounds/.
Tutto in RE, come la musica dei tumuli e del titolo: corno vichingo (704440, RE4), corno di bosco (373269, RE3), voce di gola
e ciotole accordati lì. Più è grande il momento, più è basso e lungo.
"""
from sound_kit import *

OUT = FS / "progress"
RES = "game/ui/sounds"
names: dict[str, list[str]] = {}
L = lambda x, db=-20.0: level(x, db)


def out(group, i, x, lufs, note, **kw):
    f = OUT / (f"{group}_{i:02d}.ogg" if i else f"{group}.ogg")
    kw.setdefault("tail", 40)
    save(x, f, lufs, note, **kw)
    names.setdefault(group, []).append(f.relative_to(ROOT).as_posix())


horn = lambda d, st=0.0, i=0.06, o=0.5, a=0.62: fade(rec(704440, a, d, st, af="lowpass=f=2600"), i, o)          # RE4 a 0, LA3 a -5, RE3 a -12
mellow = lambda d, st=0.0, i=0.08, o=0.6: fade(rec(373269, 0.05, d, st, af="lowpass=f=1800"), i, o)               # RE3 a 0
low = lambda d, st=-3.0, i=0.08, o=0.6: fade(rec(374271, 0.05, d, st, af="lowpass=f=1500"), i, o)                 # tuba: RE3 a -3, LA2 a -8, RE2 a -15
drum = lambda st=-2.0, d=1.6: fade(rec(373935, 0.0, d, st), 0.001, d * 0.6)
skin = lambda st=0.0, d=1.4: fade(rec(345636, 0.0, d, st), 0.001, d * 0.6)                                       # tamburo a cornice
bowl = lambda d=2.0, st=-1.0: fade(rec(616335, 0.0, d, st), 0.004, d * 0.7)                                       # RE3 a -1
glow = lambda d, st=1.07, i=0.3, o=0.8, a=2.0: fade(rec(732443, a, d, st, af="highpass=f=60"), i, o)              # voce di gola, RE2
paper = lambda a, d, st=-1.0: fade(rec(753282, a, d, st), 0.01, 0.1)

coin = lambda s, a, d, st: fade(rec(s, a, d, st, af="lowpass=f=11000"), 0.002, 0.15)
p = [(L(fade(rec(683179, 0.0, 1.6, -3), 0.05, 0.8)), 0.0, 0), (L(fade(rec(563138, 1.0, 2.2, -3), 0.3, 1.2)), 0.05, -3), (L(drum(-4, 1.8)), 0.12, 2), (L(low(2.2, -15, 0.12, 1.0)), 0.12, 1),
     (L(mellow(2.2, 0, 0.15, 1.0)), 0.14, -2), (L(horn(1.9, -5, 0.2, 0.9)), 0.45, -6), (L(fade(own("third_party/freesound/forge/forge_fire_loop.ogg", 9.0, 2.0), 0.6, 1.0)), 0.8, -11)]
out("hearth_raise", 0, room(place(p, 3.3, 1.7), "sala", -12), -17, "il focolare che sale: vampa, tamburo, corno grave", tail=32)
p = [(L(drum(-4, 2.4)), 0.0, 4), (L(skin(-3, 1.6)), 0.0, 1), (L(low(3.4, -15, 0.05, 1.8)), 0.0, 1), (L(low(3.4, -8, 0.08, 1.8)), 0.0, -3), (L(mellow(3.4, 0, 0.1, 1.8)), 0.0, 0),
     (L(drum(-4, 2.0)), 1.25, 1), (L(horn(3.0, -5, 0.15, 1.5)), 1.25, -3), (L(horn(2.6, 0, 0.2, 1.4)), 1.75, -5), (L(glow(3.8, 1.07, 0.5, 2.0)), 0.3, -4),
     (L(drum(-4, 2.6)), 2.6, 5), (L(skin(-3, 1.6)), 2.6, 2), (L(fade(rec(703247, 0.05, 2.0, -3), 0.05, 1.4)), 0.0, -8), (L(bowl(2.6, -1)), 2.6, -6)]
out("king_fallen", 0, room(place(p, 5.2, 2.0), "sala", -8), -16, "un re è caduto: tamburi, corni gravi in quinta, voce di gola; 5 s", tail=36, end=1.4)
p = [(L(fade(rec(852822, 60.0, 5.0, -3), 1.2, 2.2)), 0.0, -6), (L(drum(-5, 2.4)), 0.5, 2), (L(horn(2.6, -12, 0.5, 1.4)), 0.7, 0), (L(horn(2.2, -5, 0.6, 1.2)), 1.3, -7), (L(glow(2.6, 1.07, 0.6, 1.4)), 0.7, -6)]
out("title_open", 0, room(place(p, 4.3, 2.2), "sala", -7), -19, "il titolo appare: vento, un tamburo, un corno da lontano", tail=32)
out("page_turn", 1, place([(L(paper(3.02, 0.55, 0)), 0.0, 0)], 0.6), -25, "pagina di pergamena")
out("page_turn", 2, place([(L(paper(6.63, 0.42, 0)), 0.0, 0)], 0.5), -25, "pagina di pergamena")
for i, (s, a, d, st) in enumerate(((776103, 0.10, 0.45, -3), (161315, 2.34, 0.42, -3), (770106, 9.26, 0.4, -1))):
    out("coin_silver", i + 1, room(place([(L(coin(s, a, d, st)), 0, 0)], 0.5), "pietra", -18), -23, "argento del tumulo che tintinna")
licence(OUT, "tools/audio/build_progress_sounds.py")
for g in ("page_turn", "coin_silver"):
    bank(f"{RES}/{g}.tres", names[g], 1.05, 1.5)
