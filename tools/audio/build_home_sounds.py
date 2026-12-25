"""Gesti quieti e suoni di casa: bere e mangiare, cogliere, fasciarsi, il paiolo, la cote, il fuoco del focolare.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_home_sounds.py [drink|pick|bandage|cauldron|whetstone|hearth]
Uscita: assets/third_party/freesound/home/ (il fuoco in hearth/) e i randomizer accanto a chi li suona.
Scelti a orecchio dall'utente il 2026-12-25; la prima variante è quella ascoltata, le altre la stessa un filo più grave o più acuta.
"""
import sys

from sound_kit import *

OUT = FS / "home"
ONLY = sys.argv[1:]
SHIFT = (0.0, -0.8, 0.9)       # semitoni di ogni variante
L = lambda x, db=-20.0: level(x, db)


def one(sid, a, d, st=0.0, lo=45, hi=9000, i=0.002, o=0.15):
    return fade(rec(sid, a, d, st, af=f"highpass=f={lo},lowpass=f={hi}"), i, o)


def out(name, count, make, lufs, note, res, lands=0.0):
    files = [OUT / f"{name}_{i + 1:02d}.ogg" for i in range(count)]
    for f, s in zip(files, SHIFT):
        save(make(s), f, lufs, note, end=0.25, tail=46, passes=3)
    bank(f"{res}.tres", [f.relative_to(ROOT).as_posix() for f in files], 1.04, 1.0, lands)


def sips(s):        # due sorsi pieni e la deglutita
    return place([(L(one(574077, 0.0, 1.0, s - 2, 60, 6000, 0.005, 0.2)), 0.0, 0), (L(one(531755, 0.10, 0.45, s - 2, 50, 5000, 0.01, 0.2)), 0.85, -2)], 1.45, 0.2)


def meal(s):        # un morso e un sorso, a tavola con gli altri
    bite = own("third_party/freesound/combat/eat_bite.ogg", st=s - 1, af="lowpass=f=7000")
    return place([(L(fade(bite, 0.003, 0.15)), 0.0, 0), (L(one(531755, 0.10, 0.45, s - 2, 50, 5000, 0.01, 0.2)), 0.95, -1)], 1.55, 0.2)


def drink():
    out("drink", 2, sips, -22, "due sorsi pieni", "game/player/drink")
    out("meal", 2, meal, -20, "un morso e un sorso", "game/ui/folk/meal")


def leaves(s):      # cespuglio frugato e strappo leggero
    return place([(L(one(178615, 0.0, 0.7, s, 180, 7500, 0.03, 0.3)), 0.0, -3), (L(one(327894, 0.02, 0.4, s, 120, 8000)), 0.14, 0)], 0.8, 0.2)


def stem(s):        # gambo che esce dalla terra
    return place([(L(one(503672, 8.57, 0.35, s, 90, 5000, 0.03, 0.2)), 0.0, -5), (L(one(327894, 0.02, 0.4, s - 6, 90, 5000)), 0.12, 0)], 0.65, 0.2)


def pick():
    out("pick_leaves", 3, leaves, -22, "cespuglio frugato e strappo leggero", "game/world/pickup/pickup_leaves_sound", 0.22)
    out("pick_mushroom", 3, stem, -23, "gambo che esce dalla terra", "game/world/pickup/pickup_mushroom_sound", 0.22)


def bandage():
    cloth = lambda s: place([(L(one(591195, 0.03, 0.5, s - 3, 100, 7000)), 0.0, -4), (L(one(718668, 0.45, 1.4, s, 90, 6500, 0.04, 0.4)), 0.4, 0)], 1.7, 0.3)
    out("bandage", 2, cloth, -22, "panno strappato e avvolto", "game/player/bandage")


def cauldron():
    """L'acqua che bolle in cerchio finché cuoce, il coperchio quando è pronto."""
    boil = rec(456382, 0.6, 13.6, -3, af="highpass=f=80,lowpass=f=6500")
    save_loop(loop(limit(boil * gain(16.0), 0.5), 3.0), OUT / "cauldron_boil_loop.ogg", -26.0, "acqua che bolle nel paiolo")
    out("cauldron_lid", 2, lambda s: one(389172, 0.50, 0.6, s - 4, 150, 5500), -20, "il coperchio del paiolo", "game/systems/crafting/cauldron_lid")


def whetstone():
    blade = lambda s: place([(L(one(336588, 0.05, 1.3, s - 4, 300, 8000, 0.06, 0.4)), 0.0, 0), (L(one(336589, 0.05, 1.3, s - 4, 300, 8000, 0.06, 0.4)), 1.15, -1)], 2.5, 0.4)
    out("whetstone", 2, blade, -22, "la lama passata sulla cote, due volte", "game/ui/folk/whetstone")


def hearth():
    """Fiamma e scoppiettii, 22 s in cerchio: la registrazione è pianissima con scoppi 45 dB sopra, qui il fondo sale e gli scoppi restano sotto il tetto."""
    fire = rec(508110, 1.0, 26.0, af="highpass=f=130,highpass=f=130,lowpass=f=9500")
    save_loop(loop(limit(fire * gain(33.0), 0.6), 4.0), FS / "hearth/hearth_fire_loop.ogg", -26.5, "fuoco di casa: fiamma e scoppiettii")
    licence(FS / "hearth", "tools/audio/build_home_sounds.py", heard=True)


if not ONLY or "hearth" in ONLY:
    hearth()
for make in (drink, pick, bandage, cauldron, whetstone):
    if not ONLY or make.__name__ in ONLY:
        make()
if ONLY != ["hearth"]:
    licence(OUT, "tools/audio/build_home_sounds.py", heard=True)
