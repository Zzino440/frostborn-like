# TODO

Idee e lavori rimandati. Lo stato del lavoro corrente sta in `CLAUDE.md` → "Stato del lavoro".

## Prossimi lavori

- [ ] Icone delle varianti di ogni modello 3D (`asset-icon`).
- [ ] Pino: variante `tall` con `tools/blender/make_pine_boughs.py`; concept `tall`/`dead`/`broken` da riallineare allo stile rado; vento sugli alberi in Godot.
- [ ] Oggetti bassi per riempire la base (in ordine di resa): ciuffi d'erba alta (anche come mesh del terreno in Terrain3D), cespugli, felci, ceppi, tronchi a terra, fiori; poi in `tools/godot/bake_base_draft.gd` (`docs/world.md`).
- [ ] Texture del sentiero per la prima mappa (`asset-texture`): forse superata, la base ora non ha sentieri disegnati.
- [ ] Modello 3D dell'accetta (`asset-3d`); varianti di materiale.
- [ ] Skill per kit modulari d'ambiente (catacombe…).
- [ ] Personaggio vero con scheletro e animazioni (piano in `docs/character.md`); animazioni da fermo/camminata con un attrezzo in mano; mano sinistra sul manico nelle animazioni d'azione a due mani.
- [ ] Interfaccia: `Theme` in Godot (`docs/ui.md`).

## Pipeline asset

- [ ] **Valutare Pixal3D come motore image→3D alternativo a TRELLIS.2.**
  Il template ComfyUI `3d_pixal3d_trellis2_image_to_model` supporta entrambi; abbiamo tenuto solo TRELLIS.2.
  Quando può servire: se TRELLIS.2 dà forme poco fedeli al concept (Pixal3D stima la camera con MoGe e allinea meglio la geometria all'immagine).
  Per provarlo: scaricare `pixal3d_int8_convrot.safetensors` (5,2 GB, `models/diffusion_models`, da huggingface.co/Comfy-Org/Pixal3D) e `moge_2_vitl_normal_fp16.safetensors` (631 MB, `models/geometry_estimation`, da huggingface.co/Comfy-Org/MoGe); riscaricare il template e confrontare sullo stesso concept.

- [ ] **Rivedere il budget complessivo del gioco** quando sapremo quanti modelli e asset ci saranno (oggetti × varianti di materiale, ambiente, personaggi).
  Oggi: budget per singolo modello in `art/style-guide.md` → "Budget modelli 3D" (piccone 0,22 MB). Da stimare: peso dell'APK e VRAM per scena.
  Leve se si sfora: atlas di texture condivise tra oggetti simili, varianti di materiale che riusano la mesh e cambiano solo il colore, `size_limit` delle texture nell'import di Godot, LOD sugli oggetti grandi.

## Addon da valutare

Regola in `CLAUDE.md` → "Addon Godot: segnalali sempre".

- [ ] **Terrain3D** (github.com/TokisanGames/Terrain3D) — *installato e abilitato (v1.1.0, 2026-12-08), provato in `playground/terrain_test`, su git con le librerie in LFS*.
  Perché: serve per il terreno della prima mappa (texture erba/terra/sottobosco/sentiero).
  Come aiuta: si dipingono i materiali a pennello nell'editor, si fondono in base alla height, LOD e scultura del terreno inclusi.
  Costo: GDExtension in C++, supporta il renderer Mobile, licenza MIT. Alternativa: mesh piana con shader di splatmap a 4 texture.

## Prove e test

- [ ] **Prova su telefono vero** (su PC, RTX 5070, `terrain_test` fa ~120 FPS col renderer Mobile): preset di export Android (SDK, template, keystore di debug) + deploy con un clic dall'editor; nel preset escludere `playground/*` ma fare un preset "playground" che parte da `sandbox/sandbox.tscn` (terreno + personaggio col joystick virtuale) per misurare gli FPS e provare i controlli touch sul dispositivo.
