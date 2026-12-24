"""Voci e colpi dei nemici dalle registrazioni CC0 che ci sono già (assets/third_party/freesound): intonazione, strati,
inviluppo. Scrive gli OGG in assets/third_party/freesound/enemies/ e i randomizer in game/world/enemies/sounds/.
  python3 tools/audio/build_enemy_sounds.py        (dalla cartella del progetto; servono ffmpeg e numpy)
Uno strato = (file, da secondi, durata, intonazione, volume, ritardo, passa-alto Hz, passa-basso Hz).
Intonazione 0,5 = un'ottava sotto e il doppio più lungo; il segno meno lo suona al contrario.
"""
import os
import subprocess
import numpy as np

RATE = 44100
SRC = "assets/third_party/freesound/"
OUT = SRC + "enemies/"
RES = "game/world/enemies/sounds/"

W, D, A, F, C, P = "wolf/wolf_", "debris_", "ambience/amb_", "forge/forge_", "crafting/craft_", "hit_pickaxe_stone_rec_"

# nome: (varianti, picco, rimbombo)
SOUNDS = {
    # draugr: gola secca e bassa, ossa e legno marcio
    "draugr_hurt": ([[(W + "growl_0%d" % n, 0.15, 0.30, 0.52, 1.0, 0.0, 60, 1500), (D + "wood_%s" % w, 0.0, 0.3, 0.8, 0.35, 0.0, 200, 5000)]
                     for n, w in ((1, "06"), (3, "07"), (4, "12"))], 0.55, 0.0),
    "draugr_death": ([[(W + "growl_0%d" % n, 0.1, 1.1, 0.46, 1.0, 0.0, 50, 1300), (D + "wood_%s" % w, 0.0, 0.8, 0.7, 0.55, 0.85, 100, 4500),
                       (C + "close_bag_15", 0.0, 0.47, 0.55, 0.7, 0.95, 40, 2000)] for n, w in ((2, "10"), (6, "13"))], 0.6, 0.12),
    "draugr_alert": ([[(W + "growl_0%d" % n, 0.05, 0.9, 0.56, 1.0, 0.0, 60, 1700)] for n in (2, 4, 6)], 0.45, 0.1),
    "draugr_swing": ([[(W + "growl_0%d" % n, 0.3, 0.3, 0.62, 0.8, 0.0, 70, 1800), (A + "gust_0%d" % g, 6.0, 1.3, 3.4, 0.8, 0.12, 250, 5000)]
                      for n, g in ((1, 1), (3, 2), (5, 3))], 0.42, 0.0),
    # umani: niente voci registrate, si sentono cuoio, maglia e fiato del colpo
    "raider_hurt": ([[(W + "bite_flesh_0%d" % n, 0.02, 0.25, 0.7, 1.0, 0.0, 60, 3500), (C + "close_bag_%d" % b, 0.0, 0.3, 0.8, 0.7, 0.0, 60, 3000)]
                     for n, b in ((1, 15), (2, 28), (3, 35))], 0.5, 0.0),
    "raider_death": ([[(W + "bite_flesh_0%d" % n, 0.02, 0.25, 0.6, 1.0, 0.0, 60, 3000), (C + "close_bag_%d" % b, 0.0, 0.45, 0.5, 1.0, 0.55, 40, 2500),
                       (P + "05", 0.0, 0.4, 1.5, 0.12, 0.62, 900, 9000)] for n, b in ((1, 15), (4, 37))], 0.6, 0.0),
    "blade_swing": ([[(A + "gust_0%d" % g, s, 1.6, 4.6, 1.0, 0.0, 500, 8000)] for g, s in ((1, 5.0), (2, 7.0), (3, 6.0), (4, 5.0))], 0.32, 0.0),
    "heavy_swing": ([[(A + "gust_0%d" % g, s, 1.7, 2.7, 1.0, 0.0, 120, 3500)] for g, s in ((1, 6.0), (3, 5.0), (4, 6.5))], 0.4, 0.0),
    "steel_hit": ([[(P + n, 0.0, 0.5, 1.3, 0.45, 0.0, 700, 9000), (W + "bite_flesh_0%d" % m, 0.02, 0.2, 0.75, 0.9, 0.0, 60, 3000)]
                   for n, m in (("01", 1), ("07", 2), ("15", 3))], 0.55, 0.0),
    "shield_block": ([[(P + n, 0.0, 0.5, 0.92, 0.9, 0.0, 300, 9000), (D + "wood_%s" % w, 0.0, 0.25, 0.7, 0.8, 0.0, 60, 2500)]
                      for n, w in (("03", "06"), ("08", "10"), ("16", "14"))], 0.6, 0.0),
    "bow_draw": ([[(C + "work_saw_%s" % n, 0.0, 0.9, 0.75, 1.0, 0.0, 200, 3500)] for n in ("06", "10")], 0.22, 0.0),
    "bow_shot": ([[(C + "work_tap_%s" % n, 0.0, 0.2, 0.7, 1.0, 0.0, 80, 5000), (A + "gust_02", s, 1.2, 5.5, 0.9, 0.02, 900, 9000)]
                  for n, s in (("02", 6.0), ("07", 8.0))], 0.45, 0.0),
    "war_horn": ([[(W + "howl_0%d" % n, 0.5, 1.5, 0.62, 1.0, 0.0, 90, 1400), (W + "howl_0%d" % n, 0.5, 1.5, 0.31, 0.8, 0.0, 50, 700)] for n in (1, 2)], 0.6, 0.18),
    # colpi pesanti: terra, ghiaccio, fuoco
    "slam_ground": ([[("rock_break_stones_settle", 0.0, 0.9, 0.62, 1.0, 0.0, 30, 3500), (D + "stone_%s" % n, 0.0, 0.7, 0.8, 0.5, 0.08, 100, 6000),
                      (C + "close_bag_15", 0.0, 0.4, 0.35, 1.3, 0.0, 25, 400)] for n in ("07", "10", "17")], 0.8, 0.1),
    "ice_crack": ([[(D + "stone_%s" % n, 0.0, 0.7, 1.55, 0.7, 0.0, 900, 12000), (P + p, 0.0, 0.4, 1.9, 0.5, 0.0, 1500, 14000)]
                   for n, p in (("07", "11"), ("17", "14"), ("10", "18"))], 0.45, 0.15),
    "ice_burst": ([[("rock_break_stones_settle", 0.0, 1.0, 1.25, 1.0, 0.0, 200, 12000), (D + "stone_07", 0.0, 0.8, 1.7, 0.6, 0.05, 1200, 14000),
                    (A + "gust_stone_01", 5.0, 1.4, 1.8, 0.7, 0.0, 100, 3000)]], 0.6, 0.2),
    "fire_burst": ([[(F + "bellows_0%d" % n, 0.0, 1.3, 0.8, 1.0, 0.0, 60, 5000), (F + "fire_loop", 2.0 + n, 1.4, 0.8, 0.9, 0.05, 80, 7000)] for n in (1, 2, 3)], 0.6, 0.0),
    # bestie grosse e re
    "bear_roar": ([[(W + "growl_0%d" % n, 0.05, 1.3, 0.62, 1.0, 0.0, 45, 2200), (W + "growl_0%d" % m, 0.1, 1.2, 0.45, 0.8, 0.04, 40, 1200)] for n, m in ((6, 1), (4, 6))], 0.65, 0.1),
    "bear_hurt": ([[(W + "growl_0%d" % n, 0.2, 0.45, 0.66, 1.0, 0.0, 50, 2200)] for n in (1, 3, 5)], 0.55, 0.0),
    "bear_death": ([[(W + "death_0%d" % n, 0.0, 2.2, 0.58, 1.0, 0.0, 45, 2000), (C + "close_bag_15", 0.0, 0.47, 0.4, 1.2, 1.0, 30, 900)] for n in (1, 3)], 0.6, 0.0),
    "king_roar": ([[(W + "growl_06", 0.0, 1.3, 0.42, 1.0, 0.0, 35, 1500), (W + "howl_0%d" % n, 0.6, 1.0, 0.4, 0.8, 0.1, 50, 900),
                    (A + "gust_stone_02", 5.0, 2.0, 0.8, 0.5, 0.0, 60, 1200)] for n in (1, 3)], 0.8, 0.35),
    "king_hurt": ([[(W + "growl_0%d" % n, 0.15, 0.35, 0.42, 1.0, 0.0, 40, 1300), (P + p, 0.0, 0.4, 0.9, 0.4, 0.0, 400, 7000)] for n, p in ((1, "05"), (3, "17"), (4, "22"))], 0.6, 0.15),
    "king_death": ([[(W + "death_02", 0.0, 1.9, 0.42, 1.0, 0.0, 35, 1100), ("rock_break_stones_settle", 0.0, 1.1, 0.5, 1.0, 1.5, 30, 3000),
                     (C + "close_bag_15", 0.0, 0.47, 0.3, 1.4, 1.5, 25, 500)]], 0.8, 0.3),
    "enemy_steps_heavy": ([[(C + "close_bag_%d" % b, 0.0, 0.3, 0.55, 1.0, 0.0, 30, 900), ("footstep_gravel_%d" % g, 0.0, 0.3, 0.8, 0.5, 0.0, 80, 3500)]
                           for b, g in ((15, 14), (28, 18), (35, 22), (37, 24))], 0.5, 0.0),
}


def read(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", SRC + name + ".ogg", "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def band(x, low, high):
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / RATE)
    gain = 1 / np.sqrt(1 + (low / np.maximum(f, 1e-3)) ** 6) / np.sqrt(1 + (f / high) ** 6)
    return np.fft.irfft(np.fft.rfft(x) * gain, n)


def layer(name, start, length, pitch, volume, delay, low, high):
    x = read(name)[int(start * RATE):int((start + length) * RATE)]
    if pitch < 0:
        x, pitch = x[::-1], -pitch
    x = np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)
    x = band(x, low, high)
    x /= max(np.abs(x).max(), 1e-6)
    fade_in, fade_out = int(0.012 * RATE), int(len(x) * 0.45)
    if name.startswith("ambience/amb_gust"):   # fruscio: sale e scende
        x *= np.sin(np.linspace(0, np.pi, len(x))) ** 2
    x[:fade_in] *= np.linspace(0, 1, fade_in)
    x[-fade_out:] *= np.linspace(1, 0, fade_out) ** 1.6
    return np.concatenate([np.zeros(int(delay * RATE)), x * volume])


def build(layers, peak, room):
    parts = [layer(*spec) for spec in layers]
    out = np.zeros(max(map(len, parts)) + (int(0.7 * RATE) if room else 0))
    for part in parts:
        out[:len(part)] += part
    if room:   # coda di stanza: echi radi e sempre più scuri
        dry = out.copy()
        for i, t in enumerate((0.047, 0.083, 0.131, 0.191, 0.27, 0.37, 0.5)):
            k = int(t * RATE)
            out[k:] += band(dry, 60, 3000 / (i + 1))[:-k] * room * 0.82 ** i
        tail = int(0.3 * RATE)
        out[-tail:] *= np.linspace(1, 0, tail)
    return out / np.abs(out).max() * peak


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (variants, peak, room) in SOUNDS.items():
        files = []
        for i, layers in enumerate(variants):
            path = "%s%s_%02d.ogg" % (OUT, name, i + 1)
            data = build(layers, peak, room).astype(np.float32).tobytes()
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3",
                            "-map_metadata", "-1", path], input=data, check=True)
            files.append(path)
        text = '[gd_resource type="AudioStreamRandomizer" format=3]\n\n'
        text += "".join('[ext_resource type="AudioStream" path="res://%s" id="%d"]\n' % (f, i + 1) for i, f in enumerate(files))
        text += "\n[resource]\nplayback_mode = 0\nrandom_pitch = 1.06\nrandom_volume_offset_db = 1.0\nstreams_count = %d\n" % len(files)
        text += "".join('stream_%d/stream = ExtResource("%d")\n' % (i, i + 1) for i in range(len(files)))
        open("%s%s.tres" % (RES, name), "w").write(text)
        print(name, len(files))


main()
