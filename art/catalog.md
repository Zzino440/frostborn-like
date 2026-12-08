# Catalogo asset

Una riga per **oggetto + variante**. Ogni colonna è un passaggio del flusso: la versione approvata (`v01`…) o `—` se manca.
Le skill aggiornano la propria colonna; seed, prompt e origine stanno nel `.txt` accanto a ogni file.

- **Concept**: solo per la variante `base` (forma master), in `art/concept/...`.
- **Modello**: `.glb` finale in `assets/...` (sorgente `.blend` in `art/blender/...`). Per le texture del terreno: il set di mappe (sorgenti in `art/concept/...`, versione impacchettata per Terrain3D in `assets/...`).
- **Icona**: obbligatoria per gli oggetti da inventario (tools, weapons, resources, consumables); `n/a` per gli altri. In `assets/...` accanto al modello.
- **Stato**: `concept ok` → `modello ok` → `completo` (tutte le colonne richieste piene).

| Oggetto | Cartella | Variante | Concept | Modello | Icona | Stato |
|---|---|---|---|---|---|---|
| tool_pickaxe | items/tools/pickaxe | base | v01 | v03 (v01 + punti Grip/Grip2, a due mani + manico 5 cm) | v01 | completo |
| tool_axe | items/tools/axe | base | v01 | — | — | concept ok |
| weapon_spear | items/weapons/spear | base | v01 | v01 (1,7 m, a una mano, punto Grip) | v01 | completo |
| ground_grass | environment/ground/grass | base | v01 | texture v01 (albedo/normal/roughness/height) | n/a | completo |
| ground_dirt | environment/ground/dirt | base | v01 | texture v01 (albedo/normal/roughness/height) | n/a | completo |
| ground_forest_floor | environment/ground/forest_floor | base | v01 | texture v01 (albedo/normal/roughness/height) | n/a | completo |
