"""Suoni delle scritte della storia (StoryStage): poche cose piccole, sotto le parole (2026-12-24).

  braci      uno scoppiettio per parola sui cartelli neri
  scalpello  i colpi veri di una cava, a frasi, mentre si legge una pietra di Ásta (StoryStage.STROKES); uno per lettera per il nome scelto
  lastra     la mano spazza la polvere, la lastra si assesta
  mano       la pietra è finita: l'ultimo colpo, poi il soffio che porta via la polvere
  borchie    un gradino di un'impresa si pianta nella sua scheda: bronzo sordo, argento chiaro (l'oro no)

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_story_sounds.py [chisels|slab|hand|…]
Scrive in assets/third_party/freesound/story e i randomizer in game/ui/saga. Scalpello, lastra e mano da
Freesound, scelti a orecchio dall'utente il 2026-12-25; il resto da suoni già nel progetto, con le misure. CC0.
Note, buio, fiato e borchia d'oro stanno in build_voice_sounds.py, il nome scelto in build_reward_sounds.py.
"""
import sys

import sound_kit
from sound_kit import *

HERE = FS / "story"
HEARTH = "../art/sounds/hearth_fire_v01.ogg"     # il focolare di prima del 2026-12-25
KENNEY = Path.home() / "Downloads/Game Dev/kenney_impact-sounds/Audio"
STONE = "third_party/freesound/"
POPS = (14.465, 21.005, 3.130, 7.230, 16.835, 0.475)     # gli scoppi più netti del fuoco di casa
QUARRY = {0: 2.614, 1: 3.068, 2: 4.47, 3: 5.388, 4: 6.321, 5: 7.693, 12: 14.662}     # colpi dello scalpellino al lavoro (841053)


L = lambda x, db=-20.0: level(x, db)


def uses(source):
    """Segna la sorgente per LICENSE.txt, una volta per suono."""
    if source not in sound_kit._used:
        sound_kit._used.append(source)


def pack(name, st=0.0, af=""):
    """Un suono del pacchetto Kenney (CC0, fuori dal progetto)."""
    uses("«Impact Sounds» di Kenney - https://www.kenney.nl/assets/impact-sounds")
    chain = ["aresample=%d" % SR] + (["asetrate=%d" % round(SR * 2 ** (st / 12)), "aresample=%d" % SR] if st else []) + ([af] if af else [])
    cmd = ["ffmpeg", "-v", "error", "-i", str(KENNEY / (name + ".ogg")), "-af", ",".join(chain), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).copy()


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


def slab():
    drag = fade(rec(743243, 0.02, 0.5, -3, af="highpass=f=70,lowpass=f=3200"), 0.12, 0.25)
    p = [(L(dust(0.0, 0.75, -5)), 0.0, -4), (L(dust(1.05, 0.7, -6)), 0.42, -8), (L(drag), 0.12, 0)]
    save(room(place(p, 1.35, 0.3), "pietra", -14), HERE / "story_slab.ogg", -23.0, "la mano spazza la polvere, la lastra si assesta", tail=40)


def hand():
    breath = fade(rec(717167, 0.05, 1.2, -2, af="highpass=f=300,lowpass=f=4500"), 0.1, 0.6)
    p = [(L(stroke(12, -2, 0.4)), 0.0, 0), (L(breath), 0.34, -8), (L(dust(4.35, 0.6)), 0.5, -12)]
    save(room(place(p, 2.4, 0.5), "pietra", -10), HERE / "story_sign.ogg", -20.0, "la pietra è finita: l'ultimo colpo, poi il soffio sulla polvere", tail=40, end=0.4)


def studs():
    for metal, st, ring, lufs in (("bronze", -5.0, 0.35, -21.0), ("silver", 0.0, 0.5, -20.0)):
        tap = pack("impactPlate_medium_002", st * 0.5 - 2, af="lowpass=f=5200")
        bell = pack("impactMetal_light_001", st - 3, af="highpass=f=500,lowpass=f=7500")
        p = [(L(fade(head(tap, 0.3), 0.0008, 0.18)), 0.0, 0), (L(fade(head(bell, 0.9), 0.0008, ring)), 0.0, -7)]
        save(room(place(p, 1.0, 0.4), "sala", -13), HERE / f"story_stud_{metal}.ogg", lufs, "una borchia piantata nella scheda di un'impresa", tail=34, end=0.3)


if __name__ == "__main__":
    sound_kit._used.clear()
    for build in (chisels, embers, slab, hand, studs):
        if not sys.argv[1:] or build.__name__ in sys.argv[1:]:
            build()
    licence(HERE, "tools/audio/build_story_sounds.py, build_reward_sounds.py e build_voice_sounds.py", "story_chisel, story_slab e story_sign: scelti a orecchio il 2026-12-25; story_name (build_reward_sounds.py) il 2026-12-26.")
