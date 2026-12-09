"""Prepara i workflow musicali ACE-Step 1.5 XL (formato API) per un run.

  t2m: testo -> musica      (comfy/workflows/acestep15xl_t2m.json)
  a2a: musica -> musica     (comfy/workflows/acestep15xl_a2a.json): ritocco "umano" di un nostro brano
       o nuovo brano partendo da una reference. --audio copia il file nella cartella input di ComfyUI.

Scrive il workflow pronto in --out (default: comfy/output/music_run.json), il template non si tocca.
"""
import argparse
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COMFY_INPUT = Path("Z:/Comfy-Desktop/ComfyUI-Shared/input")
TEMPLATES = {"t2m": "acestep15xl_t2m.json", "a2a": "acestep15xl_a2a.json"}


def duration_of(path: Path) -> float:
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                          "-of", "csv=p=0", str(path)], capture_output=True, text=True, check=True)
    return float(out.stdout.strip())


def main():
    p = argparse.ArgumentParser()
    p.add_argument("mode", choices=["t2m", "a2a"])
    p.add_argument("--tags-file", required=True, help="file di testo con i tag (una riga, separati da virgole)")
    p.add_argument("--prefix", required=True, help="es. audio/frostborn-like/music_base_cand1")
    p.add_argument("--seed", type=int, default=1234)
    p.add_argument("--duration", type=float, default=150, help="t2m; in a2a si legge dal file")
    p.add_argument("--bpm", type=int, default=70)
    p.add_argument("--key", default="D minor")
    p.add_argument("--cfg", type=float, default=3.0)
    p.add_argument("--temp", type=float, default=1.0)
    p.add_argument("--denoise", type=float, default=0.55, help="a2a: 0.5-0.6 ritocco, >=0.75 brano nuovo")
    p.add_argument("--audio", help="a2a: file audio di partenza")
    p.add_argument("--out", default=str(ROOT / "comfy/output/music_run.json"))
    a = p.parse_args()

    wf = json.loads((ROOT / "comfy/workflows" / TEMPLATES[a.mode]).read_text(encoding="utf-8"))
    enc = wf["94"]["inputs"]
    enc.update(tags=Path(a.tags_file).read_text(encoding="utf-8").strip(), seed=a.seed, bpm=a.bpm,
               keyscale=a.key, cfg_scale=a.cfg, temperature=a.temp)
    wf["3"]["inputs"]["seed"] = a.seed
    wf["111"]["inputs"]["filename_prefix"] = a.prefix

    if a.mode == "t2m":
        enc["duration"] = a.duration
        wf["98"]["inputs"]["seconds"] = a.duration
    else:
        if not a.audio:
            p.error("a2a richiede --audio")
        src = Path(a.audio)
        shutil.copy2(src, COMFY_INPUT / src.name)
        wf["120"]["inputs"]["audio"] = src.name
        enc["duration"] = round(duration_of(src), 1)
        wf["3"]["inputs"]["denoise"] = a.denoise

    Path(a.out).write_text(json.dumps(wf, indent=1), encoding="utf-8")
    print(f"{a.mode} pronto: {a.out} (durata {enc['duration']} s, seed {a.seed})")


if __name__ == "__main__":
    main()
