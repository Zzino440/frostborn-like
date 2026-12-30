"""Suoni del tocco nei menu (docs/ui.md → «Il suono del tocco»). Scelta a orecchio dall'utente la D, cuoio (2026-12-30).

Uso: python tools/audio/build_tap_sounds.py                      → la D nel gioco: OGG, randomizer in game/ui/sounds/, LICENSE.txt
     python tools/audio/build_tap_sounds.py prova <cartella>     → <cartella>/{d,e,f}/tap_<cosa>_<n>.ogg, solo da ascoltare
Un gesto vero per suono: preso intero da una registrazione, senza strati, con la sua coda. Più piani del «posare» dello Zaino
(-25…-29): scegliere e spostare devono restare due gesti diversi.
Bocciate dall'utente (2026-12-30, «poco adatte»): A scatoletta di legno, B pedine, C inizio dei suoni dello Zaino, tagliate a un
decimo di secondo e a strati.
"""
import sys
from pathlib import Path

import numpy as np

import sound_kit as k

BELT, BUCKLE, STRAPS = 829198, 734599, 805470              # cinghia di cuoio, fibbia su giacca di pelle, cinghie d'armatura
ARMOUR, REMOVED = 887408, 760848                            # armatura che si muove, armatura che si toglie
SMALL_WOOD, LOGS, AXE = 521469, 734628, 669463              # legnetti, ceppi, ascia maneggiata
RUB_A, RUB_B, RUSTY_A, RUSTY_B, SMALL_METAL = 743265, 743266, 743248, 743247, 743260
DENIM = 778503, 778511, 778513                              # stoffa pesante

LEVEL = {"button": -30.0, "main": -27.5, "material": -30.0, "tool": -30.0, "cloth": -31.0, "metal": -31.0}


def take(sid, at, length, top=9000):
    """Un gesto intero da `at`: via solo il rombo sotto e la punta sopra `top`."""
    return k.rec(sid, max(0.0, at - 0.01), length + 0.04, af=f"highpass=f=90,lowpass=f={top}")


def takes(*many, top=9000):
    return (take(sid, at, length, top) for sid, at, length in many)   # uno alla volta: save() segna in LICENSE.txt le registrazioni di quello


VERSIONS = {
    # Cuoio: la cinghia toccata; le cose, il loro materiale
    "d": lambda: {
        "button": takes((BELT, 1.936, 0.13), (BELT, 16.368, 0.11), (BELT, 18.822, 0.13)),
        "main": takes((BELT, 11.918, 0.16), (BELT, 17.58, 0.15)),
        "material": takes((SMALL_WOOD, 3.727, 0.12), (SMALL_WOOD, 3.253, 0.12), (SMALL_WOOD, 0.843, 0.1)),
        "tool": takes((AXE, 5.438, 0.14), (LOGS, 5.567, 0.15), (LOGS, 0.414, 0.1)),
        "cloth": takes((DENIM[0], 0.09, 0.22), (DENIM[1], 0.05, 0.14), (DENIM[2], 0.28, 0.14)),
        "metal": takes((ARMOUR, 0.21, 0.24), (ARMOUR, 2.49, 0.26), (ARMOUR, 6.34, 0.24), top=7000),
    },
    # Cinghie e fibbie: più ferro, più equipaggiamento
    "e": lambda: {
        "button": takes((BUCKLE, 0.274, 0.13), (STRAPS, 8.271, 0.16), (BUCKLE, 1.23, 0.1), top=4500),
        "main": takes((BUCKLE, 11.74, 0.17), (BUCKLE, 4.61, 0.14), top=5000),
        "material": takes((LOGS, 0.414, 0.1), (LOGS, 10.3, 0.15), (LOGS, 5.567, 0.15)),
        "tool": takes((SMALL_METAL, 0.0, 0.1), (RUSTY_A, 0.165, 0.12), (RUSTY_B, 0.165, 0.12), top=7000),
        "cloth": takes((RUB_A, 0.04, 0.2), (RUB_B, 0.045, 0.2), top=7000),
        "metal": takes((STRAPS, 3.72, 0.2), (STRAPS, 0.469, 0.17), (REMOVED, 7.99, 0.22), top=4500),
    },
    # Cuoio morbido: sfregato invece che toccato, il più quieto
    "f": lambda: {
        "button": takes((BELT, 4.051, 0.14), (BELT, 21.366, 0.15), (BELT, 0.5, 0.14), top=6000),
        "main": takes((BELT, 5.59, 0.19), (BELT, 10.06, 0.17), top=7000),
        "material": takes((RUB_A, 0.04, 0.2), (RUB_B, 0.045, 0.2), top=5000),
        "tool": takes((LOGS, 3.21, 0.18), (LOGS, 14.946, 0.16), (LOGS, 10.027, 0.17), top=6000),
        "cloth": takes((DENIM[1], 0.05, 0.14), (DENIM[2], 0.28, 0.14), (DENIM[0], 0.09, 0.22), top=5000),
        "metal": takes((REMOVED, 8.63, 0.22), (ARMOUR, 1.73, 0.26), (ARMOUR, 9.42, 0.26), top=5000),
    },
}

NOTES = {"button": "pulsanti e linguette, cinghia di cuoio toccata", "main": "pulsante principale, cinghia più piena",
         "material": "risorse e cibo, legnetti", "tool": "attrezzi e armi, ascia e ceppi", "cloth": "vestiti, stoffa pesante",
         "metal": "armature di metallo che si muovono"}


def build(version, out):
    """Tutti i suoni di una versione in `out`: {cosa: [file]}."""
    files = {}
    for what, sounds in VERSIONS[version]().items():
        for i, x in enumerate(sounds, 1):
            path = out / f"tap_{what}_{i:02d}.ogg"
            k.save(x, path, LEVEL[what], NOTES[what], quiet=k.SHARP, tail=40.0, end=0.06, passes=3)
            files.setdefault(what, []).append(path)
    return files


if __name__ == "__main__":
    if sys.argv[1:2] == ["prova"]:
        for name in VERSIONS:
            build(name, Path(sys.argv[2]) / name)
    else:
        for what, files in build("d", k.FS / "taps").items():
            k.bank(f"game/ui/sounds/tap_{what}.tres", [f.relative_to(k.ROOT).as_posix() for f in files], pitch=1.04, volume=1.0)
        k.licence(k.FS / "taps", "tools/audio/build_tap_sounds.py", heard=True, when="2026-12-30")
