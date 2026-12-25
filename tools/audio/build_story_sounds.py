"""Suoni delle scritte della storia (StoryStage): poche cose piccole, sotto le parole (2026-12-24).

  note       una nota di lira per cartello, con un tamburo appena: in fila fanno le frasi della musica del titolo
  braci      uno scoppiettio per parola sui cartelli neri
  scalpello  i colpi veri di una cava, a frasi, mentre si legge una pietra di Ásta (StoryStage.STROKES); uno per lettera per il nome scelto
  buio       lo schermo che si copre: la ciotola di bronzo molto grave e un respiro di vento
  lastra     la mano spazza la polvere, la lastra si assesta
  mano       la pietra è finita: l'ultimo colpo, poi il soffio che porta via la polvere
  nome       il nome scelto è inciso: la lira intera, il tamburo, i cristalli
  fiato      un sussurro sta per arrivare
  borchie    un gradino di un'impresa si pianta nella sua scheda: bronzo sordo, argento chiaro, oro coi cristalli

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_story_sounds.py [chisels|slab|hand|…]
Scrive in assets/third_party/freesound/story e i randomizer in game/ui/saga. Lira, ciotola, cristalli e tamburo vengono da
build_feast_sounds.py, scalpello, lastra e mano da Freesound, il resto da suoni già nel progetto. CC0.
Scalpello, lastra e mano scelti a orecchio dall'utente il 2026-12-25; il resto con le misure, ancora da ascoltare.
"""
import sys

import build_feast_sounds as feast
from build_feast_sounds import *

HERE = FS / "story"
F3, G3, F4 = 53, 55, 65
HEARTH = "../art/sounds/hearth_fire_v01.ogg"     # il focolare di prima del 2026-12-25
SNOW = "third_party/freesound/ambience/amb_gust_snow_%02d.ogg"
STONE = "third_party/freesound/"
BLOWS = (0.26, 0.51, 0.805)                    # i tre colpi puliti della registrazione dello scalpello
POPS = (14.465, 21.005, 3.130, 7.230, 16.835, 0.475)     # gli scoppi più netti del fuoco di casa
QUARRY = {0: 2.614, 1: 3.068, 2: 4.47, 3: 5.388, 4: 6.321, 5: 7.693, 12: 14.662}     # colpi dello scalpellino al lavoro (841053)


def hit(i, st):
    """Un colpo di scalpello dentro la pietra: il ferro in alto, un sasso toccato sotto, che non resti solo un tintinnio."""
    uses(CHISEL_FROM)
    iron = own("../art/sounds/chisel_quarry.ogg", BLOWS[i] - 0.006, 0.11, st, af="highpass=f=300,lowpass=f=6000")
    rock = own(STONE + "footstep_rock_%02d.ogg" % (2, 5, 11)[i], 0.0, 0.16, 5 + st, af="highpass=f=180,lowpass=f=3200")
    return place([(L(fade(iron, 0.0005, 0.07)), 0.0, 0), (L(fade(head(rock, 0.12), 0.001, 0.08)), 0.0, -4)], 0.2)


def stroke(i, st=-1.0, d=0.34):
    """Un colpo di scalpello vero, in cava."""
    return fade(rec(841053, QUARRY[i] - 0.006, d, st, af="highpass=f=110,lowpass=f=6500"), 0.001, 0.2)


def dust(a, d, st=-3.0):
    """La mano che spazza la polvere dalla pietra."""
    return fade(rec(464579, a, d, st, af="highpass=f=350,lowpass=f=5200"), 0.05, 0.25)


def chisels():
    for i in range(6):
        save(room(L(stroke(i, -1 + 0.6 * (i % 3 - 1))), "pietra", -14), HERE / f"story_chisel_{i + 1:02d}.ogg", -22.0, "un colpo di scalpello vero, in cava", tail=40)
    bank("game/ui/saga/story_chisel.tres", ["assets/third_party/freesound/story/story_chisel_%02d.ogg" % k for k in range(1, 7)], 1.04, 1.2)


def embers():
    pop = lambda at, st=0.0: L(fade(own(HEARTH, at - 0.004, 0.09, st, af="highpass=f=420"), 0.001, 0.05))
    for k, at in enumerate(POPS, 1):
        other = POPS[(k + 2) % len(POPS)]
        save(room(place([(pop(at), 0.0, 0), (pop(other, 2.0), 0.035 + 0.012 * k, -9)], 0.24), "pietra", -16), HERE / f"story_ember_{k:02d}.ogg", -27.0,
             "uno scoppiettio di brace, per parola", tail=30, end=0.06)
    bank("game/ui/saga/story_ember.tres", ["assets/third_party/freesound/story/story_ember_%02d.ogg" % k for k in range(1, 7)], 1.08, 3.0)


def notes():
    for name, note in (("d3", D3), ("f3", F3), ("g3", G3), ("a3", A3), ("d4", D4), ("f4", F4)):
        p = [(pluck(note, 2.6, 0.1), 0.0, 0), (drum(-3, 1.2), 0.0, -13)] + ([(pluck(note + 12, 1.8, 0.5, 3), 0.03, -15)] if note < D4 else [])
        save(room(place(p, 2.6, 1.0), "sala", -10), HERE / f"story_note_{name}.ogg", -21.0, "una nota di lira per cartello, col tamburo appena sotto", tail=38, end=0.9)


def dark():
    wind = own(SNOW % 1, 0.0, 3.6, -5, af="highpass=f=120,lowpass=f=900")
    bowl = fx(feast._bowl, "asetrate=%d,aresample=%d" % (round(SR * 2 ** (-14 / 12)), SR))
    feast.uses(BOWL_FROM)
    p = [(L(warm(fade(head(bowl, 4.0), 0.25, 2.2), 0.5)), 0.0, -2), (L(fade(wind, 0.9, 1.6)), 0.0, -7)]
    save(room(place(p, 4.0, 1.6), "sala", -10), HERE / "story_dark.ogg", -23.0, "lo schermo si copre: la ciotola di bronzo grave e un respiro di vento", tail=38, end=1.4)


def slab():
    drag = fade(rec(743243, 0.02, 0.5, -3, af="highpass=f=70,lowpass=f=3200"), 0.12, 0.25)
    p = [(L(dust(0.0, 0.75, -5)), 0.0, -4), (L(dust(1.05, 0.7, -6)), 0.42, -8), (L(drag), 0.12, 0)]
    save(room(place(p, 1.35, 0.3), "pietra", -14), HERE / "story_slab.ogg", -23.0, "la mano spazza la polvere, la lastra si assesta", tail=40)


def hand():
    breath = fade(rec(717167, 0.05, 1.2, -2, af="highpass=f=300,lowpass=f=4500"), 0.1, 0.6)
    p = [(L(stroke(12, -2, 0.4)), 0.0, 0), (L(breath), 0.34, -8), (L(dust(4.35, 0.6)), 0.5, -12)]
    save(room(place(p, 2.4, 0.5), "pietra", -10), HERE / "story_sign.ogg", -20.0, "la pietra è finita: l'ultimo colpo, poi il soffio sulla polvere", tail=40, end=0.4)


def name():
    chord = [(pluck(n, 2.8, 0.15, 7), 0.10 + 0.034 * k, g) for k, (n, g) in enumerate(((D3, -5), (A3, -4), (D4, -3), (F4, -8), (A4, -4), (D5, -2)))]
    p = [(drum(-3, 1.6), 0.0, -3), (hit(0, -2.0), 0.0, -6)] + chord + [(crystal(D6, 1.9), 0.42, -11), (crystal(A6, 1.7), 0.62, -14), (crystal(D7, 1.5), 0.86, -18)]
    save(room(place(p, 3.0, 1.2), "sala", -11), HERE / "story_name.ogg", -18.5, "il nome scelto è inciso: la lira intera sul tamburo, poi i cristalli", tail=38, end=1.1)


def breath():
    for k, (i, at, st) in enumerate(((1, 0.6, 3), (2, 0.5, 2), (3, 0.7, 4)), 1):
        air = own(SNOW % i, at, 1.1, st, af="highpass=f=850,lowpass=f=5200")
        air = curve(L(air), [(0.0, -40), (0.16, 0), (0.30, -3), (0.85, -38)])
        save(room(place([(air, 0.0, 0), (crystal(D6, 0.9), 0.12, -22)], 1.0, 0.3), "pietra", -14), HERE / f"story_breath_{k:02d}.ogg", -29.0,
             "un fiato prima del sussurro", tail=34, end=0.2)
    bank("game/ui/saga/story_breath.tres", ["assets/third_party/freesound/story/story_breath_%02d.ogg" % k for k in range(1, 4)], 1.05, 1.5)


def studs():
    for metal, st, ring, lufs in (("bronze", -5.0, 0.35, -21.0), ("silver", 0.0, 0.5, -20.0), ("gold", 3.0, 0.8, -18.5)):
        tap = feast.pack("impactPlate_medium_002", st * 0.5 - 2, af="lowpass=f=5200")
        bell = feast.pack("impactMetal_light_001", st - 3, af="highpass=f=500,lowpass=f=7500")
        p = [(L(fade(head(tap, 0.3), 0.0008, 0.18)), 0.0, 0), (L(fade(head(bell, 0.9), 0.0008, ring)), 0.0, -7)]
        if metal == "gold":
            p += [(crystal(D6, 1.2), 0.07, -10), (crystal(A6, 1.2), 0.16, -12)]
        save(room(place(p, 1.0, 0.4), "sala", -13), HERE / f"story_stud_{metal}.ogg", lufs, "una borchia piantata nella scheda di un'impresa", tail=34, end=0.3)


if __name__ == "__main__":
    sound_kit._used.clear()
    for build in (chisels, embers, notes, dark, slab, hand, name, breath, studs):
        if not sys.argv[1:] or build.__name__ in sys.argv[1:]:
            build()
    licence(HERE, "tools/audio/build_story_sounds.py", "story_chisel, story_slab e story_sign: scelti a orecchio il 2026-12-25.")
