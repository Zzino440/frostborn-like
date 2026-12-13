# Passo 4b: colore con UltraTex

## 4b. Colore con UltraTex (sempre: dopo lo slim del passo 5.1, prima della prova in gioco)

Si fa sul `_slim.glb` (capo da gioco, 512) e sul `cand<N>.glb` del bake (versione alta, 1024): stessa mesh, stesse UV.
`--lift` nel bake non serve più (il colore di TRELLIS si butta).

Template ComfyUI `3d_ultratex_texture_3d_model` (FLUX.2 Klein base 9B + LoRA UltraTex, in locale, gratis), salvato in
`comfy/workflows/ultratex_texture_mesh.json` (formato UI). Renderizza la mesh in 6 viste (4 attorno + sopra e sotto),
le dipinge come il concept e le cuoce **sulle UV della mesh**: la texture si mette sul capo da gioco senza bake.
Modelli (13 GB, cartelle condivise di ComfyUI): elenco e link nella nota del template; alla prima apertura del
template Comfy Desktop offre il download.

1. `upload_file` del concept del capo (`wear_<capo>_<outfit>_concept_vNN.png`).
2. Copia `comfy/workflows/ultratex_texture_mesh.json` nello scratchpad, poi
   `blender.exe --background --factory-startup --python tools/blender/ultratex_prep_mesh.py -- <capo da gioco.glb> wear_<capo>_<outfit> Z:/Comfy-Desktop/ComfyUI-Shared/input/3d/<nome nuovo>.glb <copia del workflow> <concept.png>`
   → mesh in metri senza materiali e workflow con mesh, concept e camera frontale da +Z sul centro del capo.
3. `validate_workflow` e `run_workflow` (`wait=False`, poi `job wait`): ~2 min sulla 5070. Uscite in
   `output/ultratex/<nome>_albedo_*.png` (4096), `_roughness_`, `_metallic_` e il `.glb` dipinto.
4. Anteprima: `preview_model.py` sul `.glb` dipinto e sulla versione attuale ridotta alla sola mesh del capo (stessa
   inquadratura) → confronto con il concept.
5. Albedo ridotta a 512 JPEG q85 (PIL, LANCZOS), poi
   `blender.exe --background --factory-startup --python tools/blender/ultratex_apply_color.py -- <capo da gioco.glb> wear_<capo>_<outfit> <colore.jpg> <out.glb>`;
   per la versione alta lo stesso su `…_hires.glb` con l'albedo a 1024 PNG. Normal map e ORM restano quelle del capo.
   **Capi con pezzi sovrapposti (lame, fasce, piastre, alette): sempre `--fill-hidden`** (problema noto «Macchie chiare
   sotto i pezzi sovrapposti»); il log `HIDDEN facce coperte N su M` dice quante ne ha riempite.
6. Prova in gioco come al passo 5 (punti 2-5), poi approvazione al passo 6: le mappe UltraTex 4K vanno accanto alla
   versione alta in `art/blender/…` (`wear_<capo>_<outfit>_ultratex_albedo_vNN_4k.png`).

Tinta: UltraTex può saturare troppo (stivali: cuoio s 0,73 contro 0,47 del concept, arancione accanto a guanti e
cintura). Confronta la tinta media (pixel con rosso > blu + 0,12) dell'albedo con quella del concept e correggi in HSV
sull'albedo 4K prima di ridurla (stivali: s ×0,71, v ×0,85); giudica nel viewer con l'outfit intero, non in
`preview_model`.

**Stivali: punta accartocciata** (c'era dalla v01: le dita del corpo in `make_wear`, ~470 vertici in 5 cm). Prima di
UltraTex: `tools/blender/boots_toe_fix.py -- <stivali.glb> <out.glb> <uv_mask.json>` (levigatura + proiezione radiale
sull'inviluppo convesso della punta, 8,5 cm sfumati in 3,5) e `tools/blender/boots_toe_maps.py -- <out.glb>
<uv_mask.json> <out_maps.glb>` (normal map piatta e occlusione uniforme sulla punta, sennò le vecchie grinze tornano).
Stessi due passi sulla versione alta. Poi UltraTex sulla mesh corretta (nome nuovo in `input/3d/`).

Attenzione: la passata di colore dell'outfit (passo 8, `passata-finale.md`: `shade_outfit.py` senza `--rough-only`) ricolora verso le
tinte comuni e sovrascriverebbe il colore UltraTex.
