"""Suoni dello scontro: schivata, avviso, arco, colpi, scudo, voce del PG, cuore.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_combat_sounds.py
Uscita: assets/third_party/freesound/fight/ e randomizer in game/systems/combat/sounds/ (quelli dei nemici in
game/world/enemies/sounds/). La cartella non si chiama combat per non mescolarsi coi suoni dei galdr già lì.
Il PG ha una voce sola (803168, uomo che si fa male senza parole, -1 semitono). Colpi: carne con l'attacco ammorbidito e
un tonfo che si sente anche dal telefono (150-400 Hz), niente «splat». Arciere: tende e scocca a 0,43 o a 0,85 s.
"""
from sound_kit import *

OUT = FS / "fight"
RES = "game/systems/combat/sounds"
FOES = "game/world/enemies/sounds"
names: dict[str, list[str]] = {}
L = lambda x, db=-20.0: level(x, db)


def out(group, i, x, lufs, note, **kw):
    f = OUT / (f"{group}_{i:02d}.ogg" if i else f"{group}.ogg")
    kw.setdefault("tail", 40)
    save(x, f, lufs, note, **kw)
    names.setdefault(group, []).append(f.relative_to(ROOT).as_posix())


thud = lambda i, st=0.0: fade(rec(482267, (1.74, 3.79, 6.02)[i % 3], 0.35, st, af="highpass=f=70,lowpass=f=3000"), 0.002, 0.2)
flesh = lambda i, st=-2.0: fade(rec(259542, (0.155, 1.465, 2.695, 3.955, 5.145, 6.245, 7.345, 8.365)[i % 8], 0.3, st, af="lowpass=f=5200"), 0.012, 0.15)
whoosh = lambda i, st=0.0: fade(rec(434872, (0.27, 1.33, 2.24, 4.5, 5.73)[i % 5], 0.42, st), 0.03, 0.12)
jacket = lambda i, st=0.0: fade(rec(495390, (0.0, 1.42, 2.82, 4.0, 5.12)[i % 5], 0.5, st, af="highpass=f=110"), 0.01, 0.15)
boom = lambda st=0.0: fade(rec(373935, 0.0, 0.9, st, af="lowpass=f=900"), 0.001, 0.6)
wood = lambda i, st=-2.0: fade(rec(545557, (3.06, 5.53, 0.63)[i % 3], 0.3, st), 0.001, 0.15)
ring = lambda i, st=-3.0: fade(rec(588277, (9.05, 14.02, 17.82)[i % 3], 0.45, st, af="lowpass=f=6500"), 0.001, 0.25)
ground = lambda n, st=0.0: fade(own(f"third_party/freesound/footstep_forest_{n:02d}.ogg", 0.0, 0.5, st), 0.004, 0.15)
hurt = lambda a, d, st=-1.0, o=0.12: fade(rec(803168, a, d, st, af="highpass=f=80"), 0.004, o)
leather = lambda a, d, st=-1.0: fade(rec(559079, a, d, st, af="highpass=f=150"), 0.05, 0.08)
fly = lambda a, st=2.0: fade(rec(675821, a, 0.55, st), 0.03, 0.2)

for i in range(3):
    p = [(L(jacket(i + 1)), 0.0, 0), (L(whoosh(i, 1)), 0.0, -3), (L(thud(i, 1)), 0.21, -3), (L(ground((6, 27, 33)[i], -1)), 0.19, -5), (L(ground((8, 31, 51)[i], 1)), 0.34, -9)]
    out("dodge", i + 1, room(place(p, 0.75), "bosco", -16), -20, "scarto: vesti nell'aria, spalla a terra a 0,2 s, foglie")
p = [(L(curve(fade(rec(685256, 1.55, 0.62, 3), 0.1, 0.05), [(0, -14), (0.5, 0)])), 0.0, 0), (L(curve(fade(ring(1, -1)[::-1].copy(), 0.1, 0.02), [(0, -12), (0.4, 0)])), 0.1, -8)]
out("warning", 0, room(place(p, 0.6), "pietra", -16), -18, "avviso corto che sale: fra poco arriva il colpo pesante (forte: deve passare sopra i tamburi del re)", lead=None)

out("bow_draw", 0, place([(L(leather(0.15, 0.75)), 0.0, 0), (L(fade(rec(536187, 0.95, 0.5, -1), 0.05, 0.1)), 0.05, -4)], 0.8), -23, "corda e legno che si tendono")
shot = lambda i: [(L(fade(head(rec(394185 if i != 1 else 394179, 0.0, None, (0, 0, -2)[i]), 0.32, 12, 0.003), 0.001, 0.15)), 0.0, 0), (L(fly((0.28, 1.33, 2.43)[i])), 0.03, -4)]
for i in range(3):
    out("arrow_shot", i + 1, room(place(shot(i), 0.7), "bosco", -16), -18, "corda che scocca e freccia che parte")
    out("arrow_hit", i + 1, room(place([(L(fade(head(rec(384919 if i != 1 else 534956, 0.6 if i != 1 else 0.0, 0.6, (0, -2, -3)[i], af="highpass=f=80"), 0.4, 12, 0.003), 0.001, 0.2)), 0.0, 0), (L(thud(i, 2)), 0.0, -3), (L(flesh(i + 2)), 0.0, -5)], 0.5), "bosco", -16), -18,
        "freccia che si pianta")
for name, at in (("archer_shot", 0.43), ("archer_shot_slow", 0.85)):
    for i in range(2):
        p = [(L(leather((0.2, 2.6)[i], at - 0.02, 0)), 0.02, -6), (L(fade(rec(536187, (0.95, 1.95)[i], min(0.6, at - 0.05), 0), 0.05, 0.08)), 0.02, -10)]
        out(name, i + 1, room(place(p + [(x, t + at, g + 2) for x, t, g in shot(i)], at + 0.7), "bosco", -16), -19, f"arco che si tende, scocca a {at:.2f} s".replace(".", ","), lead=None)

for i in range(4):
    p = [(L(flesh(i, -3)), 0.0, 0), (L(thud(i, -2)), 0.0, 1), (L(boom((-3, -5, -4, -6)[i])), 0.0, 0), (L(ground((8, 32, 27, 6)[i], -2)), 0.02, -9)]
    out("heavy_hit", i + 1, room(place(p, 0.8), "bosco", -15), -15.5, "colpo pesante che entra: carne, tonfo, un colpo di tamburo sotto", end=0.42)
for i in range(3):
    out("blow_fist", i + 1, room(place([(L(thud(i, 2)), 0.0, 0), (L(flesh(i + 4, -1)), 0.0, -4), (L(jacket(i, 2)), 0.0, -10)], 0.45), "bosco", -16), -18, "pugno sul PG: cuoio e corpo")
    out("blow_blade", i + 1, room(place([(L(flesh((3, 5, 7)[i], -1)), 0.0, 0), (L(fade(rec(395373, (0.19, 1.45, 0.19)[i], 0.32, (-3, -2, -5)[i], af="lowpass=f=6000"), 0.01, 0.15)), 0.0, -6), (L(thud(i, 1)), 0.0, -3)], 0.5), "bosco", -16), -17.5,
        "lama sul PG: cuoio tagliato e corpo")
    out("shield_block", i + 1, room(place([(L(wood(i)), 0.0, 0), (L(ring(i)), 0.0, -7), (L(thud(i, -1)), 0.0, -3)], 0.6), "bosco", -14), -16.5, "colpo fermato dallo scudo: legno, borchia, peso")
p = [(L(fade(rec(395373, 0.19, 0.34, -1), 0.004, 0.15)), 0.0, 0), (L(flesh(1, -3)), 0.03, 0), (L(boom(-7)), 0.05, 3), (L(fade(rec(850702, 9.3, 0.8, -3), 0.05, 0.5)), 0.12, -10)]
out("sneak_hit", 0, room(place(p, 1.2), "pietra", -12), -16, "colpo di sorpresa: lama, un battito cupo, poi il fiato che esce")

for i, (a, d) in enumerate(((0.12, 0.38), (2.96, 0.34), (7.30, 0.38), (10.07, 0.50))):
    out("player_hurt", i + 1, room(place([(L(hurt(a, d)), 0.02, 0), (L(thud(i, 1)), 0.0, -6)], 0.65), "bosco", -17), -18, "il PG si fa male, senza parole")
p = [(L(hurt(13.27, 0.88, -3, 0.4)), 0.0, 0), (L(fade(rec(734629, 0.10, 1.1, 0), 0.003, 0.4)), 0.62, 1), (L(jacket(1, -2)), 0.55, -7), (L(fade(rec(850702, 5.35, 1.2, -2), 0.2, 0.8)), 0.95, -8), (L(boom(-8)), 0.62, 0)]
out("player_death", 0, room(place(p, 2.4), "pietra", -13), -17, "gemito, corpo a terra a 0,62 s, ultimo fiato")

# cuore: otto battiti giusti, chiusi in cerchio nel silenzio fra uno e l'altro; +5 semitoni e una seconda armonica per il telefono
beat = 0.75
x = rec(332819, 0.0, 8 * beat, 0, af="highpass=f=35")
x = np.tanh(x * 2.2) * 0.6
x = fx(x, "bass=g=2:f=90,equalizer=f=220:t=q:w=1:g=9,lowpass=f=900")[:int(8 * beat * SR)]
x = warm(x, 4.0, 210, 1300)                  # un cuore sta sotto i 100 Hz: sul telefono resta solo quello che si aggiunge qui
save_loop(fade(x, 0.002, 0.03), OUT / "heartbeat.ogg", -24, "cuore a 80 battiti, otto battiti in cerchio", q=4)

licence(OUT, "tools/audio/build_combat_sounds.py")
for g in ("dodge", "arrow_shot", "heavy_hit", "shield_block", "player_hurt"):
    bank(f"{RES}/{g}.tres", names[g], 1.06, 1.5)
for g in ("arrow_hit", "blow_fist", "blow_blade", "archer_shot", "archer_shot_slow"):
    bank(f"{FOES}/{g}.tres", names[g], 1.05, 1.5)
