"""Prepara un workflow ComfyUI del progetto impostando prompt, seed, batch, immagine e prefisso.

Esiste perché `set_workflow_slot` di comfy-mcp sfasa i parametri dei subgraph dei template FLUX.2 Klein.
Modifica il JSON direttamente. Dopo: validate_workflow + run_workflow (comfy-mcp) sul file indicato.

Uso:
  python comfy/tools/prep.py t2i  --prompt-file P.txt --prefix frostborn-like/axe [--seed 1234] [--batch 4]
  python comfy/tools/prep.py edit --prompt-file P.txt --image nome_in_input.png --prefix frostborn-like/axe_edit [--seed 1234]

Per `edit` l'immagine va prima caricata nella cartella input di ComfyUI (upload_file di comfy-mcp).
"""
import argparse
import json
from pathlib import Path

WF = Path(__file__).resolve().parent.parent / "workflows"
MODEL = "flux-2-klein-4b-fp8.safetensors"
CLIP = "qwen_3_4b.safetensors"
VAE = "flux2-vae.safetensors"


def prep_t2i(d, a):
    # Template image_flux2_klein_text_to_image ridotto al solo ramo distilled (4 step): 76 prompt -> 77 subgraph -> 78 SaveImage.
    # Il ramo base (75 -> 9, modello flux-2-klein-base-4b non installato) è stato tolto dal JSON.
    by = {n["id"]: n for n in d["nodes"]}
    by[76]["widgets_values"][0] = a.prompt
    by[78]["widgets_values"][0] = a.prefix
    sub = by[77]
    # L'editor di ComfyUI legge widgets_values nell'ordine di properties.proxyWidgets, il convertitore di
    # comfy-cli (run/validate) nell'ordine degli input del subgraph. Il template ha "text" per primo nei
    # proxyWidgets e ultimo negli input → nell'editor i valori risultavano sfasati di uno.
    # Allineo proxyWidgets all'ordine degli input (+ seed in coda) così le due letture coincidono.
    sub["properties"]["proxyWidgets"] = [["-1", "value"], ["-1", "value_1"], ["-1", "unet_name"],
                                         ["-1", "clip_name"], ["-1", "vae_name"], ["-1", "text"],
                                         ["73", "noise_seed"], ["73", "control_after_generate"]]
    sub["widgets_values"] = [a.width or a.size, a.height or a.size, MODEL, CLIP, VAE, "", a.seed, "fixed"]
    for sg in d["definitions"]["subgraphs"]:
        if sg["id"] == sub["type"]:
            for m in sg["nodes"]:
                if m["id"] == 73:  # RandomNoise
                    m["widgets_values"][0] = a.seed
                    m["widgets_values"][1] = "fixed"
                if m["id"] == 66:  # EmptyFlux2LatentImage
                    m["widgets_values"][2] = a.batch
                if m["id"] == 70:  # UNETLoader
                    m["widgets_values"][0] = MODEL


def prep_edit(d, a):
    # Template image_flux2_klein_image_edit_4b_distilled: 76 LoadImage -> 75 subgraph -> 9 SaveImage.
    by = {n["id"]: n for n in d["nodes"]}
    if not a.image:
        raise SystemExit("--image obbligatorio per edit")
    by[76]["widgets_values"][0] = a.image
    by[75]["widgets_values"][3] = a.prompt
    by[75]["widgets_values"][4] = a.seed
    by[9]["widgets_values"][0] = a.prefix


def main():
    p = argparse.ArgumentParser()
    p.add_argument("mode", choices=["t2i", "edit"])
    p.add_argument("--prompt-file", required=True)
    p.add_argument("--prefix", required=True)
    p.add_argument("--seed", type=int, default=1234)
    p.add_argument("--batch", type=int, default=4)
    p.add_argument("--size", type=int, default=1024)
    p.add_argument("--width", type=int)    # t2i non quadrato (es. artwork 16:9: 1344 x 768)
    p.add_argument("--height", type=int)
    p.add_argument("--image")
    a = p.parse_args()
    # Il prompt è il primo blocco del file; dopo una riga vuota ci sono i metadati (seed, prompt_id…).
    a.prompt = Path(a.prompt_file).read_text(encoding="utf-8").strip().split("\n\n")[0].strip()
    path = WF / ("klein4b_t2i.json" if a.mode == "t2i" else "klein4b_edit.json")
    d = json.loads(path.read_text(encoding="utf-8"))
    (prep_t2i if a.mode == "t2i" else prep_edit)(d, a)
    path.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding="utf-8")
    print(path)


if __name__ == "__main__":
    main()
