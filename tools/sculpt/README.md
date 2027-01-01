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
I corredi dei draugr (`draugr_kin.py`, `draugr_guises.py`) anche, sulla distanza da un corpo che esiste già, col suo stesso scheletro; poi `tools/godot/bake_guises.gd` → `docs/dungeon.md` → «Draugr diversi l'uno dall'altro».

**Bastoni del mago** (2026-12-28): `staves.py` (legno, corteccia, nodi, spago, penne, brace, crepe che ardono) e una figura per bastone, `staff_base.py`, `staff_seer.py`, `staff_stag.py` e `staff_cinder.py` (drago: collo su una curva, testa a sezioni, zanne e spine fatte a mano in `MADE`):
`python tools/sculpt/build.py staff_seer <cartella> 512`, poi `tools/blender/make_staff.py -- <out.glb> staff_seer <cartella>` → skill `asset-3d` → 2c. Chi ha un davanti (cervo, drago) dice `FACING`, i gradi perché in mano guardi avanti.

## Vestiti
Le vesti lunghe (`gown.py` la base, `seer.py` l'outfit del veggente): il passo 2 lo lancia `tools/wear_3dbuilds/outfit.sh <outfit>`, che poi fa pesi, prova nei gesti ed
export come per gli altri outfit → skill `asset-outfit` → `references/scolpito.md`. Una figura può dire in più, tutto facoltativo:

| Voce | Cosa fa |
|---|---|
| `ALSO` | altri file da cui prende gli attrezzi: `build.py` ci accende e spegne il rilievo fine insieme al suo |
| `HALVED` | pezzi a metà, da specchiare sul piano di mezzo (texture due volte più fitta) |
| `UNSEEN` | per pezzo, le facce che non si vedono mai (`back_of` di `gown.py`: il rovescio): si tolgono prima di ridurre, il taglio si liscia (`even`) e le fessure si cuciono (`sew`); se ne resta una, `build.py` scrive `  ! <pezzo>: buco o fessura` |
| `WHOLE` | per un pezzo tagliato da uno più lungo, la forma intera da cui prendere le normali |
| `SHEETS` | lamine sottili (penne, nastri): normali dritte fino all'orlo |
| `SHADE` | quanta luce resta in fondo alle pieghe (0,12; stoffe chiare 0,32) |
| `furs()` | le linee dei bordi di pelo, per `tools/wear_3dbuilds/fur_cards.py` |

## Problemi noti
- **Una mesh e un osso con lo stesso nome**: il glTF rinomina l'osso (`Bar` → `Bar_2`) e in Godot niente si aggancia più, senza errori. Nomi diversi.
- **Stoffa strappata o a macchie scure in gioco**: quasi sempre è il rovescio → skill `asset-outfit` → `references/scolpito.md` → «Problemi noti».
- Pezzi sottili strappati dalla riduzione: `build.py` li ingrossa di un filo e chiude i vuoti prima di ridurre.
- Gli occhi e quello che si accende stanno nell'emissione del materiale, un `BaseMaterial3D`: li leggono risveglio (`CoffinWake`) e dissolvenza (`Passing`).
- **Il corpo che buca i vestiti** quando si china o corre: la pelle finisce poco sotto l'orlo che la copre (il busto dei Legati sotto la corda dei calzoni), non continua dentro. Si vede solo in movimento e da dietro: `look.py --clip=run@.1,... --views=180/5`.
- Vene e disegni sulla pelle vanno proiettati sulla superficie (`_channels` in `gaunt.py`): segnati a mano con pochi punti finiscono dentro la carne e non si vedono.
- Trama della stoffa a macchie nere in gioco (zaino di canapa): rilievo dei fili troppo alto (0,005 → 0,002) e l'ombra degli incavi calcolata sulla trama invece che sulla forma liscia.
