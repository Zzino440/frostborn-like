"""Voce e corpo del draugr, del draugr di brina e della guardia dei tumuli.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_draugr_sounds.py [solo questi gruppi…]
Uscita: assets/third_party/freesound/draugr/ e randomizer in game/world/enemies/sounds/.
Idea: un cadavere secco. Una gola sola per tutta la famiglia (il rantolo a scatti di 445995 e il canto di gola di 445981,
stesso autore) sotto il respiro raschiato di 189281; ossa che schioccano e tonfi asciutti, niente umido.
Tempi presi dalle clip (tools/godot, misurati il 2026-12-22): pugni all'impatto 0,39 e 1,86 s, colpo d'arma 0,39 s; nella clip
di morte le ginocchia toccano a 0,16 s e il busto a 0,46 s.
Brina = la stessa voce con ghiaccio che scricchiola; guardia = la stessa voce dentro un elmo chiuso (risonanze + ferro).
"""
import sys

from sound_kit import *

OUT = FS / "draugr"
RES = "game/world/enemies/sounds"
ONLY = sys.argv[1:]
RASP = 189281        # respiro roco vicino al microfono
FRY = 445995         # rantolo a scatti
THROAT = 445981      # gola bassa tenuta
GARGLE = 445983      # gorgoglio secco
MOAN = 683281        # lamenti che cambiano
KNUCKLES = 637746    # rametto spezzato: abbassato sembra osso

names: dict[str, list[str]] = {}


def out(group, i, x, lufs, note, **kw):
    f = OUT / f"{group}_{i:02d}.ogg"
    save(x, f, lufs, note, **kw)
    names.setdefault(group, []).append(f.relative_to(ROOT).as_posix())


def rasp(a, d, st=-2.0):
    return fade(rec(RASP, a, d, st, af="highpass=f=120,lowpass=f=7000"), 0.12, 0.25)


def bone(i, st=-9.0):
    a = [(0.25, 0.3), (2.05, 0.4), (4.2, 0.35)][i % 3]
    return fade(rec(KNUCKLES, a[0], a[1], st, af="lowpass=f=5200"), 0.001, 0.1)


def thud(i, st=0.0):
    """Tonfo asciutto di corpo: cuscino pieno colpito."""
    a = (1.74, 3.79, 6.02)[i % 3]
    return fade(rec(482267, a, 0.35, st, af="highpass=f=60,lowpass=f=2600"), 0.002, 0.2)


def whoosh(i, st=-3.0):
    a = (0.27, 1.33, 2.24, 4.5, 5.73)[i % 5]
    return fade(rec(434872, a, 0.42, st), 0.03, 0.12)


def body(i):
    """Caduta del busto: peso vero, senza foglie."""
    return fade([rec(734629, 0.10, 1.1, 1.0), rec(395331, 0.05, 0.7, -2.0), rec(734629, 2.60, 0.9, 1.0)][i % 3], 0.003, 0.3)


def glue(x, wet=-13.0):
    return room(x, "bosco", wet)


# --- voce di base: ogni verso è una funzione, così brina ed elmo la riusano ---------------------------------------------

def idle(i):
    if i == 0:
        p = [(level(rasp(8.40, 1.7), -20), 0.0, 0), (level(fade(rec(FRY, 0.0, 1.3, -4), 0.3, 0.5), -20), 0.35, -7)]
    elif i == 1:
        p = [(level(rasp(25.25, 1.15, -3), -20), 0.0, 0), (level(rasp(26.6, 0.7, -3), -20), 1.25, -3),
             (level(fade(rec(THROAT, 0.0, 1.5, -6), 0.4, 0.7), -20), 0.2, -10)]
    elif i == 2:
        p = [(level(rasp(11.33, 0.85), -20), 0.0, -1), (level(rasp(12.25, 0.9), -20), 0.95, 0),
             (level(fade(rec(GARGLE, 0.05, 0.75, -5), 0.15, 0.4), -20), 0.75, -8)]
    else:
        p = [(level(fade(rec(FRY, 0.0, 1.35, -2), 0.25, 0.5), -20), 0.0, -1), (level(rasp(2.34, 1.0, -3), -20), 0.7, -3)]
    return place(p, 2.3)


def alert(i):
    if i == 0:
        p = [(level(fade(rec(THROAT, 0.0, 1.5, -1), 0.02, 0.5), -20), 0.12, 0), (level(rasp(0.25, 0.95, 0), -20), 0.15, -7), (level(bone(0), -20), 0.0, -4)]
    elif i == 1:
        p = [(level(fade(rec(MOAN, 5.0, 1.9, -3), 0.03, 0.6), -20), 0.1, 0), (level(fade(rec(GARGLE, 0.0, 0.86, -3), 0.05, 0.3), -20), 0.15, -5),
             (level(bone(1), -20), 0.0, -5)]
    else:
        p = [(level(fade(rec(565792, 0.1, 1.9, -2, af="lowpass=f=6000"), 0.03, 0.7), -20), 0.1, -2), (level(fade(rec(FRY, 0.0, 1.4, 1), 0.02, 0.5), -20), 0.1, -2),
             (level(bone(2), -20), 0.0, -5)]
    return place(p, 2.0)


def hurt(i, dry=True):
    v = [lambda: rec(GARGLE, 0.09, 0.5, -1), lambda: rec(754441, 0.12, 0.5, -5), lambda: rec(555426, 0.18, 0.4, -4), lambda: rec(754438, 0.14, 0.55, -6)][i]()
    p = [(level(fade(v, 0.006, 0.2), -20), 0.03, 0), (level(fade(rec(FRY, 0.45, 0.45, 2), 0.02, 0.2), -20), 0.08, -7)]
    if dry:
        p += [(level(thud(i), -20), 0.0, -2), (level(bone(i, -7), -20), 0.01, -5)]
    return place(p, 0.85)


def death(i, dry=True):
    if i == 0:
        v = [(level(fade(rec(671190, 1.60, 1.1, -3), 0.01, 0.45), -20), 0.0, 0), (level(fade(rec(FRY, 0.0, 1.4, -5), 0.2, 0.8), -20), 0.85, -3)]
    elif i == 1:
        v = [(level(fade(rec(516766, 0.0, 1.0, -7), 0.01, 0.4), -20), 0.0, -1), (level(fade(rec(612699, 10.25, 1.5, -3), 0.2, 0.9), -20), 0.75, -4)]
    else:
        v = [(level(fade(rec(559621, 0.03, 0.75, -4), 0.01, 0.35), -20), 0.0, -1), (level(fade(rec(671190, 8.15, 1.5, -5), 0.2, 0.9), -20), 0.65, -3)]
    v = [(curve(place(v, 2.6), [(0, 0), (0.38, 0), (0.5, -9), (0.8, -5), (2.6, -7)]), 0.0, 0)]   # alla caduta il fiato si rompe
    if dry:
        v += [(level(thud(i, -2), -20), 0.155, -1), (level(body(i), -20), 0.45, 4), (level(bone(i, -8), -20), 0.47, -1),
              (level(bone(i + 1, -6), -20), 0.68, -8), (level(bone(i + 2, -10), -20), 1.02, -11)]
    return place(v, 2.6)


def swing(i, at=0.39):
    """Sforzo che sale e fendente nell'aria poco prima dell'impatto."""
    v = [lambda: rec(213509, 3.60, 0.70, -3), lambda: rec(GARGLE, 0.05, 0.7, -2), lambda: rec(MOAN, 11.55, 0.8, -1)][i % 3]()
    if at > 0.6:                                          # carica lunga: prima il respiro che si riempie, poi lo sforzo
        return [(x, t + at - 0.39, g) for x, t, g in swing(i)] + [(level(curve(rasp((30.0, 28.0)[i % 2], at - 0.25, -1), [(0, -10), (at - 0.3, 0)]), -20), 0.0, -8)]
    v = fade(v[:int((at + 0.2) * SR)], 0.06, 0.18)
    v = curve(v, [(0, -9), (at - 0.05, 0), (at + 0.2, -6)])
    return [(level(v, -20), 0.0, 0), (level(whoosh(i), -20), at - 0.17, -1)]


# --- elmo e ghiaccio ----------------------------------------------------------------------------------------------------

def helmet(x):
    """Dentro un elmo chiuso: due risonanze di lamiera, riflessi cortissimi, meno acuti e meno bassi."""
    y = fx(x, "highpass=f=140,lowpass=f=4200,equalizer=f=620:t=q:w=4:g=9,equalizer=f=1450:t=q:w=5:g=7,"
              "aecho=0.9:0.8:4|7.3|11.1:0.55|0.4|0.28")
    return y[:len(x)]


def plate(i, st=-2.0):
    """Lamiera d'elmo e corazza che si muove (registrazione di un elmo vero)."""
    a = (1.38, 4.36, 7.43, 10.41, 13.42, 20.5, 23.83, 28.98)[i % 8]
    return fade(rec(675817, a, 0.75, st), 0.003, 0.3)


def ice(i, st=0.0):
    a = [(0.27, 1.2), (1.62, 1.4), (4.93, 0.7), (9.47, 0.9), (12.77, 0.8), (14.77, 0.45), (19.91, 1.5)][i % 7]
    return fade(rec(785104, a[0], a[1], st, af="highpass=f=500"), 0.005, 0.3)


def main():
    want = lambda g: not ONLY or g in ONLY
    if want("draugr_idle"):
        for i in range(4):
            out("draugr_idle", i + 1, glue(idle(i)), -20, "respiro raschiato su rantolo di gola, a nastro -2/-6 semitoni")
    if want("draugr_alert"):
        for i in range(3):
            out("draugr_alert", i + 1, glue(alert(i)), -17, "schiocco d'osso, poi gola bassa e rantolo: ti ha visto", squeeze=True)
    if want("draugr_hurt"):
        for i in range(4):
            out("draugr_hurt", i + 1, glue(hurt(i)), -17, "tonfo asciutto, osso e verso corto", squeeze=True)
    if want("draugr_death"):
        for i in range(3):
            out("draugr_death", i + 1, glue(death(i)), -18.5, "verso, ginocchia a 0,16 s, busto a 0,46 s, ossa che si posano, rantolo", squeeze=True)
    if want("draugr_windup"):
        for i in range(2):
            out("draugr_windup", i + 1, glue(place(swing(i), 1.0)), -18, "sforzo che sale, fendente all'impatto (0,39 s)", squeeze=True, lead=None)
            out("draugr_windup_slow", i + 1, glue(place(swing(i, 0.76), 1.3)), -18, "come draugr_windup, impatto a 0,76 s (arma pesante)", squeeze=True, lead=None)
        for i in range(2):
            p = swing(i) + [(x, t + 1.47, g) for x, t, g in swing(i + 1)]
            out("draugr_punches", i + 1, glue(place(p, 2.5)), -18, "due pugni: impatti a 0,39 e 1,86 s", squeeze=True, lead=None)
    if want("draugr_step"):
        for i, n in enumerate((2, 5, 8, 12)):
            p = [(level(fade(own(f"third_party/freesound/footstep_rock_{n:02d}.ogg", st=-3), 0.002, 0.15), -20), 0.0, 0),
                 (level(fade(own(f"third_party/freesound/footstep_gravel_{(14, 18, 22, 24)[i]}.ogg", 0.0, 0.35, -4), 0.002, 0.12), -20), 0.01, -6),
                 (level(thud(i, 0), -20), 0.0, -9), (level(bone(i, -5), -20), 0.05, -9)]
            out("draugr_step", i + 1, place(p, 0.42), -26, "passo secco e pesante: suola su pietra abbassata, ghiaia, tonfo e osso")
    if want("draugr_frost"):
        for i in range(3):
            x = place([(level(idle(i), -20), 0.0, 0), (level(ice((2, 3, 5)[i], -3), -20), 0.5, -4)], 2.3)
            out("draugr_frost_idle", i + 1, glue(x), -20, "come draugr_idle, con ghiaccio che scricchiola")
        for i in range(2):
            x = place([(level(alert(i), -20), 0.0, 0), (level(ice((0, 1)[i], -2), -20), 0.05, 0)], 2.0)
            out("draugr_frost_alert", i + 1, glue(x), -17, "come draugr_alert, con brina che si spacca", squeeze=True)
        for i in range(3):
            x = place([(level(hurt(i), -20), 0.0, 0), (level(ice((3, 4, 5)[i], 0), -20), 0.0, 1)], 0.95)
            out("draugr_frost_hurt", i + 1, glue(x), -17, "come draugr_hurt, con scheggia di ghiaccio", squeeze=True)
        for i in range(2):
            x = place([(level(death(i), -20), 0.0, 0), (level(ice(1, -4), -20), 0.44, 2), (level(ice(6, -2), -20), 0.7, -5)], 2.7)
            out("draugr_frost_death", i + 1, glue(x), -18.5, "come draugr_death, il corpo di ghiaccio si spezza a terra", squeeze=True)
    if want("guard"):
        for i in range(3):
            x = place([(helmet(level(idle(i), -20)), 0.0, 0), (level(plate((0, 3, 5)[i]), -20), 0.9, -15)], 2.4)
            out("guard_idle", i + 1, glue(x), -20.5, "respiro del draugr dentro un elmo chiuso, lamiera piano")
        for i in range(2):
            x = place([(helmet(level(alert(i), -20)), 0.05, 0), (level(plate((1, 6)[i]), -20), 0.0, -6)], 2.1)
            out("guard_alert", i + 1, glue(x), -17, "draugr_alert dentro l'elmo, corazza che si muove", squeeze=True)
        for i in range(3):
            x = place([(helmet(level(hurt(i, dry=False), -20)), 0.02, -1), (level(plate((2, 4, 7)[i], 0), -20), 0.0, 1), (level(thud(i, -2), -20), 0.0, -3)], 0.95)
            out("guard_hurt", i + 1, glue(x), -17, "colpo sulla lamiera, verso dentro l'elmo", squeeze=True)
        for i in range(2):
            x = place([(helmet(level(death(i, dry=False), -20)), 0.0, 0), (level(thud(i, -3), -20), 0.155, -4), (level(plate(1, -3), -20), 0.14, -8),
                       (level(body(i), -20), 0.45, 4), (level(plate((4, 6)[i], -4), -20), 0.45, 3), (level(plate(3, -1), -20), 0.95, -12)], 2.8)
            out("guard_death", i + 1, glue(x), -18.5, "verso nell'elmo, corazza a terra a 0,46 s", squeeze=True)
        for i in range(2):
            x = place([(helmet(a), t, g) if k == 0 else (a, t, g) for k, (a, t, g) in enumerate(swing(i, 0.76))] + [(level(plate((0, 5)[i], 1), -20), 0.45, -10)], 1.4)
            out("guard_windup_slow", i + 1, glue(x), -18, "sforzo nell'elmo e ferro, impatto a 0,76 s", squeeze=True, lead=None)
            x = place([(helmet(a), t, g) if k == 0 else (a, t, g) for k, (a, t, g) in enumerate(swing(i, 0.43))] + [(level(plate((2, 4)[i], 1), -20), 0.12, -10)], 1.1)
            out("guard_windup", i + 1, glue(x), -18, "sforzo nell'elmo e ferro, impatto a 0,43 s", squeeze=True, lead=None)
        for i, a in enumerate((1.17, 4.11, 6.96, 10.55)):
            p = [(level(fade(head(rec(770072, a, 0.5, -2), 0.26), 0.003, 0.12), -20), 0.0, 0), (level(thud(i, -3), -20), 0.0, -6), (level(plate(i + 2, -1)[:int(0.35 * SR)], -20), 0.02, -9)]
            out("guard_step", i + 1, curve(place(p, 0.5), [(0, 0), (0.2, 0), (0.36, -16)]), -24, "passo in armatura", end=0.12)
    if not ONLY:
        licence(OUT, "tools/audio/build_draugr_sounds.py")
        for g, files in names.items():
            bank(f"{RES}/{g}.tres", files, 1.06 if "step" not in g else 1.08, 1.5)


main()
