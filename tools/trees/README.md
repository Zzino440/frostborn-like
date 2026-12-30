# Alberi da script

Alberi interi senza crediti: fronde dipinte, crescita, piede con le radici, tacca, ceppo, caduta, tronchi a terra, neve e vento. Decisioni e criteri: [docs/world.md](../../docs/world.md) → «Alberi: una famiglia per terra». Costi: [docs/optimization.md](../../docs/optimization.md) → «Alberi nuovi».

Serve Python con `numpy` e `pillow`. `S` = cartella di lavoro fuori dal progetto, percorso Windows, una per specie. Da un minuto a tre per specie.

| Specie | Si fa con | Nel gioco: `python tools/trees/into_game.py S …` |
|---|---|---|
| Abete | `frond.py S`, poi `fir.py S fir` | `fir fir` |
| Vecchio abete coi licheni | `fir.py S fir_old` (si dipinge le sue fronde) | `fir fir_old` |
| Abete incrostato di neve, anche spezzato | `frond.py S`, poi `fir.py S fir_snow` (texture dell'abete) | `fir fir_snow` |
| Abete secco, spezzato | `snag.py S fir` | `snag fir` |
| Pino silvestre · pino piegato (vivo, secco, spezzato) | `tuft.py S`, poi `pine.py S scots` · `pine.py S bent` | `pine scots` · `pine bent` |
| Betulla (viva, secca, spezzata) | `birch.py S` | `birch birch` |
| Quercia, viva e spoglia | `oak.py S` | `oak oak` |
| Carbonizzati, tutto (in piedi, spezzati, a terra) | `char.py S` | `char char` |
| Tronchi a terra e sradicati | `logs.py S fir` · `birch` · `bent` | `logs fir` · `birch` · `bent` |
| Ceppo segato (da spaccare, sgabello, sedili) | `block.py S` | `block` |
| Vecchio pino caduto, luogo memorabile del Bosco di pini | `giant.py S --game` | lo fa da solo; scena a mano, `fallen_giant.tscn` |

Gli script stanno in `tools/trees/`; molti rifanno una parte sola (`--shapes` = solo le forme, `--only=…`: testata di ognuno). `into_game.py` copia forme e texture in `assets/environment/trees/<cartella>/`, importa in un progetto a parte (va bene anche con l'editor aperto) e scrive materiali e scene di `game/world/tree_<cartella>/`: deve dire `IMPORT ok`. **I numeri di una specie stanno in fondo al suo script, in `GAME`**: si cambiano là e si rilancia, mai a mano nelle scene, che si riscrivono.

Pezzi comuni: `kit.py` (maglia, tronco, rami, fronde, luce, `.glb`) · `trunk.py` (piede e radici, corteccia e muschio) · `cut.py` (taglio, cima del ceppo, fondo del tronco) · `snag.py` (legno nudo, corteccia che si stacca, rotture, mensole) · `logs.py` (pelle di un fusto steso, zolla con le radici: `Log.plate`).

**Foto e filmati**: `bash tools/trees/shots/shots.sh <cosa> S` con `row` (accanto all'albero di confronto), `close`, `low` (tronchi a terra), `notch`, `map` (la terra vera), `wind`, `chop`, `cost`, `cover`; opzioni nella testata. Fotogrammi in fila: `shots/strip.py`.

Nel gioco: `tree_fronds.gdshader`, `tree_wood.gdshader` e la parte comune `tree_sway.gdshaderinc` in `game/world/ambience/` · `tree_node.gd` (forma, tacca, ceppo) e `felling.gd` (caduta) in `game/systems/harvest/` · `fallen_log.gd` (tronchi a terra), `ground.gd` (`settle`, `rest`: come si poggia una cosa) e `crown_litter.gd` (tappeto sotto la chioma) in `game/world/terrain/` · `GroundMaps` (il suolo che il piede legge).

## Regole che tengono insieme i pezzi
- **Un piede solo per albero e ceppo**: il ceppo nasce da `trunk.mesh(top=.69)`, lo stesso piede dell'albero in piedi; il fondo del tronco ha le schegge che combaciano. Una specie nuova vuole il suo piede (`trunk.Foot`, sei radici), quindi il suo ceppo.
- **La tacca sta dove batte l'accetta**: filo a 0,66 m da terra, ~55° a sinistra di chi taglia (misurato col PG vero). `CUT_Y .68`, `HALF .12` e la profondità (`girth` × 1,2368) sono scritti uguali in `cut.py`, `tree_wood.gdshader` e `felling.gd`: si cambiano insieme. `girth` = raggio del tronco al taglio = `hit_radius` della scena.
- **Vertici.** Fronde: colore r = luce del cielo, g = tono, b = quanto flette (0 tronco, 1 punta), a = colmo della neve; UV2.x = fase del ramo (vento e neve che cade un ramo alla volta). Legno: r = luce, g = secco, b = flessione, a = 0 pigna, da 0,2 a 1 il raggio del ramo fino a 32 mm; UV2 = fase, peso del suolo. UV2.x vale anche 1 = bordo del ceppo, 3 = legno fresco, 0,5 = tronco steso e la sua lettiera (niente colletto di neve). Mai 0,5 su quello che si taglia: darebbe puntini lungo la tacca. Nello shader UV2 si confronta con tolleranza: Godot la comprime.
- **Nella texture del legno l'alfa è quanto il suolo copre** (lettiera): conta solo dove UV2.y > 0.
- **Il punto Python (x, y, z) in Godot è (x, z, −y)**: un angolo attorno al tronco cambia segno.
- **La camera non gira mai**: l'albero si costruisce per quella vista, si gira di ±35° e si specchia. Con l'albero specchiato `Basis.get_scale()` è negativa: la misura si prende da `basis.y.length()`. Chi pende col vento non si specchia (`mirrors = false`) e cadendo si posa sulla piega; il vento della sua terra soffia da quella parte.
- **Il piede legge il suolo**: `GroundMaps` dà quattro mappe globali, un punto per metro: `floor_height`, `floor_look` (tinta e neve), `floor_lean` (pendenza), `floor_drift` (dune). La lettiera fra le radici è la texture del terreno che l'albero ha sotto: `ground` in `GAME` (0 erba, 1 terra, 2 sottobosco, 3 ghiaia, 4 roccia), la stessa di `litter`. La neve ha la formula di `terrain_light.gdshader`: se cambia là, cambia anche in `floor_snow`.
- **La zolla di uno sradicato non è un disco**: l'orlo sta dove le radici tengono la terra e rientra fra l'una e l'altra; le radici ne escono, si storcono e si biforcano. Quelle grosse nascono sottili da dentro il fusto: con l'anello largo si vedrebbe il taglio.
- **Un tronco steso è rigido**: `Ground.rest` lo poggia sulle due gobbe più alte ai lati del suo mezzo; sopra 14 cm d'aria il posto si scarta. Il profilo di sotto, se non è dritto, sta in `under`.
- **Neve al suolo sotto la chioma** (`SnowLay._shelter`, solo per le scene in `LEAFY`): poca sotto i rami, ammucchiata contro il tronco. Senza il mucchio l'orlo del piede si vede.
- **Neve sui rami**: i rametti sottili si imbiancano solo sul dorso (`twig_up`, dal raggio nel colore a). Con poca neve la foglia s'impolvera prima di coprirsi, e `dust_at` dice da quanta: abete 0,12 · pini 0,17 · betulla 0,30 · quercia 0,34. Più la foglia è chiara o calda, più tardi, o diventa grigia.
- **Chioma a terra**: `felled` gira la luce verso il cielo; senza, il lato caduto verso la camera è nero.
- **Neve sul fusto** (`stuck` in `tree_wood.gdshader`): solo dal lato da cui soffia il vento, al più un terzo del giro, col bordo rotto e più scura di quella a terra. Chiara uguale, su un suolo bianco pare che manchi mezzo tronco.
- **La neve legge la normale**: l'interno di una cima cava o di una scheggia tiene la sua, vera. Se guarda in su per prendere luce, il gioco la copre di neve.
- **Niente neve nel passaggio delle ombre** (`IN_SHADOW_PASS`): lì contano solo i ritagli.
- **Chi scrolla l'albero non pulisce il piede**: `snow_shed` libera rami e fusto, non le radici; sul legno fresco niente neve.
- **Un pixel vale circa un centimetro** (8,8 mm a 1080p, 15 sul telefono): aghi e foglie vanno a mazzetti, i rami sotto i 2 cm sfarfallano.
- Colori: tinta degli aghi `1.13, 1.08, 0.97`; legno fresco `bd8c55`, `9c6a3a`, `633d22`.

## Una specie nuova
1. **Foto di alberi veri** accanto, poi lo script: si parte dal più vicino (`fir.py` a palchi, `pine.py` a nuvole, `birch.py` a rametti che pendono, `oak.py` a chioma larga). Ogni fronda parte dal legno, a meno di 6 mm (`ATTACCO ok`).
2. **`GAME`** in fondo allo script, poi `into_game.py`.
3. **Chioma e neve**: il nome della scena in `SnowLay.LEAFY`; che cosa vola quando cade (`sheds`, `Litter.Kind`): foglie della stessa tinta della chioma.
4. **Dove cresce**: `tree_kinds` e pesi nella scena della terra, tronchi a terra in `decor`. Il ceppo di rovine e bauli segue da solo: è quello del primo di `tree_kinds`.
5. **Prove**: `run_tests.sh test_trees test_ground atmosphere living_world`. `test_trees` trova da sola ogni specie con `tree_node.gd` (`TREES ok`), `test_ground` scene, ceppi e tronchi.
6. **Foto** in gioco (`map --place=… --only=tree_<specie>`), asciutto e con la neve a 0,4 e 0,7, poi bufera; caduta da almeno due lati (`chop --from=90`, `--from=270`); suolo coperto (`cover`) e costo.
7. **Mappa del mondo**: `TREES` in `tools/godot/bake_world_map.gd` e `CELLS` in `tools/world_map_ground.py`, nello stesso ordine; poi `tools/world_map_bake.sh`.

**Suolo coperto** dalla camera di gioco (`cover`): abeti 9–10 m², querce 14 (la vecchia 22,5). Una specie nuova resta lì attorno.

## Problemi noti
- **Niente alpha-to-coverage sugli aghi**: porta le fronde nel passaggio dei trasparenti e la sagoma azzurra del PG sparisce dietro la chioma. Solo ritaglio (`ALPHA_SCISSOR_THRESHOLD`).
- **Facce girate al rovescio** nel piede (buchi neri da un lato): `glb()` le raddrizza.
- **Spiraglio fra corteccia e legno in cima al ceppo**: lo chiude l'anello scuro `plug()` di `cut.py`.
- **`kit.lines` in errore** sui mazzetti larghi in cima (la quercia): il contorno si scrive a parte, `snug` in `oak.py`.
- **Tronco grosso**: in `cut.top` e `cut.butt` il raggio aumenta il numero delle schegge, non la larghezza → `crown` di `oak.py`.
- **Macchie scure a terra nelle foto**: sono ombre di contatto e luoghi della mappa che la prova nasconde; `tree_shot.gd` li toglie prima che si dipingano.
- Un'immagine con l'alfa a zero perde il colore quando PIL la rimpicciolisce (aloni scuri attorno agli aghi): si usa `trunk.shrink`.
- **Import con l'editor di Godot aperto**: `--headless --import` nel progetto rompe la cache (`CLAUDE.md`); `into_game.py` importa in un progetto a parte e copia i risultati.
- **Tacca grigia nelle foto**: è quella di un salvataggio, tagliata da tempo (`cut_new` a 0). Mentre si taglia il gioco la mette a 1.
- **Costi**: fra un giro e l'altro lo stesso albero varia fino a 0,08 ms; si confrontano solo numeri dello stesso giro.
