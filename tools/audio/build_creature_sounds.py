"""Orso, predoni e re dei tumuli.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_creature_sounds.py [bear|raider|king]
Uscita: assets/third_party/freesound/{bear,raider,king}/ e randomizer in game/world/enemies/sounds/.
Orso: una voce sola (479380, bestia grossa registrata lunga) più respiro e ringhio veri; tutto pesante e senza fretta.
Predoni: grida e sforzi di uomo senza parole, una voce per gli attacchi (719511) e una per il dolore (643670), -2 semitoni.
Re: canto di gola (732443) e grugniti di uomo grosso (770124) abbassati, ferro, pietra; stanza di cripta già dentro.
Impatti: LANDS qui sotto; caduta degli umani 0,16 e 0,46 s.
I lamenti sono solo voce, 0,05 s dopo il colpo: arma, carne e ferro li suona chi colpisce (build_blow_sounds.py, dal 2026-12-25).
"""
import sys

from sound_kit import *

RES = "game/world/enemies/sounds"
ONLY = sys.argv[1:]
BEAST = 479380
LANDS = {"bear_attack": 0.50, "bear_attack_slow": 0.98, "raider_effort": 0.43, "raider_effort_slow": 0.76, "king_windup": 0.85, "king_windup_slow": 1.35}   # secondi all'impatto
names: dict[str, list[str]] = {}


def out(who, group, i, x, lufs, note, **kw):
    f = FS / who / (f"{group}_{i:02d}.ogg" if i else f"{group}.ogg")
    save(x, f, lufs, note, squeeze=kw.pop("squeeze", True), **kw)
    names.setdefault(group, []).append(f.relative_to(ROOT).as_posix())


def thud(i, st=0.0):
    return fade(rec(482267, (1.74, 3.79, 6.02)[i % 3], 0.35, st, af="highpass=f=60,lowpass=f=2600"), 0.002, 0.2)


def whoosh(i, st=-3.0):
    return fade(rec(434872, (0.27, 1.33, 2.24, 4.5, 5.73)[i % 5], 0.42, st), 0.03, 0.12)


def body(i, st=0.0):
    return fade([rec(734629, 0.10, 1.1, 1 + st), rec(395331, 0.05, 0.7, -2 + st), rec(734629, 2.60, 0.9, 1 + st)][i % 3], 0.003, 0.3)


def plate(i, st=-2.0):
    a = (1.38, 4.36, 7.43, 10.41, 13.42, 20.5, 23.83, 28.98)[i % 8]
    return fade(rec(675817, a, 0.75, st), 0.003, 0.3)


def beast(a, d, st=0.0, fin=0.03, fout=0.4):
    return fade(rec(BEAST, a, d, st, af="highpass=f=55"), fin, fout)


def bear():
    snort = lambda a, d, st=5.0: fade(warm(rec(744788, a, d, st, af="highpass=f=90"), 1.6, 260, 3000), 0.15, 0.4)
    for i in range(3):
        p = [[(level(snort(12.85, 2.2), -20), 0, 0), (level(beast(17.5, 1.7, -2, 0.3, 0.8), -20), 0.5, -7)],
             [(level(snort(26.0, 2.4), -20), 0, 0), (level(beast(23.6, 1.6, -1, 0.4, 0.8), -20), 0.9, -8)],
             [(level(beast(42.5, 2.0, -2, 0.35, 0.9), -20), 0, -2), (level(snort(17.95, 1.2), -20), 0.9, -2)]][i]
        p.append((level(fade(rec(850702, (1.30, 5.30, 9.20)[i], 1.3, -6), 0.3, 0.7), -20), 0.6, -7))
        out("bear", "bear_idle", i + 1, room(place(p, 2.6)), -21, "respiro grosso e brontolio, verso di chi non ti ha visto", squeeze=False)
    for i in range(3):
        p = [[(level(beast(8.2, 2.0, -1), -20), 0, 0), (level(fade(rec(763026, 2.75, 1.5, -2), 0.05, 0.5), -20), 0.15, -4)],
             [(level(beast(34.2, 2.0, -2), -20), 0, 0), (level(fade(rec(771873, 0.0, 1.2, -1), 0.01, 0.5), -20), 0.0, -6)],
             [(level(fade(rec(763026, 2.25, 2.2, -1), 0.04, 0.6), -20), 0, 0), (level(beast(56.4, 1.8, -2), -20), 0.3, -4)]][i]
        out("bear", "bear_alert", i + 1, room(place(p, 2.4)), -16.5, "ruggito che si apre: ti ha visto")
    for i in range(3):
        v = [beast(9.3, 0.8, 1, 0.01, 0.35), fade(rec(771873, 0.0, 0.75, 1), 0.005, 0.35), beast(35.2, 0.85, 2, 0.01, 0.35)][i]
        out("bear", "bear_hurt", i + 1, room(place([(level(v, -20), 0.05, 0)], 1.0)), -20, "ringhio corto, solo voce", lead=None)
    for i in range(2):
        v = [beast(27.4, 3.2, -1, 0.02, 1.8), beast(36.8, 2.9, -3, 0.02, 1.6)][i]
        v = curve(v, [(0, 0), (0.55, 0), (0.75, -7), (2.9, -14)])
        p = [(level(v, -20), 0, 0), (level(body(0, -4), -20), 0.62, 4), (level(body(2, -5), -20), 0.86, -2), (level(snort(26.2, 1.8, 3), -20), 1.3, -8)]
        out("bear", "bear_death", i + 1, room(place(p, 3.3)), -18, "ruggito che si spezza, peso che cade a 0,62 s, ultimo soffio")
    for name, at in (("bear_attack", 0.50), ("bear_attack_slow", 0.98)):
        for i in range(2):
            d = at + 0.42
            v = [beast(8.2, d, 0, 0.05, 0.3), beast(56.6, d, -1, 0.05, 0.3)][i]
            p = [(level(curve(v, [(0, -9), (at - 0.08, 0), (d, -8)]), -20), 0, 0), (level(whoosh(i, -6), -20), at - 0.23, -3)]
            out("bear", name, i + 1, room(place(p, at + 0.6)), -17.5, f"ringhio che sale e zampata nell'aria, impatto a {at:.2f} s".replace(".", ","), lead=None)
    p = [(level(fade(rec(734629, 0.1, 1.2, -3), 0.002, 0.5), -20), 0, 0), (level(fade(rec(703247, 0.05, 1.6, -2), 0.002, 0.9), -20), 0.01, -6),
         (level(fade(rec(856174, 0.6, 1.2, 0), 0.01, 0.8), -20), 0, -8), (level(beast(9.0, 0.7, -2, 0.02, 0.4), -20), 0.02, -6)]
    out("bear", "bear_slam", 0, room(place(p, 1.9), "pietra", -14), -14.5, "zampe a terra con tutto il peso, terriccio che ricade")
    for i, k in enumerate((0, 1, 2, 0)):
        p = [(level(fade(rec(734629, (5.63, 6.28, 1.53, 5.63)[i], 0.3, (4, 2, 3, 2)[i], af="lowpass=f=2600"), 0.002, 0.15), -20), 0, 0),
             (level(fade(own(f"third_party/freesound/footstep_grass_{(8, 27, 31, 33)[i]:02d}.ogg", 0.0, 0.35, -3), 0.002, 0.15), -20), 0.0, 0)]
        out("bear", "bear_step", i + 1, place(p, 0.36), -25, "zampa pesante su terra", squeeze=False)


def raider():
    YELL = 719511
    voice = lambda a, d, st=-2.0, fin=0.01, fout=0.15: fade(rec(YELL, a, d, st, af="lowpass=f=8500"), fin, fout)
    for i, (a, d) in enumerate(((4.00, 1.0), (16.50, 0.9), (20.74, 0.92))):
        out("raider", "raider_alert", i + 1, room(place([(level(voice(a, d, (-2, -3, -2)[i]), -20), 0.02, 0), (level(plate((3, 5, 1)[i], 1), -20), 0.0, -14)], 1.25)), -17,
            "grido d'allarme senza parole")
    for i, (a, d, t) in enumerate(((10.58, 0.55, 0.36), (2.24, 0.62, 0.41), (18.24, 0.40, 0.25))):
        # t = dove sta il massimo della voce nel pezzo: cade sull'impatto a 0,43 s
        p = [(level(voice(a, d), -20), max(0.0, 0.41 - t * 1.12), 0), (level(whoosh(i, -1), -20), 0.24, -4)]
        out("raider", "raider_effort", i + 1, room(place(p, 0.95)), -18, "sforzo e lama nell'aria, impatto a 0,43 s", lead=None)
        p = [(x, at + 0.33, g) for x, at, g in p] + [(level(fade(rec(850702, (0.30, 4.30, 8.20)[i], 0.55, -2), 0.1, 0.1), -20), 0.05, -9)]
        out("raider", "raider_effort_slow", i + 1, room(place(p, 1.3)), -18, "fiato preso, sforzo e arma pesante nell'aria, impatto a 0,76 s", lead=None)
    for i, (a, d) in enumerate(((10.45, 0.44), (12.94, 0.36), (15.24, 0.42))):
        v = fade(rec(643670, a, d, -2), 0.005, 0.12)
        out("raider", "raider_hurt", i + 1, room(place([(level(v, -20), 0.05, 0)], 0.75)), -20, "gemito corto, solo voce", lead=None)
    for i, (a, d) in enumerate(((9.10, 0.62), (3.15, 0.62), (0.08, 0.56))):
        v = fade(rec(643670, a, d, -4), 0.005, 0.25)
        breath = fade(rec(850702, (1.35, 5.35, 9.25)[i], 1.1, -2), 0.15, 0.7)
        p = [(level(v, -20), 0.0, 0), (level(thud(i, -1), -20), 0.155, -3), (level(body(i), -20), 0.45, 2), (level(plate((6, 1, 4)[i], -1), -20), 0.46, -5), (level(breath, -20), 0.75, -9)]
        out("raider", "raider_death", i + 1, room(place(p, 2.2)), -18, "gemito, ginocchia a 0,16 s, corpo e ferro a terra a 0,46 s, ultimo fiato")
    for i, n in enumerate((6, 27, 31, 51)):
        p = [(level(fade(own(f"third_party/freesound/footstep_grass_{n:02d}.ogg", st=-1), 0.002, 0.12), -20), 0, 0), (level(plate(i * 2, 2)[:int(0.3 * SR)], -20), 0.0, -13)]
        out("raider", "raider_step", i + 1, fade(place(p, 0.42), 0.002, 0.1), -25, "stivale e cinghie", squeeze=False)


def king():
    KARG = 732443
    chant = lambda a, d, st=-3.0, fin=0.2, fout=0.6: fade(rec(KARG, a, d, st, af="highpass=f=50"), fin, fout)
    sub = lambda d=1.2: fade(rec(856174, 0.5, d), 0.01, d * 0.7)
    stone = lambda a, d, st=-3.0: fade(rec(738784, a, d, st), 0.15, 0.35)
    drum = lambda st=-2.0: fade(rec(373935, 0.0, 3.0, st), 0.001, 1.8)      # timpano d'orchestra
    # si alza dalla tomba: la lastra gratta, la gola si accende, ferro, un colpo di tamburo quando è in piedi (2,45 s)
    rise = [(level(stone(3.45, 1.5), -20), 0.0, 0), (level(stone(11.0, 1.4, -5), -20), 1.0, -3),
            (level(curve(chant(0.75, 3.0), [(0, -16), (1.6, -3), (2.35, 0), (2.55, -8), (3.4, -13)]), -20), 0.35, 1),
            (level(fade(rec(445981, 0.0, 1.5, -5), 0.3, 0.6), -20), 1.5, -2), (level(plate(1, -4), -20), 1.35, -6), (level(plate(6, -5), -20), 2.15, -4),
            (level(drum(-4), -20), 2.45, 9), (level(sub(1.0), -20), 2.45, 3)]
    out("king", "king_rise", 0, room(place(rise, 4.0), "cripta", -11), -15.5, "lastra che gratta, canto di gola che si accende, ferro, tamburo a 2,45 s", tail=30)
    for i in range(2):
        roar = [rec(487513, 0.05, 2.1, -3), rec(489901, 0.35, 2.0, -3)][i]
        p = [(level(fade(roar, 0.04, 0.8), -20), 0.0, 0), (level(chant((2.0, 5.5)[i], 1.6, -2, 0.05, 0.7), -20), 0.0, -4),
             (level(fade(rec(445981, 0.0, 1.5, -3), 0.03, 0.6), -20), 0.05, -5), (level(sub(1.2), -20), 0.05, -6)]
        out("king", "king_shout", i + 1, room(place(p, 2.5), "cripta", -12), -14.5, "urlo del re: ruggito e canto di gola insieme", tail=36)
    for i, (a, d) in enumerate(((2.02, 0.36), (3.04, 0.42), (5.99, 0.42))):
        v = fade(rec(770124, a, d, -4), 0.004, 0.15)
        p = [(level(v, -20), 0.05, 0), (level(fade(rec(445995, 0.4, 0.5, -3), 0.02, 0.25), -20), 0.07, -6)]
        out("king", "king_hurt", i + 1, room(place(p, 1.0), "pietra", -14), -20, "grugnito di uomo enorme, solo voce", lead=None)
    v = curve(fade(rec(487513, 0.05, 2.3, -7), 0.02, 1.2), [(0, 0), (1.0, 0), (1.25, -10), (3.2, -16)])
    p = [(level(v, -20), 0.0, 0), (level(curve(chant(7.0, 4.0, -5, 0.05, 2.4), [(0, -4), (1.05, 0), (1.25, -10), (4.5, -18)]), -20), 0.05, -2),
         (level(thud(0, -5), -20), 0.62, 0), (level(plate(4, -5), -20), 0.62, -4), (level(body(0, -4), -20), 1.25, 9), (level(plate(6, -5), -20), 1.27, 6),
         (level(fade(rec(703247, 0.02, 3.2, -4), 0.005, 1.8), -20), 1.27, 1), (level(drum(-5), -20), 1.25, 6), (level(sub(1.4), -20), 1.25, 2),
         (level(fade(rec(445995, 0.0, 1.4, -8), 0.3, 1.0), -20), 2.1, -7)]
    out("king", "king_death", 0, room(place(p, 4.6), "cripta", -11), -15.5, "urlo che cede, ginocchio a 0,62 s, crollo di ferro e pietre a 1,25 s, rantolo", tail=32)
    for name, at in (("king_windup", 0.85), ("king_windup_slow", 1.35)):
        for i in range(2):
            v = [rec(770124, 3.96, 0.42, -4), rec(445983, 0.05, 0.75, -5)][i]
            p = [(level(curve(fade(v, 0.05, 0.2), [(0, -6), (0.3, 0), (0.7, -6)]), -20), at - 0.34, 0), (level(whoosh(i + 2, -7), -20), at - 0.22, 0),
                 (level(plate((0, 5)[i], -4), -20), 0.05, -9)]
            p.append((level(curve(chant((3.0, 8.0)[i], at - 0.15, -3, 0.3, 0.3), [(0, -14), (at - 0.15, 0)]), -20), 0.0, -4))
            out("king", name, i + 1, room(place(p, at + 0.8), "pietra", -14), -16.5, f"carica del colpo del re, impatto a {at:.2f} s".replace(".", ","), lead=None)


for who, make in (("bear", bear), ("raider", raider), ("king", king)):
    if ONLY and who not in ONLY:
        continue
    names.clear()
    make()
    licence(FS / who, "tools/audio/build_creature_sounds.py")
    for g, files in names.items():
        if len(files) > 1:
            bank(f"{RES}/{g}.tres", files, 1.08 if "step" in g else 1.05, 1.5, LANDS.get(g, 0.0))
