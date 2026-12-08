# playground/ — scene di prova

Qui si provano asset e idee (texture, modelli, luci, prestazioni) **senza toccare il gioco**.

## Regole
- Niente in `game/`, `data/` o `assets/` deve mai puntare a file di `playground/`. Il contrario sì: il playground usa gli asset veri.
- Ogni prova in una sua cartella: `playground/<prova>/<prova>.tscn` (+ eventuali file suoi). Da buttare quando non serve più.
- Il playground **non va nell'export**: nel preset di esportazione (quando lo creeremo) mettere in *Resources → Filters to exclude* `playground/*`.
- Si avvia senza cambiare la scena principale: apri la scena e premi **F6** (Esegui scena corrente).

## Cosa c'è
| Cartella | Cosa |
|---|---|
| `common/` | `playground_camera.gd` (camera dall'alto: WASD/frecce o trascina per muoverti, rotella o pizzico per lo zoom), `debug_overlay.tscn` (FPS, draw call, VRAM, risoluzione; F3 lo nasconde) |
| `model_review/` | Revisione di un modello 3D candidato: `candidate.glb` (fuori da git, sovrascritto a ogni modello) su piano neutro con luce del gioco e capsula di 1,8 m. **Tab** = camera libera / camera di gioco (55°), **F** = wireframe, trascina = ruota, rotella = zoom. In basso: triangoli, dimensioni in metri, texture, peso del file. |
| `terrain_test/` | Terreno Terrain3D con le texture di `assets/environment/ground/`. Capsula alta 1,8 m per giudicare la scala. Fuori dalle regioni il terreno è piatto e infinito (`world_background = Flat`); per dipingere o scolpire crea una regione con gli strumenti di Terrain3D (i dati vanno in `terrain_test/terrain_data/`). Le texture si aggiungono in `terrain_test_assets.tres`. |
