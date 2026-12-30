"""Attrezzi comuni per montare gli effetti sonori da registrazioni CC0 di Freesound (dal 2026-12-22).

Li usano gli script build_*_sounds.py scritti dopo quella data: ogni registrazione si indica col numero di Freesound.
Le sorgenti (anteprime -hq.ogg) stanno fuori dal progetto, in AUDIO_SRC/<numero>/s.ogg (variabile d'ambiente; di base
nella cartella temporanea del sistema): se mancano le scarica `rec`, solo se sulla pagina la licenza è CC0.
Livelli: `level` porta il tratto udibile (finestre di 0,1 s pesate K, scartate quelle 14 dB sotto la più forte) al
livello chiesto. Riferimenti misurati così sui suoni già approvati a orecchio: versi del lupo -17 (morte -19,5), colpi -18,
passi del PG -18…-24, passi del lupo -27, porta e coperchio -17, prodotto pronto -17, interfaccia -21…-25, uccelli -16.
"""
import json
import os
import re
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from html import unescape
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
FS = ROOT / "assets/third_party/freesound"
SRC = Path(os.environ.get("AUDIO_SRC", Path(tempfile.gettempdir()) / "suoni_cc0"))
SR = 44100
UA = {"User-Agent": "Mozilla/5.0"}

_used: list[str] = []      # registrazioni usate dal suono che si sta montando (finiscono in LICENSE.txt)
_log: list[tuple[str, str, list[str]]] = []


# --- sorgenti ---------------------------------------------------------------------------------------------------------

def web(url: str) -> bytes:
    """Freesound rifiuta (403 o 429) chi chiede troppo in fretta: si aspetta e si riprova."""
    for wait in (15, 30, 0):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180).read()
        except urllib.error.HTTPError as error:
            if error.code not in (403, 429) or not wait:
                raise
            time.sleep(wait)


def fetch(sid: str) -> Path:
    """La registrazione `sid`: dal disco, o da Freesound se manca (solo CC0)."""
    folder = SRC / sid
    sound, info = folder / "s.ogg", folder / "info.json"
    if sound.exists() and info.exists():
        return sound
    folder.mkdir(parents=True, exist_ok=True)
    page = web(f"https://freesound.org/s/{sid}/").decode()
    licence = re.search(r'title="Go to the full license text" href="([^"]+)"', page)[1]
    if "publicdomain/zero" not in licence:
        raise SystemExit(f"{sid}: licenza {licence}, non CC0")
    info.write_text(json.dumps({"title": unescape(re.search(r'data-title="([^"]*)"', page)[1]),
                                "user": re.search(r'href="/people/([^/"]+)/sounds/' + sid, page)[1]}, ensure_ascii=False))
    url = re.search(r'data-ogg="([^"]+)"', page)[1].replace("-lq.ogg", "-hq.ogg")
    sound.write_bytes(web(url))
    return sound


def rec(sid, start=0.0, length=None, st=0.0, tape=True, ch=1, af="") -> np.ndarray:
    """Tratto di una registrazione. `st` = semitoni: a nastro (cambia anche la durata) o, con tape=False, a durata uguale."""
    sid = str(sid)
    if sid not in _used:
        _used.append(sid)
    ratio = 2 ** (st / 12)
    chain = ["aresample=%d" % SR]
    if st:
        chain += ["asetrate=%d" % round(SR * ratio), "aresample=%d" % SR]
        if not tape:
            chain.append("atempo=%.5f" % (1 / ratio))
    if af:
        chain.append(af)
    cmd = ["ffmpeg", "-v", "error", "-ss", f"{start:.4f}"] + (["-t", f"{length:.4f}"] if length else [])
    cmd += ["-i", str(fetch(sid)), "-af", ",".join(chain), "-ac", str(ch), "-ar", str(SR), "-f", "f32le", "-"]
    x = np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).copy()
    return x if ch == 1 else x.reshape(-1, ch)


def own(path: str, start=0.0, length=None, st=0.0, ch=1, af="") -> np.ndarray:
    """Tratto di un suono già nel progetto (percorso da assets/)."""
    ratio = 2 ** (st / 12)
    chain = ["aresample=%d" % SR] + (["asetrate=%d" % round(SR * ratio), "aresample=%d" % SR] if st else []) + ([af] if af else [])
    cmd = ["ffmpeg", "-v", "error", "-ss", f"{start:.4f}"] + (["-t", f"{length:.4f}"] if length else [])
    cmd += ["-i", str(ROOT / "assets" / path), "-af", ",".join(chain), "-ac", str(ch), "-ar", str(SR), "-f", "f32le", "-"]
    x = np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).copy()
    if path not in _used:
        _used.append(path)
    return x if ch == 1 else x.reshape(-1, ch)


def fx(x: np.ndarray, af: str) -> np.ndarray:
    """Filtri di ffmpeg su un segnale già in memoria."""
    ch = 1 if x.ndim == 1 else x.shape[1]
    cmd = ["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-af", af, "-ac", str(ch),
           "-ar", str(SR), "-f", "f32le", "-"]
    y = np.frombuffer(subprocess.run(cmd, input=x.astype(np.float32).tobytes(), capture_output=True, check=True).stdout, np.float32).copy()
    return y if ch == 1 else y.reshape(-1, ch)


# --- forma ------------------------------------------------------------------------------------------------------------

def gain(db: float) -> float:
    return 10 ** (db / 20)


def fade(x, t_in=0.005, t_out=0.1):
    x = x.copy()
    a, b = min(int(t_in * SR), len(x)), min(int(t_out * SR), len(x))
    up, down = np.sin(np.linspace(0, np.pi / 2, a)) ** 2, np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    if x.ndim > 1:
        up, down = up[:, None], down[:, None]
    if a:
        x[:a] *= up
    if b:
        x[-b:] *= down
    return x


def onset(x, below=20.0) -> int:
    """Primo punto entro `below` dB dal massimo (inviluppo a 5 ms)."""
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    hop = 220
    e = np.sqrt(np.mean(m[:len(m) // hop * hop].reshape(-1, hop) ** 2, 1)) + 1e-9
    return int(np.argmax(e > e.max() * gain(-below))) * hop


def head(x, length, below=20.0, lead=0.005):
    """Dal primo attacco in poi, per `length` secondi."""
    a = max(0, onset(x, below) - int(lead * SR))
    return x[a:a + int(length * SR)]


def curve(x, points):
    """Volume nel tempo: [(secondi, dB)…] a spezzata."""
    t = np.arange(len(x)) / SR
    g = gain(np.interp(t, [p[0] for p in points], [p[1] for p in points]))
    return x * (g if x.ndim == 1 else g[:, None])


def bend(x, points):
    """Altezza che cambia nel verso: [(secondi, semitoni)…] a spezzata, a nastro."""
    t = np.arange(len(x)) / SR
    way = np.cumsum(2 ** (np.interp(t, [p[0] for p in points], [p[1] for p in points]) / 12))
    way = way[way < len(x) - 1]
    return np.interp(way, np.arange(len(x)), x).astype(np.float32)


def peak_time(x) -> float:
    """Secondi del massimo dell'inviluppo (2,5 ms)."""
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    hop = 110
    return int(np.argmax(m[:len(m) // hop * hop].reshape(-1, hop).max(1))) * hop / SR


def hit(parts, total, at=0.02, end=0.12):
    """Strati coi massimi insieme, `at` secondi dall'inizio: (suono, ritardo del suo massimo, dB). Quel che cade prima si taglia."""
    out = []
    for x, late, g in parts:
        s = at + late - peak_time(x)
        if s < 0:
            x, s = fade(x[int(-s * SR):], 0.002, 0.0), 0.0
        out.append((x, s, g))
    return place(out, total, end)


def place(parts, total, end=0.12):
    """Somma strati: (segnale, secondo d'inizio, dB). Tutti mono o tutti stereo. Quelli più lunghi del totale sfumano negli
    ultimi `end` secondi: 0,12 per i rumori, 1 o più per le note tenute, se no il corno si spegne di colpo."""
    ch = max(1 if p[0].ndim == 1 else 2 for p in parts)
    out = np.zeros((int(total * SR), 2) if ch == 2 else int(total * SR), np.float32)
    for x, t, g in parts:
        if ch == 2 and x.ndim == 1:
            x = np.stack([x, x], 1)
        a = int(t * SR)
        if len(x) > len(out) - a > 0:                      # tagliato dalla fine: sfuma, se no fa clic
            x = fade(x[:len(out) - a], 0.0, end)
        x = x[:max(0, len(out) - a)]
        out[a:a + len(x)] += x * gain(g)
    return out


_rng = np.random.default_rng(7)


def _tail(seconds, dark, pre=0.0, seed=7):
    """Coda di una stanza: rumore che decade, più scura man mano (`dark` = passa-basso a un polo in Hz)."""
    n = int(seconds * SR)
    ir = np.random.default_rng(seed).standard_normal(n) * np.exp(-6.9 * np.arange(n) / n)
    f = np.fft.rfftfreq(n, 1 / SR)
    ir = np.fft.irfft(np.fft.rfft(ir) / np.sqrt(1 + (f / dark) ** 2) * (f / np.sqrt(f ** 2 + 90 ** 2)), n)
    k = n // 6
    ir[-k:] *= np.linspace(1, 0, k)                    # il filtro è circolare: senza, l'attacco rispunta come un'eco in fondo
    ir = np.concatenate([np.zeros(int(pre * SR)), ir])
    return (ir / np.sqrt(np.sum(ir ** 2))).astype(np.float32)


ROOMS = {"bosco": (0.35, 3500, 0.0), "pietra": (0.7, 3800, 0.012), "cripta": (1.9, 2600, 0.028), "sala": (3.2, 2200, 0.045)}


def room(x, name="bosco", wet=-13.0, keep_tail=True):
    """Colla: tutti gli strati nella stessa stanza (senza, si sentono staccati). `wet` = coda rispetto al suono, in dB."""
    sec, dark, pre = ROOMS[name]
    if x.ndim == 1:
        return _conv(x, _tail(sec, dark, pre), wet, keep_tail)
    return np.stack([_conv(x[:, c], _tail(sec, dark, pre, 7 + c), wet, keep_tail) for c in range(x.shape[1])], 1)


def _conv(x, ir, wet, keep_tail):
    n = len(x) + len(ir)
    size = 1 << (n - 1).bit_length()
    w = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:n].astype(np.float32)
    rms = lambda v: np.sqrt(np.mean(v ** 2)) + 1e-9
    out = np.zeros(n, np.float32)
    out[:len(x)] = x
    out += w * (rms(x) / rms(w[:len(x)]) * gain(wet))
    return out if keep_tail else out[:len(x)]


# --- livelli ----------------------------------------------------------------------------------------------------------

def _k_weight(x):
    """Peso K di BS.1770 (solo l'ampiezza: serve a misurare)."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    z = np.exp(-2j * np.pi * f / 48000)
    s1 = (1.53512485958697 - 2.69169618940638 * z + 1.19839281085285 * z ** 2) / (1 - 1.69065929318241 * z + 0.73248077421585 * z ** 2)
    s2 = (1 - 2 * z + z ** 2) / (1 - 1.99004745483398 * z + 0.99007225036621 * z ** 2)
    return np.fft.irfft(np.fft.rfft(x) * np.abs(s1 * s2), len(x))


def loudness(x) -> float:
    """Livello del tratto udibile in dB pesati K (circa LUFS), valido anche per i suoni corti."""
    m = x if x.ndim == 1 else None
    pow_ = _k_weight(m) ** 2 if m is not None else sum(_k_weight(x[:, c]) ** 2 for c in range(x.shape[1]))
    win, hop = int(0.1 * SR), int(0.025 * SR)
    pow_ = np.concatenate([pow_, np.zeros(max(0, win - len(pow_)))])
    c = np.concatenate([[0], np.cumsum(pow_)])
    i = np.arange(0, len(pow_) - win + 1, hop)
    e = (c[i + win] - c[i]) / win
    e = e[e > e.max() * 10 ** (-14 / 10)]
    return float(-0.691 + 10 * np.log10(e.mean() + 1e-12))


def limit(x, top=0.84, look=0.004):
    """Limitatore coi picchi sotto `top` (0,84 = -1,5 dB), senza distorcere: il guadagno scende prima del picco."""
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    if m.max() <= top:
        return x
    if len(x) > 12 * SR:                      # letti e musiche: quello di ffmpeg, più svelto
        return fx(x, "alimiter=limit=%.4f:attack=5:release=80:level=0" % top)
    n = int(look * SR)
    pad = np.concatenate([m, np.zeros(n)])
    peak = np.lib.stride_tricks.sliding_window_view(pad, n + 1).max(1)
    g = np.minimum(1.0, top / np.maximum(peak, 1e-9))
    rel = np.exp(-1 / (0.06 * SR))            # rilascio 60 ms
    out = np.empty_like(g)
    v = 1.0
    for k in range(len(g)):
        v = g[k] if g[k] < v else 1 - (1 - v) * rel if 1 - (1 - v) * rel < g[k] else g[k]
        out[k] = v
    ker = np.hanning(n + 2)[1:-1]
    out = np.minimum(np.convolve(np.pad(out, (n // 2, n // 2), mode="edge"), ker / ker.sum(), "same")[n // 2:n // 2 + len(g)], 1.0)
    y = x * (out if x.ndim == 1 else out[:, None])
    return np.clip(y, -top, top).astype(np.float32)


def true_peak(x) -> float:
    """Picco vero (4 volte i campioni): fra un campione e l'altro l'onda può salire oltre, e il telefono gracchia."""
    n = len(x)
    return float(np.abs(np.fft.irfft(np.fft.rfft(x, axis=0), 4 * n, axis=0)).max() * 4)


def level(x, lufs):
    return x * gain(lufs - loudness(x))


SQUEEZE = "acompressor=threshold=-20dB:ratio=2:attack=10:release=120"   # leggera: tiene vivi gli attacchi


def trim_tail(x, below=46.0):
    """Via la coda che non si sente più (sotto il massimo di `below` dB), sfumando gli ultimi 60 ms."""
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    hop = 441
    e = np.sqrt(np.mean(m[:len(m) // hop * hop].reshape(-1, hop) ** 2, 1)) + 1e-9
    last = np.nonzero(e > e.max() * gain(-below))[0][-1]
    return fade(x[:min(len(x), (last + 2) * hop)], 0.0, 0.06)


SHARP = 16.0


def save(x, path: Path, lufs=-16.0, note="", q=6, lead=0.0, squeeze=False, top=0.84, tail=46.0, end=0.02, passes=1, quiet=42.0):
    """OGG al livello chiesto. Toglie il silenzio in testa (tranne `lead` secondi) e in coda, registra le sorgenti per LICENSE.txt.
    `quiet` = dB sotto il massimo entro cui la testa è ancora silenzio: 16 (SHARP) per gli impatti, che devono sentirsi subito.
    `end` = secondi di sfumo in fondo: allungarlo quando la coda è ancora viva lì dove il suono finisce (note, risonanze, polvere).
    `passes` = giri del limitatore: di più per i colpi col picco altissimo, che se no restano sotto il livello dei loro vicini."""
    if squeeze:
        x = fx(level(x, -22), SQUEEZE)
    if lead is not None:
        x = x[max(0, onset(x, quiet) - int((lead + 0.004) * SR)):]
    if tail:
        x = trim_tail(x, tail)
    x = fade(x, 0.004, end)
    x = level(x, lufs)
    best = None
    for _ in range(passes):                   # un giro in più può anche peggiorare (il rilascio mangia il corpo): si tiene il più vicino al livello
        x = level(limit(x, top), lufs)
        y = limit(x, top)
        if best is None or loudness(y) > loudness(best) + 0.1:
            best = y
    x = best
    for _ in range(4):                        # colpi secchi (corda dell'arco): il picco vero sta sopra quello dei campioni
        if len(x) > 12 * SR or (peak := true_peak(x)) <= 0.87:
            break
        x = limit(x, float(np.abs(x).max()) * 0.85 / peak)
    path.parent.mkdir(parents=True, exist_ok=True)
    ch = 1 if x.ndim == 1 else x.shape[1]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-c:a", "libvorbis",
                    "-q:a", str(q), "-map_metadata", "-1", str(path)], input=x.astype(np.float32).tobytes(), check=True)
    _log.append((path.name, note, list(_used)))
    _used.clear()
    print(f"{path.name:34s} {len(x) / SR:6.2f} s  {loudness(x):6.1f} dB  picco {20 * np.log10(np.abs(x).max() + 1e-9):5.1f}")
    return x


def warm(x, amount=0.3, lo=170, hi=2600):
    """Armoniche sopra i colpi gravi: l'altoparlante del telefono non fa i 70 Hz, l'orecchio li ricostruisce da queste."""
    top = np.sqrt(np.mean(x ** 2)) * 4 + 1e-9
    return x + fx(np.tanh(x / top * 3) * top, f"highpass=f={lo},highpass=f={lo},lowpass=f={hi}")[:len(x)] * amount


def loop(x, xf=8.0):
    """Cerchio senza giunta: gli ultimi `xf` secondi si dissolvono (a potenza costante) sull'inizio."""
    n = int(xf * SR)
    t = np.linspace(0, np.pi / 2, n, dtype=np.float32)
    up, down = np.sin(t), np.cos(t)
    if x.ndim == 2:
        up, down = up[:, None], down[:, None]
    y = x[:-n].copy()
    y[:n] = x[:n] * up + x[-n:] * down
    return y


def save_loop(x, path: Path, rms=-26.0, note="", q=4, top=0.7):
    """Letto in cerchio: guadagno fisso fino al livello medio `rms`, niente sfumature ai capi. In Godot va messo `loop`."""
    x = x * gain(rms) / np.sqrt(np.mean(x ** 2))
    if np.abs(x).max() > top:
        x = np.tanh(x / top) * top
    path.parent.mkdir(parents=True, exist_ok=True)
    ch = 1 if x.ndim == 1 else x.shape[1]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-c:a", "libvorbis",
                    "-q:a", str(q), "-map_metadata", "-1", str(path)], input=x.astype(np.float32).tobytes(), check=True)
    _log.append((path.name, note, list(_used)))
    _used.clear()
    seam = np.abs(x[0] - x[-1]).max()
    print(f"{path.name:34s} {len(x) / SR:6.2f} s  medio {rms:5.1f} dB  picco {20 * np.log10(np.abs(x).max()):5.1f}  giunta {seam:.4f}  {path.stat().st_size // 1024} KB")
    return x


def bank(path: str, files: list[str], pitch=1.05, volume=1.5, lands=0.0):
    """AudioStreamRandomizer (percorso da res://) con le varianti: niente ripetizioni, altezza e volume un filo diversi.
    `lands` = secondo del suono in cui cade il colpo che annuncia (sforzo e arma nell'aria di un nemico): EnemyMoves lo fa partire in
    tempo per quello vero. 0 = un grido, parte con la mossa."""
    out = ROOT / path
    out.parent.mkdir(parents=True, exist_ok=True)
    head_ = '[gd_resource type="AudioStreamRandomizer" format=3]\n\n'
    ext = "".join(f'[ext_resource type="AudioStream" path="res://{f}" id="{i}"]\n' for i, f in enumerate(files, 1))
    body = f"\n[resource]\nplayback_mode = 0\nrandom_pitch = {pitch}\nrandom_volume_offset_db = {volume}\nstreams_count = {len(files)}\n"
    body += "".join(f'stream_{i}/stream = ExtResource("{i + 1}")\n' for i in range(len(files)))
    if lands:
        body += f"metadata/lands = {lands}\n"
    out.write_text(head_ + ext + body)


def licence(folder: Path, script: str, extra="", file="LICENSE.txt", heard=False, when=""):
    """LICENSE.txt della cartella: per ogni gruppo di file che cosa è, da quali registrazioni e la licenza. `heard` = scelti a orecchio
    dall'utente fra i candidati di una pagina d'ascolto."""
    when = when or ("2026-12-25" if heard else "2026-12-22")
    lines = [f"Suoni montati da {script} ({when}). Sorgenti: anteprime -hq.ogg di Freesound, tutte Creative Commons 0",
             "(CC0 1.0, attribuzione non obbligatoria), licenza ricontrollata sulla pagina di ognuna. Da ascoltare: scelti",
             "con le misure (forma d'onda, spettro, livello), non ancora a orecchio.", ""]
    if heard:
        lines = [f"Suoni montati da {script} ({when}). Sorgenti: anteprime -hq.ogg di Freesound, tutte Creative Commons 0",
                 "(CC0 1.0, attribuzione non obbligatoria), licenza ricontrollata sulla pagina di ognuna. Scelti a orecchio.", ""]
    if extra:
        lines += [extra, ""]
    blocks: dict[str, list[str]] = {}
    if (folder / file).exists():                 # rifatto un gruppo solo: le righe degli altri file restano
        name = ""
        for line in (folder / file).read_text(encoding="utf-8").splitlines():
            found = re.match(r"(\S+\.ogg): ", line)
            name = found[1] if found else name if line.startswith("  ") else ""
            if name and (folder / name).exists():
                blocks.setdefault(name, []).append(line)
    for name, note, ids in _log:
        block = blocks[name] = [f"{name}: {note}"]
        for sid in ids:
            if sid.isdigit():
                d = json.loads((SRC / sid / "info.json").read_text())
                block.append(f'  "{d["title"]}" di {d["user"]} - https://freesound.org/s/{sid}/')
            elif sid.startswith("«"):               # già detto per intero da chi lo usa (pacchetti, note riprese da una musica)
                block.append(f"  {sid}")
            else:
                block.append(f"  assets/{sid} (già nel progetto, licenza nel suo LICENSE.txt)")
    lines += [line for block in blocks.values() for line in block]
    folder.mkdir(parents=True, exist_ok=True)
    (folder / file).write_text("\n".join(lines) + "\n", encoding="utf-8")
    _log.clear()
