---
name: asset-tree
description: Crea o rifà un albero del gioco con tutta la sua famiglia (vivo in più forme, secco, spezzato, ceppo, tronco a terra, sradicato) da script, senza crediti e senza concept - foto di alberi veri come guida, fronde e corteccia dipinte, crescita, piede che si perde nel suolo, tacca e caduta, vento e neve, foto e filmati nel gioco vero, costo misurato, prove, mappa del mondo. Usala ogni volta che si parla degli alberi del gioco, "un albero nuovo", "una specie nuova", "facciamo un larice", "gli alberi della terra nuova", "rifai la quercia", "un albero secco / spezzato / bruciato", "un tronco a terra", "il ceppo non è coerente", "le fronde sembrano staccate", "i rami sembrano incollati al tronco", "l'albero è squadrato / pixelato / troppo fitto", "gli alberi innevati", "quando cade si vede male", anche senza nominare la skill. Per cespugli, erbe e funghi usa asset-plant; per rocce e oggetti asset-3d; per la texture del terreno asset-texture.
---

# asset-tree

Nata dalle otto famiglie di alberi approvate il 30 e 31 dicembre 2026. Il riferimento tecnico è `tools/trees/README.md` (quale script fa quale specie, colori dei vertici, regole che tengono insieme i pezzi, difetti di resa): **si legge prima di toccare gli script**. Qui ci sono i passi, i limiti e che cosa guardare.

**Perché da script**: la chioma sono carte ritagliate che portano punto per punto vento, neve e piega. TRELLIS e Meshy spezzano gli aghi; un modello pieno (3D Builds) andrebbe rifatto per il telefono; TreeGen fa la chioma chiusa, che copre il tronco. Il concept non serve: per l'utente conta il risultato.

`S` = cartella di lavoro fuori dal progetto, percorso Windows (`C:/…`), una per specie. **Tempo**: da tre quarti d'ora a un'ora e tre quarti a specie, quasi tutto a guardare e correggere.

**Solo un ritocco a un albero che c'è già**: foto del difetto (sezione 4), causa, correzione nello script o nello shader, `check_same.py`, le stesse foto di nuovo.

## 1. Prima di cominciare
- **Dove va**: tabella delle terre in `docs/world.md` → «Alberi: una famiglia per terra». Chi usa già la specie: `git grep -n "tree_<specie>" -- game tools data`.
- **Quanti pezzi**: albero comune di una terra = vivo, secco e spezzato in tre forme, fondo del tronco, un ceppo per il vivo e uno per i secchi, tre tronchi a terra, due sradicati. Albero raro = due forme, fondo e ceppo.
- **Scelte dell'utente che restano**: densità e colori dell'abete come base, niente forme squadrate, fronde unite ai rami, tronco che resta a terra un po', PG coperto = solo sagoma, prestazioni non peggiori.
- **Più specie**: la prima si porta fino in fondo e si fa approvare, poi le altre (metodo dell'utente).
- **Specie da rifare**: prima di toccarla, foto di oggi (`row`, `map`) da rifare uguali alla fine. Colpi e legna sono economia: non cambiano senza dirlo.
- Più di un ritocco = branch da `develop`. L'editor può restare aperto (`into_game.py` importa in un progetto a parte), ma alla fine l'utente ricarica il progetto prima di salvare.

## 2. Limiti

| | Triangoli | Misura | `girth` | Colpi |
|---|---|---|---|---|
| Vivo | 2.200–4.800 | 3,3–6,9 m | 0,13–0,26 | 4 (vecchio 5, piccolo 3) |
| Raro e grosso (quercia) | 5.500, spoglia 4.500 | 5,2–5,5 m | 0,36 | 4, accetta di ferro (`tier` 2) |
| Secco | 1.500–2.700 | 2,8–5,4 m | del vivo | 3 |
| Spezzato | 740–1.350 | 1,7–3,1 m | del vivo | 2 |
| Ceppo · fondo del tronco | 670–950 · 290–510 | 0,83–0,86 m | del vivo | — |
| Tronco a terra · sradicato | 760–1.040 · 3.000–3.700 | lunghi 2,2–3,0 · 5,0–5,5 m | — | — |

- Due materiali, legno e fronde. Texture: fronde 1024×512, legno 384×512 (secco 384×768, a terra 512×768, quercia 512×512), taglio 256×256.
- **Suolo coperto** dalla camera di gioco: 9–10 m², quercia 14. Di più nasconde PG e nemici.
- **Costo**: fino a 1,1 volte l'abete dello stesso giro; di più solo per un albero che sta una volta per terra.

## 3. La forma
1. **Foto di alberi veri** di quella specie (Wikimedia Commons, categoria col nome latino): portamento, piede, corteccia, punta di un ramo, ramo con la neve. Si guardano e basta. Se ne ricavano 4–5 segni che la fanno riconoscere da 14 metri: betulla = bianco sporco coi tagli neri e rametti che ricadono; silvestre = tronco arancio in alto e chioma a nuvole.
2. **Si copia lo script più vicino**: `fir.py` a palchi, `pine.py` a nuvole, `birch.py` a rametti che pendono, `oak.py` a chioma larga, `snag.py` senza chioma, `logs.py` a terra. Ogni specie vuole il suo piede (`trunk.Foot`, sei radici), quindi il suo ceppo.
3. **Che cosa la rende credibile** dalla nostra camera (53° dall'alto, un pixel ≈ un centimetro):
   - tronco dritto fino a 1 m (tacca e ceppo sono gli stessi per tutte le forme), sinuoso da lì in su;
   - rami che si allargano all'attacco e fronde che partono dal legno;
   - aghi e foglie a mazzetti, con dita e vuoti di 2–4 cm: linee sottili tremolano, una massa piena pare una palla;
   - carte su piani diversi, qualcuna ritta: tutte piatte fanno una chioma senza spessore;
   - sagoma storta, con vuoti da cui si vedono tronco e rami: mai un cono, mai una palla;
   - toni spenti e freddi: accanto all'abete deve sembrare della stessa mano.
4. `python tools/trees/<script>.py S`: triangoli nei limiti e `ATTACCO ok`. Le texture (`S/tree_*.png`) si guardano subito, prima di aprire Godot.
5. **`GAME`** in fondo allo script; i campi e i loro valori di base stanno in testa a `into_game.py`. Materiali: `ground` (suolo della terra: 0 erba, 1 terra, 2 sottobosco, 3 ghiaia, 4 roccia), `height`, `bend`, `girth`, `bark_v` (quanta texture passa in un metro alla tacca: lo calcola la riga con quel nome in `pine.py`), `bark_deep` (9; più basso con la corteccia chiara), `dust_at` (più alto con la foglia chiara). Scene: `looks`, `stump`, `butt`, `hits`, `girth` (uguale al materiale), `litter` (uguale a `ground`), `lying` (a terra: a quanti metri dal fondo lo tengono su i rami, di quanto, quanto è lungo), `sheds` (che cosa vola quando tocca terra e quanto, coi numeri di `Litter.Kind`; il primo se ne va anche col vento), `icon` (`data/map_icons/`), `fx`.
6. `python tools/trees/into_game.py S <script> <specie>` → `IMPORT ok`.

## 4. Guardarla nel gioco
`bash tools/trees/shots/shots.sh <cosa> S/foto/<variante> --tree=res://game/world/tree_<cartella>/tree_<specie>.tscn --place=<terra>`, una alla volta. Aspetta da sola se il PC è carico e resta in secondo piano. Una cartella per variante (i file hanno sempre lo stesso nome); se due foto si confrontano, `--seed=7` in tutti e due i comandi, o la terra cambia a ogni lancio.

| Cosa | Opzioni in più | Che cosa si guarda |
|---|---|---|
| `row` | nessuna | accanto all'abete: stessa mano, stesso tono, sagoma che si riconosce |
| `close` | | piede senza orlo, attacco dei rami, cima, carte viste di taglio, facce nere |
| `row` | `--atmosphere=snowfall --snow=0.4`, poi `0.7`, poi `--atmosphere=blizzard --snow=1.0` | punte verdi, foglie mai grigie, tronco leggibile sul bianco, piede che si fonde col suolo |
| `notch` | anche con la neve | la corteccia non scorre quando si apre la tacca, il ceppo è di quell'albero, niente spiragli |
| `chop` | `--from=90`, `--from=270`, `--mirror`; `--only=30,60,90` per pochi fotogrammi | cade lontano da chi taglia, la chioma si adagia e resta chiara, il tronco poggia |
| `wind` | `--near` | le fronde restano sui rami a raffica piena, niente tremolio |
| `low` | scene `_log` e `_fallen` | poggiano, estremità rotte e non tagliate, zolla che non è un disco |
| `map` | `--only=tree_<specie>` | nella terra vera, asciutta e con la neve |
| `cover` | al posto delle opzioni, i `.glb` separati da virgole | metri quadri nascosti |
| `cost` | | contro l'abete dello stesso giro |

- **Un difetto alla volta, e prima la causa.** Metà delle «macchie» non veniva dagli alberi (ombra di una nuvola, terreno dipinto, cose che c'erano già): si rifà la stessa foto con l'abete, o senza albero, prima di correggere.
- **Difetti già incontrati, da cercare prima che li veda l'utente**: ciuffi a mezz'aria, puntini bianchi, buchi; rami come pezzi incollati; tronchi a tubo con le estremità dritte; legno azzurrino, muschio giallo, terra color terracotta; radici tagliate nette, o tutte bianche sul suolo nudo; neve a velo uguale dappertutto; tronco che «sparisce» sul bianco; chioma a terra nera; tronco steso sotto terra o per aria.
- **Toccato un pezzo comune** (`kit`, `trunk`, `cut`, `frond`, `snag`, `logs`): `python tools/trees/check_same.py S/uguali` deve dare `SAME ok`, o una specie approvata è cambiata senza volerlo.

## 5. Collegarla al resto
1. **Terra**: `tree_kinds` con i pesi in `tree_odds` (stesso ordine), rari in `rare_trees`, tronchi in `decor` + `decor_counts`. Il primo di `tree_kinds` dà il ceppo di rovine e bauli.
2. **Chioma**: il nome della scena in `SnowLay.LEAFY`. Quello che vola è `Litter.Kind`; una foglia nuova vuole la forma in `tools/godot/make_air_meshes.gd` e la voce **in coda** all'elenco (le scene salvano il numero), della stessa tinta della chioma. Schegge e foglie del colpo: `hit_fx_<specie>.tscn`, copia di quella della betulla coi suoi colori.
3. **Prove**: `tools/godot/run_tests.sh test_trees test_ground atmosphere living_world green_lands zones`. `test_trees` trova da sola la specie nuova; in `test_ground.gd` le sue scene vanno in `UPRIGHT`. Cambiati gli alberi di una terra, anche `balance_report.gd` (`BALANCE ok`): conta la legna.
4. **Mappa del mondo**: `TREES` in `tools/godot/bake_world_map.gd`; `CELLS`, `LIFT` e `species` in `tools/world_map_ground.py`, nello stesso ordine; poi `tools/world_map_bake.sh <cartella>` e l'import (con l'editor aperto lo fa lui). Se la terra ha cambiato aspetto, anche l'anteprima del viaggio: `tools/godot/place_previews.gd -- <terra>`.

## 6. Ok dell'utente e archivio
1. Un foglio per specie (prima e ora, asciutto e neve, ceppo) con `python tools/trees/shots/sheet.py <foglio.jpg> "asciutto=<foto>" "neve=<foto>" + "ceppo=<foto>"`, più il filmato della caduta: `SendUserFile`. Si dicono i difetti che si vedono e il costo; si aspetta l'ok esplicito.
2. Dopo l'ok: nota `tree_<specie>_v01.txt` accanto ai modelli (copia di quella della betulla), riga in `art/catalog.md`, tabella delle terre in `docs/world.md`, riga dei costi in `docs/optimization.md`, riga nella tabella del README, voce in `JOBS` di `check_same.py`.
3. Quello che sostituisce si toglie solo adesso, dopo `git grep` su nomi e uid: modelli, scene, effetti, `LEAFY`, prove e strumenti. Quello che usa anche altro resta (la corteccia della vecchia quercia sta sull'ingresso di una cripta).
4. All'utente: ricaricare il progetto, F5 (taglio, caduta, neve); telefono con `prestazioni-telefono`. Commit solo se lo chiede.

## Più specie insieme
Una copia (fork) per specie, al massimo due al lavoro, un Godot a testa. Ognuna scrive solo nel suo script, in `S/<specie>` e nelle sue due cartelle; pezzi comuni, terre, prove e documenti li tocca la sessione principale. Se un pezzo comune non basta, la copia lo ridefinisce nel suo script e lo segnala. Nelle istruzioni: segni della specie, sezioni 2, 3 e 4 di questa pagina, foto e difetti rimasti nella risposta. Le foto si riguardano prima di accettarle.

## Problemi noti
- **Errori nascosti**: con `2>/dev/null` uno script fermo sembra finito e nel gioco resta il modello di prima. Gli errori si lasciano vedere.
- **Nel gioco una texture di prima** (tronchi carbonizzati, 2026-12-31): `into_game.py` copia quello che trova in `S`, e il ritocco era stato provato in un'altra cartella. Prima si rilancia lo script in `S`; se ne accorge `check_same.py`.
- **Scena scritta a mano che torna com'era**: le scene le riscrive `into_game.py`; il numero si cambia in `GAME`.
- Difetti di resa (puntini, facce nere, spiragli, aloni, tacca grigia) e costi che ballano: `tools/trees/README.md` → «Problemi noti».

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione, o il README se riguarda gli script (vedi CLAUDE.md).
