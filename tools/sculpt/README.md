# Creature scolpite da script

Un nemico umanoide intero, senza crediti e senza Blender aperto: forme, colore, scheletro e animazioni escono da questi file. Provato con il **Portachiusa** (`gatekeeper`, 2026-12-27), lo **Scarno** (`gaunt`), il **Veglio** (`swathed`) e i **Legati** (`bound`, 2026-12-28): [docs/dungeon.md](../../docs/dungeon.md) → «Le figure delle cripte».

Serve Python con `pip install bpy numpy scipy scikit-image xatlas pillow` (bpy 5.3.1). `F` = nome della figura, `S` = cartella di lavoro fuori dal progetto.

| Passo | File | Cosa fa |
|---|---|---|
| 1. Forme | `sdf.py` (attrezzi), `F.py` (la figura), `paint.py` (materiali) | ogni pezzo è una somma di volumi morbidi: corpo, stoffa, pelo, corda, legno; ognuno col suo materiale |
| 2. Mesh e texture | `python3 build.py F S 1024` (30 s – 2 min) | volumi → triangoli leggeri, UV, colore, normali, ORM e luce presi dalle forme |
| 3. Scheletro | `python3 rig.py F S S/m.glb` | pesi dalla posizione; ossa coi nomi dei pacchetti Human (`bones.py`) più quelle sue (`Door`, `Bar`, barba, stoffa, capelli) |
| 4. Movimento | `motion.py` (attrezzi), `python3 F_clips.py S/m.glb S/anim.glb` (~1 min) | le clip, scritte come pose chiave del corpo; stampa per ognuna quanto mani e piedi mancano il punto (sotto 0,15) |
| 5. Guardarla subito | `python3 look.py F S foto.png --clip=walk,rake@0/.4/.8` | una posa per ogni secondo scritto dopo `@`, senza Blender e senza Godot, da ogni lato: è il modo di correggere forme e gesti |
| 6. In Godot | copiare `S/anim.glb` in `assets/creatures/<nome>/`, importare | mappa ossa `humanpack_bone_map.tres` nel `.import`; nei `.jpg.import` estratti `compress/mode=2` e `detect_3d/compress_to=0` (le normali anche `compress/normal_map=1`), poi `--import`: `test_textures.gd` |
| 7. Nel gioco | `tools/godot/clip_sheet.gd`, `tools/godot/coffin_film.gd` | un foglio di fotogrammi per clip, e il filmato dello scontro |

**Perché i movimenti non sembrano meccanici** (`motion.py`): prima si muove il bacino, poi petto, spalle, braccio e per ultima l'arma, ognuno in ritardo sul precedente; il peso passa sul piede che regge prima che l'altro si stacchi; i piedi non scivolano; ogni colpo ha carico, scatto, oltre e ritorno lento; barba e stoffa seguono con una molla; il fermo respira e non è mai uguale fra destra e sinistra. Una clip nuova si scrive così, non spostando un braccio solo.

## Una figura nuova
1. `F.py`, copiando la più vicina: misure (`JOINTS`, `FINGERS`), pezzi (`PARTS`: forme, scatola, passo, triangoli, atlante), `OBJECTS` (i nodi del modello), `WEIGHTS`, quello che tiene in mano (`PROPS`, `HELD`) e quello che pende (`HANGING`), i suoi materiali in `PAINT`. Una seconda luce (le vene dello Scarno che beve) va in `EXTRA`, un secondo colore (il Veglio bruciato) in `SKINS`: si guardano con `look.py --glow=` e `--skin=`, le parti di una veste sola si tolgono con `--hide=`.
   Una veste lunga: catene di ossa attorno ai fianchi (`Gown…1`, `Gown…2`) e uno strascico, con le loro molle in `SWINGS` di `motion.py` (`gown`, `train`); `FLOOR` le tiene fuori dal pavimento, `SKIRTS` fuori dalle gambe. Capelli lunghi e corde sulla schiena o sul petto sono `laid`: chinandosi restano appoggiati invece di passare attraverso il busto. Un bastone si tiene dal suo osso (`ROD`).
2. `F_clips.py`: `clips()` ritorna {nome: (secondi, funzione del tempo[, True se gira in tondo])}. I secondi dell'impatto sono gli stessi di `windup` nelle mosse. Un gesto che esce dalle due parti si scrive una volta sola: `mirror` (`motion.py`). Un corpo steso per terra o per aria si gira tutto intero con `lie`.
3. Quello che cresce addosso in ogni terra sono oggetti a parte con lo stesso nome del corpo: `IceBody`, `RootsBody`. Li accende `CryptFigure`, che dà anche luce, tinta, polvere e risveglio: la scena nuova eredita da lì.
4. **Fin dove arriva**: `tools/godot/measure_reach.gd -- <nome>` dice dove sta la mano all'impatto; `reach` della mossa = quello (per 1,1, la misura dei morti col nome) più 0,15 m. Se è corto si allunga il passo nella clip, non il numero.
5. Una prova sua (`tools/godot/test_gaunt.gd` è il modello): impatti a tempo coi gesti, clip senza scatti, mani e piedi a terra.
6. Voci sue: `tools/audio/build_crypt_sounds.py`, montate sui secondi delle clip, poi `check_sync.py`.

## Oggetti che si portano addosso
Gli zaini (`packs.py`, `pack_base.py`) usano solo il passo 2, coi volumi della loro icona (`bags.py`); poi `tools/blender/make_pack.py` → `docs/character.md` → «Lo zaino addosso».

## Problemi noti
- **Una mesh e un osso con lo stesso nome**: il glTF rinomina l'osso (`Bar` → `Bar_2`) e in Godot niente si aggancia più, senza errori. Nomi diversi.
- Pezzi sottili strappati dalla riduzione: `build.py` li ingrossa di un filo e chiude i vuoti prima di ridurre.
- Gli occhi e quello che si accende stanno nell'emissione del materiale, un `BaseMaterial3D`: li leggono risveglio (`CoffinWake`) e dissolvenza (`Passing`).
- **Il corpo che buca i vestiti** quando si china o corre: la pelle finisce poco sotto l'orlo che la copre (il busto dei Legati sotto la corda dei calzoni), non continua dentro. Si vede solo in movimento e da dietro: `look.py --clip=run@.1,... --views=180/5`.
- Vene e disegni sulla pelle vanno proiettati sulla superficie (`_channels` in `gaunt.py`): segnati a mano con pochi punti finiscono dentro la carne e non si vedono.
- Trama della stoffa a macchie nere in gioco (zaino di canapa): rilievo dei fili troppo alto (0,005 → 0,002) e l'ombra degli incavi calcolata sulla trama invece che sulla forma liscia.
