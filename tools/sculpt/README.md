# Creature scolpite da script

Un nemico umanoide intero, senza crediti e senza Blender aperto: forme, colore, scheletro e animazioni escono da questi file. Provato il 2026-12-27 con il **Portachiusa** (`gatekeeper`, [docs/dungeon.md](../../docs/dungeon.md) → «Le tre figure delle cripte»).

Serve Python con `pip install bpy numpy scipy scikit-image xatlas pillow` (bpy 5.3.1). `S` = cartella di lavoro fuori dal progetto.

| Passo | File | Cosa fa |
|---|---|---|
| 1. Forme | `sdf.py` (attrezzi), `gatekeeper.py` (il personaggio) | ogni pezzo è una somma di volumi morbidi: corpo, stoffa, pelo, corda, legno; ognuno col suo materiale |
| 2. Mesh e texture | `python3 build.py S 1024` (~2 min) | volumi → triangoli leggeri, UV, colore, normali, ORM e luce presi dalle forme |
| 3. Scheletro | `python3 rig.py S S/m.glb` | pesi dalla posizione; ossa coi nomi dei pacchetti Human più quelle sue (`Door`, `Bar`, barba, stoffa) |
| 4. Movimento | `motion.py` (attrezzi), `python3 gatekeeper_clips.py S/m.glb S/anim.glb` (~1 min) | le clip, scritte come pose chiave del corpo; stampa per ognuna quanto le mani mancano la presa (sotto 0,15) |
| 5. In Godot | copiare `S/anim.glb` in `assets/creatures/<nome>/`, importare | mappa ossa `humanpack_bone_map.tres` nel `.import`; nei `.jpg.import` estratti `compress/mode=2` e `detect_3d/compress_to=0` (le normali anche `compress/normal_map=1`), poi `--import`: `test_textures.gd` |
| 6. Guardarle | `tools/godot/clip_sheet.gd` | un foglio di fotogrammi per clip, dal modello vero |

**Perché i movimenti non sembrano meccanici** (`motion.py`): prima si muove il bacino, poi petto, spalle, braccio e per ultima l'arma, ognuno in ritardo sul precedente; il peso passa sul piede che regge prima che l'altro si stacchi; i piedi non scivolano; ogni colpo ha carico, scatto, oltre e ritorno lento; barba e stoffa seguono con una molla; il fermo respira e non è mai uguale fra destra e sinistra. Una clip nuova si scrive così, non spostando un braccio solo.

**Una figura nuova**: un file come `gatekeeper.py` e uno come `gatekeeper_clips.py`. I secondi dell'impatto (`IMPACT`) sono gli stessi di `windup` nelle mosse: `tools/godot/test_gatekeeper.gd` lo controlla.

## Problemi noti
- **Una mesh e un osso con lo stesso nome**: il glTF rinomina l'osso (`Bar` → `Bar_2`) e in Godot niente si aggancia più, senza errori. Nomi diversi.
- Pezzi sottili strappati dalla riduzione: `build.py` li ingrossa di un filo e chiude i vuoti prima di ridurre.
- Gli occhi e quello che si accende stanno nell'emissione del materiale, un `BaseMaterial3D`: li leggono risveglio (`CoffinWake`) e dissolvenza (`Passing`).
