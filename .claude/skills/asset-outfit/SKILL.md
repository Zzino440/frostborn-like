---
name: asset-outfit
description: Crea il modello 3D da gioco di un capo d'abbigliamento del PG (tunica, braghe, stivali, guanti/fasce, cuffia, mantello, e armature - bracciali e guanti d'arme, schinieri, elmo, piastre) dal suo concept approvato, seguendo lo standard dei capi - strato sotto ricavato dal corpo (pesi come la pelle), pezzi rigidi su un osso solo dalla mesh di base dello slot più la ricetta del capo (se la base dello slot manca, prima la costruisce), TRELLIS.2 solo come "scultura" per sagoma e pieghe dei capi morbidi, colore dipinto da UltraTex dal concept, controllo unico `WEAR ok`, oppure, a scelta dell'utente col consiglio della skill, il metodo Meshy (concept disegnato sul render del corpo, capo intero da Meshy multi-vista messo sul corpo da script, o pezzo rigido da Meshy posato in scala uniforme e ritoccato a mano; crediti con ok), fino alla prova nel viewer, all'approvazione e al .tres. Usala ogni volta che si parla di modellare un vestito o un pezzo di un outfit, "fai il 3D della tunica", "passiamo alle braghe", "modella gli stivali", "prossimo pezzo dell'outfit", "rifai il capo, è brutto/bucato/a chiazze", "il vestito si buca nella corsa", "la pelle esce dal capo", "nuovo outfit", "il capo è piatto", "mancano i rilievi", "più dettagli/profondità al capo", "nuova base per lo slot", "ricetta del capo", "armature più larghe o più aderenti", "cambia lo standard dei capi", "fallo con Meshy", "metodo Meshy o TRELLIS?", "elmo", anche senza nominare la skill. Vale anche per il concept del capo singolo ("fammi il concept della cuffia"): regole di prompt e scarto per il 3D al passo 0, comandi di asset-concept. Per armi, attrezzi e oggetti rigidi usa asset-3d; per il concept dell'outfit intero asset-concept; per l'icona asset-icon.
---

# asset-outfit

Da `art/concept/items/wear/<outfit>/wear_<capo>_<outfit>_concept_vNN.png` a
`assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb`, indossato dal PG nel gioco.

## Standard: com'è fatto ogni capo

Deciso con l'utente il 2026-12-13, dopo i bracciali `huscarl`. C'è **un metodo solo**, con un passo che serve solo ai
capi morbidi. Ogni capo è:

1. **Strato sotto morbido**, ricavato dal corpo: stessa pelle, stessi pesi, quindi si piega come il corpo e non si buca.
2. **Sagoma e pieghe da TRELLIS.2** — solo per i capi morbidi (stoffa, lana, cuoio morbido, maglia): lo strato si
   preme sulla scultura e ne prende la sagoma, e le normali della scultura si cuociono sullo strato. La scultura non è
   mai la mesh del capo e non si usa per i pezzi rigidi.
3. **Pezzi rigidi**: tutto ciò che nel concept è rigido e sporge (voci A del passo 1b). Da script, **ognuno su un osso
   solo**, dalla **mesh di base dello slot** più la **ricetta** del capo.
4. **Colore** dipinto da UltraTex dal concept, sulle UV del capo finito.
5. **Controlli** che stampano `ok` (sezione «Controlli»): senza, il capo non si propone per l'approvazione.

Regole che valgono sempre:
- **I numeri comuni stanno in un posto solo**: `tools/blender/wear_rules.py` (linee delle giunture, distanze dalla
  pelle dei pezzi rigidi e del loro strato sotto, guida dei triangoli, lato delle texture, tetto del metallo). Lo
  leggono le basi, `split_wear.py`, `wear_lengths.py` e `wear_check.py`: non si copiano in script nuovi né nei
  comandi. Restano per capo, perché sono la forma di quel capo: la distanza dalla pelle dei capi morbidi
  (`--clearance` di `bake_wear.py`, `offset` e `clearance` in `make_wear.py`) e gli scostamenti dei pezzi del metodo
  di prima (`armor_plates.py`). Per cambiare uno standard (es. armature più larghe sul PG: `ARMOR_CLEAR`) si cambia
  lì, si rilanciano le ricette dei capi di quelle basi e si ridipingono (le UV cambiano): è una versione nuova di ogni
  capo, da decidere con l'utente. Cosa segue oggi `ARMOR_CLEAR` e cosa no: `references/pezzi-rigidi.md` → «Com'è fatta
  una base».
- **Capo nuovo = ricetta nuova**, non script nuovo (`tools/blender/wear_recipes/<id>.py`). Uno script nuovo si scrive
  solo per una base che manca.
- **Base mancante → si costruisce prima del capo** (`references/pezzi-rigidi.md` → «Base mancante»). Non si aggira con
  la scultura usata come mesh né con piastre che hanno i pesi della pelle: sono i due modi che hanno dato buchi.
- **La parte coperta da un altro capo non si disegna** (`split_wear.py`, passo 5.2): nessun capo si stringe per stare
  sotto un altro. Contano i centimetri alle giunture, non i millimetri degli strati.
- **I capi approvati restano approvati**: lo standard vale per i capi nuovi e per ogni versione nuova.
- Se un passo non funziona per un capo, non aggirarlo in silenzio: correggi lo script e questa skill nella stessa chat
  (regola di auto-aggiornamento di `CLAUDE.md`).

## Scegli il metodo: standard (TRELLIS e basi) o Meshy (chiedilo sempre, prima di tutto)

Dal 2026-12-13 c'è un secondo metodo, **Meshy** (`references/meshy.md`): il concept si disegna sul render del corpo e
Meshy ne fa il modello già della misura del PG. Due percorsi: **capo intero** (M1–M7, messo sul corpo da script) e
**pezzo rigido su un osso** (P1–P5, posa automatica in scala uniforme e ritocco a mano dell'utente). **Prima di
partire chiedi all'utente quale metodo usare**, con un consiglio motivato da questa tabella e i costi; decide lui.

| Il capo è… | Consiglio | Perché |
|---|---|---|
| torso o braghe **misti** (maglia o stoffa + pettorale, spallacci, falde, ginocchiere) | **Meshy, capo intero** | lo standard non ha ancora il comando del capo misto; Meshy dà volumi e rilievi veri (torso `huscarl` v04, braghe `huscarl` v03) |
| raro o più, con molto rilievo (piastre, rivetti, incisioni) | **Meshy** | il rilievo viene da Meshy; con TRELLIS esce rotto o piatto |
| testa rigida: elmo (e pezzi staccati su un osso solo) | **Meshy, pezzo rigido** | un osso, nessuna deformazione: 5 crediti e una posa; lo standard non ha la base della testa (elmo `huscarl` v02) |
| morbido semplice e comune (tunica, braghe di stoffa, cuffia) | **standard** (morbido) | gratis, collaudato su tutti gli slot; Meshy non aggiunge molto |
| mani a pezzi rigidi (bracciali, guanti d'arme) | **standard** (rigido) | la base delle mani c'è (`gauntlet_base.py`) |
| piedi a piastre (stivali con schinieri) | **Meshy, capo intero** (`--slot feet`) | stivali `huscarl` v01: un solo stivale da Meshy, specchiato, gambale rigido sullo stinco; le piastre restano fuse nella superficie (rilievo fine dalla normal map). Lo standard non ha la base dei piedi |
| il concept non si può disegnare sul corpo (mantello che pende, oggetti lontani dal corpo) | **standard** | il metodo Meshy vive del concept disegnato sul corpo |

Costi da dire: Meshy **20 crediti** per un capo intero, **5** per un pezzo rigido (più eventuali rigenerazioni,
sempre con ok: regole in `TODO.md` → «Urgente» e `references/meshy.md`); standard gratis, più lungo se manca la
base dello slot. Col metodo Meshy l'ordine dei passi è in `references/meshy.md`; poi taglio, prova, controlli e
approvazione sono quelli del metodo standard.

## Scegli il percorso (metodo standard; dillo all'utente)

I percorsi sono due e si chiamano per nome, **morbido** e **rigido** (le lettere A, B, C sono i tipi di dettaglio del
passo 1b, un'altra cosa).

| Il capo (o la sua parte) è… | Percorso | Con cosa | Stato |
|---|---|---|---|
| morbido: tunica, braghe, stivali di cuoio, guanti e fasce di cuoio, cuffia, cotta di maglia senza piastre | **morbido** `references/strato-morbido.md` | `make_wear.py` (`build_tunic`, `build_trousers`, `build_boots`, `build_gloves`, `build_cap`) + `bake_wear.py --item …` | fatto per tutti e 5 gli slot |
| mani a pezzi rigidi: bracciali, guanti d'arme | **rigido** `references/pezzi-rigidi.md` | base `gauntlet_base.py` + ricetta | **base fatta** (bracciali `huscarl` v03) |
| piedi a pezzi rigidi: stivali a piastre con schinieri e gambali (sempre alti: «Regole dei capi») | **rigido** | base da costruire (il gambale è un anello come il polsino) | **base mancante** (stivali `huscarl` fatti col metodo Meshy; la base serve per il primo stivale a piastre fatto con lo standard) |
| testa rigida: elmo | **rigido** | base da costruire (tutto su `B-head`; prima va fissata la linea del collo, `docs/character.md` → «Regole dei capi») | **base mancante**; **col metodo Meshy si fa** (elmo `huscarl` v02) |
| torso misto: maglia o stoffa + pettorale, spallacci, falde, cintura | **misto** | strato morbido + pezzi rigidi di una base del torso | **manca il comando** (vedi sotto); oggi solo spallacci col metodo di prima; **col metodo Meshy si fa** (torso `huscarl` v04) |
| gambe miste: braghe + ginocchiere | **misto** | strato morbido + pezzi rigidi di una base delle gambe | **manca il comando**; ginocchiere oggi col metodo di prima; **col metodo Meshy si fa** (braghe `huscarl` v03) |
| schiena: mantello | — | da decidere al primo mantello (stoffa che pende: nessuno dei due percorsi com'è oggi) | **mancante** |
| pelliccia (colli, bordi) | carte di ciuffi | `references/strato-morbido.md` → «Pelliccia» | fatto (collo della tunica) |

**Capo misto: non si può ancora fare con lo standard.** L'ordine è noto (strato morbido fino alla pressione, poi i
pezzi rigidi, poi UV, bake e colore tutti insieme), ma non c'è il comando che mette i pezzi di una base sopra uno
strato morbido: `references/pezzi-rigidi.md` → «Capo misto». Se il capo richiesto è misto, dillo all'utente prima di
partire: si costruisce quel comando insieme alla base dello slot.

Leggi per intero il riferimento del tuo percorso prima di lanciare comandi.

## Ordine dei passi (scritto solo qui: i riferimenti rimandano a questa sezione)

**Capo morbido**

1. **0** concept del capo → `asset-approve`.
2. **1** cosa serve, **1b** elenco dei dettagli (mostrato all'utente).
3. **2** TRELLIS, **3** mesh pulita + bake, **4** controllo in Blender: `references/strato-morbido.md`.
4. **5.1** slim.
5. **4b** colore con UltraTex: `references/colore-ultratex.md`.
6. **5.2** taglio (solo torso e braghe).
7. **5.3** file di prova, `.tres`, import.
8. **Controlli**: `WEAR ok` e `CHECK ok`.
9. **5.4** prova nel viewer e in gioco.
10. **6** approvazione (ok esplicito), **7** documenti.

**Capo a pezzi rigidi**

1. **0**, **1**, **1b** come sopra.
   **Se la base dello slot manca**, l'ordine dell'inizio cambia: **1** (serve il `.tres` per provare il grigio) →
   `references/pezzi-rigidi.md` → «Base mancante» (la base si progetta sul concept dell'**outfit** e si approva in
   grigio) → **0** concept del capo → **1b**. Per il passo 0 chiedi all'utente se fare la prova del «concept sopra
   la base» (nota al passo 0) o un concept normale.
2. **R1** ricetta, **R2** forma in grigio, **R3** controllo della forma e ok dell'utente sulla forma:
   `references/pezzi-rigidi.md`.
3. **R4** colore (il 4b con le sue differenze). Niente 5.1: la base esce già al budget.
4. **5.2** taglio: non serve per mani, piedi e testa (nessuna parte coperta da un altro capo).
5. **5.3**, **Controlli**, **5.4**, **6**, **7** come sopra. Se durante il lavoro hai toccato una base, un modulo
   comune, `armor_plates.py` o `wear_rules.py`, tra i Controlli c'è anche `SAME ok` sui capi approvati di quella base.

Il passo **8** (`references/passata-finale.md`) è la passata sull'outfit `base` fatta prima di UltraTex: per gli
outfit nuovi è da decidere (leggi la nota in cima a quel file prima di usarlo).

Errori e soluzioni già trovate: `references/problemi-noti.md`. Cercaci il sintomo **prima** di provare una soluzione
nuova, e aggiungi lì quello che scopri.

Comandi: Blender `"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"`; Godot
`"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe"`. Percorsi
assoluti `Z:/...` per i file passati a Blender.

**File dell'inbox** `art/_inbox/wear_<capo>_<outfit>_3d/` (`<c>` = `wear_<capo>_<outfit>_male_model_cand<N>`):

| File | Cos'è | Nasce al passo |
|---|---|---|
| `raw_c<N>.glb`, `raw_c<N>_hires.glb` | sculture di TRELLIS: bassa per scegliere, alta per il bake | 2 (solo morbido) |
| `<c>.glb` | morbido: uscita di `bake_wear.py` a 1024 (con `.blend`, `_color.png`, `_normal.png`); rigido: uscita della base, in grigio (con `.blend`) | 3 / R2 |
| `<c>_slim.glb` | capo da gioco, ridotto di peso (solo morbido) | 5.1 |
| `<c>_ut.glb`, `<c>_slim_ut.glb` | gli stessi col colore di UltraTex (uscite di `ultratex_apply_color.py`): da qui in poi si usano questi | 4b / R4 |
| `<c>_cut.glb` | torso e braghe dopo `split_wear.py`: è il file che si prova e si archivia | 5.2 |

Versione da gioco = `<c>_slim_ut.glb` (morbido) o `<c>_ut.glb` (rigido), tagliata se è torso o braghe. Versione alta
(icona) = `<c>_ut.glb`.

## Controlli (ognuno stampa la sua riga: riportala all'utente)

| Quando | Comando | Deve dare |
|---|---|---|
| Costruendo un capo a pezzi rigidi | la base (`gauntlet_base.py -- <ricetta> <out.glb>`) | `BASE pezzi rigidi: N vertici, ognuno su un osso solo` |
| Dopo aver toccato una base, `armor_plates.py` (la base delle mani ne usa `_arm_lame`), un modulo comune o `wear_rules.py` | rilancia la ricetta di ogni capo **approvato** di quella base, poi `blender.exe --background --factory-startup --python tools/blender/wear_same.py -- <nuovo.glb> <approvato.glb> <oggetto>` | `SAME ok` (stesse posizioni e UV: la texture vale ancora). Se è voluto che cambi, è una versione nuova del capo |
| Sul file di prova (passo 5.3), prima di chiedere l'approvazione | `blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/wear_check.py -- <capo.glb> --slot <slot> [--hides a,b]` (o `-- --all` per tutti i capi collegati ai `.tres`) | `WEAR ok`: lunghezze alle giunture, pelle che non esce dal capo (riposo e corsa), metallo sotto `METAL_MAX`. Le righe `!` sono avvisi da dire all'utente col numero: triangoli sopra la guida dello slot, texture più grandi del lato della rarità |
| Dopo aver toccato un capo o il suo `.tres`, e prima di ogni commit | `timeout 60 Godot…console.exe --headless --path . --script tools/godot/check_character.gd` | `CHECK ok` |
| Sempre | viewer del personaggio (passo 5.4): fermo, corsa, colpo a metà, da vicino; da solo, con il suo outfit e con i capi di un altro outfit | nessun buco, niente pelle, i pezzi rigidi cambiano la sagoma |

- `--slot` è uno di `head` (testa), `chest` (torso), `hands` (mani), `legs` (gambe), `feet` (piedi), `back` (schiena);
  con un altro valore lo script si ferma. Per `head` e `back` non ci sono ancora regole di lunghezza: lo script lo
  dice con un `!` e la lunghezza si guarda a mano. `--hides` sono le regioni del corpo che il capo nasconde, le
  stesse del `.tres`.
- La rarità per il lato delle texture si legge da `data/items/wear/<id>.tres` (`<id>` = inizio del nome del file,
  `wear_<capo>_<outfit>`); senza `.tres` il controllo lo dice e non guarda le texture.
- **Torso e braghe**: `WEAR` pretende la parte coperta nella mesh `wear_part_<zona>`, quindi si lancia sul file
  **tagliato** (passo 5.2). Per guardare prima la sola forma (passi 4 e R3) si taglia una copia di prova.
- `wear_check.py` non vede l'aspetto, i colpi con gli attrezzi né due capi insieme: quelli si guardano nel viewer.

## Coerenza tra capi e outfit (linee guida: crescono con l'uso)

Servono a far stare bene insieme capi di outfit diversi senza togliere libertà ai concept. Quando un capo insegna una
regola nuova, aggiungila qui.
- **L'ingombro è dello slot, lo stile è del capo.** Dove inizia e finisce un capo e quanto sta dalla pelle lo dicono
  `wear_rules.py` e la base; materiali, numero e forma dei pezzi, bordi, incisioni e ornamenti sono liberi.
- **Stessa mano per gli stessi pezzi.** Orli arrotolati, bordi in spessore, rivetti a cupola, lame sovrapposte si fanno
  con i pezzi delle basi: così due outfit diversi sembrano dello stesso mondo.
- **Ogni pezzo sta nello slot che copre quella parte del corpo** (schinieri negli stivali, bracciali nelle mani):
  passo 1b.
- **Materiali e tinte dal concept dell'outfit**, uguali tra i suoi capi; metallo moderato (sotto `METAL_MAX`).
- **Più rarità = più pezzi e più sporto**, non più triangoli ovunque: la guida per slot resta la stessa.

## 0. Concept del capo (prima del 3D)

Si genera con i comandi di `asset-concept` (prep.py t2i, batch 4, inbox `wear_<capo>_<outfit>`), ma il prompt e
la scelta seguono queste regole, perché il concept è l'input di TRELLIS, della ricetta e di UltraTex: un concept
"bello" ma sbagliato per il 3D costa giri di aggiustamenti dopo.

**Prompt** = descrizione del capo + `STYLE_OBJECT` + `FRAMING_WEAR_PIECE` adattato al capo. Nella descrizione:
1. **Forma come indossata** dal PG massiccio a riposo e **tinta precisa** ("warm oatmeal beige", "muted dark green").
   Materiali e colori dal concept dell'outfit. **Le lunghezze dove il capo incontra gli altri (polsi, vita, stinco)
   sono solo quelle delle regole dei capi**: frasi `WEAR_LIMITS` di `art/style-guide.md`, degli slot che il capo
   tocca. Le altre lunghezze si scrivono riferite al corpo ("comes down over the ears").
2. **Epoca esplicita**: "medieval nordic …", "hand-sewn", "homespun". Vieta per nome i dettagli moderni che il
   modello tende a mettere (cuffia: "no ribbed knit, no rolled brim, no cuff, not a modern beanie"; in generale
   niente zip, bottoni moderni, loghi, cuciture industriali).
3. **Niente parti molli che pendono o sventolano**: coprirecchie a punta, frange, lacci o cinghie pendenti, cappucci,
   tese larghe. Non hanno pesi buoni e TRELLIS le fa a pareti sottili. Se servono, si scrivono "sewn flat", "tight".
   **I pezzi sovrapposti, invece, si vogliono e si chiedono nel prompt**: piastre, spallacci, bracciali, cintura con
   fibbia, borse, bordi spessi, toppe e rinforzi di cuoio. Scrivili come pezzi distinti, spessi, appoggiati sopra lo
   strato sotto, con il bordo che si legge: frase `WEAR_LAYERS` di `art/style-guide.md`, adattata ai pezzi del capo.
   Saranno i pezzi in rilievo del passo 1b. Un concept dove tutto è allo stesso livello dà un capo piatto.
4. **Supporto**: "worn by an invisible ghost mannequin … hollow inside", e sempre anche "no mannequin, no stand, no
   head/body/skin" e "floating, no shadow on the ground" (basi e ombre diventano geometria in TRELLIS).
5. **Posa del corpo a riposo** e vista per capo:

| Capo | Posa / vista nel prompt |
|---|---|
| tunica, giacche | "sleeves stretched straight out horizontally to the sides, front view" |
| braghe | "legs standing straight and slightly apart, front view", "no feet, no shoes" (i piedi escono lo stesso: si tagliano col `--cut-below`) |
| stivali | "the pair only … standing straight side by side slightly apart, toes pointing forward, front three-quarter view" |
| guanti/fasce | "the pair only … standing upright side by side, open bracer end at the top and knuckles at the bottom, backs of the hands facing the viewer, front view" |
| cuffia, copricapi | "three-quarter front view slightly from above", "the cap only" |

Prompt approvati da cui partire: i `.txt` accanto ai concept in `art/concept/items/wear/`. Quelli dell'outfit `base`
sono nati prima delle regole dei capi: prendine forma e stile, le lunghezze alle giunture da `WEAR_LIMITS`.

**Capi a pezzi rigidi: concept sopra la base — da provare col prossimo capo, poi confermare o togliere questa nota.**
La forma di fondo la dà la base dello slot, quindi un concept libero finisce con differenze che restano (bracciali
`huscarl` v03: aletta, campana e polsino diversi dal concept). Ordine della prova: la base si progetta guardando il
concept dell'**outfit** (che c'è già) e si approva in grigio; poi il concept del **capo** si fa con `asset-edit`
partendo da un render grigio della base (ricetta con solo `NAME`, vista della tabella sopra), chiedendo materiali,
pezzi sovrapposti e ornamenti dell'outfit sopra quella sagoma; da quel concept la ricetta. Il comando del render
grigio non c'è ancora: scrivilo qui alla prima prova. La fantasia resta su materiali, numero e forma dei pezzi, bordi,
incisioni, rivetti; cambiano poco ingombro e proporzioni, che sono dello standard.

**Prima di mostrare i candidati** scarta (e dillo all'utente con il motivo) quelli con:
- manichino, testa finta o supporto visibili; ombra o base sotto il capo;
- capo tagliato dall'inquadratura o più oggetti;
- parti molli che pendono (punto 3);
- nessun pezzo sovrapposto che si legga (capo liscio) quando il concept dell'outfit ne ha;
- aspetto moderno;
- sagoma lontana dal corpo (cuffia a secchio, braghe dritte se l'outfit le vuole a sbuffo);
- tinta diversa dal concept dell'outfit;
- lunghezze fuori regola (manica che finisce a metà avambraccio fuori dal guanto, torso sotto il ginocchio, stivali
  bassi, schinieri sulle braghe).

Se meno di due candidati passano, rigenera con un seed nuovo correggendo il prompt invece di proporli. Poi
`asset-approve` (concept).

## 1. Cosa serve

- Concept dell'**outfit** approvato (`wear_outfit_<outfit>_concept_vNN.png`) e concept del **capo da solo**
  approvato (`wear_<capo>_<outfit>_concept_vNN.png`, passo 0). Il capo da solo serve perché TRELLIS e UltraTex da
  un'immagine col PG intero non separano i pezzi. Nel prompt scrivi **la sagoma che il capo ha nell'outfit** (braghe
  `base`: "balloon outward over the knees") e **la tinta precisa**: con descrizioni generiche il primo giro di braghe
  è uscito dritto e grigio, da rifare.
- `data/items/wear/wear_<capo>_<outfit>.tres`. Se non c'è, crealo copiando quello di un capo dello stesso slot e
  cambia `id`, `display_name`, `description`, `rarity`, `slot`, `hides` (le regioni obbligatorie per slot sono in
  `MUST_HIDE` di `tools/godot/check_character.gd`); `wear_male` e `icon` si collegano ai passi 5.3 e 6. Dopo aver
  scritto un `.tres`, l'utente deve ricaricare il progetto in Godot (`CLAUDE.md` → «Editor Godot aperto»).
- Blend del corpo: `art/blender/characters/char_body_base_male_v07.blend` (corpo `char_body_base_male_v07_game`,
  `Armature`, metri, braccia in T).
- **Quote: v07 ovunque, tranne nei comandi del percorso morbido.** Regole dei capi, `wear_rules.py`, basi e controlli
  parlano del corpo v07. Le quote fisse di `make_wear` / `fit_wear` / `bake_wear` e i loro `--top`, `--hem`, `--waist`,
  `--cut-below`, `--cuff` si scrivono invece sul corpo **v04** (come nei `.txt` dei capi `base`, nati su quel corpo e
  portati sul v07 con `refit_wear.py`): `tools/blender/body_marks.py` (`Z()` altezze, `X()` lungo il braccio in T) le
  porta sullo stesso punto anatomico del v07. Spessori e distanze dalla pelle restano in metri.
- ComfyUI avviato dall'utente (`server_info` di comfy-mcp prima di tutto).
- Regole dei nomi, slot e rarità: `docs/character.md` → "Outfit: capi, nomi e rarità".

## 1b. Elenco dei dettagli (sempre, prima della forma)

Guarda il concept del capo **e** quello dell'outfit (fronte e retro) e scrivi l'elenco di tutti i dettagli, ognuno con
il suo tipo. Mostralo all'utente insieme al concept prima di partire col 3D: è il momento in cui si decide cosa darà
profondità al capo, e quale percorso segue ogni parte («Scegli il percorso»).

| Tipo | Cosa ci rientra | Come si fa |
|---|---|---|
| **A. Pezzo rigido in rilievo** | ogni elemento rigido che nel concept è un pezzo a sé appoggiato su un altro, sporge dalla superficie di circa 1 cm o più o fa ombra su ciò che ha sotto: spallacci, piastre del petto, scarselle, bracciali, ginocchiere, schinieri, fibbie grandi | **geometria separata**, rigida su un osso solo, dalla base dello slot (percorso rigido, `references/pezzi-rigidi.md`), nello stesso `.glb`. Dalla pelle sta almeno a `ARMOR_CLEAR`; quanto sporge sul pezzo che ha sotto si legge dal concept (misuralo rispetto alla larghezza del corpo e riportalo in cm), non si mette al minimo |
| **B. Bordo tra due strati** | dove uno strato finisce sopra un altro: orlo, polsini, scollo, maglia che esce da sotto la piastra, risvolti | **spessore vero** sul bordo (lo strato sopra più fuori di quello sotto, con la sua costa). I pezzi delle basi ce l'hanno già. **Per i bordi dello strato morbido lo strumento non c'è ancora**: oggi escono dalla normal map; scrivilo nell'elenco, voce per voce |
| **C. Rilievo fine** | sotto il centimetro: cuciture, borchie, incisioni, trama della maglia, graffi, pieghe | normal map e colore (bake + UltraTex) |

Regole:
- Nel dubbio tra A e C, è **A**: dalla camera di gioco conta la sagoma, e nello Zaino il PG si guarda da vicino.
- **Non sono A** anche se sporgono: la pelliccia (carte di ciuffi, `references/strato-morbido.md` → «Pelliccia») e i
  pezzi morbidi cuciti su un capo morbido (cintura di cuoio o stoffa, toppe, borse piatte), che oggi vengono dal bake
  come la cintura della tunica `base`. Se nel concept devono cambiare la sagoma, dillo all'utente: servono come pezzi
  di una base.
- Ogni pezzo A sta nel capo dello slot che copre quella parte del corpo («Regole dei capi» in `docs/character.md`):
  schinieri e gambali negli stivali, bracciali nelle mani, scarselle e piastre del petto nel torso. Se il concept lo
  disegna su un altro capo (schinieri sulle braghe), si sposta nel capo giusto.
- Ogni voce A ha: nome, dove sta sul corpo, osso a cui si lega, quanto sporge (stima dal concept), triangoli
  previsti. I triangoli dei pezzi contano nella guida dello slot, qui sotto.
- Se l'elenco A è **vuoto** dillo all'utente prima di procedere: o il capo è davvero liscio (succede nei `common`), o
  il concept è troppo piatto e conviene ritoccarlo (`asset-edit`) o rifarlo col punto 3 del passo 0.
- L'elenco va nel `.txt` del modello approvato (riga `dettagli:` con tipo e stato di ogni voce) e si ricontrolla al
  controllo della forma (passo 4 o R3).
- Sotto l'elenco, la riga **Limiti**: dove il capo inizia e finisce alle giunture che tocca (avambraccio, vita,
  stinco, collo), letto sul concept, e se rispetta `docs/character.md` → «Regole dei capi». Se no, si corregge il
  concept con `asset-edit` prima del 3D.

**Triangoli: guida per slot** (numeri in `wear_rules.py` → `TRIS`, li controlla `wear_check.py`; decisa con l'utente
il 2026-12-13: «attenti alle prestazioni ma senza sacrificare troppo l'aspetto»). È una guida, non un tetto: un capo
può sforare fino a ~20% se l'aspetto lo richiede (sagoma, pezzi A che si leggono, giunture senza buchi), dicendolo
all'utente con il numero. Prima di tagliare guarda dove stanno i triangoli: si tolgono dove non si vedono (parti
coperte, interno dei polsini, strato sotto semplificato), non ai pezzi che danno carattere.

| Slot | Guida | Esempio |
|---|---|---|
| torso | ≤ 5.000 | tunica `base` v07: 3.914 (col collo di pelliccia) |
| gambe | ≤ 3.000 | braghe `huscarl` v02: 2.184 |
| piedi | ≤ 2.500 | stivali `base` v04: 1.650 |
| mani (guanti, bracciali) | ≤ 2.500 | bracciali `huscarl` v03 (base + lame, campana, rivetti): 2.938, approvato |
| testa (cuffia, elmo) | ≤ 2.500 | cuffia `base` v03: 272 |
| PG raro vestito (corpo visibile, testa, capelli, barba) | ≤ ~22.000 | — |

Texture: capi comuni 512, rari 1024 (`TEX_COMMON`, `TEX_RARE`; colore, ORM e normal map). Un materiale per capo.

## 5. Peso, taglio e prova in gioco

1. **Slim** (solo capo morbido):
   `blender.exe --background --factory-startup --python tools/blender/slim_model.py -- <c>.glb <c>_slim.glb --tex <lato>`
   con `<lato>` 512 per i capi comuni e 1024 per i rari (JPEG; tunica a 512: 152 KB). Verifica che pelle e nome siano
   intatti: importa il `_slim.glb` e controlla che ci sia l'oggetto `wear_<capo>_<outfit>` con modificatore `ARMATURE`
   e i gruppi delle ossa. Poi il colore (passo 4b): da lì in poi si usano i file `_ut`.
2. **Taglio** (solo torso e braghe; dopo slim e colore, perché quegli script riesportano il capo e non conoscono la
   mesh separata; se un capo già tagliato va riesportato, si rifà il taglio sul file nuovo):
   `blender.exe --background --factory-startup --python tools/blender/split_wear.py -- <in.glb> <c>_cut.glb --slot chest|legs`
   Fine della manica → `wear_part_sleeve_end`, fondo delle braghe → `wear_part_leg_end`: in gioco le spengono guanti e
   stivali, che hanno la zona nei `hides`.
3. **File di prova.** Copia la versione da gioco in
   `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb`, con `vNN` = la versione dopo l'ultima che
   esiste in quella cartella (mai sopra una versione esistente: finché non è approvato, i giri successivi riscrivono
   questo stesso `vNN`). Poi:
   - `Godot…console.exe --headless --path . --import`: Godot scrive il `.import` e estrae le texture accanto al glb
     (`…_vNN_<nome>.jpg`; quelle del modello approvato vanno su git, quelle dei giri scartati si cancellano);
   - nel `.import` aggiungi `_subresources` con il `bone_map` copiandolo dal `.import` di un altro capo, e rilancia
     `--import`;
   - nel `.tres` punta `wear_male` al `vNN` e controlla `hides`. Annota la versione che c'era prima: se il candidato è
     scartato, rimetti quella e cancella il `vNN`. L'utente ricarica il progetto in Godot.

   Poi i **Controlli** (`WEAR ok` su questo file, `CHECK ok`).
4. **Prova.** Viewer del personaggio, da riga di comando per gli screenshot:
   `Godot…console.exe --path . res://playground/character_viewer/character_viewer.tscn -- --shot=<scratchpad>/v.png [--outfit=<outfit>] [--wear=<id>,<id>] [--hold=<id>] [--clip=<nome> --time=<s>] [--views=front,right,back,head] [--body=visible|hidden] [--studio]`
   - da solo (`--wear=<id del capo>`), con il suo outfit (`--outfit=<outfit>`) e con i capi di un altro outfit;
   - fermo, corsa, una clip di colpo a metà con `--views=threequarter,hands`, e la vista `game`; da vicino: `head`,
     `torso`, `hands`, `hand_back`, `hand_low`, `feet` (se per la parte serve una vista più vicina, aggiungila a
     `VIEWS` di `character_viewer.gd`);
   - se un altro capo dell'outfit ha ancora un pezzo che passerà a questo (braghe `huscarl` v02 con gli schinieri,
     che saranno degli stivali), dillo all'utente: la sovrapposizione dei due non è un difetto del capo nuovo;
   - `--body=visible` mostra dove la pelle buca il capo.

   `tools/godot/shot_wear.gd` (sandbox, tasto O) veste solo l'outfit `base`: serve per un capo di quell'outfit, legge
   la riga `VISIBLE [...]`.
   Mostra all'utente gli screenshot affiancati al concept, poi chiedigli di provarlo lui: viewer
   `playground/character_viewer/character_viewer.tscn` (F6: capo per capo, clip ferma o al rallentatore), sandbox
   `playground/sandbox/sandbox.tscn` (F6, **O** veste/sveste l'outfit `base`, WASD, 1 piccone, 3 accetta, Spazio
   colpo, R raccolta) e gioco (F5, dallo zaino). Il colpo di piccone e accetta va guardato a mano: lo screenshot non lo
   prova.

## 6. Approvazione (solo con ok esplicito)

Si chiede l'ok solo con `WEAR ok` e `CHECK ok` sul file di prova, che è già quello definitivo (tagliato, se torso o
braghe), e con `SAME ok` sui capi approvati se hai toccato una base, un modulo comune, `armor_plates.py` o
`wear_rules.py`. `WEAR` comprende le lunghezze alle giunture («Regole dei capi», corpo v07) e fallisce anche se la parte oltre
il taglio non è in `wear_part_<zona>`; `CHECK` fallisce se nel `.tres` mancano i `hides` obbligatori dello slot. Per slot:
- torso: manica corta (fino a 0,50) o almeno fino a 0,545; oltre il taglio (0,565) forma libera;
- gambe: scendono sotto il taglio (0,435);
- mani: partono tra 0,545 e 0,565; `hides` con "sleeve_end";
- piedi: cima tra 0,435 e 0,455; `hides` con "feet", "leg_end";
- testa: `hides` con "hair".

Usa `asset-approve` (parte "Modelli 3D") con queste differenze per i vestiti:
- il file finale è già al suo posto (`…_male_model_vNN.glb` del passo 5.3). `.txt` accanto con: origine, comandi con
  i parametri, risultato (tris, texture, KB, hides), riga `WEAR ok`, riga `dettagli:` del passo 1b, differenze dal
  concept rimaste, percorsi della versione alta e dei file di lavoro. In più, per percorso:
  - morbido: seed, prompt_id e file grezzi di TRELLIS (bassa e alta), polsini e orlo dal log del bake, prompt_id di
    UltraTex;
  - rigido: base, ricetta, righe `BASE …`, prompt_id di UltraTex e opzioni di `ultratex_apply_color.py`.
- In `art/blender/items/wear/<outfit>/` (solo locale): la versione alta `…_male_model_vNN_hires.glb` (`<c>_ut.glb`;
  per un capo a pezzi rigidi è lo stesso file del gioco), le mappe UltraTex 4K
  `wear_<capo>_<outfit>_ultratex_<mappa>_vNN_4k.png`, il `.blend` di lavoro `wear_<capo>_<outfit>_vNN.blend` e, per un
  capo morbido, la scultura alta `wear_<capo>_<outfit>_trellis_vNN.glb`.
- `art/catalog.md`, tabella dei capi: Modello `vNN` con il metodo in breve, Stato `modello ok`.
- Svuota l'inbox (`Get-ChildItem -LiteralPath … -File | Remove-Item`).
- Prossimo passo: l'icona con `asset-icon` dalla versione alta (i vestiti hanno le loro opzioni: `--wear`, `--pair`
  per guanti e bracciali, `--arms-down`, `--no-rim`).

## 7. Documenti (stessa chat)

- `docs/character.md`: paragrafo del capo (metodo, parametri, hides).
- `CLAUDE.md` → "Stato del lavoro": solo il rimando.
- Questa skill: ogni problema nuovo e la sua soluzione in `references/problemi-noti.md`. Capo morbido nuovo: la sua
  riga nella tabella di «Capi nuovi» (`references/strato-morbido.md`) con i parametri veri. Pezzo nuovo di una base:
  la sua riga in «Pezzi che le basi hanno già» (`references/pezzi-rigidi.md`). Base nuova: riga di «Scegli il
  percorso» qui sopra.
- Uno standard cambiato (numero di `wear_rules.py`, regola, percorso): `docs/character.md` → «Standard dei capi» e una
  riga nello Storico di `art/style-guide.md`.
