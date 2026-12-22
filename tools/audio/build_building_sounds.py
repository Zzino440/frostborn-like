"""Suoni della Costruzione: pezzo posato (legno, pietra), smantellato, potenziato. Solo ritagli CC0 già nel progetto.

Uso: python tools/audio/build_building_sounds.py
Uscita: assets/third_party/freesound/building/*.ogg e i randomizer game/ui/sounds/build_{place,place_stone,remove,upgrade}.tres
Picco a -14 dB: si costruisce a raffica, e il tocco non deve coprire l'ambiente della base.
"""
from sound_kit import *
import sound_kit as kit

OUT = FS / "building"
F = "third_party/freesound/"
RES = "assets/third_party/freesound/building/"
PEAK = -14.0
SQUASH = 6.0      # il limitatore abbassa solo l'attacco: senza, a -14 di picco erano 6 dB più piano del suono dello zaino di prima
tap = lambda n, st=0.0: head(own(F + f"crafting/craft_work_tap_{n}.ogg", st=st), 0.3)
wood = lambda n, st, dark: head(own(F + f"hit_axe_wood_rec_{n}.ogg", st=st, af=f"lowpass=f={dark}"), 0.5)
stone = lambda n, st, dark: head(own(F + f"hit_pickaxe_stone_rec_{n}.ogg", st=st, af=f"lowpass=f={dark}"), 0.6)


def unit(x):
    """Ogni strato parte dallo stesso picco: i dB in `place` sono quelli fra uno strato e l'altro."""
    return x / np.abs(x).max()


def write(name, x, note):
    x = fade(trim_tail(x, 46), 0.003, 0.05)
    x = limit(x * gain(PEAK + SQUASH) / np.abs(x).max(), gain(PEAK))
    x = x * gain(PEAK) / np.abs(x).max()
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "6",
                    "-map_metadata", "-1", str(OUT / name)], input=x.astype(np.float32).tobytes(), check=True)
    kit._log.append((name, note, list(kit._used)))
    kit._used.clear()
    print(f"{name:28s} {len(x) / SR:5.2f} s  {loudness(x):6.1f} dB")


for i, (w, st, a, b) in enumerate([("01", -5, "02", "13"), ("05", -6, "07", None), ("08", -4, "20", "05")], 1):
    parts = [(unit(wood(w, st, 2400)), 0.0, 0.0), (unit(tap(a, -2)), 0.17, -7.0)]
    if b:
        parts.append((unit(tap(b, -1)), 0.33, -9.0))
    write(f"build_place_{i:02d}.ogg", place(parts, 0.75), "legno che si appoggia, poi uno o due colpetti di martello")

for i, (s, st, d) in enumerate([("01", -5, "07"), ("05", -6, "10"), ("11", -4, "17")], 1):
    parts = [(unit(stone(s, st, 2600)), 0.0, 0.0), (unit(wood("02", -9, 700)), 0.0, -5.0), (unit(head(own(F + f"debris_stone_{d}.ogg"), 0.6)), 0.06, -14.0)]
    write(f"build_place_stone_{i:02d}.ogg", place(parts, 0.8), "blocco di pietra posato, con un tonfo sotto e un po' di briciole")

for i, (w, st, d) in enumerate([("02", -8, "12"), ("06", -7, "07"), ("09", -9, "14")], 1):
    parts = [(unit(wood(w, st, 900)), 0.0, 0.0), (unit(head(own(F + f"debris_wood_{d}.ogg"), 0.75)), 0.05, -5.0)]
    write(f"build_remove_{i:02d}.ogg", place(parts, 0.85), "tonfo sordo e pezzi di legno che cadono")

for i, (run, done) in enumerate([(("02", "07", "13"), "02"), (("05", "20", "02"), "03")], 1):
    parts = [(unit(tap(n, st)), t, g) for n, st, t, g in zip(run, (-2, -1, 0), (0.0, 0.14, 0.27), (-6.0, -4.5, -3.0))]
    parts.append((unit(head(own(F + f"crafting/craft_done_{done}.ogg"), 0.75)), 0.42, 0.0))
    write(f"build_upgrade_{i:02d}.ogg", place(parts, 1.2), "tre colpetti che stringono e il pezzo finito")

for name, count in (("build_place", 3), ("build_place_stone", 3), ("build_remove", 3), ("build_upgrade", 2)):
    bank(f"game/ui/sounds/{name}.tres", [f"{RES}{name}_{i:02d}.ogg" for i in range(1, count + 1)], pitch=1.05, volume=1.0)
licence(OUT, "tools/audio/build_building_sounds.py")
