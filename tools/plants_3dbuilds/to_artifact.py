"""Dai file di grow.py alla cartella project/ dell'artefatto 3D Builds: un pezzo per colore più main.asm.
  python tools/plants_3dbuilds/to_artifact.py <cartella di grow.py> <artefatto>/project "<titolo>"
"""
import base64, os, sys
src, dst, title = sys.argv[1:4]
PARTS = dict(stems=("Rami", "Wood", 600, "#4a3a2c"), leaves_shade=("Foglie in ombra", "Leaf", 700, "#2c4029"), leaves_mid=("Foglie", "Leaf", 700, "#48663b"),
             leaves_light=("Foglie giovani", "Leaf", 700, "#6a8a4c"), berries=("Bacche", "Berry", 1000, "#a01c1f"), crowns=("Corone delle bacche", "Berry", 1000, "#33201c"))
os.makedirs(dst, exist_ok=True); use, joint = [], []
for n, (label, mat, dens, color) in PARTS.items():
    f = f"{src}/{n}.stl"
    if not os.path.exists(f): continue
    open(f"{dst}/{n}.stl.txt", "w", newline="").write(base64.b64encode(open(f, "rb").read()).decode())
    open(f"{dst}/{n}.part.txt", "w", encoding="utf-8", newline="\n").write(f'partdown 2\npart "{label}" {{\n  material "{mat}" (density: {dens} kg/m3)\n  color "{color}"\n  made by "growing"\n\n  // Forma già cresciuta a parte: ogni pezzo sta al suo posto nel cespuglio\n  body = import("{n}.stl")\n  frame zero = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}}\n')
    use.append(f'  use {n} = part("{n}.part")'); joint.append(f"  joint hold_{n} = fixed(world, {n}.zero, same_way: true)")
open(f"{dst}/main.asm.txt", "w", encoding="utf-8", newline="\n").write(f'partdown 2\nassembly "{title}" {{\n' + "\n".join(use + joint) + "\n}\n")
