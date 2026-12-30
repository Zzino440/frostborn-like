# Alberi da script

Alberi interi senza crediti: fronde dipinte, crescita, piede con le radici, tacca, ceppo, caduta, neve e vento. Decisioni e criteri: [docs/world.md](../../docs/world.md) → «Alberi: una famiglia per terra». Il primo è l'**abete** (approvato e nel gioco dal 2026-12-30): tre forme, un ceppo, un fondo di tronco.

Serve Python con `numpy` e `pillow`. `S` = cartella di lavoro fuori dal progetto, percorso Windows.

| Passo | Comando | Cosa fa |
|---|---|---|
| 1. Fronde | `python tools/trees/frond.py S` (~25 s) | quattro rametti di aghi veri dipinti dall'alto, asciutti e con la loro neve: `cells.npy`, `atlas_view.png` da guardare |
| 2. Alberi | `python tools/trees/fir.py S --seeds 1,2,3` (~60 s) | `tree_fir_a/b/c.glb`, `tree_fir_stump.glb` (ceppo), `tree_fir_butt.glb` (fondo del tronco che cade) e le tre texture comuni: `fronds.png`, `wood.png`, `cut.png` (legno fresco). Deve dire `ATTACCO ok`: ogni fronda parte dal legno, a meno di 6 mm |
| 3. Nel gioco | copiare tutto in `assets/environment/trees/<specie>/` coi nomi `tree_<specie>_…_v01` | i `.glb` sono solo forma: nel `.import` i materiali «fronde» e «legno» puntano ai due `.tres` della specie |
| 4. Foto e filmati | `bash tools/trees/shots/shots.sh <cosa> S` | `row` (accanto al pino), `close`, `notch`, `map`, `wind`, `chop`, `cost`, `cover`; opzioni nella testata. Fotogrammi in fila: `shots/strip.py` |

`trunk.py` = piede e radici (una forma sola col tronco, corteccia e muschio dipinti sulla forma) · `cut.py` = taglio, cima del ceppo, fondo del tronco.

Nel gioco: `game/world/ambience/tree_fronds.gdshader`, `tree_wood.gdshader` e la parte comune `tree_sway.gdshaderinc` (vento, frustata, affondamento) · `game/systems/harvest/tree_node.gd` (forma, tacca, ceppo) e `felling.gd` (caduta) · `game/world/terrain/crown_litter.gd` (tappeto di aghi) · `GroundMaps` (il suolo che il piede legge).

## Regole che tengono insieme i pezzi
- **Un piede solo per albero e ceppo**: il ceppo nasce da `trunk.mesh(top=.69)`, lo stesso piede dell'albero in piedi; il fondo del tronco ha le schegge che combaciano. Una specie nuova vuole il suo piede, quindi il suo ceppo.
- **La tacca sta dove batte l'accetta**: filo a 0,66 m da terra, ~55° a sinistra di chi taglia (misurato col PG vero). `CUT_Y .68`, `HALF .12`, `DEEP .235`, `R .19` sono scritti uguali in `cut.py`, `tree_wood.gdshader` e `felling.gd`: si cambiano insieme.
- **Vertici.** Fronde: colore r = luce del cielo, g = tono, b = quanto flette (0 tronco, 1 punta), a = colmo della neve; UV2.x = fase del ramo (vento e neve che cade un ramo alla volta). Legno: r = luce, g = secco, b = flessione, a = 1 − pigna; UV2 = fase, peso del suolo; UV2.x 1 = bordo del ceppo, 3 = legno fresco. Nello shader UV2 si confronta con tolleranza: Godot la comprime.
- **Il punto Python (x, y, z) in Godot è (x, z, −y)**: un angolo attorno al tronco cambia segno.
- **La camera non gira mai**: l'albero si costruisce per quella vista, si gira di ±35° e si specchia. Con l'albero specchiato `Basis.get_scale()` è negativa: la misura si prende da `basis.y.length()`.
- **Il piede legge il suolo**: `GroundMaps` dà quattro mappe globali, un punto per metro: `floor_height` (altezza), `floor_look` (tinta e neve), `floor_lean` (pendenza), `floor_drift` (dune). La lettiera fra le radici è la texture del terreno che l'albero ha sotto: `floor_tex` e `floor_mean` (il suo colore medio) nel materiale del legno, la stessa di `litter_id` nella scena. La neve ha la formula di `terrain_light.gdshader`: se cambia là, cambia anche in `floor_snow`.
- **Neve al suolo sotto la chioma** (`SnowLay._shelter`, l'alfa del color map, `d` = metri dal tronco, `e` = `d` col bordo mosso dal rumore): `−0.62 × (1 − smoothstep(0.7, 2.7, e)) + 0.80 × exp(−max(d − 0.5, 0) / 0.42)`: poca sotto i rami, ammucchiata contro il tronco. Senza il mucchio l'orlo del piede si vede.
- **Niente neve nel passaggio delle ombre** (`IN_SHADOW_PASS`): lì contano solo i ritagli.
- **Chi scrolla l'albero non pulisce il piede**: `snow_shed` libera rami e fusto, non le radici; sul legno fresco niente neve.
- Colori: tinta degli aghi `1.13, 1.08, 0.97`; legno fresco `bd8c55`, `9c6a3a`, `633d22`.

## Quanto costa
Numeri e confronto col pino: [docs/optimization.md](../../docs/optimization.md) → «Alberi nuovi». In breve, su PC: quattro volte i triangoli del pino, stesso costo; gli aghi nel vento tremolano meno (da −23% a −52%). **Telefono: da misurare.**

**Suolo coperto** dalla camera di gioco (`cover`): 10,1 · 9,1 · 9,0 m² contro i 9,7 del pino, anche se a e b sono più alti (5,5 e 6,0 m contro 5,0): la chioma è più stretta. Una specie nuova resta lì attorno.

## Una specie nuova nel gioco
1. **Scena** `game/world/tree_<specie>/tree_<specie>.tscn`, copia di `tree_fir.tscn`: `tree_node.gd` sulla radice, `looks` (le forme), `butt`, `stump`, `litter_id` (la texture del terreno che la chioma lascia sotto), schegge (`hit_fx`). E la scena del suo ceppo.
2. **Chioma e neve**: il nome della scena in `SnowLay.LEAFY`; se non ha aghi, cosa vola quando cade (`Litter.Kind` in `felling.gd`).
3. **Dove cresce**: `tree_kinds` e pesi nella scena della terra. Il ceppo di rovine e bauli segue da solo: è quello del primo di `tree_kinds`.
4. **Prove**: `run_tests.sh test_trees atmosphere ground living_world`. `test_trees` trova da sola ogni specie con `tree_node.gd` e deve dare `TREES ok`; in `test_ground.gd` scena e ceppo vanno in `UPRIGHT`.
5. **Foto** in gioco (`map --only=tree_<specie>`), asciutto e con la neve a 0,4 e 0,7, poi bufera; costo e telefono prima della specie dopo.

## Problemi noti
- **Niente alpha-to-coverage sugli aghi**: porta le fronde nel passaggio dei trasparenti e la sagoma azzurra del PG sparisce dietro la chioma. Solo ritaglio (`ALPHA_SCISSOR_THRESHOLD`).
- **Facce girate al rovescio** nel piede (buchi neri da un lato): `glb()` le raddrizza.
- **Spiraglio fra corteccia e legno in cima al ceppo**: lo chiude l'anello scuro `plug()` di `cut.py`.
- **Macchie scure a terra nelle foto**: sono ombre di contatto e luoghi della mappa che la prova nasconde; `tree_shot.gd` li toglie prima che si dipingano.
- Un'immagine con l'alfa a zero perde il colore quando PIL la rimpicciolisce (aloni scuri attorno agli aghi): si usa `trunk.shrink`.
- **Import con l'editor di Godot aperto**: `--headless --import` nel progetto rompe la cache (`CLAUDE.md`). Se i file servono subito a una prova, si importano in un progetto vuoto a parte con gli stessi percorsi `res://` e si copiano i risultati in `.godot/imported/`; altrimenti li importa l'editor appena torna in primo piano.
- **Tacca grigia nelle foto**: è quella di un salvataggio, tagliata da tempo (`cut_new` a 0). Mentre si taglia il gioco la mette a 1.
