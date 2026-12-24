"""Suoni dei luoghi: passi del PG su neve, legno e pietra della cripta, ambienti delle quattro terre nuove, focolare.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_places_sounds.py [steps|lands|hearth|beds]
Uscita: assets/third_party/freesound/{footsteps,ambience,hearth}/, randomizer dei passi in game/player/ e le scene pronte
game/systems/audio/ambiences/ambience_<terra>.tscn (nodo `AmbientSound`, AmbiencePlayer): una mappa la istanzia e basta.
Letti da registrazioni nuove per foresta morta e vette; quelli di bosco cupo e gola, e le raffiche del bosco cupo, si ricavano da
pino e pietra (`beds`, dal 2026-12-24, senza sorgenti da scaricare). Le scene sono state ritoccate a mano dopo: `lands` le riscrive. Livelli
della skill asset-ambience: letto a -26 dB medi, raffiche col picco a -6, versi col picco a -3.
"""
import sys

from sound_kit import *

ONLY = sys.argv[1:]
AMB = FS / "ambience"
SCENES = ROOT / "game/systems/audio/ambiences"
L = lambda x, db=-20.0: level(x, db)


def peak(x, db):
    return x * gain(db) / np.abs(x).max()


def raw(x, path, note, q=5):
    """Scrive così com'è (il livello è già quello del picco): per raffiche e versi d'ambiente."""
    path.parent.mkdir(parents=True, exist_ok=True)
    ch = 1 if x.ndim == 1 else x.shape[1]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-c:a", "libvorbis",
                    "-q:a", str(q), "-map_metadata", "-1", str(path)], input=x.astype(np.float32).tobytes(), check=True)
    import sound_kit as k
    k._log.append((path.name, note, list(k._used)))
    k._used.clear()
    print(f"{path.name:34s} {len(x) / SR:6.2f} s  picco {20 * np.log10(np.abs(x).max()):5.1f}")


def steps():
    out = FS / "footsteps"
    sets = {
        "snow": (613849, (0.0, 1.89, 2.75, 4.48, 6.38, 9.34), 0.42, "highpass=f=70", None, -22.5, "stivale nella neve"),
        "wood": (543685, (1.85, 3.24, 4.22, 10.34, 11.23, 12.07), 0.32, "highpass=f=70", None, -21.5, "stivale su assi di legno"),
        "stone": (521590, (0.07, 0.66, 1.23, 1.78, 2.37, 2.98), 0.30, "highpass=f=70", ("cripta", -15), -21.5, "stivale sulla pietra della cripta, coda corta"),
    }
    for name, (sid, at, d, af, where, lufs, note) in sets.items():
        files = []
        for i, a in enumerate(at):
            x = fade(head(rec(sid, a, d + 0.2, af=af), d, 14, 0.004), 0.002, 0.12)
            if name == "snow":                     # lo scarpone si assesta a 0,25 s: più forte del passo, sembra un secondo piede
                x = curve(x, [(0, 0), (0.15, 0), (0.24, -18), (0.4, -30)])
            if where:
                x = room(x, *where)
            f = out / f"footstep_{name}_{i + 1:02d}.ogg"
            save(x, f, lufs, note, tail=34, passes=4)
            files.append(f.relative_to(ROOT).as_posix())
        bank(f"game/player/footstep_{name}.tres", files, 1.08, 2.0)
    licence(out, "tools/audio/build_places_sounds.py")


def gust(name, sid, a, d, st=0.0, af="highpass=f=90", note="raffica", air=None):
    """`air` = (registrazione, inizio, dB): aria vera sotto un vento che è quasi solo una nota, se no sembra un ronzio o un bicchiere."""
    x = rec(sid, a, d, st, ch=2, af=af)
    if air:
        y = rec(air[0], air[1], len(x) / SR, 0, ch=2, af="highpass=f=160,lowpass=f=5000")
        n = min(len(x), len(y))
        rms = lambda v: v / np.sqrt(np.mean(v ** 2))
        x = rms(x[:n]) + rms(y[:n]) * gain(air[2])
    x = level(fade(x, 2.5, 3.5), -20)            # come le raffiche già approvate (-19 la base, -22 la Pietraia): a pari picco un fischio usciva 8 dB più forte
    raw(peak(x, -6) if np.abs(x).max() > gain(-6) else x, AMB / f"{name}.ogg", note, 4)


def call(name, sid, a, b, st=0.0, af="highpass=f=300", note="verso", db=-3, after=0.35, push=0, body=None):
    """Verso fra `a` e `b` secondi. `after` = quanto resta dopo: poco se subito dopo ne comincia un altro, che uscirebbe tagliato.
    `push` = dB tolti ai picchi, per chi resta troppo piano. `body` = semitoni del ramo vero messo sotto uno schiocco tutto acuto."""
    x = fade(rec(sid, max(0.0, a - 0.15), b - a + 0.15 + after, st, af=af), 0.1, min(0.3, after))
    if body is not None:
        y = fade(rec(452109, 0.47, 0.35, body, af="highpass=f=90"), 0.004, 0.2)
        at = max(0, onset(x, 2) - onset(y, 2))
        y = y[:len(x) - at] * (0.6 * np.abs(x).max() / np.abs(y).max())
        x[at:at + len(y)] += y
    if push:
        x = limit(x / np.abs(x).max(), gain(-push))
    raw(peak(x, db), AMB / f"{name}.ogg", note)


def lands():
    # letti nuovi: aria sottile fra rami nudi, tormenta sulle vette
    air = rec(454373, 0.0, 74.0, 0, ch=2, af="highpass=f=150,highpass=f=150,treble=g=4:f=2500")
    save_loop(loop(air[:int(70 * SR)], 8.0), AMB / "amb_wind_dead_forest_loop.ogg", -27, "vento sottile fra alberi nudi, tagliato sotto i 150 Hz", 3)
    storm = rec(505999, 0.0, 74.0, 0, ch=2, af="highpass=f=130,highpass=f=130,lowpass=f=6500")
    howl = np.concatenate([loop(rec(797852, 0.5, 31.0, 0, ch=2, af="highpass=f=110"), 5.0)] * 3)
    m = min(len(storm), len(howl), int(70 * SR))
    rms = lambda x: x / np.sqrt(np.mean(x ** 2))
    save_loop(loop(rms(storm[:m]) + rms(howl[:m]) * 0.55, 8.0), AMB / "amb_wind_iron_peaks_loop.ogg", -24.5, "tormenta forte con ululo del vento sotto", 3)
    # bosco cupo: allocchi e tronchi che scricchiolano
    for i, (s, a, b) in enumerate(((745208, 6.54, 6.79), (745208, 27.30, 28.60), (688869, 2.47, 3.12), (688869, 14.66, 15.34), (465697, 0.24, 1.00))):
        call(f"amb_owl_{i + 1:02d}", s, a, b, 0, "highpass=f=380,lowpass=f=5000", "allocco nel bosco cupo", -5)
    for i, (s, a, b, st) in enumerate(((554651, 1.55, 2.82, -2), (554651, 19.36, 20.37, -3), (554651, 23.64, 25.32, -1), (441041, 6.45, 6.96, -4), (620759, 44.12, 45.38, 0))):
        call(f"amb_creak_{i + 1:02d}", s, a, b, st, "highpass=f=110,lowpass=f=6000", "tronco che scricchiola nel vento", -6, push=(0, 0, 0, 4, 6)[i])
    # foresta morta: rami secchi che cedono
    for i, (s, a, b, st) in enumerate(((452109, 0.47, 0.72, 0), (824111, 3.42, 3.60, -5), (824111, 9.10, 9.24, -7), (637746, 2.03, 2.40, -3), (441041, 10.99, 11.41, -2))):
        call(f"amb_branch_{i + 1:02d}", s, a, b, st, "highpass=f=150", "ramo secco che cede", -7, body=(None, 2, -2, -4, None)[i], push=(0, 3, 4, 6, 0)[i])
    # corvi in più: corvo imperiale e cornacchia
    for i, (s, a, b, st) in enumerate(((572720, 0.75, 1.11, 0), (572720, 1.70, 2.10, 0), (572720, 2.60, 3.28, 0), (741366, 0.10, 0.98, -3), (675958, 7.77, 8.62, -2))):
        call(f"amb_raven_{i + 8:02d}", s, a, b, st, "highpass=f=300,highpass=f=300,lowpass=f=6500", "corvo, variazione", after=0.35 if i < 3 else 0.13)
    # gola: vento che canta nella roccia; vette: raffiche di neve
    gust("amb_gust_gorge_01", 233191, 2.0, 13.0, -3, "highpass=f=90,lowpass=f=2500", "vento che canta in una fessura della gola", air=(117610, 20.0, 0))
    gust("amb_gust_gorge_02", 117610, 2.0, 12.0, -2, "highpass=f=130,lowpass=f=3000", "vento che ulula fra le rocce")
    gust("amb_gust_gorge_03", 546871, 5.0, 11.0, -7, "highpass=f=120,lowpass=f=2200", "fischio basso del vento nella gola", air=(117610, 6.0, 0))
    gust("amb_gust_snow_01", 117136, 6.0, 13.0, 0, "highpass=f=140,highpass=f=140", "raffica di neve sulle vette")
    gust("amb_gust_snow_02", 505999, 40.0, 12.0, 1, "highpass=f=160,highpass=f=160,lowpass=f=8000", "raffica di neve sulle vette")
    gust("amb_gust_snow_03", 546871, 6.0, 10.0, -4, "highpass=f=150", "il vento che fischia in quota", air=(505999, 20.0, 1))
    licence(AMB, "tools/audio/build_places_sounds.py", "Solo i suoni delle terre nuove; per gli altri file di questa cartella vedi ../LICENSE.txt.", file="LICENSE_terre_nuove.txt")
    g = lambda n, k: [f"{n}_{i:02d}" for i in k]
    scene("dark_wood", "amb_wind_dark_wood_loop", -5.0, g("amb_gust_wood", (1, 2, 3)), (16, 34), g("amb_owl", range(1, 6)) + g("amb_creak", range(1, 6)), (9, 24), 0.2)
    scene("rock_gorge", "amb_wind_gorge_loop", -4.0, g("amb_gust_gorge", (1, 2, 3)) + g("amb_gust_stone", (1, 3)), (10, 24), g("amb_pebbles", (1, 3, 5, 6)) + g("amb_raven", (8, 10)) + ["amb_rockslide_01"], (10, 28), 0.15)
    scene("dead_forest", "amb_wind_dead_forest_loop", -4.0, g("amb_gust_stone", (2, 4)) + g("amb_gust", (4,)), (12, 28), g("amb_branch", range(1, 6)) + g("amb_creak", (4, 5)) + g("amb_raven", (9, 11, 12)), (7, 20), 0.25)
    scene("iron_peaks", "amb_wind_iron_peaks_loop", -3.0, g("amb_gust_snow", (1, 2, 3)), (7, 16), g("amb_raven", (10,)) + g("amb_creak", (3,)) + g("amb_pebbles", (2, 4)), (18, 45), 0.0)
    scene("barrow", "../barrow/barrow_bed", -4.0, [f"../barrow/barrow_far_{i:02d}" for i in range(1, 5)], (14, 32), [f"../barrow/barrow_near_{i:02d}" for i in range(1, 7)], (5, 14), 0.3)


def scene(name, bed, bed_db, gusts, gust_pause, calls, call_pause, again):
    """Nodo AmbientSound già pronto: la mappa lo istanzia."""
    import os.path
    files = [bed] + gusts + calls
    res = "\n".join(f'[ext_resource type="AudioStream" path="res://{os.path.normpath(f"assets/third_party/freesound/ambience/{f}.ogg")}" id="{i + 2}"]' for i, f in enumerate(files))
    ids = lambda a, n: ", ".join(f'ExtResource("{i}")' for i in range(a, a + n))
    text = f'''[gd_scene format=3]

[ext_resource type="Script" path="res://game/systems/audio/ambience_player.gd" id="1"]
{res}

[node name="AmbientSound" type="Node"]
script = ExtResource("1")
bed = ExtResource("2")
bed_volume_db = {bed_db}
gusts = Array[AudioStream]([{ids(3, len(gusts))}])
gust_pause = Vector2({gust_pause[0]}, {gust_pause[1]})
birds = Array[AudioStream]([{ids(3 + len(gusts), len(calls))}])
bird_pause = Vector2({call_pause[0]}, {call_pause[1]})
bird_repeat_chance = {again}
'''
    SCENES.mkdir(parents=True, exist_ok=True)
    (SCENES / f"ambience_{name}.tscn").write_text(text, encoding="utf-8")


def hearth():
    """Focolare: più caldo e lento del fuoco della fucina (meno soffio, più brace), 26 s in cerchio."""
    fire = rec(444920, 1.0, 30.0, 0, af="highpass=f=60,bass=g=3:f=160,treble=g=-3:f=5000")
    crack = rec(484338, 12.0, 30.0, -2, af="highpass=f=400,lowpass=f=7000")
    rms = lambda x: x / np.sqrt(np.mean(x ** 2))
    m = min(len(fire), len(crack), int(30 * SR))
    x = rms(loop(rms(fire[:m]) + np.tanh(rms(crack[:m]) * 0.5) * 0.7, 4.0))
    big = np.abs(x) > 3.2                    # uno schiocco solo, 22 dB sopra il resto, fa riconoscere il giro: piegato a 14
    x[big] = np.sign(x[big]) * (3.2 + 1.8 * np.tanh((np.abs(x[big]) - 3.2) / 1.8))
    save_loop(x, FS / "hearth/hearth_fire_loop.ogg", -25, "focolare che arde piano, brace e qualche schiocco", 4)
    licence(FS / "hearth", "tools/audio/build_places_sounds.py")


def beds():
    """Letti di bosco cupo e gola ricavati da quelli di pino e pietra, così ogni terra ha il suo vento."""
    amb = "third_party/freesound/ambience/"
    under = "highpass=f=110,lowpass=f=2100:p=1,lowpass=f=3400"      # sotto le chiome fitte: il fruscio in alto resta fuori
    wood = own(amb + "amb_wind_pine_loop.ogg", 0.0, None, -3, ch=2, af=under)[:int(70 * SR)]
    save_loop(loop(wood, 8.0), AMB / "amb_wind_dark_wood_loop.ogg", -25.0, "vento dei pini più grave e ovattato, sotto chiome fitte", 3)
    for i in (1, 2, 3):
        x = level(fade(own(amb + f"amb_gust_{i:02d}.ogg", 0.0, None, -3, ch=2, af=under), 1.5, 3.0), -20.5)
        raw(peak(x, -6) if np.abs(x).max() > gain(-6) else x, AMB / f"amb_gust_wood_{i:02d}.ogg", "raffica che passa alta sulle chiome", 4)
    rms = lambda x: x / np.sqrt(np.mean(x ** 2))
    walls = rms(own(amb + "amb_wind_stone_loop.ogg", 0.0, 70.0, 0, ch=2))
    hum = sum(rms(fx(walls, f"bandpass=f={f}:width_type=q:w=9")) * g for f, g in ((196, 0.5), (294, 0.6), (466, 0.35)))    # la gola risuona
    far = place([(level(own(amb + f"amb_gust_gorge_{i:02d}.ogg", 0.0, None, st, ch=2, af="lowpass=f=1400"), -20), at, db)
                 for i, st, at, db in ((2, -2, 5.0, 0), (1, -4, 26.0, -3), (3, -1, 47.0, -1))], 70.0, 3.0)
    x = walls + hum * 0.8 + far / np.sqrt(np.mean(walls ** 2)) * 11.0
    save_loop(loop(room(x, "cripta", -9.0, False), 8.0), AMB / "amb_wind_gorge_loop.ogg", -25.2, "vento di pietra che risuona fra le pareti, ululi lontani", 3)


for part in (steps, lands, hearth, beds):
    if not ONLY or part.__name__ in ONLY:
        part()
