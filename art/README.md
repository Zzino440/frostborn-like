# Risorse grafiche — convenzioni

## Struttura

```
frostborn-like/            ← diventerà la radice del progetto Godot (res://)
├─ art/                    sorgenti di lavoro, NON importate da Godot (.gdignore)
│  ├─ _inbox/              candidati da revisionare (si svuota dopo la scelta)
│  ├─ concept/             immagini di riferimento approvate (input per il 3D)
│  └─ blender/             file .blend sorgente
├─ assets/                 file finali usati dal gioco (importati da Godot)
└─ comfy/                  workflow ComfyUI e output grezzi (.gdignore)
```

Le sottocartelle di `concept/`, `blender/` e `assets/` seguono **la stessa gerarchia**:
`<macro>/<categoria>/<oggetto>/` → es. `items/tools/pickaxe/`.

Macro previste: `items` (tools, weapons, resources, consumables), `characters`, `creatures`, `environment` (props, buildings, terrain), `ui` (icons, hud).
Le cartelle si creano solo quando serve la prima risorsa.

## Nomi dei file

`<categoria>_<oggetto>_<variante>_<tipo>_v<NN>.<ext>` — tutto minuscolo, inglese, underscore.

- **categoria**: `tool`, `weapon`, `res`, `prop`, `char`, `ui`…
- **variante**: `base` = forma master; poi il materiale: `wood`, `stone`, `iron`, `gold`…
- **tipo**: `concept`, `model`, `albedo`, `normal`, `icon`…
- **vNN**: versione, si incrementa invece di sovrascrivere.

Esempi: `tool_pickaxe_base_concept_v01.png`, `tool_pickaxe_iron_model_v01.glb`, `tool_pickaxe_stone_icon_v01.png`.

## Flusso

1. Genera in ComfyUI → candidati in `art/_inbox/<oggetto>/` con `prompt.txt`.
2. Scelto il candidato → si sposta in `art/concept/...` rinominato `_v01`; gli altri si cancellano.
3. Immagine → 3D (TRELLIS.2) → ritocco in `art/blender/...`.
4. Export finale (`.glb`, texture) → `assets/...`.
5. Icona: render del modello finale (una per variante di materiale) → `assets/...` accanto al modello, es. `tool_pickaxe_iron_icon_v01.png`. Obbligatoria per gli oggetti da inventario (tools, weapons, resources, consumables); non serve per ambiente, personaggi, creature. Regole di stile in `art/style-guide.md`.
6. Ogni passaggio approvato aggiorna `art/catalog.md`.

## Catalogo

Lo stato di ogni oggetto (concept, modello, icona) è in `art/catalog.md`. Seed, prompt e origine di ogni file stanno nel `.txt` accanto al file.
