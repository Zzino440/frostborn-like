"""Scrive un workflow API (ComfyUI) che segmenta un'immagine con SAM3 da testo e salva la maschera come PNG bianco/nero.
uso: python comfy/tools/sam3_mask.py <immagine in ComfyUI-Shared/input> "<testo, es. face, bare arm>" <prefisso output> <out.json> [--threshold 0.5]
Testo: massimo 32 token; più soggetti separati da virgola, ':N' per il numero massimo per soggetto."""
import json, sys
img, text, prefix, out = sys.argv[1:5]
thr = float(sys.argv[sys.argv.index("--threshold") + 1]) if "--threshold" in sys.argv else 0.5
wf = {
    "1": {"class_type": "LoadImage", "inputs": {"image": img}, "_meta": {"title": "Vista"}},
    "2": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "sam3.1_multiplex_fp16.safetensors"}, "_meta": {"title": "SAM3"}},
    "3": {"class_type": "CLIPTextEncode", "inputs": {"text": text, "clip": ["2", 1]}, "_meta": {"title": "Cosa segmentare"}},
    "4": {"class_type": "SAM3_Detect", "inputs": {"model": ["2", 0], "image": ["1", 0], "threshold": thr, "refine_iterations": 2,
                                                  "individual_masks": False, "conditioning": ["3", 0]}, "_meta": {"title": "SAM3 Detect"}},
    "5": {"class_type": "MaskToImage", "inputs": {"mask": ["4", 0]}, "_meta": {"title": "Maschera"}},
    "6": {"class_type": "SaveImage", "inputs": {"images": ["5", 0], "filename_prefix": prefix}, "_meta": {"title": "Salva maschera"}},
}
json.dump(wf, open(out, "w"), indent=1)
