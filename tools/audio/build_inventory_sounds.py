# Suoni dello Zaino (docs/ui.md -> "Suoni dello Zaino"). Serve ffmpeg nel PATH.
# I numeri sono i candidati di export_inventory_candidates.py (cartella prova_inventario), scelti a orecchio
# dall'utente: materiali = colpi morbidi 01-05, vestiti 1,2,3,4,7,9,10,13,17,19,20, armatura = catena 1,2,3 e
# armadietto 10 mescolati ai vestiti, rifiuto 6,7,8. Attrezzi lasciati scegliere: legno 01-05 + martello per posare,
# asse 06-08 + metallo leggero 15-17 per impugnare.
# Ogni pezzo si ritaglia dalla registrazione originale (sorgente e inizio in _sorgenti.txt) facendolo partire
# 30 ms prima del picco: così il suono arriva insieme all'oggetto nello slot.
# Uso: python tools/audio/build_inventory_sounds.py <prova_inventario> <cartella sorgenti> <uscita_kenney> <uscita_darkworld>
import subprocess, sys, os, numpy as np

cand, src, out_k, out_d = sys.argv[1:5]
SR = 44100
KENNEY = os.path.join(src, "kenney_impact-sounds", "Audio")
DARK = os.path.join(src, "free sounds", "Darkworld Audio - Survival Effects [Free]")
DIRS = ["Clothing", "Equipment", "Environment", "Tools", "Footsteps"]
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


PLACE, EQUIP = -26.0, -23.0     # impugnare e indossare 3 dB sopra lo spostare; bassi perché il tetto del picco
                                # (-1 dB) non scatti sui pezzi con crest alto, il volume lo dà ItemSound (-4 dB)
os.makedirs(out_k, exist_ok=True); os.makedirs(out_d, exist_ok=True)
M, T, C, A, R = "a_materiali", "b_attrezzi", "c_vestiti", "d_armatura", "e_rifiuto"

# Materiali: colpo morbido + filo di borsa (vestiti 13) a -12 dB, se no sotto i 200 Hz il telefono non lo fa sentire.
for i, n in enumerate([1, 2, 3, 4, 5], 1):
    write(shape(mix(piece(M, n, 0.25, 0.01), shape(piece(C, 13, 0.2), 0.1), -12), 0.1), f"{out_d}/inv_material_place_{i:02d}.ogg", PLACE)

# Attrezzi: posare = legno + martello a -12 dB (la testa di ferro); impugnare = asse + metallo leggero a -6 dB, 20 ms dopo.
for i, (n, h) in enumerate([(1, 9), (2, 10), (3, 11), (4, 9), (5, 10)], 1):
    write(shape(mix(piece(T, n, 0.3, 0.01), piece(T, h, 0.15, 0.01), -12), 0.12), f"{out_d}/inv_tool_place_{i:02d}.ogg", PLACE)
for i, (n, m) in enumerate([(6, 15), (7, 16), (8, 17)], 1):
    write(shape(mix(piece(T, n, 0.35, 0.01), piece(T, m, 0.2, 0.01), -6, 0.02), 0.15), f"{out_k}/inv_tool_equip_{i:02d}.ogg", EQUIP)

# Vestiti: posare = i pezzi con l'attacco netto, corti; indossare = i più pieni, più lunghi (il 20, preferito, in tutti e due).
CLOTH_PLACE = [2, 4, 10, 13, 20]
CLOTH_EQUIP = [1, 3, 7, 9, 17, 19, 20]
LEAD = {20: 0.18}   # il 20 è a fine registrazione: tiene il fruscio che precede il colpo, come nel candidato ascoltato
for i, n in enumerate(CLOTH_PLACE, 1):
    write(shape(piece(C, n, 0.35, LEAD.get(n, 0.03)), 0.15), f"{out_d}/inv_cloth_place_{i:02d}.ogg", PLACE)
for i, n in enumerate(CLOTH_EQUIP, 1):
    write(shape(piece(C, n, 0.5, LEAD.get(n, 0.06)), 0.2), f"{out_d}/inv_cloth_equip_{i:02d}.ogg", EQUIP)

# Armatura: stoffa + catena a -3 dB per posare; per indossare stoffa piena + catena + armadietto (10) a -8 dB, 40 ms dopo.
for i, (c, a) in enumerate([(2, 3), (4, 2), (13, 1)], 1):
    write(shape(mix(piece(C, c, 0.35), piece(A, a, 0.4), -3), 0.15), f"{out_d}/inv_metal_place_{i:02d}.ogg", PLACE)
for i, (c, a) in enumerate([(17, 1), (19, 2), (20, 3)], 1):
    x = mix(piece(C, c, 0.5, 0.06), piece(A, a, 0.5, 0.03), -2, 0.03)
    write(shape(mix(x, piece(A, 10, 0.3), -8, 0.04), 0.2), f"{out_d}/inv_metal_equip_{i:02d}.ogg", EQUIP)

# Rifiuto: colpi sordi 6, 7, 8 così come sono.
for i, n in enumerate([6, 7, 8], 1):
    write(shape(piece(R, n, 0.25, 0.01), 0.1), f"{out_k}/inv_reject_{i:02d}.ogg", PLACE)
