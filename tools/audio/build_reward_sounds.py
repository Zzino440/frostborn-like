"""Suoni dei premi: impresa, livello, runa pronta e incisa, pezzo raro ed epico, sigillo, nome scelto (2026-12-26).

Prima erano lira e cristallo ricostruiti con onde pure: all'utente sembravano «suonini metallici da
gioco anni 90». Adesso solo registrazioni vere, scelte a orecchio dall'utente: tamburi e corni, più la materia di ogni premio
(scudo, lama, pietra, ceralacca, scalpello). Tutto in RE come le musiche; acuti e bassi come i suoni già approvati: medie
(300-4000 Hz) sopra -5 dB del totale, se no sul telefono non resta niente.

Uso: python3 tools/audio/build_reward_sounds.py [cartella di prova]
"""
import sys

from sound_kit import *

TRY = Path(sys.argv[1]) if len(sys.argv) > 1 else None
OUT, STORY = TRY or FS / "progress", TRY or FS / "story"
L = lambda x: level(x, -20.0)
hit_ = lambda x, d, o=0.5: fade(head(x, d), 0.002, d * o)

# --- tamburi (semitoni: verso il RE) ----------------------------------------------------------------------------------
bodhran = lambda k=0, d=1.2: L(warm(hit_(rec(521586, (0.0, 1.25, 2.5, 4.95)[k], 1.1), d), 0.5))
frame = lambda d=1.6: L(warm(hit_(rec(345623, 0, 3, -5.4), d), 0.6))
timpani = lambda d=2.4: L(warm(hit_(rec(573254, 0, 3.5, 1.34), d, 0.7), 0.4))
bass = lambda d=1.8: L(warm(hit_(rec(375276, 0, 4, -1), d, 0.6), 0.7))
bendir = lambda d=1.8: L(warm(hit_(rec(696751, 1.0, 2.8), d, 0.6), 0.7))


def horn(d, st=0, i=0.12, o=0.8, lp=1800):
    """Il corno vichingo in RE4: -12 = RE3, -5 = LA3."""
    return L(fade(rec(704440, 0.75, d / 2 ** (-st / 12) + 0.05, st, af=f"lowpass=f={lp}")[:int(d * SR)], i, o))


# --- materia ----------------------------------------------------------------------------------------------------------
shield = lambda: L(hit_(rec(621326, 1.8, 2.0, -2, af="lowpass=f=3000"), 0.7, 0.7))
slam = lambda d=1.2: L(hit_(rec(841804, 0, 3, af="lowpass=f=2600"), d, 0.7))
draw = lambda d: L(fade(rec(577619, 0, 1.6, -5, af="highpass=f=300,lowpass=f=4200")[:int(d * SR)], 0.05, d * 0.5))
stone = lambda d: L(warm(hit_(rec(669719, 0.55, 1.1), d, 0.6), 0.6))
fire = lambda d: L(fade(rec(186374, 1.2, 3.0, -2, af="highpass=f=60,lowpass=f=3500")[:int(d * SR)], 0.06, d * 0.6))
whoosh = lambda d: L(warm(fade(rec(877977, 0.1, d + 0.3)[:int(d * SR)], 0.12, d * 0.6), 0.5))
wax = lambda: L(hit_(rec(759526, 0.2, 0.8, -3, af="lowpass=f=3500"), 0.6))
toll = lambda d: L(fade(rec(530914, 0.05, d + 0.5, -3, af="lowpass=f=1400")[:int(d * SR)], 0.006, d * 0.7))
chisel = lambda: L(hit_(rec(841053, 1.6, 0.44, -1, af="lowpass=f=5000"), 0.4, 0.6))


def mids(x):
    m, f = np.abs(np.fft.rfft(x)) ** 2, np.fft.rfftfreq(len(x), 1 / SR)
    return 10 * np.log10(m[(f > 300) & (f < 4000)].sum() / m.sum())


def out(folder, name, x, lufs, note, hall="sala", wet=-10.0, end=0.7):
    y = fx(room(x, hall, wet), "highpass=f=45,equalizer=f=2900:t=q:w=1:g=-2")
    for _ in range(9):
        if mids(y) > -5:
            break
        y = fx(y, "bass=g=-2.5:f=170:t=q:w=0.6")
    save(y, folder / f"{name}.ogg", lufs, note, tail=38, end=end, squeeze=True)


out(OUT, "goal_done", place([(shield(), 0, -3), (bodhran(0), 0.01, 1), (bass(1.0), 0, -3)], 1.1, 0.5), -19.5,
    "impresa o obiettivo: uno scudo battuto e il tamburo; 0,9 s", "pietra", -11, 0.4)
out(OUT, "level_up", place([(bodhran(1, 0.4), 0, -9), (bodhran(2, 0.4), 0.17, -7), (bodhran(0, 0.4), 0.32, -4), (timpani(), 0.5, 2),
    (bendir(), 0.5, 0), (horn(2.2, -12, 0.08, 1.3), 0.5, -1), (horn(1.9, -5, 0.2, 1.2), 0.72, -4),
    (horn(1.7, 0, 0.25, 1.2, 2200), 0.98, -6)], 3.0, 1.2), -18.0, "livello nuovo: rullo, timpano e tre corni che si aprono; 3,7 s")
out(OUT, "rune_ready", place([(stone(0.9), 0, -1), (whoosh(1.4), 0.02, -5), (fire(1.3), 0.15, -8)], 1.6, 0.8), -20.5,
    "una runa da incidere: la pietra batte e prende fiato; 2,3 s", "sala", -9, 0.5)
# i tre colpi di scalpello sono i BLOWS di rune_card.gd; la runa si accende a 0,9 s (HOLD)
out(OUT, "rune_carve", place([(L(own("../art/sounds/chisel_quarry.ogg", af="lowpass=f=6500")), 0, 0), (stone(1.1), 0.9, 2),
    (whoosh(1.4), 0.8, -4), (horn(1.9, -12, 0.15, 1.2), 0.92, -4), (horn(1.7, -5, 0.25, 1.1), 1.1, -8)], 3.0, 1.2), -18.5,
    "runa incisa: lo scalpello, poi a 0,9 s la pietra e i corni; 3,5 s")
out(OUT, "recipe_new", place([(draw(0.75), 0, -5), (bodhran(0), 0.34, 1), (frame(1.0), 0.34, -3)], 1.4, 0.6), -19.5,
    "un pezzo raro trovato o creato: la lama sfoderata e il tamburo; 1,2 s", "pietra", -11, 0.4)
out(OUT, "find_epic", place([(draw(0.95), 0, -5), (timpani(2.2), 0.5, 2), (bendir(), 0.5, 0), (horn(2.0, -12, 0.08, 1.2), 0.5, -2),
    (horn(1.8, -5, 0.12, 1.2), 0.56, -4), (slam(), 0.5, -9)], 2.8, 1.2), -18.0,
    "un pezzo epico trovato o creato: la lama, il timpano e due corni; 3,4 s")
out(OUT, "seal_get", place([(wax(), 0, -3), (timpani(2.0), 0.03, 1), (toll(2.2), 0.04, -4)], 2.4, 1.1), -18.5,
    "un sigillo in mano: la ceralacca impressa, il timpano e una campana grave; 2,6 s")
if not TRY:
    licence(OUT, "tools/audio/build_progress_sounds.py, build_reward_sounds.py e build_voice_sounds.py",
            "goal_done, level_up, rune_ready, rune_carve, recipe_new, find_epic e seal_get (build_reward_sounds.py): scelti a orecchio il 2026-12-26.")
out(STORY, "story_name", place([(chisel(), 0, -3), (bendir(), 0.22, 1), (horn(2.4, -12, 0.25, 1.4, 1400), 0.24, -1),
    (horn(2.1, -5, 0.35, 1.3, 1500), 0.55, -5)], 3.0, 1.3), -19.0, "il nome scelto è inciso: l'ultimo colpo, il tamburo e corni calmi; 3,5 s")
if not TRY:
    licence(STORY, "tools/audio/build_story_sounds.py, build_reward_sounds.py e build_voice_sounds.py",
            "story_chisel, story_slab e story_sign: scelti a orecchio il 2026-12-25; story_name (build_reward_sounds.py) il 2026-12-26.")
