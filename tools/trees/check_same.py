"""Le specie approvate vengono ancora uguali? Le rifà da zero in una cartella nuova e confronta forme e texture, byte per byte, con quelle in
assets/environment/trees/. Da lanciare dopo aver toccato un pezzo comune (kit, trunk, cut, frond, snag, logs), da solo:
  python tools/trees/check_same.py <cartella di lavoro> [birch oak …]       tutte: ~7 minuti, tre alla volta a priorità bassa
Deve dare `SAME ok`. Una specie nuova si aggiunge a JOBS. Non tocca il progetto."""
import os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
HERE = Path(__file__).resolve().parent; GAME = HERE.parent.parent / "assets/environment/trees"
JOBS = {"fir": ["frond", "fir fir"], "fir_old": ["fir fir_old"], "fir_snow": ["frond", "fir fir_snow"], "snag": ["snag fir"], "pine": ["tuft", "pine scots", "pine bent"], "birch": ["birch"], "oak": ["oak"],
    "char": ["char"], "logs_fir": ["logs fir"], "logs_birch": ["logs birch"], "logs_bent": ["logs bent"], "block": ["block"]}

def again(job, work):
    """[quanti uguali, che cosa non va, secondi]"""
    work.mkdir(parents=True, exist_ok=True); start = time.time(); same, bad = 0, []
    for step in JOBS[job]:
        script, *kind = step.split(); p = subprocess.run([sys.executable, str(HERE / f"{script}.py"), work.as_posix(), *kind], capture_output=True, text=True, encoding="utf-8", errors="replace", env={**os.environ, "PYTHONIOENCODING": "utf-8"}, creationflags=getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0))
        if p.returncode: bad.append(f"{script}.py si ferma: " + (p.stderr.strip().splitlines() or ["?"])[-1])
    for f in sorted([*work.glob("tree_*.glb"), *work.glob("tree_*.png")]):
        there = next(GAME.glob(f"*/{f.stem}_model_v*.glb" if f.suffix == ".glb" else f"*/{f.stem}_v*.png"), None)
        if there and there.read_bytes() == f.read_bytes(): same += 1
        else: bad.append(f"{f.name}: " + ("cambiato" if there else "non è nel gioco"))
    return same, bad, time.time() - start

if __name__ == "__main__":
    want = sys.argv[2:] or list(JOBS); wrong = 0
    with ThreadPoolExecutor(3) as pool:
        for job, (same, bad, took) in zip(want, pool.map(lambda j: again(j, Path(sys.argv[1]) / j), want)):
            wrong += bool(bad) or not same; print(f"  {'NO' if bad or not same else 'ok'}  {job}: {same} uguali, {took:.0f} s", *["\n        " + b for b in bad], flush=True)
    print("SAME ok" if not wrong else f"SAME {wrong} specie cambiate"); sys.exit(wrong > 0)
