"""Musica di tamburi, corni e voci tenute: tumulo, re, titolo. Nessuna melodia che finge una canzone.

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_drum_music.py [barrow|king|title]
Uscita: assets/audio/music/{barrow,king,title}/ (OGG 48 kHz stereo, q6) con il .txt accanto, come gli altri brani.
Tutto in RE da registrazioni CC0 di strumenti veri: tamburo a cornice (696751, intonato a RE con +2,6 semitoni), violoncello,
viola, corno vichingo, corno di bosco, tuba, canto di gola, ciotola, lira dell'età del ferro. I colpi non cadono mai
perfetti sul tempo (±8 ms, ±1,5 dB) e non si ripete mai due volte di fila lo stesso.
Il re ha due intensità, calm e rage: stesso tempo (96 battiti al minuto), stessa lunghezza al campione (40 battute, 100 s),
così si possono suonare insieme e sfumare l'una nell'altra (music_king_a_v01.tres, AudioStreamSynchronized).
"""
import sys

from sound_kit import *

ONLY = sys.argv[1:]
MUSIC = ROOT / "assets/audio/music"
rng = np.random.default_rng(1012)
L = lambda x, db=-20.0: level(x, db)
hp = "highpass=f=45"


def st_to(have, want):
    return 12 * np.log2(want / have)


# --- strumenti --------------------------------------------------------------------------------------------------------
LOW = [L(fade(rec(696751, a, 1.02, 2.6), 0.001, 0.35)) for a in (4.15, 7.13, 10.14, 13.16, 16.14, 19.15, 22.15, 31.14, 37.11, 43.13, 52.17, 58.15)]
TAK = [L(fade(rec(696751, a, 0.5, 2.6, af="highpass=f=90"), 0.001, 0.25)) for a in (2.29, 3.42, 6.40, 9.37, 12.38, 15.40, 18.39, 21.38, 27.37, 29.65, 33.37, 39.39)]
THUD = [L(fade(rec(518943, a, 0.4, -3, af="bass=g=5:f=80"), 0.001, 0.2)) for a in (1.95, 4.63, 6.10, 8.61, 18.24)]
_last = {}


def pick(name, bank_):
    """Un colpo a caso, mai lo stesso due volte di fila."""
    i = int(rng.integers(len(bank_)))
    if i == _last.get(name):
        i = (i + 1) % len(bank_)
    _last[name] = i
    return bank_[i]


def pan(x, p=0.0):
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], 1).astype(np.float32) * 1.2


class Bus:
    def __init__(self, seconds):
        self.x = np.zeros((int(seconds * SR), 2), np.float32)

    def put(self, x, t, db=0.0, p=0.0, human=True):
        if human:
            t += rng.normal(0, 0.008)
            db += rng.normal(0, 1.0)
        a = max(0, int(t * SR))
        y = pan(x, p) if x.ndim == 1 else x
        y = y[:max(0, len(self.x) - a)]
        self.x[a:a + len(y)] += y * gain(db)

    def wet(self, name, db):
        return room(self.x, name, db, keep_tail=False)


def drone(sid, a, d, st, seconds, af=hp, xf=2.5):
    """Nota tenuta lunga quanto serve: la registrazione in cerchio, i due canali presi in punti diversi."""
    y = loop(rec(sid, a, d, st, af=af), xf)
    n = int(seconds * SR)
    left = np.tile(y, n // len(y) + 2)
    return np.stack([left[:n], left[len(y) // 3:len(y) // 3 + n]], 1)


cello = lambda want, s: L(drone(48028, 1.0, 11.5, st_to(97.8, want), s))
viola = lambda want, s: L(drone(191344, 3.0, 50.0, st_to(259.2, want), s, "highpass=f=60,lowpass=f=1800"))
throat = lambda a, d, i=0.4, o=0.9, st=1.07: L(fade(rec(732443, a, d, st, af="highpass=f=55"), i, o))
cave = lambda a, d, i=0.3, o=0.7: L(fade(rec(816640, a, d, -5, af="highpass=f=60"), i, o))
horn = lambda d, st=0.0, i=0.12, o=0.9, dark=2200: L(fade(rec(704440, 0.6, d, st, af=f"lowpass=f={dark}"), i, o))
mellow = lambda d, st=0.0, i=0.1, o=0.8: L(fade(rec(373269, 0.05, d, st, af="lowpass=f=1500"), i, o))
tuba = lambda d, st=-3.0, i=0.05, o=0.7: L(fade(rec(374271, 0.05, d, st, af="lowpass=f=1300"), i, o))
stab = lambda st=-5.0: L(fade(rec(374943, 0.08, 0.7, st, af="lowpass=f=3200"), 0.004, 0.35))
timp = lambda st=-2.0, d=2.6: L(fade(rec(373935, 0.0, d, st), 0.001, 1.6))
bowl = lambda d=8.0: L(fade(rec(616335, 0.0, d, -0.98), 0.005, d * 0.6))
sub = lambda: L(fade(rec(856174, 0.5, 1.4), 0.02, 0.9))


def swell(x, t_in, t_out):
    return fade(x, t_in, t_out)


# --- finitura ---------------------------------------------------------------------------------------------------------

def measure(x):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-af", "ebur128", "-f", "null", "-"],
                       input=x.astype(np.float32).tobytes(), capture_output=True)
    return float(re.findall(rb"I:\s+(-?[\d.]+) LUFS", r.stderr)[-1])


def master(x, path, lufs, circle=False, text=""):
    """Livello d'insieme `lufs`, picco -1,5 dB; in cerchio il limitatore gira due volte così la giunta non si sente."""
    for _ in range(3):
        x = x * gain(lufs - measure(x))
        y = np.concatenate([x, x]) if circle else x
        y = fx(y, "alimiter=limit=0.80:attack=6:release=120:level=0")
        x = y[len(x):2 * len(x)] if circle else y[:len(x)]
    path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-ar", "48000", "-c:a", "libvorbis", "-q:a", "6",
                    "-map_metadata", "-1", str(path)], input=x.astype(np.float32).tobytes(), check=True)
    print(f"{path.name:34s} {len(x) / SR:7.2f} s  {measure(x):6.1f} LUFS  picco {20 * np.log10(np.abs(x).max()):5.1f}  {path.stat().st_size // 1024} KB")
    return x


def note(path, title, how):
    import sound_kit as k
    lines = [title, "", how.strip(), "", "Montaggio: tools/audio/build_drum_music.py (2026-12-22). Da ascoltare: misurato, non ancora sentito.",
             "Sorgenti (anteprime -hq.ogg di Freesound, tutte Creative Commons 0, licenza ricontrollata sulla pagina):"]
    for sid in k._used:
        d = json.loads((SRC / sid / "info.json").read_text())
        lines.append(f'  "{d["title"]}" di {d["user"]} - https://freesound.org/s/{sid}/')
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


# --- brani ------------------------------------------------------------------------------------------------------------

def barrow():
    """3 min 24 s: note tenute che salgono e muoiono, un tamburo lontano, silenzi lunghi."""
    n = 204.0
    D2, A2, C2, D3 = 73.42, 110.0, 65.41, 146.83
    tone, far, voice = Bus(n), Bus(n), Bus(n)
    # quattro respiri con dentro il silenzio: fra l'uno e l'altro resta solo l'aria della cripta
    for t, d, notes in ((4, 34, ((D2, 0),)), (48, 38, ((D2, 0), (A2, -7))), (98, 44, ((C2, 0), (D3, -10))), (120, 34, ((D2, 0), (A2, -6))), (166, 30, ((D2, 0),))):
        for want, db in notes:
            tone.put(swell(cello(want, d), 9.0, 12.0), t, db - 4, human=False)
        tone.put(swell(viola(D3, d - 8), 10.0, 12.0), t + 5, -17, human=False)
    t = 9.0
    while t < 92:                                              # colpi lontani, mai regolari; a volte due
        far.put(pick("low", LOW), t, 0, rng.uniform(-0.5, 0.5))
        if rng.random() < 0.4:
            far.put(pick("low", LOW), t + 0.62, -6, rng.uniform(-0.5, 0.5))
        t += rng.uniform(8.0, 14.5)
    for k in range(11):                                        # qualcosa si muove là sotto: passo lento, ogni 3,2 s
        t = 104.0 + 3.2 * k
        far.put(pick("low", LOW), t, -4 + 0.25 * k, 0.0)
        far.put(pick("tak", TAK), t + 1.6, -12 + 0.3 * k, 0.35)
        if k % 4 == 3:
            far.put(pick("low", LOW), t + 2.4, -4, -0.3)
    far.put(timp(-2, 3.6), 139.2, -2)
    t = 156.0                                                  # dopo il colpo, quasi nulla
    while t < 190:
        far.put(pick("low", LOW), t, -2, rng.uniform(-0.5, 0.5))
        t += rng.uniform(10.0, 15.0)
    for t, a, d in ((26.0, 9.9, 4.6), (74.0, 21.4, 1.8), (77.0, 23.7, 1.3), (128.0, 9.9, 4.8), (176.0, 30.5, 2.3)):
        voice.put(cave(a, d), t, -8, rng.uniform(-0.4, 0.4))
    voice.put(throat(5.0, 6.0, 2.0, 2.5), 112.0, -9)
    for t in (40.0, 92.0, 150.0):
        voice.put(bowl(9.0), t, -13, 0.25)
    voice.put(horn(4.0, -12, 1.2, 2.0, 900), 130.0, -9, -0.2)
    # il fondo a 73 Hz sul telefono non c'è: archi meno gonfi sotto e più presenti attorno ai 500 Hz
    strings = fx(warm(tone.wet("sala", -6), 1.6), "bass=g=-7:f=130,equalizer=f=520:t=q:w=0.7:g=5") * gain(4)
    x = strings + fx(warm(far.wet("sala", 1), 1.2), "lowpass=f=2400") * gain(1) + voice.wet("sala", 0) * gain(2)
    f = MUSIC / "barrow/music_barrow_a_v01.ogg"
    master(fade(x, 2.0, 6.0), f, -18.5)
    note(f.with_suffix(".txt"), "Sottofondo dei tumuli (3 min 24 s)", """
Violoncello e viola tenuti su RE con la quinta, che salgono e muoiono; un tamburo a cornice lontano; canto di gola che risponde
dalla pietra; un corno grave una volta sola. Silenzi lunghi: li riempie il letto barrow_bed. A 1:44 il tamburo si mette al passo
(ogni 3,2 s) fino a un colpo di timpano a 2:19, poi quasi niente. -18,5 LUFS (più piano degli altri brani: è rado), picco -1,5 dB.""")


BPM = 96.0
STEP = 60.0 / BPM / 4                                          # sedicesimo
BAR = STEP * 16
BARS = 40


def king():
    n = BAR * BARS
    tail = 6.0
    D2, A2 = 73.42, 110.0

    def pattern(bus, bank_name, bank_, hits, db, p=0.0, bars=range(BARS)):
        for b in bars:
            for step, vel in hits[b % len(hits)]:
                bus.put(pick(bank_name, bank_), b * BAR + step * STEP + 0.012, db + vel, p)

    def close(bus_mix):
        """La coda oltre l'ultima battuta torna sulla prima: cerchio senza giunta."""
        m = int(round(n * SR))
        y = bus_mix[:m].copy()
        k = len(bus_mix) - m
        y[:k] += bus_mix[m:]
        return y

    # --- calmo: ti gira attorno
    drums, tone = Bus(n + tail), Bus(n + tail)
    low = [[(0, 0), (6, -5), (10, -3)], [(0, 0), (3, -8), (6, -5), (10, -2)], [(0, 0), (6, -5), (10, -3)], [(0, 0), (6, -4), (8, -6), (10, -4), (12, -3), (14, -1)]]
    tak = [[(4, -3), (12, -2)], [(4, -3), (12, -2), (14, -6), (15, -5)], [(4, -3), (12, -2)], [(4, -3), (13, -5), (15, -3)]]
    pattern(drums, "low", LOW, low, 0)
    pattern(drums, "tak", TAK, tak, -8, 0.3)
    for b in range(0, BARS, 4):
        drums.put(timp(), b * BAR + 0.012, -3)
    circle = lambda x: np.concatenate([x[:int(n * SR)], np.zeros((int(tail * SR), 2), np.float32)])
    hold = cello(D2, n + 4)
    tone.x += circle(loop(hold, 4.0)[:int(n * SR)]) * gain(-9)
    for b in (4, 20):
        tone.put(throat(1.0, 9.0, 0.8, 1.6), b * BAR, -7, human=False)
    for b in (12, 28):
        tone.put(throat(6.0, 8.3, 0.8, 1.6), b * BAR, -7, human=False)
    for b, st in ((8, -12), (16, -12), (24, -12), (32, -17), (36, -12)):
        tone.put(horn(2.6, st, 0.25, 1.4, 1300), b * BAR, -7, -0.2, human=False)
        tone.put(mellow(3.0, st + 12, 0.25, 1.4), b * BAR, -8, 0.2, human=False)
    calm = close(warm(drums.wet("sala", -10), 0.9) + warm(tone.wet("sala", -7), 0.5))

    # --- furia: lo stesso passo, ma addosso
    drums, brass, men = Bus(n + tail), Bus(n + tail), Bus(n + tail)
    low = [[(0, 0), (3, -4), (6, -2), (8, -3), (11, -4), (14, -2)], [(0, 0), (3, -4), (6, -2), (8, -3), (10, -4), (12, -2), (14, -1)],
           [(0, 0), (3, -4), (6, -2), (8, -3), (11, -4), (14, -2)], [(0, 0), (2, -5), (4, -3), (6, -3), (8, -2), (10, -2), (12, -1), (13, -4), (14, 0), (15, -2)]]
    tak = [[(2, -7), (4, 0), (5, -8), (7, -6), (10, -6), (12, 0), (13, -8), (15, -5)], [(2, -7), (4, 0), (5, -8), (7, -6), (9, -7), (12, 0), (13, -6), (15, -4)]]
    big = [[(0, 0), (6, -3), (8, -2), (14, -3)], [(0, 0), (6, -3), (10, -3), (14, -2)]]
    pattern(drums, "low", LOW, low, 0)
    pattern(drums, "tak", TAK, tak, -7, 0.3)
    pattern(drums, "thud", THUD, big, -1, -0.2)
    shield = [L(fade(rec(545557, a, 0.3, -2), 0.001, 0.15)) for a in (3.06, 5.53, 0.63)]
    pattern(drums, "shield", shield, [[(4, 0), (12, 0)]], -11, 0.45, range(16, BARS))       # scudi battuti dalla metà in poi
    for b in range(0, BARS, 2):
        drums.put(timp(), b * BAR + 0.012, -1)
        drums.put(sub(), b * BAR + 0.012, -10)
    brass.x += circle(loop(hold, 4.0)[:int(n * SR)]) * gain(-10)
    for b in range(0, BARS, 4):                                                               # corni bassi a colpi: RE, RE, DO, RE
        for bar, step, st, db in ((0, 0, -5, 0), (0, 6, -5, -4), (1, 10, -5, -2), (2, 0, -5, 0), (2, 6, -7, -3), (3, 0, -7, 0), (3, 8, -5, -1), (3, 12, -5, 0)):
            brass.put(stab(st), (b + bar) * BAR + step * STEP + 0.01, db - 3, -0.25)
            brass.put(tuba(0.9, st + 2, 0.02, 0.5), (b + bar) * BAR + step * STEP, db - 2, 0.2)
    for b in (7, 15, 23, 31, 39):                                                             # chiamata di guerra
        brass.put(horn(1.5, -5, 0.05, 0.6, 3200), b * BAR, -4, -0.3, human=False)
        brass.put(horn(2.6, 0, 0.05, 1.2, 3600), b * BAR + 6 * STEP, -2, -0.3, human=False)
    for b in (4, 20):
        brass.put(throat(1.0, 9.0, 0.3, 1.2), b * BAR, -3, human=False)
    shouts = [(770124, 2.03, 0.36, -2), (770124, 3.05, 0.4, -4), (511023, 9.04, 0.36, -3), (511023, 16.65, 0.36, -2), (719511, 0.69, 0.36, -4), (643670, 11.77, 0.36, -3)]
    hey = [L(fade(rec(s, a, d, st), 0.004, 0.12)) for s, a, d, st in shouts]
    for b in range(3, BARS, 4):                                                               # uomini che gridano insieme sul quarto giro
        for step, db in ((12, 0), (14, 2)) if b % 8 == 7 else ((12, 0),):
            for k, v in enumerate(hey):
                men.put(v, b * BAR + step * STEP + rng.uniform(0, 0.03), db - 9, (k - 2.5) / 3)
    rage = close(warm(drums.wet("sala", -11), 0.7) + brass.wet("sala", -9) + men.wet("sala", -5))
    print("battute", BARS, "campioni", len(calm), len(rage))
    for x, name, lufs in ((calm, "calm", -17.5), (rage, "rage", -14.5)):
        master(x, MUSIC / f"king/music_king_a_v01_{name}.ogg", lufs, circle=True)
    note(MUSIC / "king/music_king_a_v01.txt", "Lotta col re (100 s in cerchio, due intensità)", """
music_king_a_v01_calm: tamburo a cornice e timpano, violoncello su RE, canto di gola, corni gravi ogni otto battute. -17,5 LUFS.
music_king_a_v01_rage: stesso passo con tamburi fitti, scudi battuti (dalla battuta 17), colpi di tromboni e tuba (RE, RE, DO, RE),
chiamata di corno ogni otto battute, uomini che gridano insieme. -14,5 LUFS.
96 battiti al minuto, 40 battute di 2,5 s, stessa lunghezza al campione: music_king_a_v01.tres le tiene insieme
(AudioStreamSynchronized: 0 = calm, 1 = rage) e si sfuma da una all'altra senza perdere il tempo. Picco -1,5 dB.""")


def title():
    """2 min: vento, violoncello, un tamburo, la lira a note sole."""
    n = 120.0
    notes = {"D3": (14.62, 159.5, 146.83), "F3": (13.08, 202.9, 174.61), "G3": (13.08, 202.9, 196.0), "A3": (12.35, 216.0, 220.0), "C4": (11.64, 241.9, 261.63),
             "D4": (10.24, 319.0, 293.66), "F4": (9.51, 364.4, 349.23), "A4": (8.17, 432.0, 440.0)}
    lyre = {k: L(fade(rec(191883, a, 0.68, st_to(h, w), af="highpass=f=90"), 0.002, 0.3)) for k, (a, h, w) in notes.items()}
    tone, far, pluck = Bus(n), Bus(n), Bus(n)
    wind = np.stack([rec(852822, a, 122.0 if a == 0 else 118.0, -1, af="highpass=f=140,lowpass=f=1600")[:int(n * SR)] for a in (0, 3)], 1)
    m = np.arange(len(wind))[:, None] / SR
    tone.x[:len(wind)] += L(wind) * gain(-13) * (0.7 + 0.45 * np.sin(2 * np.pi * m / 40.0 - 1.2)).astype(np.float32)
    for t, d, want, db in ((2, 40, 73.42, -5), (36, 34, 73.42, -4), (36, 34, 110.0, -11), (64, 26, 65.41, -4), (84, 34, 73.42, -4), (84, 32, 110.0, -10)):
        tone.put(swell(cello(want, d), 7.0, 9.0), t, db, human=False)
    tone.put(swell(viola(146.83, 60), 12.0, 14.0), 34, -16, human=False)
    for k, t in enumerate(np.arange(8.0, 112.0, 10.0)):
        far.put(pick("low", LOW), t, -1, 0.0)
        far.put(pick("low", LOW), t + 0.94, -7, 0.2)
        if k % 3 == 2:
            far.put(pick("tak", TAK), t + 5.0, -13, 0.4)
    phrases = ((16.0, "D3 A3 D4"), (28.0, "A3 G3 F3 D3"), (41.0, "D3 A3 C4 A3"), (54.0, "D4 C4 A3 G3 D3"), (68.0, "C4 G3 F3"), (81.0, "D3 A3 D4 F4"), (94.0, "D4 C4 A3 D3"), (107.0, "A3 D3"))
    for t, line in phrases:
        for k, name in enumerate(line.split()):
            pluck.put(lyre[name], t, -2 if k == 0 else -4, -0.15 + 0.1 * (k % 3))
            t += (1.25, 1.88, 1.25, 2.5, 1.25)[k % 5]
    tone.put(horn(4.2, -12, 1.2, 2.2, 1000), 60.0, -7, -0.3, human=False)
    tone.put(horn(4.2, -5, 1.4, 2.4, 900), 100.0, -10, 0.3, human=False)
    x = warm(tone.wet("sala", -9), 0.5) + fx(warm(far.wet("sala", -4), 0.8), "lowpass=f=3200") + pluck.wet("sala", -5) * gain(1)
    f = MUSIC / "title/music_title_a_v01.ogg"
    master(fade(x, 1.5, 6.0), f, -16)
    note(f.with_suffix(".txt"), "Schermata del titolo (2 min)", """
Vento basso, violoncello tenuto su RE, un tamburo ogni dieci secondi, la lira dell'età del ferro a note sole (re, fa, sol, la, do),
due richiami di corno da lontano. -16 LUFS, picco -1,5 dB. Si può ripetere: comincia e finisce nel silenzio.""")


for part in (king, title, barrow):
    if not ONLY or part.__name__ in ONLY:
        import sound_kit
        sound_kit._used[:] = ["696751"]
        part()
