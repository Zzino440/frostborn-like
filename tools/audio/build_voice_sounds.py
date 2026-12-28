"""Suoni che avevano sotto il canto di gola (732443) o note ricostruite con onde pure, rifatti il 2026-12-26.

All'utente sembravano «versi strani» (il primo: la schermata iniziale). Qui solo registrazioni vere: gridi di uomo, corni, tamburi,
pietra, arpa corda per corda. Versioni consigliate dopo le misure, prese dall'utente dalla pagina d'ascolto; rifiniture in futuro.
I tempi che contano: il tamburo di king_rise a 2,45 s, il colpo di song_learn a 1,9 s.

Uso: AUDIO_SRC=<cartella delle sorgenti> python3 tools/audio/build_voice_sounds.py [title|cast|shout|learn|rise|king_shout|king_howl|door|fallen|notes|dark|breath|gold]
"""
import sys

from sound_kit import *

ONLY = sys.argv[1:]
SNOW = "third_party/freesound/ambience/amb_gust_snow_%02d.ogg"
L = lambda x: level(x, -20.0)
hit_ = lambda x, d, o=0.6: fade(head(x, d), 0.002, d * o)

# --- strumenti, tutti sul RE ------------------------------------------------------------------------------------------
bodhran = lambda k=0, d=1.2: L(warm(hit_(rec(521586, (0.0, 1.25, 2.5, 4.95)[k], 1.1), d, 0.5), 0.5))
timpani = lambda d=2.4: L(warm(hit_(rec(573254, 0, 3.5, 1.34), d, 0.7), 0.4))
bendir = lambda d=1.8: L(warm(hit_(rec(696751, 1.0, 2.8), d), 0.7))
sub = lambda d=1.2: L(fade(rec(856174, 0.5, d), 0.01, d * 0.7))
HARP = {38: (373564, 0), 50: (373562, 2), 53: (373567, 1), 55: (373567, 3), 57: (373559, -1.86), 62: (373565, 0.1), 65: (373570, 0), 69: (373556, 0.13)}
harp = lambda n, d=2.4, lp=4500: L(fade(head(rec(HARP[n][0], 0, d * 1.4, HARP[n][1], af=f"lowpass=f={lp}"), d), 0.001, d * 0.7))


def horn(d, st=0, i=0.12, o=0.8, lp=1800):
    """Il corno vichingo in RE4: -12 = RE3, -5 = LA3."""
    return L(fade(rec(704440, 0.75, d / 2 ** (-st / 12) + 0.05, st, af=f"lowpass=f={lp}")[:int(d * SR)], i, o))


# --- voci e materia ---------------------------------------------------------------------------------------------------
grunt = lambda sid, st=0, a=0, d=0.5: L(fade(head(rec(sid, a, 2.0, st, af="highpass=f=80"), d), 0.02, 0.14))     # 621361 grido corto, 623440 «HA!»
inhale = lambda a=0.30: L(fade(rec(850702, a, 0.35, 0), 0.06, 0.1))
air = lambda a, d, st=-3, i=0.6, o=1.2: L(fade(rec(852822, a, d * 1.3, st, af="highpass=f=120,lowpass=f=2500")[:int(d * SR)], i, o))
drag = lambda a, d, st=-3, i=0.15, o=0.35: L(fade(rec(738784, a, d * 1.2, st)[:int(d * SR)], i, o))
stone = lambda d: L(warm(hit_(rec(669719, 0.55, 1.1), d), 0.6))
slam = lambda d=1.2: L(hit_(rec(841804, 0, 3, af="lowpass=f=2600"), d, 0.7))
iron = lambda a, d, st=-3: L(fade(rec(703247, a, d, st, af="lowpass=f=6000"), 0.01, d * 0.6))
shield = lambda: L(hit_(rec(621326, 1.8, 2, -2, af="lowpass=f=3000"), 0.7, 0.7))


def mids(x):
    m, f = np.abs(np.fft.rfft(x)) ** 2, np.fft.rfftfreq(len(x), 1 / SR)
    return 10 * np.log10(m[(f > 300) & (f < 4000)].sum() / m.sum())


def out(file, x, lufs, note, hall="sala", wet=-10.0, end=0.7, tail=38, low=-6, lead=0.0, wide=False):
    """Meno bassi finché le medie, quelle che il telefono sa suonare, non arrivano a `low` dB del totale."""
    y = fx(room(x, hall, wet), "highpass=f=45,equalizer=f=2900:t=q:w=1:g=-2")
    for _ in range(9):
        if mids(y) > low:
            break
        y = fx(y, "bass=g=-2.5:f=170:t=q:w=0.6")
    if wide:                                  # stereo, come gli altri suoni lontani che suona AmbiencePlayer
        y = np.stack([y, np.roll(y, int(0.011 * SR)) * 0.92], 1)
    save(y, FS / f"{file}.ogg", lufs, note, tail=tail, end=end, squeeze=True, lead=lead)


def title():
    p = [(air(60, 5), 0, -6), (timpani(), 0.5, 2), (bendir(), 0.5, 0), (horn(2.6, -12, 0.5, 1.4, 1400), 0.7, 0), (horn(2.2, -5, 0.6, 1.2, 1500), 1.3, -6)]
    out("progress/title_open", place(p, 4.3, 2), -19, "il titolo appare: vento, un tamburo e due corni lontani", "sala", -7, 1.2)


def cast():
    for i, (sid, st, a) in enumerate(((621361, -1, 0.30), (621360, -1, 4.30)), 1):
        p = [(inhale(a), 0, -8), (grunt(sid, st), 0.1, 0), (bodhran(i - 1, 0.5), 0.1, -6)]
        out(f"galdr/song_cast_{i:02d}", place(p, 0.75, 0.2), -18, "fiato e grido corto, con un colpo di pelle, 0,6 s", "pietra", -12, 0.2)


def shout():
    p = [(L(fade(rec(719511, 4.04, 0.95, -3), 0.006, 0.5)), 0, 2), (grunt(623440, -3, 0.1, 0.6), 0, 1), (sub(1.1), 0.02, 1),
         (L(fade(rec(767407, 2.80, 0.62, -7), 0.03, 0.3)), 0.03, 0), (slam(1.1), 0.03, -3)]
    out("galdr/song_shout", place(p, 1.6, 0.5), -14.5, "urlo che spinge: un uomo che urla e l'aria", "sala", -9, 0.4)


def learn():
    p = [(drag(3.45, 1.6, -4, 0.4, 0.5), 0, -5), (air(40, 3.6, 0, 1, 1.4), 0, -6), (horn(1.7, -12, 0.9, 0.5, 1300), 0.25, -3), (timpani(2), 1.9, 3),
         (stone(1), 1.9, -2), (horn(1.9, -12, 0.1, 1.2), 1.92, -1), (horn(1.7, -5, 0.2, 1.1), 2.0, -5)]
    out("galdr/song_learn", place(p, 4, 1.4), -17, "la pietra si muove, il corno cresce, il colpo a 1,9 s", "sala", -8, 1, lead=None)


def rise():
    p = [(drag(3.45, 1.5), 0, 0), (drag(11, 1.4, -5), 1.0, -3), (iron(0.02, 1.4, -4), 1.35, -8), (iron(0.02, 1.6, -5), 2.15, -7), (timpani(2.2), 2.45, 6),
         (sub(1), 2.45, 1), (L(fade(rec(850702, 1.35, 1.1, -4), 0.3, 0.4)), 1.2, -3), (horn(2.0, -12, 1.5, 0.25, 1200), 0.6, -1)]
    out("king/king_rise", place(p, 4.2, 1.4), -15.5, "lastra che gratta, respiro, corno grave che monta, tamburo a 2,45 s", "cripta", -11, 1, lead=None)


def king_shout():
    for i, (st, a) in enumerate(((-7, 0.35), (-8.5, 0.50)), 1):
        p = [(grunt(623440, st, 0.1, 1.1), 0, 2), (L(fade(rec(489901, a, 1.8, -4), 0.05, 0.8)), 0.05, -3), (sub(1.2), 0.05, -4), (slam(1.3), 0.03, -6)]
        out(f"king/king_shout_{i:02d}", place(p, 2.5, 0.6), -14.5, "urlo del re: grido d'uomo enorme", "cripta", -12, 0.5)


def king_howl():
    """Vemund chiama i suoi lupi con la sua gola, non con la loro (là sotto nessun lupo ulula: test_audio.gd): un lamento di lupo tirato
    giù all'altezza del suo grido, attorno a 235 Hz, col petto un'ottava sotto e la raschiatura del grido sopra. Bocca aperta a 0,60 s."""
    way = [(0, -7), (0.28, 0), (0.85, 0.5), (1.45, -8)]
    files = []
    for i, (n, a, st) in enumerate(((3, 0.9, -9), (2, 1.5, -8)), 1):
        def tone(low):
            return L(fade(bend(own(f"third_party/freesound/wolf/wolf_howl_{n:02d}.ogg", a, 2.0, st + low), way)[:int(1.5 * SR)], 0.07, 0.6))
        rough = L(fade(own(f"third_party/freesound/king/king_shout_{i:02d}.ogg", 0.42, 1.1, af="highpass=f=150"), 0.18, 0.5))
        gulp = L(fade(rec(511256, (38.0, 45.12)[i - 1], 0.45, -5, af="highpass=f=200,lowpass=f=6000")[:int(0.42 * SR)], 0.1, 0.08))
        p = [(gulp, 0, -13), (tone(0), 0.34, 2), (tone(-12), 0.35, -5), (rough, 0.44, -4)]
        out(f"king/king_howl_{i:02d}", place(p, 2.3, 0.5), -14.5, "Vemund ulula: gola d'uomo che sale e cade, a bocca aperta a 0,60 s", "cripta", -12, 0.6, lead=None)
        files.append(f"assets/third_party/freesound/king/king_howl_{i:02d}.ogg")
    bank("game/world/enemies/sounds/king_howl.tres", files, lands=0.6)


def door():
    breath = lambda a: L(fade(rec(850702, a, 1.3, -6), 0.4, 0.6))
    p = [(breath(1.35), 0.3, 0), (breath(5.35), 2.6, -2), (drag(16.2, 1.2, -5, 0.3, 0.4), 1.5, -8)]
    out("barrow/barrow_far_04", fx(place(p, 5.5, 2), "lowpass=f=2600"), -25, "dietro la porta del re: qualcuno di enorme che respira nel sonno", "sala", -4, 1.5, 40, -9, wide=True)


def fallen():
    p = [(timpani(), 0, 4), (bendir(), 0, 1), (timpani(2), 1.25, 1), (timpani(), 2.6, 5), (bendir(), 2.6, 2), (shield(), 0, 0), (shield(), 2.6, 0),
         (horn(2.4, -12, 0.05, 1.2), 0, 0), (horn(2.4, -5, 0.1, 1.4), 2.6, -1), (horn(2.4, 0, 0.2, 1.4, 2200), 2.7, -3),
         (L(fade(rec(57204, 0.05, 1.1, -3), 0.01, 0.6)), 2.62, -3)]
    out("progress/king_fallen", place(p, 5.4, 2), -16, "un re è caduto: scudi battuti, corni e il grido degli uomini; 5,9 s", "sala", -8, 1.4)


def notes():
    for name, n in (("d3", 50), ("f3", 53), ("g3", 55), ("a3", 57), ("d4", 62), ("f4", 65)):
        out(f"story/story_note_{name}", place([(harp(n), 0, 0), (bodhran(2, 0.9), 0, -14)], 2.6, 1), -21, "una corda d'arpa per cartello, col tamburo appena sotto", "sala", -10, 0.9)


def dark():
    wind = L(fade(own(SNOW % 1, 0, 3.6, -5, af="highpass=f=120,lowpass=f=900"), 0.9, 1.6))
    out("story/story_dark", place([(timpani(2.6), 0, 0), (harp(38, 3.4, 2500), 0, -3), (wind, 0, -5)], 4, 1.6), -23,
        "lo schermo si copre: corda grave, tamburo piano e vento", "sala", -10, 1.4, 38, -9)


def breath():
    for k, (i, at, st) in enumerate(((1, 0.6, 3), (2, 0.5, 2), (3, 0.7, 4)), 1):
        x = curve(own(SNOW % i, at, 1.1, st, af="highpass=f=850,lowpass=f=5200"), [(0.0, -40), (0.16, 0), (0.30, -3), (0.85, -38)])
        out(f"story/story_breath_{k:02d}", place([(L(x), 0, 0)], 1, 0.3), -29, "un fiato prima del sussurro", "pietra", -14, 0.2, 34)


def gold():
    tap = L(own("third_party/freesound/story/story_stud_silver.ogg"))
    p = [(tap, 0, 0), (bodhran(0, 0.8), 0, -3), (harp(62, 1.6), 0.05, -7), (harp(69, 1.5), 0.09, -9)]
    out("story/story_stud_gold", place(p, 1.5, 0.6), -18.5, "la borchia d'oro: martello, tamburo e due corde d'arpa", "sala", -13, 0.4)


SCRIPTS = {"progress": "tools/audio/build_progress_sounds.py, build_reward_sounds.py", "galdr": "tools/audio/build_galdr_sounds.py", "king": "tools/audio/build_creature_sounds.py",
           "barrow": "tools/audio/build_barrow_sounds.py", "story": "tools/audio/build_story_sounds.py, build_reward_sounds.py"}
KEEP = {"progress": "goal_done, level_up, rune_ready, rune_carve, recipe_new, find_epic e seal_get (build_reward_sounds.py): scelti a orecchio il 2026-12-26.",
        "story": "story_chisel, story_slab e story_sign: scelti a orecchio il 2026-12-25; story_name (build_reward_sounds.py) il 2026-12-26."}
for folder, builds in {"progress": (title, fallen), "galdr": (cast, shout, learn), "king": (rise, king_shout, king_howl), "barrow": (door,), "story": (notes, dark, breath, gold)}.items():
    todo = [b for b in builds if not ONLY or b.__name__ in ONLY]
    for build in todo:
        build()
    if todo:
        licence(FS / folder, f"{SCRIPTS[folder]} e build_voice_sounds.py", KEEP.get(folder, ""))
