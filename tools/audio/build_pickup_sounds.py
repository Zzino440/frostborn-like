# Suono della raccolta a mano: lo strato del materiale (la mano stacca ramo o sasso da terra), che suona come
# `hit_sound` della scena del raccoglibile (docs/gameplay.md -> "Raccolta a mano"). Gli altri strati (terreno, corpo,
# borsa) li aggiunge il gioco, così valgono per ogni mappa. Serve ffmpeg nel PATH.
# Numeri dei candidati di export_pickup_candidates.py (cartella prova_raccolta) scelti dall'utente:
# ramo 11, 12, 13, 14, 15 (legnetto spezzato, rametti secchi), sasso 2, 4, 8 (sasso nel terriccio, ghiaia bagnata).
# Sotto ognuno, a -8/-6 dB, un altro dei pezzi scelti: rametti sotto lo spezzato, ghiaia sotto il sasso.
# Uso: python tools/audio/build_pickup_sounds.py <prova_raccolta> <cartella sorgenti> <uscita>
import subprocess, sys, os, numpy as np

cand, src, out = sys.argv[1:4]
SR = 44100
KENNEY = os.path.join(src, "kenney_impact-sounds", "Audio")
DARK = os.path.join(src, "free sounds", "Darkworld Audio - Survival Effects [Free]")
DIRS = ["Clothing", "Equipment", "Environment", "Tools", "Footsteps", "Destruction"]
_cache = {}


def find(name):
    if name.endswith(".ogg"):
        return os.path.join(KENNEY, name)
    for d in DIRS:
        p = os.path.join(DARK, d, name)
        if os.path.exists(p):
            return p
    raise FileNotFoundError(name)


def load(path):
    if path not in _cache:
        _cache[path] = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR),
            "-f", "f32le", "-"], capture_output=True).stdout, np.float32)
    return _cache[path]


def sources(family):
    rows = [l.split("\t") for l in open(os.path.join(cand, family, "_sorgenti.txt"), encoding="utf-8").read().split("\n") if l]
    return {int(r[0]): (r[1], float(r[2]), float(r[3])) for r in rows}


def piece(family, n, length, lead=0.03):
    """Candidato n della famiglia, rifatto dalla registrazione: parte `lead` s prima del primo colpo forte del suo tratto."""
    name, start, win = sources(family)[n]
    x = load(find(name))
    a, b = int(start * SR), int((start + win) * SR)
    hop = int(0.005 * SR); seg = x[a:b]; n = len(seg) // hop
    db = 20 * np.log10(np.sqrt(np.mean(seg[:n * hop].reshape(n, hop) ** 2, 1)) + 1e-9)
    peak = a + int(np.argmax(db > db.max() - 8)) * hop      # il primo colpo forte, non per forza il più forte
    s = max(0, peak - int(lead * SR))
    return x[s:s + int(length * SR)].copy()


def shape(x, fade_out):
    x = x.copy(); fi = int(0.004 * SR); fo = min(int(fade_out * SR), len(x) // 2)
    x[:fi] *= np.linspace(0, 1, fi); x[-fo:] *= np.linspace(1, 0, fo)
    return x


def mix(base, layer, db, delay=0.0):
    """layer sotto base a `db` dB, dopo `delay` s (livelli presi a pari RMS)."""
    layer = layer / (np.sqrt(np.mean(layer ** 2)) + 1e-9) * np.sqrt(np.mean(base ** 2)) * 10 ** (db / 20)
    d = int(delay * SR); n = max(len(base), d + len(layer))
    y = np.zeros(n, np.float32); y[:len(base)] += base; y[d:d + len(layer)] += layer
    return y


def write(x, path, rms_db):
    x = x * (10 ** (rms_db / 20) / (np.sqrt(np.mean(x ** 2)) + 1e-9))
    pk = np.abs(x).max()
    if pk > 0.89:
        x *= 0.89 / pk
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", path], input=x.astype(np.float32).tobytes(), check=True)
    print(os.path.basename(path), f"{len(x) / SR:.2f}s")



LEVEL = -24.0   # più piano di un colpo d'attrezzo (-16 LUFS): è un gesto leggero
os.makedirs(out, exist_ok=True)
R, S = "a_ramo", "b_sasso"
for i, (n, under) in enumerate([(12, 11), (13, 7), (14, 11), (15, 7), (11, 14)], 1):
    write(shape(mix(piece(R, n, 0.4, 0.02), piece(R, under, 0.3, 0.02), -8), 0.15), f"{out}/pickup_branch_{i:02d}.ogg", LEVEL)
for i, (n, under) in enumerate([(2, 8), (4, 8), (8, 2)], 1):
    write(shape(mix(piece(S, n, 0.4, 0.02), piece(S, under, 0.3, 0.02), -6), 0.15), f"{out}/pickup_stone_{i:02d}.ogg", LEVEL)
