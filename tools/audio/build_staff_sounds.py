"""I suoni del bastone del mago (docs/combat.md → «Il Veggente»): il lancio, il dardo che scoppia, lo scoppio del terzo colpo, le due mosse.

Uso: python tools/audio/build_staff_sounds.py       (le sorgenti sono suoni già nel progetto, tutti CC0: niente da scaricare)
Uscita: assets/third_party/freesound/staff/ e randomizer in game/systems/combat/sounds/.
Tempi: il lancio ha il massimo a CAST (CAST_STRONG quello forte), e il gesto lo fa partire perché cada 0,04 s prima che il fuoco parta
(ActionData.swing_at, controllo in tools/audio/check_sync.py); scoppi e mosse partono all'istante.
"""
from sound_kit import *

OUT = FS / "staff"
RES = "game/systems/combat/sounds"
CAST, CAST_STRONG = 0.26, 0.44
F = "third_party/freesound/"


def layer(path, st=0.0, af="", db=-20.0, length=None, start=0.0, i=0.002, o=0.12):
    return level(fade(own(F + path, start, length, st, af=af), i, o), db)


def out(name, takes, lufs, note, **kw):
    made = []
    for i, x in enumerate(takes, 1):
        f = OUT / f"{name}_{i:02d}.ogg"
        save(x, f, lufs, note, passes=3, **kw)
        made.append(f.relative_to(ROOT).as_posix())
    bank(f"{RES}/{name}.tres", made, 1.06, 1.5)


def cast(i):
    """L'asta nell'aria e la fiamma che si stacca dalla brace."""
    n = i % 3 + 1
    return room(hit([
        (layer(f"blows/swing_heavy_{n:02d}.ogg", 3, "highpass=f=160"), 0.0, -3),
        (layer(f"blows/fire_burst_{n:02d}.ogg", 5 + i, "highpass=f=220,lowpass=f=9000", length=0.6, i=0.03, o=0.3), 0.03, 0),
    ], 0.95, at=CAST, end=0.35), "bosco", -16)


def cast_strong():
    """Il fuoco che si raccoglie (un mantice) e poi si stacca in una volta."""
    return room(hit([
        (layer("forge/forge_bellows_02.ogg", 2, "highpass=f=140", length=0.8, i=0.12, o=0.25), -0.10, -5),
        (layer("blows/swing_heavy_02.ogg", 0, "highpass=f=90"), 0.0, -1),
        (layer("blows/fire_burst_02.ogg", 1, "highpass=f=110,lowpass=f=9000", i=0.03, o=0.4), 0.03, 1),
    ], 1.3, at=CAST_STRONG, end=0.45), "bosco", -15)


def bolt(i):
    """Il dardo addosso: una fiammata corta con un colpo sotto."""
    n = i % 3 + 1
    x = hit([
        (layer(f"blows/fire_burst_{n:02d}.ogg", 3 - i, "highpass=f=90,lowpass=f=10000", length=0.55, o=0.35), 0.0, 0),
        (layer(f"crypts/swathed_burn_{i % 2 + 1:02d}.ogg", 1, "highpass=f=180", o=0.25), 0.0, -4),
        (layer(f"blows/body_flesh_{n:02d}.ogg", -4, "lowpass=f=900"), 0.0, -3),
    ], 0.75, at=0.012, end=0.3)
    return room(warm(x, 0.25), "bosco", -16)


def blast(i):
    """Lo scoppio del terzo colpo: grave, con le faville che ricadono."""
    x = hit([
        (layer(f"barrow/trap_fire_{i + 1:02d}.ogg", -3, "highpass=f=55,lowpass=f=9000", o=0.6), 0.0, 0),
        (layer(f"blows/fire_burst_{i + 1:02d}.ogg", -6, "highpass=f=45,lowpass=f=6000", o=0.5), 0.0, 1),
        (layer(f"blows/hit_hammer_{i + 1:02d}.ogg", -7, "lowpass=f=420", o=0.2), 0.0, 1),
    ], 1.8, at=0.012, end=0.7)
    return room(warm(x, 0.35), "bosco", -14)


def ash():
    """Sparisce: il fuoco risucchiato (una fiammata al contrario) e lo spostamento d'aria."""
    back = layer("blows/fire_burst_01.ogg", 4, "highpass=f=200", length=0.7, o=0.3)[::-1].copy()
    return room(place([(fade(back[-int(0.22 * SR):], 0.05, 0.03), 0.0, -2), (layer("fight/dodge_02.ogg", -2, "highpass=f=120"), 0.13, 0),
                       (layer("crypts/swathed_burn_02.ogg", 5, "highpass=f=500", o=0.3), 0.2, -6)], 0.9, 0.3), "bosco", -13)


def ring():
    """Il cerchio: prende, corre attorno e poi crepita finché resta acceso (4,5 s, EmberRing)."""
    fire = level(fade(own(F + "hearth/hearth_fire_loop.ogg", 1.0, 4.9, 0, af="highpass=f=120"), 0.5, 0.9), -24)
    return place([(layer("barrow/trap_fire_02.ogg", -2, "highpass=f=60", o=0.7), 0.0, 1), (layer("barrow/brazier_light_01.ogg", -1, "highpass=f=80", o=0.9), 0.05, -1),
                  (layer("blows/fire_burst_03.ogg", -3, "highpass=f=60", o=0.4), 0.16, -2), (fire, 0.2, 1)], 5.1, 0.9)


out("staff_cast", (cast(i) for i in range(3)), -18, "asta nell'aria e fiamma che si stacca", lead=None)
out("staff_cast_strong", (f() for f in [cast_strong]), -16.5, "il fuoco si raccoglie e parte in una volta", lead=None)
out("hit_staff", (bolt(i) for i in range(3)), -15, "il dardo scoppia addosso", quiet=SHARP)
out("staff_blast", (blast(i) for i in range(2)), -13.5, "lo scoppio del terzo colpo", quiet=SHARP, end=0.2)
out("staff_ash", (f() for f in [ash]), -17, "Passo di cenere", end=0.1)
out("staff_ring", (f() for f in [ring]), -17, "Cerchio di braci: prende e poi crepita", end=0.5)
licence(OUT, "tools/audio/build_staff_sounds.py", when="2026-12-28")
