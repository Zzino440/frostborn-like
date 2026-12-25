"""Suoni della Costruzione: ogni pezzo posato suona di quello che è (BuildPieceData.made_of), poi smantellare, potenziare e il muro che
crolla in un assalto (docs/gameplay.md → «Il peso dei pezzi»).

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_building_sounds.py
Uscita: assets/third_party/freesound/building/*.ogg e i randomizer game/ui/sounds/build_*.tres e game/systems/raid/wall_fall.tres
Scelti a orecchio dall'utente il 2026-12-25; la prima variante è quella ascoltata, le altre la stessa un filo più grave o più acuta.
Tempi: il pezzo tocca terra 0,11 s dopo il tocco (PieceFx.FALL), il muro 0,42 s dopo il colpo (RaidWalls): il tonfo sta lì, niente taglio in testa.
"""
from sound_kit import *

OUT = FS / "building"
AT = 0.11
SHIFT = (0.0, -0.8, 0.9)       # semitoni di ogni variante
L = lambda x, db=-20.0: level(x, db)


def one(sid, a, d, st=0.0, lo=45, hi=9000, i=0.002, o=0.15):
    return fade(rec(sid, a, d, st, af=f"highpass=f={lo},lowpass=f={hi}"), i, o)


def after(base, extra, total, end=0.2):
    return place([(base, 0, 0)] + [(L(x), t, g) for x, t, g in extra], total, end)


def wood(s):        # posato di peso, poi due colpi di mazzuolo che lo fissano
    h = hit([(L(one(693582, 0.02, 0.6, s)), 0, 0), (L(one(386228, 0.0, 0.4, s - 3, 80, 6000)), 0.0, -4)], 0.8, AT)
    return room(after(h, [(one(204946, 8.551, 0.26, s - 4, 90, 4500), 0.36, -9), (one(204946, 8.95, 0.28, s - 5, 90, 4500), 0.60, -7)], 0.95), "bosco", -16)


def stone(s):       # masso spinto che va a posto, con un filo di ghiaia
    h = hit([(L(one(513694, 0.09, 0.8, s - 2, 45, 7000)), 0, 0), (L(one(504389, 0.0, 0.4, s - 4, 100, 6000)), 0.004, -7)], 0.95, AT)
    return room(after(h, [(one(558254, 0.0, 0.35, s + 3, 50, 3000, 0.06), 0.0, -8), (one(567249, 1.6, 0.5, s - 1, 300, 6000, 0.08, 0.3), 0.28, -16)], 0.95), "bosco", -15)


def iron(s):        # ghisa che si appoggia
    return room(hit([(L(one(513887, 1.03, 0.9, s - 2, 60, 6500)), 0, 0), (L(one(640204, 0.16, 0.5, s + 4, 45, 3000)), 0.0, -4)], 1.0, AT), "bosco", -15)


def banner(s):      # l'asta piantata, poi la stoffa che si apre
    h = hit([(L(one(503672, 6.32, 0.4, s - 2, 60, 7000)), 0, 0), (L(one(743678, 0.14, 0.34, s - 1, 45, 5000)), 0.0, -3)], 1.2, AT)
    return room(after(h, [(one(637534, 1.24, 0.75, s - 1, 80, 6500, 0.03, 0.4), 0.26, -1)], 1.15), "bosco", -16)


def fur(s):
    return room(hit([(L(one(517723, 0.05, 0.5, s - 1, 60, 6000)), 0, 0), (L(one(428336, 0.1, 0.4, s, 120, 6000)), 0.0, -5)], 0.7, AT), "bosco", -17)


def earth(s):       # vanga e zolle che cadono
    h = hit([(L(one(503672, 4.02, 0.6, s - 2, 60, 6000)), 0, 0), (L(one(319222, 0.27, 0.35, s - 2, 50, 4000)), 0.0, 0)], 1.1, AT)
    return room(after(h, [(one(503672, 7.42, 0.5, s - 3, 150, 6000, 0.02, 0.3), 0.42, -6)], 1.05), "bosco", -17)


def remove(s):      # assi schiodate: chiodo che cede, legno che si stacca
    return room(place([(L(one(731199, 1.86, 0.5, s - 3, 90, 6500)), 0.0, 0), (L(one(731199, 2.66, 0.55, s - 3, 90, 6500)), 0.30, -2),
                       (L(one(386228, 0.0, 0.35, s - 4, 70, 5000)), 0.62, -4)], 1.0, 0.2), "bosco", -16)


def upgrade(s):     # quattro martellate vere, poi il pezzo che si assesta
    nails = [(L(one(204946, a - 0.01, 0.3, s - 2, 90, 7000)), t, g) for a, t, g in ((8.241, 0.0, -3), (8.561, 0.27, -2), (8.96, 0.54, -1), (10.546, 0.83, 0))]
    return room(place(nails + [(L(one(693582, 0.02, 0.5, s)), 0.86, -4)], 1.4, 0.2), "bosco", -16)


def fall(s):        # l'assito cede, e a 0,4 s è a terra
    p = [(L(one(794523, 0.0, 0.5, s - 2, 60, 7000)), 0.0, -5), (L(one(794522, 0.0, 1.5, s - 1, 45, 7000, 0.001, 0.6)), 0.40, 0), (L(one(693582, 0.02, 0.6, s - 3)), 0.41, -3)]
    return room(place(p, 1.9, 0.5), "bosco", -13)


for name, make, count, lufs, note, lead in (
        ("build_place", wood, 3, -20, "legno posato di peso, due colpi di mazzuolo", None),
        ("build_place_stone", stone, 3, -20, "masso spinto a posto, un filo di ghiaia", None),
        ("build_place_iron", iron, 2, -20, "ghisa che si appoggia", None),
        ("build_place_banner", banner, 2, -21, "l'asta piantata, poi la stoffa si apre", None),
        ("build_place_fur", fur, 2, -22, "pelle stesa a terra", None),
        ("build_place_earth", earth, 2, -21, "vanga e zolle che cadono", None),
        ("build_remove", remove, 3, -20, "assi schiodate", 0.0),
        ("build_upgrade", upgrade, 2, -20, "quattro martellate e il pezzo si assesta", 0.0),
        ("wall_fall", fall, 3, -18, "il muro cede e crolla", None)):
    files = [OUT / f"{name}_{i + 1:02d}.ogg" for i in range(count)]
    for f, s in zip(files, SHIFT):
        save(make(s), f, lufs, note, lead=lead, end=0.25, tail=46, passes=3)
    bank(f"{'game/systems/raid' if name == 'wall_fall' else 'game/ui/sounds'}/{name}.tres", [f.relative_to(ROOT).as_posix() for f in files], 1.04, 1.0)
licence(OUT, "tools/audio/build_building_sounds.py", heard=True)
