"""Ricava height, normal e roughness da un'albedo tileabile (stile dipinto, camera dall'alto).

Uso:
  python comfy/tools/pbr.py ALBEDO.png [--strength 3.0] [--rough 0.85] [--pack-dir assets/.../<oggetto>]
Scrive accanto: *_height.png, *_normal.png (convenzione OpenGL / Y+, quella di Godot), *_roughness.png
(stesso nome dell'albedo con "_albedo" sostituito, es. ground_grass_base_normal_v01.png).
Con --pack-dir scrive anche le due immagini RGBA che vuole Terrain3D: *_albedo_height (RGB albedo, A height)
e *_normal_roughness (RGB normal, A roughness).

Tutte le operazioni "girano" sui bordi (wrap), quindi anche le mappe restano tileabili.
- height: luminosità con le basse frequenze tolte (le chiazze di colore non diventano dossi), normalizzata.
- normal: gradiente della height (differenze centrali con wrap) × strength.
- roughness: valore base `--rough` (erba/terra = opache) con una piccola variazione: le zone chiare
  (sassi, fili illuminati) un po' meno ruvide.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image


def blur_wrap(a, r):
    # Sfocatura gaussiana (sigma r) via FFT: la convoluzione FFT è circolare, quindi gira sui bordi da sola.
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    fx = np.fft.fftfreq(a.shape[1])[None, :]
    g = np.exp(-2 * (np.pi * r) ** 2 * (fx ** 2 + fy ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g)).astype(np.float32)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("albedo")
    p.add_argument("--strength", type=float, default=3.0)
    p.add_argument("--rough", type=float, default=0.85)
    p.add_argument("--pack-dir")
    a = p.parse_args()

    src = Path(a.albedo)
    name = lambda m: str(src.with_name(src.stem.replace("_albedo", f"_{m}") + ".png"))
    rgb = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)

    hgt = lum - blur_wrap(lum, 40)      # toglie le variazioni larghe di colore
    hgt = blur_wrap(hgt, 1.0)           # toglie il rumore di pixel
    lo, hi = np.percentile(hgt, [1, 99])
    hgt = np.clip((hgt - lo) / (hi - lo), 0, 1)

    dx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 0.5 * a.strength
    dy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 0.5 * a.strength
    n = np.dstack([-dx, dy, np.ones_like(hgt)])  # Y+ (OpenGL): l'asse y dell'immagine va verso il basso
    n /= np.linalg.norm(n, axis=2, keepdims=True)

    rough = np.clip(a.rough - (hgt - 0.5) * 0.15, 0, 1)

    Image.fromarray((hgt * 255).astype(np.uint8)).save(name("height"))
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(name("normal"))
    Image.fromarray((rough * 255).astype(np.uint8)).save(name("roughness"))
    print(name("height"), name("normal"), name("roughness"), sep="\n")

    if a.pack_dir:
        out = lambda m: str(Path(a.pack_dir) / Path(name(m)).name)
        u8 = lambda x: (x * 255).astype(np.uint8)
        Image.fromarray(np.dstack([u8(rgb), u8(hgt)])).save(out("albedo_height"))
        Image.fromarray(np.dstack([u8(n * 0.5 + 0.5), u8(rough)])).save(out("normal_roughness"))
        print(out("albedo_height"), out("normal_roughness"), sep="\n")


if __name__ == "__main__":
    main()
