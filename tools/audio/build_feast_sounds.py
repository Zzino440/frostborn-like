"""Strumenti ripresi dalle musiche del progetto (lira, ciotola, tamburo) e dal pacchetto Kenney, per build_story_sounds.py.

Fino al 2026-12-26 da qui uscivano anche i suoni dei premi: lira e cristallo sono ricostruiti sommando onde pure e all'utente
sembravano «da gioco anni 90». I premi ora vengono da registrazioni vere: build_reward_sounds.py. Non usarli per suoni nuovi.
"""
import sound_kit
from sound_kit import *

KENNEY = Path.home() / "Downloads/Game Dev/kenney_impact-sounds/Audio"
P = "third_party/freesound/progress/"
L = lambda x, db=-20.0: level(x, db)
midi = lambda n: 440 * 2 ** ((n - 69) / 12)
LYRE_FROM = "«Lyre.flac» di Hedmarking - https://freesound.org/s/191883/ (note riprese da music_title_a_v01.ogg)"
BOWL_FROM = "«Singing Bowl - Soft Stick Meditative Hit» di Rimych - https://freesound.org/s/616335/ (ripresa da music_barrow_a_v01.ogg)"
DRUM_FROM = "«BASS BENDIR» di hadescolossus - https://freesound.org/s/696751/ (un colpo ripreso da music_barrow_a_v01.ogg)"
D3, A3, D4, E4, G4, A4, D5, E5, G5, A5, D6, E6, A6, D7 = 50, 57, 62, 64, 67, 69, 74, 76, 79, 81, 86, 88, 93, 98


def uses(source):
    """Segna la sorgente per LICENSE.txt, una volta per suono."""
    if source not in sound_kit._used:
        sound_kit._used.append(source)


def pack(name, st=0.0, af=""):
    """Un suono del pacchetto Kenney (CC0, fuori dal progetto)."""
    uses("«Impact Sounds» di Kenney - https://www.kenney.nl/assets/impact-sounds")
    chain = ["aresample=%d" % SR] + (["asetrate=%d" % round(SR * 2 ** (st / 12)), "aresample=%d" % SR] if st else []) + ([af] if af else [])
    cmd = ["ffmpeg", "-v", "error", "-i", str(KENNEY / (name + ".ogg")), "-af", ",".join(chain), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).copy()


# --- la lira ----------------------------------------------------------------------------------------------------------
# Dove suona ogni nota nella musica del titolo (build_drum_music.py, title).
PHRASES = ((16.0, "D3 A3 D4"), (28.0, "A3 G3 F3 D3"), (41.0, "D3 A3 C4 A3"), (54.0, "D4 C4 A3 G3 D3"), (68.0, "C4 G3 F3"),
           (81.0, "D3 A3 D4 F4"), (94.0, "D4 C4 A3 D3"), (107.0, "A3 D3"))
STEP = (1.25, 1.88, 1.25, 2.5, 1.25)
PITCH = {"D3": 50, "F3": 53, "G3": 55, "A3": 57, "C4": 60, "D4": 62, "F4": 65}
LEAD = 0.09                                    # secondi prima dell'attacco in ogni nota ripresa


def takes():
    """nota -> la media delle sue copie, allineate sull'attacco."""
    x = own("audio/music/title/music_title_a_v01.ogg")
    high = fx(x, "highpass=f=500")
    at = {}
    for t, line in PHRASES:
        for k, name in enumerate(line.split()):
            at.setdefault(name, []).append(t)
            t += STEP[k % 5]
    cut = lambda sig, t, d: sig[int(t * SR):int(t * SR) + int(d * SR)]
    out = {}
    for name, times in at.items():
        first, rows = cut(high, times[0] - LEAD + 0.04, 0.35), []
        for t in times:
            near = cut(high, t - LEAD, 0.43)
            k = int(np.argmax(np.correlate(near, first, "valid")))
            same = near[k:k + len(first)]
            rows.append(cut(x, t - LEAD + k / SR - 0.04, 1.2) * float(first @ same / (same @ same)))
        out[name] = np.mean(rows, 0)
    return out


def strings(y, f0, most=16):
    """Le armoniche di una nota: (frequenza, inviluppo complesso) di quelle che escono dal vento."""
    a = int((LEAD + 0.03) * SR)
    n, seg = 2 ** 17, y[a:a + int(0.42 * SR)]
    m, f = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n)), np.fft.rfftfreq(n, 1 / SR)
    t, w = np.arange(len(y)) / SR, np.hanning(int(0.022 * SR))
    out = []
    for h in range(1, most + 1):
        near = np.where(np.abs(f - h * f0) < max(12, h * f0 * 0.025))[0]
        k = near[np.argmax(m[near])]
        floor = np.median(m[(np.abs(f - f[k]) > 25) & (np.abs(f - f[k]) < f0 * 0.45)])
        if m[k] > floor * 4:
            out.append((f[k], np.convolve(y * np.exp(-2j * np.pi * f[k] * t), w / w.sum(), "same") * 2))
    return out


LYRE = takes()
_strings = {name: strings(y, midi(PITCH[name])) for name, y in LYRE.items()}


def pluck(note, ring=1.6, soft=0.0, seed=0):
    """Una corda di lira a qualunque altezza: il tocco vero della registrazione, le sue armoniche e una coda che dura `ring`
    secondi (nel brano la nota è già sfumata a 0,7 s). `soft` = quanto è spenta in alto, in dB per armonica."""
    uses(LYRE_FROM)
    rng = np.random.default_rng(note * 10 + seed)
    low = note - 12 if note > 66 else note     # le corde acute: la stessa lira, un'ottava più piccola
    name = min(PITCH, key=lambda n: (abs(PITCH[n] - low), n))
    ratio = midi(note) / midi(PITCH[name])
    n = int((ring + 0.1) * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    start = int(LEAD * SR)
    for h, (f, env) in enumerate(_strings[name], 1):
        if f * ratio > 9000:
            continue
        real = env[start:start + int(0.30 * SR)]
        amp = np.abs(real)
        a = np.median(amp[int(0.10 * SR):int(0.26 * SR)])          # da qui in poi la corda si spegne da sola
        fall = ring * 0.42 / (1 + 0.22 * (h - 1)) * (1 + 0.1 * rng.standard_normal())
        late = np.maximum(0, t - 0.18)
        tail = a * (0.6 * np.exp(-late / (fall * 0.55)) + 0.4 * np.exp(-late / (fall * 1.35))) * (1 + 0.05 * np.sin(2 * np.pi * (1.1 + 0.4 * h) * t + h))
        e = tail.copy()
        k = min(n, len(real))
        mix = np.clip((np.arange(k) / SR - 0.10) / 0.12, 0, 1)
        e[:k] = amp[:k] * (1 - mix) + tail[:k] * mix
        turn = np.angle(real[int(0.05 * SR)])
        out += e * np.cos(2 * np.pi * f * ratio * t + turn) * gain(-soft * (h - 1))
    x = LYRE[name]                                                   # il tocco del dito: quello che nel primo istante non è nota
    touch = fx(fade(x[start - int(0.004 * SR):start + int(0.045 * SR)], 0.001, 0.035), "highpass=f=700")
    out[:len(touch)] += touch * gain(-soft * 2)
    return L(fade(out.astype(np.float32), 0.001, ring * 0.35))


# --- gli altri --------------------------------------------------------------------------------------------------------
_bowl = own("audio/music/barrow/music_barrow_a_v01.ogg", 40.0, 3.9)
_drum = own("audio/music/barrow/music_barrow_a_v01.ogg", 34.02, 2.6, af="highpass=f=55")
_chisel = own("../art/sounds/chisel_quarry.ogg")
sound_kit._used.clear()                        # da qui ogni festa segna le sue


def crystal(note, ring=1.5):
    """Un rintocco di cristallo: la ciotola di bronzo tre o quattro ottave più piccola, con un tocco di vetro sull'attacco.
    Così in alto la registrazione finirebbe in un terzo di secondo: il colpo è il suo, poi continuano le sue due note, che
    dopo l'attacco sono pure (re e, quasi due ottave sopra, il la un po' calante che la fa suonare di bronzo)."""
    uses(BOWL_FROM)
    st, f = note - D3, midi(note)
    t = np.arange(int(ring * SR)) / SR
    y = np.zeros(len(t))
    for k, (ratio, db, fall) in enumerate(((1.0, 0, 0.34), (1.0016, -9, 0.40), (2.917, -13, 0.16), (5.556, -26, 0.08))):
        if f * ratio < 12000:
            y += np.sin(2 * np.pi * f * ratio * t + k) * np.exp(-t / (ring * fall)) * gain(db)
    y = L(fade(y.astype(np.float32), 0.004, ring * 0.3))
    hit = fx(_bowl, "asetrate=%d,aresample=%d,highpass=f=%d" % (round(SR * 2 ** (st / 12)), SR, f * 0.7))[:int(0.05 * SR)]
    glass = fx(pack("impactGlass_medium_004", note - 81.35)[:int(0.12 * SR)], "highpass=f=%d" % (f * 0.7))
    for x, db in ((hit, -8), (glass, -10)):
        y[:len(x)] += L(fade(x, 0.001, len(x) / SR * 0.7)) * gain(db)
    return L(y)


def drum(st=0.0, d=1.3):
    """Un colpo solo di tamburo a cornice."""
    uses(DRUM_FROM)
    x = fx(_drum, "asetrate=%d,aresample=%d" % (round(SR * 2 ** (st / 12)), SR)) if st else _drum
    return L(warm(fade(head(x, d), 0.001, d * 0.6), 0.6))
