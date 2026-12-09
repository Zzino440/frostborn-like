# playground/ — scene di prova

Qui si provano asset e idee (texture, modelli, luci, prestazioni) **senza toccare il gioco**.

## Regole
- Niente in `game/`, `data/` o `assets/` deve mai puntare a file di `playground/`. Il contrario sì: il playground usa gli asset veri.
- Il codice che il gioco userà (personaggio, camera, sistemi) va in `game/` anche se nasce per una prova: qui restano solo le scene di prova e i loro script di supporto.
- Ogni prova in una sua cartella: `playground/<prova>/<prova>.tscn` (+ eventuali file suoi). Da buttare quando non serve più.
- Il playground **non va nell'export**: nel preset di esportazione (quando lo creeremo) mettere in *Resources → Filters to exclude* `playground/*`.
- Si avvia senza cambiare la scena principale: apri la scena e premi **F6** (Esegui scena corrente).

## Cosa c'è
| Cartella | Cosa |
|---|---|
| `common/` | `playground_camera.gd` (camera dall'alto: WASD/frecce o trascina per muoverti, rotella o pizzico per lo zoom), `debug_overlay.tscn` (FPS, draw call, VRAM, risoluzione; F3 lo nasconde) |
| `map_preview/` | Anteprima di un pezzo di mappa con le texture approvate: prato, sentiero di terra con bordi sfumati, bosco con sottobosco, leggere colline. Tutto generato in memoria all'avvio (non salva dati del terreno); alberi (coni) e rocce sono segnaposto. Nell'Inspector del nodo `MapPreview`: `map_seed` per un'altra disposizione, larghezza sentiero, altezza colline, densità alberi. Stessa camera e overlay di `terrain_test`. |
| `model_review/` | Revisione di un modello 3D candidato: `candidate.glb` (fuori da git, sovrascritto a ogni modello) su piano neutro con luce del gioco e capsula di 1,8 m. **Tab** = camera libera / camera di gioco (55°), **F** = wireframe, trascina = ruota, rotella = zoom. In basso: triangoli, dimensioni in metri, texture, peso del file. |
| `sandbox/` | Il personaggio di prova (`game/player/`, base provvisoria Quaternius alta 1,8 m con capelli, barba e animazioni) si muove sul terreno di `terrain_test` (stesse texture e stessi dati: se scolpisci lì, cambia anche qui). **WASD/frecce** o **joystick virtuale** (in basso a sinistra, touch) per muoverti, rotella per lo zoom della camera. Oggetto in mano: pulsanti in alto a destra o tasti **1…9** (**0** = mani vuote); la lista è `held_items` nell'Inspector del nodo `Sandbox` (aggiungi lì un nuovo .glb). Ogni oggetto si impugna dal suo punto `Grip` (`finish_model.py --grip`), con le dita chiuse; se ha anche `Grip2` (`--grip2`) è a due mani: camminando lo porta in spalla con la destra. Una cassa da 1 m e un pilastro da 2,5 m come riferimento di scala e collisione. Colpi con **Spazio** o il pulsante in basso a destra: piccone (roccia di prova), lancia, accetta (taglio laterale: la roccia lascia il posto a un tronco di prova). Tasto **R**: gesto di raccolta da terra candidato (con la destra a mani vuote, con la sinistra se c'è un oggetto in mano; `pickup_loot_*.tres` in `sandbox/anim_candidates/`, vedi `docs/gameplay.md` → "Raccolta a mano"). Col piccone in mano il menu sopra «Piccona» (o il tasto **V**) sceglie quale colpo provare: l'attuale o un candidato messo in `sandbox/anim_candidates/` (fuori da git): un `.glb` di HY-Motion oppure un `.tres` con la clip già cotta, es. `…_presa.tres` con la sinistra sul manico (vedi `docs/character.md` → HY-Motion). |
| `terrain_test/` | Terreno Terrain3D con le texture di `assets/environment/ground/`. Capsula alta 1,8 m per giudicare la scala. Fuori dalle regioni il terreno è piatto e infinito (`world_background = Flat`); per dipingere o scolpire crea una regione con gli strumenti di Terrain3D (i dati vanno in `terrain_test/terrain_data/`). Le texture si aggiungono in `game/world/terrain/terrain_assets.tres` (comune a gioco e playground). |
