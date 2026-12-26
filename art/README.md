# Risorse grafiche — convenzioni

## Struttura

```
frostborn-like/            ← è la radice del progetto Godot (res://)
├─ art/                    sorgenti di lavoro, NON importate da Godot (.gdignore)
│  ├─ _inbox/              candidati da revisionare (si svuota dopo la scelta)
│  ├─ concept/             immagini di riferimento approvate (input per il 3D)
│  ├─ animations/          clip candidate fatte da script, prima di entrare nel gioco (es. kicks/)
│  └─ blender/             file .blend sorgente (solo in locale, fuori da git: fare backup; su git solo il corpo in uso)
├─ assets/                 file finali usati dal gioco (importati da Godot)
└─ comfy/                  workflow ComfyUI e output grezzi (.gdignore)
```

Le sottocartelle di `concept/`, `blender/` e `assets/` seguono **la stessa gerarchia**:
`<macro>/<categoria>/<oggetto>/` → es. `items/tools/pickaxe/`.

Macro previste: `items` (tools, weapons, wear, resources, consumables), `characters`, `creatures`, `environment` (props, buildings, ground = texture del terreno), `ui` (icons, hud, loading = artwork di caricamento).
Le cartelle si creano solo quando serve la prima risorsa.

## Nomi dei file

`<categoria>_<oggetto>_<variante>_<tipo>_v<NN>.<ext>` — tutto minuscolo, inglese, underscore.

- **categoria**: `tool`, `weapon`, `wear` (vestiti e armature indossabili), `build` (pezzi della Costruzione, in `environment/buildings/`), `ruin` (rovine delle zone: capanna crollata, palizzata rotta, carro rotto, in `environment/ruins/`), `bag` (zaini e sacchi che allargano lo Zaino, in `items/bags/`), `res`, `prop`, `char`, `ui`…
- **variante**: `base` = forma master; poi il materiale: `wood`, `stone`, `iron`, `gold`… Per i vestiti (`wear`) la variante è l'**outfit** a cui il capo appartiene, es. `wear_tunic_base`; cartelle per outfit (`items/wear/<outfit>/`), regole in `docs/character.md` → "Outfit: capi, nomi e rarità".
- **corpo** (solo per ciò che dipende dal corpo: corpi, teste, vestiti): `male`/`female` prima del tipo, es. `wear_tunic_leather_male_model_v01.glb`. Dettagli in `docs/character.md`.
- **tipo**: `concept`, `model`, `albedo`, `normal`, `icon`…
- **vNN**: versione, si incrementa invece di sovrascrivere.

Esempi: `tool_pickaxe_base_concept_v01.png`, `tool_pickaxe_iron_model_v01.glb`, `tool_pickaxe_stone_icon_v01.png`.

## Flusso

1. Genera in ComfyUI → candidati in `art/_inbox/<oggetto>/` con `prompt.txt`.
2. Scelto il candidato → si sposta in `art/concept/...` rinominato `_v01`; gli altri si cancellano.
3. Immagine → 3D (TRELLIS.2, output grezzo in `comfy/output/`) → ritocco in `art/blender/...`.
4. Export finale (`.glb`, texture) → `assets/...`.
5. Icona: render del modello finale (una per variante di materiale) → `assets/...` accanto al modello, es. `tool_pickaxe_iron_icon_v01.png`. Obbligatoria per gli oggetti da inventario (tools, weapons, resources, consumables); non serve per ambiente, personaggi, creature. Regole di stile in `art/style-guide.md`.
6. Ogni passaggio approvato aggiorna `art/catalog.md`.

## Cosa va su git

- **Su git (binari in LFS)**: concept approvati in `art/concept/` e tutto `assets/` (`.glb`, texture, icone) — solo versioni approvate.
- **Basi dei capi** in `art/wear_bases/<base>/` (su git, LFS): forma approvata dei capi di un outfit sul corpo attuale, da ricolorare per outfit nuovi con lo stesso taglio (README nella cartella). Senza colore, o col colore approvato se lo dipingono i nostri script (`hunter`). I `.glb` e, se la forma viene da 3D Builds, la scultura in `sculpt/`; il `.blend` resta in locale.
- **Solo in locale**: `art/blender/` e ogni `.blend`, `comfy/output/` (output grezzi ComfyUI e TRELLIS.2). Pesanti e salvati spesso: in LFS consumerebbero lo spazio gratuito a ogni salvataggio. Vanno coperti con un backup esterno (cartella sincronizzata o disco).
- **Eccezione: il `.blend` del corpo in uso** (`art/blender/characters/char_body_base_male_v10.blend`, 22 MB), su git per scelta dell'utente del 2026-12-23: serve a ogni vestito nuovo. Si aggiorna solo quando cambia il corpo, col nome nuovo anche in `.gitignore`. Dentro ci sono il manichino e tre clip del pacchetto Human comprato: va bene finché la repo è privata, prima di aprirla va tolto.
- Spazio LFS usato: GitHub → Settings → Billing and licensing → Usage.

## Ambiente installato

- ComfyUI Desktop v0.47.4 in `Z:\Zzino\Programs\Game Dev\Comfy UI\ComfyUI`; modelli FLUX.2 Klein 4B fp8 + qwen_3_4b + flux2-vae.
- TRELLIS.2: modelli in `Z:\Comfy-Desktop\ComfyUI-Shared\models`, workflow `comfy/workflows/trellis2_i2m.json` (solo ramo TRELLIS.2). Budget per categoria in `art/style-guide.md` → "Budget modelli 3D".
- HY-Motion (animazioni da testo, solo prove, licenza esclusa in UE): workflow `comfy/workflows/hymotion_t2m.json`, conversione `tools/blender/hymotion_npz_to_glb.py` (`docs/character.md` → "Animazioni generate con HY-Motion").
- Godot 4.7.2 con Terrain3D 1.1.0; plugin GodotPrompter di Claude Code (skill, non un addon di Godot); Blender 5.3.1. Server MCP in `.mcp.json` (comfy-mcp, godot, blender: addon da attivare in Blender; meshy e tripo remoti, login con `/mcp`).
- Plugin Claude Code `blender-agent-skills` 2.1.1 ([EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills), 28 skill `blender-*`), attivo solo in questo progetto (scope `local`, `.claude/settings.local.json`, con `BLENDER_EXE`). Priorità rispetto alle skill di progetto: `CLAUDE.md` → «Asset: usa sempre le skill».
- MPFB2 2.0.18 (MakeHuman per Blender, estensione installata da file nel repository "User Default"): base del corpo del personaggio (`docs/character.md` → "Piano").

## Catalogo

Lo stato di ogni oggetto (concept, modello, icona) è in `art/catalog.md`. Seed, prompt e origine di ogni file stanno nel `.txt` accanto al file.
