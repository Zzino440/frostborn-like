"""Prepara il workflow TRELLIS.2 (comfy/workflows/trellis2_i2m.json) per un modello da gioco mobile.

Imposta immagine di input, prefisso di salvataggio, seed, numero di triangoli finale e risoluzione delle texture.
Dopo: validate_workflow + run_workflow (comfy-mcp) sul file stampato.

Uso:
  python comfy/tools/prep3d.py --image tool_pickaxe_base_concept_v01.png --prefix frostborn-like/tool_pickaxe_3d_c1 \
      --seed 100 --tris 5000 --tex 1024

--image è il nome del file nella cartella input di ComfyUI (caricalo prima con upload_file di comfy-mcp).
"""
import argparse
import json
from pathlib import Path

WF = Path(__file__).resolve().parent.parent / "workflows" / "trellis2_i2m.json"

# Id dei nodi nel workflow (template 3d_pixal3d_trellis2_image_to_model, ramo Pixal3D rimosso)
LOAD_IMAGE, SAVE_3D = 122, 322
DECIMATE = 186                      # DecimateMesh: [triangoli, metodo]
TEX_SIZE = 288                      # PrimitiveInt -> UnwrapMesh + BakeTextureFromVoxel (colore, ORM)
NORMAL_BAKE, AO_BAKE = 224, 233     # risoluzione in widgets_values[0]
SAMPLERS = (3, 18, 23, 12)          # struttura, forma, upsample, texture: seed, seed+1, seed+2, seed+3


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--image", required=True)
    p.add_argument("--prefix", required=True)
    p.add_argument("--seed", type=int, default=56)
    p.add_argument("--tris", type=int, default=5000)
    p.add_argument("--tex", type=int, default=1024)
    a = p.parse_args()

    d = json.loads(WF.read_text(encoding="utf-8"))
    by = {n["id"]: n for n in d["nodes"]}
    by[LOAD_IMAGE]["widgets_values"][0] = a.image
    by[SAVE_3D]["widgets_values"][0] = a.prefix
    by[DECIMATE]["widgets_values"][0] = a.tris
    by[TEX_SIZE]["widgets_values"][0] = a.tex
    by[NORMAL_BAKE]["widgets_values"][0] = a.tex
    by[AO_BAKE]["widgets_values"][0] = a.tex
    for i, nid in enumerate(SAMPLERS):
        by[nid]["widgets_values"][0] = a.seed + i
        by[nid]["widgets_values"][1] = "fixed"
    WF.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding="utf-8")
    print(WF)


if __name__ == "__main__":
    main()
