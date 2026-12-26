"""Suoni del progresso e dell'interfaccia: focolare, monete, pagine. Re caduto e titolo stanno in build_voice_sounds.py.
Livello, rune, scoperte, obiettivi e sigilli stanno in build_reward_sounds.py (2026-12-26).

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_progress_sounds.py
Uscita: assets/third_party/freesound/progress/ e randomizer in game/ui/sounds/.
Tutto in RE, come la musica dei tumuli e del titolo: corno vichingo (704440, RE4), corno di bosco (373269, RE3). Più è grande il momento, più è basso e lungo.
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
paper = lambda a, d, st=-1.0: fade(rec(753282, a, d, st), 0.01, 0.1)

coin = lambda s, a, d, st: fade(rec(s, a, d, st, af="lowpass=f=11000"), 0.002, 0.15)
p = [(L(fade(rec(683179, 0.0, 1.6, -3), 0.05, 0.8)), 0.0, 0), (L(fade(rec(563138, 1.0, 2.2, -3), 0.3, 1.2)), 0.05, -3), (L(drum(-4, 1.8)), 0.12, 2), (L(low(2.2, -15, 0.12, 1.0)), 0.12, 1),
     (L(mellow(2.2, 0, 0.15, 1.0)), 0.14, -2), (L(horn(1.9, -5, 0.2, 0.9)), 0.45, -6), (L(fade(own("third_party/freesound/forge/forge_fire_loop.ogg", 9.0, 2.0), 0.6, 1.0)), 0.8, -11)]
out("hearth_raise", 0, room(place(p, 3.3, 1.7), "sala", -12), -17, "il focolare che sale: vampa, tamburo, corno grave", tail=32)
out("page_turn", 1, place([(L(paper(3.02, 0.55, 0)), 0.0, 0)], 0.6), -25, "pagina di pergamena")
out("page_turn", 2, place([(L(paper(6.63, 0.42, 0)), 0.0, 0)], 0.5), -25, "pagina di pergamena")
for i, (s, a, d, st) in enumerate(((776103, 0.10, 0.45, -3), (161315, 2.34, 0.42, -3), (770106, 9.26, 0.4, -1))):
    out("coin_silver", i + 1, room(place([(L(coin(s, a, d, st)), 0, 0)], 0.5), "pietra", -18), -23, "argento del tumulo che tintinna")
licence(OUT, "tools/audio/build_progress_sounds.py, build_reward_sounds.py e build_voice_sounds.py")
for g in ("page_turn", "coin_silver"):
    bank(f"{RES}/{g}.tres", names[g], 1.05, 1.5)
