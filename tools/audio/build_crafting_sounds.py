# Suoni della schermata Crafting (docs/ui.md -> "Crafting: barra e suoni"). Serve ffmpeg nel PATH.
# Numeri = pezzi dell'ascolto in prova_crafting (scelti dall'utente: intaglio e martelli; borsa scelta qui).
# Uso: python tools/audio/build_crafting_sounds.py <cartella con le registrazioni> <cartella_uscita> [anteprima.ogg]
import subprocess, sys, os, numpy as np

src, out = sys.argv[1], sys.argv[2]
preview = sys.argv[3] if len(sys.argv) > 3 else None
sr = 44100
BAG = os.path.join(src, "freesound_community-bag_leather-67945.mp3")
WHITTLE = os.path.join(src, "481889__craigsmith__r22-41-whittle-wood-with-knife.wav")
HAMMER = os.path.join(src, "75307__moxobna__hammer_drop.wav")

# inizio del pezzo nell'ascolto (s); il taglio vero parte dall'attacco trovato qui dentro
OPEN = {1: 0.87, 17: 17.55, 21: 21.98, 25: 25.56}       # fruscio chiaro che cresce: la borsa si apre
CLOSE = {15: 15.73, 28: 28.31, 35: 35.13, 37: 36.85}    # colpo scuro e breve: la patta si chiude
WHITTLE_CUTS = {4: 2.41, 5: 2.82, 6: 3.26, 7: 3.73, 8: 4.33, 10: 5.37, 17: 11.44, 19: 12.81, 27: 18.18}
TAPS = {2: 2.93, 5: 6.52, 7: 9.63, 13: 20.72, 20: 31.05}   # martello posato leggero: colpetti durante il lavoro
DROPS = {4: 6.01, 12: 20.21, 21: 32.97}                   # martello posato pieno: fine della creazione
CLINK = 12.35                                            # martello 08: tocco chiaro, solo come strato


_clean = {}


def load(path, t, d):
    """Registrazione intera pulita una volta sola (rimbombo sotto 110 Hz, fruscio di fondo), poi il tratto [t, t+d]."""
    if path not in _clean:
        _clean[path] = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(sr),
            '-af', 'highpass=f=110,afftdn=nr=15:nf=-52', '-f', 'f32le', '-'], capture_output=True).stdout, np.float32)
    i = int(max(0, t) * sr)
    return _clean[path][i:i + int(d * sr)].copy()


def env_db(x, ms=5):
    hop = int(sr * ms / 1000); n = max(1, len(x) // hop)
    return 20 * np.log10(np.sqrt(np.mean(x[:n * hop].reshape(n, hop) ** 2, 1)) + 1e-9), hop


def cut(path, t, d, search=0.8):
    """Dal primo punto entro 25 dB dal picco (meno 10 ms), lungo d: tutti i pezzi partono sull'attacco."""
    x = load(path, t, search + d)
    db, hop = env_db(x[:int(search * sr)])
    start = max(0, np.nonzero(db > db.max() - 25)[0][0] * hop - int(0.01 * sr))
    return x[start:start + int(d * sr)]


def gate(x, below=36.0, knee=12.0):
    """Espansore morbido: sotto (picco - below) dB il fruscio rimasto scende a zero, con 30 ms di rilascio."""
    db, hop = env_db(x)
    g = np.clip((db - (db.max() - below)) / knee + 1, 0, 1)
    for i in range(1, len(g)):                      # rilascio lento, attacco subito
        g[i] = max(g[i], g[i - 1] * 0.85)
    return x * np.pad(np.repeat(g, hop), (0, len(x)), mode='edge')[:len(x)]


def shape(x, fade_out):
    x = x.copy(); fi = int(0.004 * sr); fo = int(fade_out * sr)
    x[:fi] *= np.linspace(0, 1, fi); x[-fo:] *= np.linspace(1, 0, fo)
    return x


def level(x, rms_db, peak_db=-1.5):
    """Livello sulla parte attiva (100 ms più forti): ebur128 non va sotto 0,4 s (asset-sfx, Problemi noti)."""
    w = int(0.1 * sr); e = np.convolve(x ** 2, np.ones(w) / w, 'valid')
    g = 10 ** (rms_db / 20) / np.sqrt(e.max() + 1e-12)
    return x * min(g, 10 ** (peak_db / 20) / (np.abs(x).max() + 1e-9))


def mix(*layers):
    """layers: (segnale, inizio s, guadagno dB); un inizio negativo sposta avanti tutti gli strati"""
    t0 = min(t for _, t, _ in layers)
    n = max(int((t - t0) * sr) + len(s) for s, t, _ in layers); y = np.zeros(n, np.float32)
    for s, t, g in layers:
        i = int((t - t0) * sr); y[i:i + len(s)] += s * 10 ** (g / 20)
    return y


def peak_time(x):
    return np.abs(x).argmax() / sr


def save(x, name):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(sr), '-ac', '1', '-i', '-', '-c:a', 'libvorbis',
        '-q:a', '6', os.path.join(out, name)], input=x.astype(np.float32).tobytes(), check=True)
    print(name, f'{len(x) / sr:.2f}s')


os.makedirs(out, exist_ok=True)
clink = shape(gate(cut(HAMMER, CLINK, 0.4)), 0.15)

# Apertura: fruscio della borsa; nella 01 e nella 25 un tintinnio lontano di attrezzi dentro
for k, t in OPEN.items():
    x = shape(gate(cut(BAG, t, 0.65)), 0.2)
    if k in (1, 25):
        x = mix((x, 0, 0), (clink, 0.12, -20))
    save(level(shape(x, 0.2), -20), f'craft_open_bag_{k:02d}.ogg')

# Chiusura: colpo scuro e corto, più basso di un semitono così si distingue dall'apertura
for k, t in CLOSE.items():
    x = shape(gate(cut(BAG, t, 0.45)), 0.15)
    x = np.interp(np.arange(0, len(x), 2 ** (-1 / 12)), np.arange(len(x)), x).astype(np.float32)
    save(level(x, -20), f'craft_close_bag_{k:02d}.ogg')

# Lavoro: passate di coltello e colpetti di martello, suonati a caso dal pannello
whittle = {}
for k, t in WHITTLE_CUTS.items():
    whittle[k] = level(shape(gate(cut(WHITTLE, t, 0.42)), 0.18), -22)
    save(whittle[k], f'craft_work_whittle_{k:02d}.ogg')
taps = {}
for k, t in TAPS.items():
    taps[k] = level(shape(gate(cut(HAMMER, t, 0.35)), 0.15), -22)
    save(taps[k], f'craft_work_tap_{k:02d}.ogg')

# Fine: ultimo gesto + attrezzo posato sul banco, picchi allineati (lo strato «fantasy» arriverà a parte)
drops = {k: shape(gate(cut(HAMMER, t, 0.75)), 0.25) for k, t in DROPS.items()}
done = [
    mix((whittle[7], 0, 0), (drops[21], 0.16 + peak_time(whittle[7]) - peak_time(drops[21]), 2)),
    mix((taps[13], 0, -4), (drops[4], 0.14 + peak_time(taps[13]) - peak_time(drops[4]), 2)),
    mix((drops[12], 0, 0), (clink, max(0, peak_time(drops[12]) + 0.05), -10)),
]
for i, x in enumerate(done, 1):
    save(level(shape(x, 0.25), -16), f'craft_done_{i:02d}.ogg')

# Anteprima per l'ascolto: apertura, 2,5 s di lavoro come lo suona il pannello, fine, chiusura
if preview:
    rng = np.random.default_rng(5)
    W = list(whittle.values()); T = list(taps.values())
    layers = [(level(shape(gate(cut(BAG, OPEN[1], 0.65)), 0.2), -20), 0.0, 0)]
    t, beat = 1.0, 0
    while t < 1.0 + 2.5:
        layers.append((W[rng.integers(len(W))], t, rng.uniform(-2, 0)))
        if beat % 3 == 2:
            layers.append((T[rng.integers(len(T))], t + rng.uniform(0.08, 0.14), -9))
        t += rng.uniform(0.30, 0.42); beat += 1
    layers.append((level(shape(done[0], 0.25), -16), 3.55, 0))
    layers.append((level(shape(gate(cut(BAG, CLOSE[28], 0.45)), 0.15), -20), 5.2, 0))
    os.makedirs(os.path.dirname(preview), exist_ok=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(sr), '-ac', '1', '-i', '-', '-c:a', 'libvorbis',
        '-q:a', '6', preview], input=mix(*layers).astype(np.float32).tobytes(), check=True)
    print('anteprima', preview)
