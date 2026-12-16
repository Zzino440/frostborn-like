# Passo 4: colore con UltraTex

## Colore con UltraTex (tutti i metodi; Meshy e basi hanno le loro differenze nel loro riferimento)

Capo morbido: si fa sul `<c>_slim.glb` (capo da gioco) e sul `<c>.glb` del bake (versione alta, 1024): stessa mesh,
stesse UV. Capo a pezzi rigidi: sul `<c>.glb` della base, con le differenze di `pezzi-rigidi.md` → «Passi del modello (3a–3c) e del colore».
Nomi dei file: `strato-morbido.md` → «File dell'inbox». Lato delle texture del capo da gioco: 512 per i capi comuni, 1024 per
i rari (`TEX_COMMON`, `TEX_RARE` di `wear_rules.py`).

Template ComfyUI `3d_ultratex_texture_3d_model` (FLUX.2 Klein base 9B + LoRA UltraTex, in locale, gratis), salvato in
`comfy/workflows/ultratex_texture_mesh.json` (formato UI). Renderizza la mesh in 6 viste (4 attorno + sopra e sotto),
le dipinge come il concept e le cuoce **sulle UV della mesh**: la texture si mette sul capo da gioco senza bake.
Modelli (13 GB, cartelle condivise di ComfyUI): elenco e link nella nota del template; alla prima apertura del
template Comfy Desktop offre il download.

1. `upload_file` del concept del capo (`wear_<capo>_<outfit>_concept_vNN.png`).
2. Copia `comfy/workflows/ultratex_texture_mesh.json` nello scratchpad, poi
   `blender.exe --background --factory-startup --python tools/_archivio/blender/ultratex_prep_mesh.py -- <capo da gioco.glb> wear_<capo>_<outfit> Z:/Comfy-Desktop/ComfyUI-Shared/input/3d/<nome nuovo>.glb <copia del workflow> <concept.png>`
   (`<concept.png>` = solo il **nome** del file caricato con `upload_file`, non il percorso)
   → mesh in metri senza materiali e workflow con mesh, concept e camera frontale da +Z sul centro del capo.
3. `validate_workflow` e `run_workflow` (`wait=False`, poi `job wait`): ~2 min sulla 5070. Uscite in
   `output/ultratex/<nome>_albedo_*.png` (4096), `_roughness_`, `_metallic_` e il `.glb` dipinto.
4. Anteprima: `preview_model.py` sul `.glb` dipinto e sulla versione attuale ridotta alla sola mesh del capo (stessa
   inquadratura) → confronto con il concept.
5. Albedo ridotta al lato del capo da gioco (512 o 1024, JPEG q85, PIL LANCZOS), poi
   `blender.exe --background --factory-startup --python tools/blender/ultratex_apply_color.py -- <c>_slim.glb wear_<capo>_<outfit> <colore.jpg> <c>_slim_ut.glb`;
   per la versione alta lo stesso su `<c>.glb` → `<c>_ut.glb` con l'albedo a 1024 PNG. La normal map resta quella del
   bake.
   **Capi con metallo** (maglia, piastre): aggiungi `--orm <roughness.png> <metallic.png> --metal-gain <g>
   --rough-floor 0.35` (mappe UltraTex 4K) e regola `<g>` finché `WEAR` dà il metallo sotto `METAL_MAX`: il valore
   dipende dal capo (cotta `huscarl` 1.2 → metallo 0,34; bracciali `huscarl` 0.6 → 0,44; con 2 e senza
   `--rough-floor` il metallo sembrava bagnato). I valori usati vanno nel `.txt` del capo.
   **Capi con pezzi sovrapposti (lame, fasce, piastre, alette): sempre `--fill-hidden`** (problema noto «Macchie chiare
   sotto i pezzi sovrapposti»); il log `HIDDEN facce coperte N su M` dice quante ne ha riempite.
6. Poi si continua da `SKILL.md`, passo 5 (finitura) e 6 (prova). All'approvazione le
   mappe UltraTex 4K vanno accanto alla versione alta in `art/blender/…`
   (`wear_<capo>_<outfit>_ultratex_albedo_vNN_4k.png`).

Tinta: UltraTex può saturare troppo (stivali: cuoio s 0,73 contro 0,47 del concept, arancione accanto a guanti e
cintura). Confronta la tinta media (pixel con rosso > blu + 0,12) dell'albedo con quella del concept e correggi in HSV
sull'albedo 4K prima di ridurla (stivali: s ×0,71, v ×0,85); giudica nel viewer con l'outfit intero, non in
`preview_model`.

Luminanza: UltraTex può anche **schiarire** troppo (elmo `huscarl` v01: acciaio a 0,34 contro 0,17 del concept e 0,14
dei bracciali; in gioco chiaro e azzurrino accanto al torso, icona argento). Misura sempre la luminanza media dei pixel
del capo (escluso lo sfondo, luminanza < 0,6) su concept e albedo; se sono lontane, correggi il valore in HSV
sull'albedo 4K prima di ridurla (elmo: s ×0,7, v ×0,5 → 0,175). Si vede subito anche all'icona: se esce più chiara
dei capi dello stesso outfit, il problema è qui.

**Stivali morbidi (`build_boots`): punta accartocciata** (c'era dalla v01: le dita del corpo in `make_wear`, ~470 vertici in 5 cm). Prima di
UltraTex: `tools/_archivio/blender/boots_toe_fix.py -- <stivali.glb> <out.glb> <uv_mask.json>` (levigatura + proiezione radiale
sull'inviluppo convesso della punta, 8,5 cm sfumati in 3,5) e `tools/_archivio/blender/boots_toe_maps.py -- <out.glb>
<uv_mask.json> <out_maps.glb>` (normal map piatta e occlusione uniforme sulla punta, sennò le vecchie grinze tornano).
Stessi due passi sulla versione alta. Poi UltraTex sulla mesh corretta (nome nuovo in `input/3d/`).

Attenzione: la passata di colore dell'outfit («Passata finale dell'outfit», `passata-finale.md`: `shade_outfit.py` senza `--rough-only`)
ricolora verso le tinte comuni e sovrascriverebbe il colore UltraTex: non lanciarla su un capo colorato da UltraTex.

Problema noto (2026-12-13): `ultratex_apply_color.py` cercava l'immagine del colore seguendo solo il primo ingresso dei
nodi; con i colori dei vertici nel `.glb` l'import mette un nodo MIX in mezzo e lo script andava in `IndexError`. Ora
segue qualsiasi ingresso collegato. I colori dei vertici però moltiplicano il colore anche in gioco: toglierli dal capo
prima dell'export (lo strato ricavato dal corpo li eredita).
