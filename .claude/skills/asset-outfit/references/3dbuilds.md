# Strada principale: una base e i suoi outfit da 3D Builds, passo per passo

Scelta dell'utente del 2026-12-23, dopo base e outfit di pelle del cacciatore («il miglior tentativo che abbiamo fatto»):
la forma la scrive uno script nell'artefatto «3D Builds» di Claude, il resto (riduzione, texture, pesi, prove) è in locale.
Niente crediti, e i pezzi fatti passano da un outfit all'altro. Qui flusso, scelte e pezzi; comandi, file e tempi in
`tools/wear_3dbuilds/README.md`; storia in `docs/character.md` → «Outfit cacciatore: base da 3D Builds».

**Fin dove è provata** (2026-12-25): base `hunter` fino al viewer, e sei outfit sopra la base fino al gioco, con forma, colore e
movimento approvati: quello di pelle (non comune, `studded` «del battitore»), quello dell'esploratore (raro, `explorer`), quello del
signore dei lupi (epico, `wolf`) e i tre da guerriero, di ferro e maglia (non comune, `bulwark` «del veterano»), di piume d'acciaio
(raro, `raven` «del corvo»), d'acciaio lucido e oro (epico, `jarl` «dello jarl»). Dall'uno all'altro sono passati metodo, script, sezioni della base e gli aiuti dei generatori
(ricami, cordoni, placche, fibbie). Un pezzo riusato così com'è non l'ha ancora fatto nessuno: il primo che ci passa corregge questa
pagina.

## 0. C'è già una base adatta?

Le basi stanno in `art/wear_bases/<base>/`, col loro README. Una base dà le **sezioni**: quanto è larga la stoffa e dove passa a
ogni altezza, già provate addosso al corpo e nei gesti. Taglio, strati e pezzi li cambia l'outfit.

| Base | Corpo | Taglio | Sculture e generatore | Capi pronti |
|---|---|---|---|---|
| `hunter` | v10 | casacca a metà coscia, maniche, braghe, stivali alti col risvolto, guanti lunghi | `sculpt/`, `gen_hunter.py` | 4 `.glb` colorati |
| `warden` | v09 | giaco trapuntato lungo, guanti a polsino lungo, braghe aderenti, stivali alti | nessuno (viene da Tripo) | 4 `.glb` senza colore |

- Outfit aderente o di volume simile (cuoio, maglia, imbottito): si parte da `hunter`, passo 2.
- Stesso taglio di `hunter`, altri colori: niente forma nuova, basta una copia di `paint_hunter.py` con altre tinte.
- Stesso taglio di `warden`: è della strada con crediti, si ricolora con Tripo (README di `warden`).
- Base nuova, passo 1: solo se cambia il corpo o il volume è un altro (veste lunga, gonna larga).

## 1. Base nuova

Solo capi lisci e continui (torso, maniche, gambe, stivali, guanti): cinture, borse e strati sono dell'outfit.

1. Misure del corpo: per il v10 ci sono già; per un altro corpo README, «Forma».
2. `gen_<base>.py`, copia di `gen_hunter.py`: in testa le sezioni di ogni capo (corpo più il margine), sotto pieghe, bordi e tagli.
3. `build.sh` finché è tutto a 0: errori, punti del corpo scoperti, bordi aperti. Dove esce la pelle si allarga il capo, non si
   tappa il buco.
4. Prima di mostrarla guarda da vicino ascelle, fine del busto, attacco della manica, base delle dita, punta dei piedi: sulla
   prima base i difetti li ha trovati l'utente, e proprio lì.
5. **Ok dell'utente sulla forma**, nell'artefatto.
6. STL, `body.stl` e `body.json` in `art/wear_bases/<base>/sculpt/`, README della base, riga nella tabella qui sopra.

Ridurla, pesarla e colorarla (`run.sh`) serve solo se la base si indossa anche da sola: all'outfit bastano sezioni e corpo.

## 2. Riferimento e differenze dalla base

Da chiedere all'utente prima di disegnare, tutto insieme:
- il riferimento (sue immagini, un concept approvato, idee da cercare) e che cosa prenderne: taglio, materiali, umore;
- capi, nome e rarità (più è raro, più pezzi e metallo: `docs/character.md` → «Rarità che si vede»);
- capo per capo, che cosa lo fa sembrare un altro outfit;
- quali pezzi riusare (tabella in fondo).

Se l'utente dà solo un tema (epico: «Signore dei lupi») si fanno quattro figure intere da testo, davanti e dietro nella stessa immagine
(skill `asset-concept`; prompt in `art/concept/items/wear/wolf/`). Ne sceglie una, e gli si dice subito che cosa cambierà nella forma.

Regole dell'utente:
- **Deve sembrare un altro outfit**, non la base con più roba sopra: si ridisegnano davanti, spalle, orli e materiali di tutti i
  capi, stivali e guanti compresi.
- **Braccia sempre coperte.**
- **Riferimento**: di solito se ne prende l'idea e il taglio è nostro. Se l'utente chiede di seguirlo (esploratore: «basarti molto
  sulle foto») si seguono taglio, strati e proporzioni, si cambiano dettagli e colori, e a ogni giro lo si mette accanto alla
  forma. I capi che nelle immagini non ci sono si disegnano noi, dello stesso insieme.
- **Più è raro, più è bello da vedere** dell'ultimo fatto: ricami, metallo, osso, pelliccia, più strati.
- **Un animale su fibbie e spille si deve riconoscere**: la testa di lupo ha muso lungo e stretto, orecchie dritte e distanti, guance di
  pelo (la prima sembrava un felino). Un drago (jarl: il primo è stato rifiutato, «bestie») ha muso lungo e stretto, fauci aperte
  coi denti in vista, corna, cresta, squame nette: si riconosce dal profilo contro il cielo, quindi testa a tutto tondo, mai un
  rilievo steso sulla piastra. Si guarda da vicino con `shot.py`, di lato, da davanti e dalla camera del gioco, prima di mostrarla.
- **Guanti con cinque dita**, sempre: è la mano della base.
- **Un artefatto nuovo per ogni outfit**: quelli vecchi non si toccano.
- In forma quello che fa ombra o si vede da lontano (strati, falde, orli, pieghe, fibbie, scaglie); cuciture, grana, trama e
  graffi in texture: i dettagli persi riducendo i triangoli tornano da lì.

Sui capi niente armi, foderi con dentro l'arma, frecce o faretre, nemmeno finti: in 3D Builds Claude non li fa, e nel gioco le
armi sono oggetti a parte.

## 3. Forma dell'outfit

1. `gen_<outfit>.py`, copia del più vicino: `gen_hunter_leather.py` (cuoio, scaglie, cinghie), `gen_explorer.py` (lana, ricami,
   bordi di pelo, mantella), `gen_wolf.py` (cuoio a strati, argento, capi interi di pelo), `gen_bulwark.py` (piastre di ferro, maglia),
   `gen_raven.py` (piume d'acciaio, bronzo a nodi, bassorilievo) o `gen_jarl.py` (acciaio lucido, oro a nodi e girali, gemme, teste di drago). Prende da solo sezioni e capi della base e i
   pezzi di `pieces.py` (quello del lupo anche ricami, cordoni e fibbie dell'esploratore); poi ha un blocco `# ---- NOME` per capo:
   si tengono quelli che servono, si riscrivono gli altri. In quello di pelle, tolto un blocco si tolgono anche i suoi nomi da `P`
   e le sue linee dall'ultima riga; nell'altro fanno da soli. I blocchi dopo possono usare le misure di quelli prima.
2. Un pezzo sopra un altro si disegna un po' dentro e gli si toglie quello che ha sotto: `cut(vest(), blend: 0)`. Le superfici
   da togliere sono già pronte: `SHIRT` (maglia), `TORSO` e `VEST` (corpetto liscio o coi rilievi), `twin(…)` (braccio, gamba, stivale).
3. Pezzi piccoli e ripetuti (scaglie, cinghie, lacci, fibbie, borse): ognuno lascia una voce in `LOW`, da cui il capo da gioco li
   rifà puliti; ridotti dalla scultura si impastano. `plates`, `lowring`, `frame` e `small` la scrivono da soli; per borse,
   lacci, tracolla e mezze maniche si copia dal blocco. Le voci vanno prima del `part(…)` del loro pezzo, che dà loro il nome.
   **Metallo fine e ripetuto** (piume, trecce, nodi, fili, un animale in rilievo): con `steel.py`, non col costruttore, che perde ciò
   che è più sottile del suo `detail` e ci mette minuti. I suoi pezzi si appoggiano alle sezioni o a un pezzo già costruito (`fuori` in
   `gen_raven.py` misura quanto sporge), e ogni piuma ha già la sua versione da gioco. Una testa o una figura piena: `carve.py`; un drago
   è già fatto in `drago.py`. Le squame sono foglie sottili posate una per una (`squama`): scavate sulla griglia vengono molli.
4. Bordi, falde e toppe che il colore dovrà seguire si aggiungono a `lines.json` (ultima riga).
5. `build.sh <cartella di lavoro> gen_<outfit>.py` finché è tutto a 0. Costruisce solo i pezzi cambiati, tre insieme; `look.png` è la
   foto intera, da vicino si guarda con `shot.py`. Ricami, cuciture e pelo si appoggiano sul capo già costruito: cambiato il capo, si
   lancia due volte (la seconda rifà solo quelli). Più capi si disegnano insieme in cartelle di lavoro separate, ognuna col suo pezzo di
   generatore; alla fine si riuniscono e si ricostruisce da capo.
6. I file di `project/` nell'artefatto. Un outfit ricco supera il tetto dei passi del disegno intero: pelo, ricami e trecce si
   pubblicano già costruiti (`lite.py`, README; ogni `.stl.txt` sotto i 4 MB). All'utente si dice di guardarlo nello stile **Realistic**: in quello normale
   ricami e pelo si coprono di linee nere. A pagina aperta lo si imposta da qui: `db_write` di `{"style":"Realistic"}` in
   `data/users/<id di db_whoami>/chat/asks/<nome nuovo>`. **Dettagli da proporre**: pezzi a parte, col titolo che comincia per «In più»,
   così l'utente li nasconde uno per uno dall'elenco Parti; nelle foto, senza e con.
7. **Ok dell'utente sulla forma**, nell'artefatto, anche accanto alla base e al riferimento.
8. STL, `low.json` e `lines.json` in `art/wear_bases/<base>/<outfit>/sculpt/` (il cacciatore di pelle: `hunter/leather/sculpt/`). Il pelo
   dei bordi si rifà a frange e non si archivia; quello che copre un capo intero sì, perché si cuoce sul guscio.

## 4. Capi da gioco

`outfit_<outfit>.py`, copia di quello più vicino (`outfit_hunter_leather.py`, `outfit_explorer.py`, `outfit_wolf.py`; di piastre, `outfit_bulwark.py`: capi, pezzi,
triangoli, chi sta sopra a chi; ogni chiave è spiegata in testa ai file), poi `outfit.sh <outfit>`.

| Passo | Cosa fa | Cosa controllare | Outfit di pelle |
|---|---|---|---|
| `low` | tiene la superficie che si vede e la riduce; rifà i pezzi piccoli da `low.json` | righe `ITEM` sulla guida; `>2 facce 0`; nessun `RAGGIO A VUOTO` | 15.431 triangoli, torso 6.368 |
| `uv` | una texture per capo, aperta dove passerebbero le cuciture | `uv.png`; riempita oltre il 40%; sovrapposte solo destra/sinistra e scaglie uguali | 43–69%, 0,5–1,5 mm per pixel a 1024 |
| `weights` | pesi dalla pelle; i pezzi sopra da quello che hanno sotto, i piccoli tutti d'un pezzo | ossa sensate nelle righe `WEIGHTS` | 28 pezzi |
| `test` | quattro gesti (corsa, piccone, capriola, seduto), momento peggiore di ognuno | `prova.png` **appena esce**, prima del colore: buchi sotto le ascelle, all'inguine, dietro la gonna; i numeri servono a confrontare due giri. Righe `SKIN`: ogni capo **da solo**, dove la pelle accesa lo buca (chi gioca può mettersi un pezzo per volta): pochi punti in una o due pose vanno bene, la stessa zona in tante no | cosce fuori dalla gonna fino a 53 mm (schivata) |
| `bake` | rilievo, ombre e spigoli dalla scultura | `senza scultura` solo su cinghie e alamari | luce 0,74–0,91 |
| `paint` | colore, ORM e normal | le immagini in `tex/`, in piano (passo 5) | 1024, circa 7 MB in tutto |
| `export` | `.glb`, taglio alle giunture, `WEAR` sul v10, candidati nel viewer | `WEAR ok` su ogni capo; avvisi `!` col numero | `WEAR ok` su 5, torso 6.572 dopo il taglio (+31%) |

- **Rifatti da zero il 2026-12-23**, sei minuti e mezzo l'uno: capi uguali agli approvati (4 su 5 identici anche nelle texture). I pezzi grandi sono
  tutti morbidi: spigoli vivi solo sui piccoli (`outfit_low.py`), sennò corpetto e stivali cambiano aspetto.
- **Dettagli sottili** (ricami, righe, fasce, bordi) non diventano triangoli: `over` li copia nella texture del pezzo che li porta.
- **Due pezzi che muovendosi si bucano**: prima i pesi (`like`: sotto un pezzo largo si muove come lui), poi la forma. `ends` la cambia
  prima della texture, `worn` dopo, quando la texture è già giusta (braghe 15 mm più strette sotto la giacca).
- **Piastre** (`outfit_bulwark.py`): ognuna tutta su un osso, o su due a quote fisse (`fix=stiff(…)`), così non si piega. Chi sta sotto
  ne prende i pesi solo da vicino (`like`, anche più pezzi, `near` = entro quanti metri) e dove è coperto rientra di 1–2 cm
  (`worn=sunk(…)`). Spallaccio (`cup`): orlo interno fermo sul petto, da 11 a 20 cm dall'asse passa al braccio. È la migliore di
  una trentina di varianti misurate su 44 pose: più in fuori la maglia lo buca, più in dentro si stacca dal collare.
- **Piume e pezzetti di metallo già in triangoli** (`outfit_raven.py`, `kind="mesh"`): li scrive il generatore con le funzioni `low*` di
  `gen_raven.py`, coi pesi (`w`) e il posto sulla penna (`uv`: di traverso e per il lungo) in `low.json`. `rows` = quali punti si muovono insieme:
  tutti per conto loro se la piuma sta su una stoffa che piega (gonna), sennò rigida. `sheet` decide il foglio della texture quando una parte non
  si vede; `whole` dà a destra e sinistra pixel diversi, dove c'è uno stemma; `voxel` tiene i particolari sotto i 2 mm.
- **Maglia stirata accanto a una piastra** (scapole, con ascia e piccone): tra la piastra, ferma sul petto, e il braccio i pesi
  cambiano in 2 cm e gli anelli si allungano di 4–5 volte. `ease=(10, dove)` li distende: 2,4 volte, quanto la pelle.
- **Camaglio** (`curtain`): in cima tutto con la testa, l'orlo 90% petto e 10% collo, raccordo in 9 cm. Con più testa il ferro lo buca
  nei colpi, col raccordo più in alto si scopre la nuca.
- **Collo e spalle a braccia giù** (jarl): la pelle sotto un capo è spenta, quindi dove collare, manica e calotta si scostano si vede il
  vuoto. A braccia aperte non si nota: si guardano da vicino, fermi e in corsa (viewer: `head_front`, `head_back`, `torso_back`). Si chiude
  con una striscia solo nel capo da gioco, scritta dal generatore (`bassa_griglia` in `gen_jarl.py`: fodera del collo, risvolto del collare,
  imbottitura della calotta), e lo si dice all'utente. Chi sta sotto un pezzo fermo sta fermo con lui (`shoulders` in `outfit_jarl.py`).
- **Manica che buca le lame della spalla** (jarl, braccio alzato): le lame seguono il braccio solo in parte (55% e 74%), la manica sotto lo seguiva
  quasi tutta. Sotto le lame prende la loro quota, e una striscia di riempimento prende i pesi della lama che ha sopra (`bassa_griglia`, `arm`).
  `sunk` si annulla vicino a un orlo anche se lo copre la lama accanto: `under_lames` guarda solo l'orlo libero e affonda fino a 3 cm. Punti di manica
  a vista in 14 gesti: da 2.866 a 510.
- **Due affondi si sommano** (`sunk` sotto il collare e sotto la calotta: 3,6 cm, un buco). Dove i due si coprono ne vale uno (`tucked`).
- **Quanto guarda la cottura**: `reach` = quanto un dettaglio può sporgere sopra il capo ridotto (9 mm se non si dice; occhi, borchie, scaglie
  e gemme del jarl 12–26: con meno escono scuri o a metà); `down` = quanto può starci sotto (6 mm); `square` = raggi dritti sulla faccia, per
  rilievi bassi su facce larghe (elmo). Una scultura fatta di solidi uno sull'altro (nodi su un disco, scaglie) va anche per prima nel suo `over`.
- **Striscia che entra nella pelle visibile** (fodera del collo del jarl): per `WEAR` è «pelle fuori». Bassa dove la pelle arriva sotto l'orlo,
  alta solo alla nuca.
- **Pezzo leggero scritto dal generatore**: tiene le aperture della scultura e, dove copre un altro pezzo, le stesse colonne di quello.
- **Che cosa si rifà**: con `worn` o `fix`, o coi soli pesi (`w`) di un pezzo del generatore, bastano `weights` ed `export`, la texture resta buona. Cambiata la mesh leggera: `uv`, cottura del
  capo (la cotta del jarl 270 s), colore, `export`. Quindi prima di ricuocere si raccolgono tutti i difetti, su foto del viewer ingrandite 4×.
- I triangoli oltre la guida si dicono all'utente col numero: la scelta è sua. Per scendere: `tris` del pezzo, o meno scaglie.
- La prova dei gesti resta leggera (richiesta dell'utente, ripetuta sul terzo outfit: il corpo è consolidato): i quattro gesti che
  piegano di più, si guarda la tavola e non si inseguono i millimetri. Un altro gesto solo per un dubbio:
  `outfit_test.py -- <outfit> <gesto>,<gesto>`.
- Cambiato qualcosa si riparte dal suo passo, non dall'inizio. I passi lunghi in background, e cose indipendenti insieme (il colore di
  un capo mentre se ne controlla un altro).

## 5. Colore e movimento

1. `paint_<outfit>.py`, copia di `paint_hunter_leather.py`: tinte in `TINT` e una funzione per capo; cuoio, lana, ferro, scaglie,
   cinghie, borse, borchie e cuciture ci sono già.
2. Tinte dal riferimento, un po' diverse tra pezzo e pezzo (orli più scuri, spalle e toppe di un altro cuoio). Nella luce del
   gioco una tinta neutra in ombra vira al celeste: si dipinge più calda di come la si vuole vedere (l'ardesia dell'esploratore è
   dipinta grigia). Rosso vivo con pelo bianco fa Babbo Natale: vinaccia scura e pelo grigio-bruno.
3. Per provare le tinte `--bozza` (README): un quarto dei pixel, circa un minuto. Colore e rilievo si guardano prima in piano, poi
   addosso: dentini, chiazze e gradini si vedono subito lì.
4. Viewer, outfit `<ID>` (comando in `SKILL.md`, passo 7): davanti, tre quarti, dietro, vista di gioco, corsa e un gesto; accanto
   la base (`hunterbase`), per vedere se sembra un altro outfit.
5. **Ok dell'utente su colore e movimento.** Poi i `.glb` interi (`glb/`, non `glb/cut/`) vanno in `art/wear_bases/<base>/<outfit>/`,
   e i pezzi nuovi nella tabella qui sotto.

## 6. Nel gioco

Da qui vale `SKILL.md`: `.tres`, «Finitura», passi 7 e 8. In più:
- **nomi**: nel gioco la testa è sempre `wear_helmet_<outfit>` e le mani `wear_bracers_<outfit>`, qualunque capo siano (i bauli
  compongono il nome così): `cap` e `gloves` della ricetta si rinominano solo lì;
- a `finish_wear.py` si danno i `.glb` interi di `glb/`, tutti in un comando (45 s; torso e braghe li taglia lui); `hides` nel `.tres`
  come in `ITEMS`;
- `finish_wear.py` controlla sul corpo v10 come `outfit.sh`; `CHECK` vuole il `.tres` vero;
- non c'è una versione alta colorata: l'icona si fa dal `.glb` intero (`--wear --no-rim`; torso anche `--arms-down 50`, bracciali `--pair`, piume e lamine sottili `--dark-back`), dopo `finish_wear.py` se il capo ha il pelo;
- **l'icona nel `.tres` si scrive quando il file c'è**: una risorsa che manca può bloccare il caricamento di tutto il `.tres`, e con lui `finish_wear.py`
  e le prove. Prima `finish_wear.py` senza la riga `icon`, poi icone, import, riga;
- **se si affianca a un altro outfit dello stesso grado** (signore dei lupi accanto al custode, veterano accanto al battitore, corvo accanto all'esploratore, jarl accanto ai due epici, 2026-12-25): `.tres` e ricette ricalcati
  sull'altro (stessi numeri, livelli e stazioni; cambia qualche ingrediente, che abbia lo stesso prezzo), `TIER_WEAR` di
  `chest_loot.gd` e `TIERS` di `balance_report.gd` tengono un elenco per grado, un traguardo suo in `MILESTONES`, l'id fra gli `or_targets` dell'impresa
  che chiedeva l'altro (testo entro 78 lettere), i testi di focolare e stazioni che nominavano solo quello (si cercano in `data/` col nome
  italiano, l'id non c'è: «abiti rari», «abiti epici»). La coppia va in `test_gear.gd`, che controlla che i numeri restino uguali; dal
  raro in su l'id va anche in `test_zones.gd`, che non vuole quei pezzi nelle terre più facili. Poi `bash tools/godot/run_tests.sh gear saga zones progression rewards`;
- **se prende il posto di un altro outfit**: ricette, `chest_loot.gd` (`TIER_WEAR`), imprese (`data/saga/`), testi di focolare e
  stazioni, `balance_report.gd`, `test_gear.gd`, `play_bot.gd`, `test_zones.gd`. I `.tres` vecchi restano se li portano nemici o
  abitanti (cercare l'id in `game/world/`), e un salvataggio che li contiene continua a funzionare;
- foto dei capi veri, anche mescolati con quelli degli altri outfit, poi via i candidati di prova da
  `playground/model_review/candidate_wear/`, sennò il viewer li mostra doppi;
- si parte da una copia del `.glb` nello scratchpad: `finish_wear.py` scrive il capo tagliato accanto all'originale.

## Pezzi riutilizzabili

Dell'outfit di pelle (`art/wear_bases/hunter/leather/sculpt/`, corpo v10). Blocco = `# ---- …` in `gen_hunter_leather.py`; voci =
in `low.json`; ricetta = in `PIECES` di `outfit_hunter_leather.py`; colore = in `paint_hunter_leather.py`.

| Pezzo | Blocco | STL (voci) | Ricetta | Colore |
|---|---|---|---|---|
| cinturone con treccia e capo a punta | CINTURONE | `belt` (band) | `belt` | `coat()`: `strap("belt"…)`, treccia, `panel` |
| tracolla | TRACOLLA | `strap` (band) | `strap` | `coat()`: `strap("strap"…)` |
| scarsella, taschina, sacca, coi loro alamari | BORSE, `pouch` | `bags` (pouch, cord) | `bags`, `toggles` | `coat()`: `bags(…)`, `toggles` |
| fibbie grandi e fibbiette | METALLO, `frame`, `small` | `buckles` (frame) | `buckles_coat`, `_legs`, `_boots` (divise per altezza) | `buckles(…)` in ogni capo |
| scaglie su collo e fianchi, mezze maniche | MAGLIA, `plates`, `scale` | `scales`, `scale_sleeves` (plate) | uguale | `coat()`: `scales(…)` |
| corpetto incrociato, falde, maglia | CORPETTO, MAGLIA | `vest`, `tails`, `shirt` | uguale | `coat()`: `panel` su `PLATE`, `WRAP`, `UP`, `LO`, `F1`–`B2` |
| maniche imbottite, gomitiera con cinghie | MANICHE | `sleeves`, `elbows` (band) | `sleeves`, `elbows`, `elbow_straps` | `coat()`: `panel` su `EL`, `EC` |
| ginocchiera a due strati | BRAGHE DI CUOIO | `knees` | `knees` | `trousers()`: `panel` su `KNEE`, `CUP` |
| cinghie di coscia e ginocchio | BRAGHE DI CUOIO, `lowring` | `thigh_straps` (band) | `thigh_straps` | `trousers()`: `strap(…)` |
| stivale con risvolto doppio e lingua | STIVALI | `boots` | `boots` | `boots()`: `panel` su `TON`, `CUT_CU` |
| puntale di ferro, scaglie dello stivale | STIVALI, `plates` | `boot_iron` (plate) | `toes`, `boot_scales` | `boots()`: `iron` su `TOE`, `scales(…)` |
| cinturini dello stivale | STIVALI, `lowring` | `boot_straps` (band) | `boot_straps` | `boots()`: `strap(…)` |
| guanto con placca sul dorso | GUANTI E BRACCIALI | `gloves` | `gloves` | `bracers()`: `panel` su `HP` |
| bracciale a tre strati | GUANTI E BRACCIALI | `bracers` | `bracers` | `bracers()`: `panel` su `LA`, `LB`, `LC` |
| cappuccio con mantellina, lacci | CAPPUCCIO | `hood`, `laces` (cord) | uguale (`fix`: segue la testa) | `helmet()` |
| placchette e fermaglio del cappuccio | CAPPUCCIO, METALLO | `hood_iron` (plate), `brooch` (cord) | uguale | `helmet()`: `iron` |

Dell'esploratore (`art/wear_bases/hunter/explorer/sculpt/`). Blocco = `# ---- …` in `gen_explorer.py`; ricetta con lo stesso nome in
`outfit_explorer.py`; colore = in `paint_explorer.py`.

| Pezzo | Blocco | STL | Colore |
|---|---|---|---|
| ricami a spirale e a onda, da posare su qualunque capo | ricami (`thread`, `spiral`, `scroll`), RICAMI | `emb_*` | `thread_(…)` in ogni capo |
| bordo di pelo | PELO (`fur`) | nessuno: voce `fur` | «Pelliccia», qui sotto |
| cordone intrecciato | cordone intrecciato | `cords`, `glove_cords` | `coat()`, `gloves()` |
| giacca di cuoio con spacco e cuciture | GIACCA | `coat`, `trim`, `seams` | `coat()` |
| maniche a rombi, avambraccio di cuoio | MANICHE | `sleeves`, `forearm` | `coat()` |
| mezze maniche con fasce tessute | MEZZE MANICHE | `half`, `bands_wine`, `bands_slate` | `coat()` |
| mantella appuntata, frangia, spilla | MANTELLA, RICAMI, SPILLA | `mantle`, `fringe`, `brooch`, `gem` | `coat()` |
| cinturone alto con placche, matassa di corda | CINTURONE, MATASSA | `belt`, `plaques`, `buttons`, `rope` | `coat()` |
| cappello con paraorecchie | CAPPELLO | `hat`, `hat_band`, `hat_gold` | `cap()` |
| occhiali da neve d'osso, cinturino | CAPPELLO | `goggles`, `hat_strap` | `cap()` |
| guanti a cinque dita, polsino svasato, disco | GUANTI | `gloves`, `gauntlets`, `wrist_band`, `glove_*` | `gloves()` |
| braghe a sbuffo con righe e banda laterale | PANTALONI | `trousers`, `stripes`, `pinstripes`, `sideband`, `waist` | `trousers()` |
| ginocchiera cucita, fasce sotto il ginocchio | PANTALONI | `knees`, `knee_rims`, `wraps` | `trousers()` |
| stivale a fasce, suola col filo d'oro | STIVALI | `boots`, `shaft`, `soles`, `welts` | `boots()` |
| risvolto col disco d'avorio, cinghie e fibbie | STIVALI | `cuffs`, `boot_discs`, `boot_straps`, `boot_gold` | `boots()` |

Del signore dei lupi (`art/wear_bases/hunter/wolf/sculpt/`). Blocco = `# ---- …` in `gen_wolf.py`; ricetta con lo stesso nome in
`outfit_wolf.py`; colore = in `paint_wolf.py`. I pezzi `fur_*` hanno una STL per tinta (`_light`, `_dark`).

| Pezzo | Blocco | STL | Colore |
|---|---|---|---|
| mantello di pelo a punta dietro, collo folto | MANTELLO | `mantle`, `fur_mantle` | `coat()` |
| giacca di cuoio coi risvolti e la gonna aperta, falda dietro, tunica sotto | GIACCA | `coat`, `lapels`, `tails`, `tunic`, `trim`, `trim_bed`, `seams`, `red_edges` | `coat()` |
| maniche, losanghe imbottite, borchie | GIACCA | `sleeves`, `loz_dark`, `loz_red`, `studs_coat` | `coat()` |
| spallacci a due lame, punte sotto l'orlo | GIACCA | `pauldrons`, `pauldron_rims`, `tabs`, `tabs_red` | `coat()` |
| cinturone alto con fori, fibbia ovale con la testa di lupo | CINTURONE | `belt`, `belt_rims`, `belt_silver`, `buckle`, `wolf` | `coat()` |
| seconda cintura di sbieco, scarsella | CINTURONE | `strap`, `strap_silver`, `bag`, `bag_rim` | `coat()` |
| pelle di lupo appesa dietro | CINTURONE | `pelt`, `fur_pelt` | `coat()` |
| fermagli a nodo, catene, collana di denti | CINTURONE | `clasps`, `chains`, `lace`, `teeth`, `caps` | `coat()` |
| cappuccio di pelo con orecchie, lembi e fodera | TESTA | `hood`, `hood_lining`, `ears`, `ears_in`, `fur_hood`, `fur_face` | `cap()` |
| guanto a cinque dita con placca a nodo | MANI | `gloves`, `glove_pads`, `hand_plate`, `hand_lace` | `gloves()` |
| bracciale svasato trapuntato a rombi, borchie, pelo in cima | MANI | `bracers`, `bracer_rims`, `bracer_straps`, `bracer_silver`, `fur_bracer` | `gloves()` |
| braghe con pannelli a losanghe sulle cosce | GAMBE | `trousers`, `waist`, `thigh_panels`, `panel_rims`, `panel_red`, `leg_seams` | `trousers()` |
| ginocchiera a scudo con cinghie | GAMBE | `knees`, `knee_rims`, `knee_straps`, `knee_studs` | `trousers()` |
| scarpa di cuoio col tacco | PIEDI | `boots`, `boot_seams`, `soles`, `welts` | `boots()` |
| gambale di pelo col davanti di cuoio, cinghie incrociate, polsino folto | PIEDI | `boot_pelt`, `boot_front`, `boot_tongue`, `boot_straps`, `boot_silver`, `fur_boot`, `fur_cuff`, `fur_ankle` | `boots()` |

Del guerriero (`art/wear_bases/hunter/bulwark/sculpt/`). Blocco = `# ---- …` in `gen_bulwark.py`; ricetta con lo stesso nome in
`outfit_bulwark.py`; colore = in `paint_bulwark.py`. I ribattini (`*_rivets`) restano nella texture.

| Pezzo | Blocco | STL | Colore |
|---|---|---|---|
| cotta di maglia col grembiule davanti e dietro, colletto | maglia di ferro (`links`), TORSO | `coat`, `coat_plain` (liscia, si cuoce questa) | `coat()`: `mail` |
| veste trapuntata a rombi con l'orlo, maniche | TORSO | `gambeson`, `gambeson_hem`, `sleeves` | `coat()`: `quilt` |
| gorgiera a V, piastra sulla schiena, spallacci | FERRO DEL TORSO | `gorget`, `backplate`, `pauldrons`, `rivets` | `coat()`: `plate` |
| piastre appese alla cintura, con le cinghiette | FERRO DEL TORSO | `tassets`, `tasset_straps` | `coat()`: `plate` |
| cinturone liscio, fibbia quadrata | FERRO DEL TORSO | `belt`, `buckle` | `coat()` |
| elmo a mezza maschera con cresta e nasale | TESTA | `helmet`, `helmet_rivets` | `cap()`: `plate` |
| camaglio fino alle spalle | TESTA | `aventail`, `aventail_plain` (liscio, si cuoce questo) | `cap()`: `mail` |
| guanto chiuso col rinforzo sul dorso | MANI | `gloves`, `glove_pads` | `gloves()` |
| bracciale di ferro aperto sotto, cinghiette | MANI | `bracers`, `bracer_leather`, `bracer_rivets` | `gloves()`: `plate` |
| braghe di lana, ginocchiere a coppa con la cinghia | GAMBE | `trousers`, `waist`, `knees`, `knee_straps`, `knee_rivets` | `trousers()` |
| stivale a lame, schiniere con la fascia alla caviglia | PIEDI | `boots`, `soles`, `greaves`, `greave_rivets` | `boots()` |

Del corvo (`art/wear_bases/hunter/raven/sculpt/`). Blocco = la funzione in `gen_raven.py`; ricetta in `outfit_raven.py`; colore = in
`paint_raven.py`. Le STL `*_edge` sono i fili chiari, `extra_*` i dettagli in più.

| Pezzo | Blocco | STL | Colore |
|---|---|---|---|
| piume di spalle, schiena, gonna, polpacci, nuca | `spalle`, `dorso`, `gonna`, `schinieri`, `elmo` | `shoulder_plumes`, `back_plumes`, `skirt_plumes`, `shin_plumes`, `helmet_plumes` | `plumes` |
| corazza liscia col corvo in rilievo | `corazza`, `corvo`, `stemma` | `cuirass`, `cuirass_rims`, `raven` | `coat()`: `burnished`, `bronze` |
| gorgiera a lame, torque con le teste di corvo | `gorgiera` | `gorget`, `gorget_rim`, `torc`, `extra_torc` | `coat()` |
| cinturone di cuoio con piramidi, fibbia e piastra a nodi | `cintura` | `belt`, `belt_bronze` | `coat()`: `strap`, `bronze` |
| piastre sui fianchi con l'intarsio | `fianchi` | `faulds`, `fauld_rims`, `extra_inlay` | `coat()` |
| tunica di lana con la treccia d'osso, ricamo delle maniche | `tunica`, `orlo`, `extra` | `coat`, `hem_braid`, `extra_embroidery` | `coat()`: `cloth`, `thread_` |
| elmo con fascia a nodi e guance, testa di corvo | `elmo` | `helmet`, `helmet_bronze`, `helmet_trim`, `extra_crest` | `cap()` |
| bracciali e schinieri a lame, ginocchiere a punta | `bracciali`, `schinieri`, `ginocchia` | `vambraces`, `shin_guards`, `knee_guards` | `gloves()`, `boots()`, `trousers()` |

Del cacciatore povero (`art/wear_bases/hunter/trapper/sculpt/`, `gen_trapper.py`, `outfit_trapper.py`, `paint_trapper.py`), per outfit senza metallo:
berretto (`cap`, `cap_stitches`, `fur_cap`), casacca senza maniche con sprone (`jerkin`, `yoke`), alamari (`toggles`, `loops`), corda in vita (`rope`),
borsetta (`bag`), toppe cucite (`patches`, `knees`), polsino allacciato (`gauntlets`, `glove_lace`), fasce con corda (`shaft`, `boot_ropes`); lana, corda, osso
e pezze stanno nella classe `Poor`.

Dello jarl (`art/wear_bases/hunter/jarl/sculpt/`). Blocco = la funzione in `gen_jarl.py`; ricetta in `outfit_jarl.py`; colore = in
`paint_jarl.py`. Quasi tutti i pezzi scrivono anche la loro versione da gioco (`bassa*`, in `low.json`).

| Pezzo | Blocco | STL | Colore |
|---|---|---|---|
| testa di drago a tutto tondo, anche in piccolo | `drago.py`: `pezzi`, `leggera`; `testa_T`, `scaglie`, `spallacci` | `shoulder_dragons`, `dragon_scales`, `dragon_horns`, `dragon_teeth`, `dragon_mouth`, `dragon_eyes`, `extra_crest` | `coat()`: `gold`; `cap()` |
| corazza lucida coi due draghi intrecciati | `corazza`, `draghi`, `stemma` | `cuirass`, `cuirass_gold`, `cuirass_piping`, `dragons` | `coat()`: `polished`, `gold` |
| collare di cuoio alto con placche d'oro e granati | `collare`, `gola`, `granato` | `collar`, `collar_gold`, `collar_gems` | `coat()` |
| spallacci lisci a due lame orlate | `spallacci`, `calotta`, `lama` | `shoulder_plates`, `shoulder_gold`, `shoulder_cloth` | `coat()` |
| disco col nodo a quattro occhielli | `disco`, `nodo4`, `intreccio` | `back_disc`, `back_gems` | `coat()` |
| cintura a placche d'oro | `cintura` | `belt`, `belt_gold`, `belt_gems` | `coat()` |
| gonna a lastre con girali, oro e acciaio | `gonna`, `pannello`, `girali` | `skirt_plates`, `skirt_gold`, `skirt_scrolls`, `skirt_gems` | `coat()` |
| elmo con la maschera d'oro, nodi sulla calotta | `elmo`, `losanga`, `extra` | `helmet`, `helmet_gold`, `helmet_plates`, `helmet_gems`, `extra_dome` | `cap()` |
| bracciali con la treccia, ginocchiere a scudo, schinieri con la spina d'oro, lame sul piede | `bracciali`, `ginocchia`, `schinieri`, `piede`, `extra` | `vambraces*`, `knee_*`, `shin_*`, `boot_*`, `extra_inlay` | `gloves()`, `trousers()`, `boots()` |
| fascia rossa e treccia d'oro su maniche e orlo | `fascia`, `extra` | `hem_band`, `extra_bands`, `extra_embroidery` | `coat()`: `cloth`, `thread_` |

Dalla base: casacca, maniche, braghe con toppe, stivali e guanti sono in `art/wear_bases/hunter/sculpt/`, colore in
`paint_hunter.py`. In coda a `gen_hunter.py` ci sono anche una cintura con coda annodata e un cappuccio più semplice, disegnati e
mai approvati.

**Togliere pezzi** (provato il 2026-12-23 fino alla prova nei gesti: outfit senza cappuccio, tracolla, borse e ginocchiere): via la voce da
`PIECES`, da `ITEMS` e da ogni `on`/`under`; le righe di `TEST` rimaste senza pezzi si saltano da sole. Le fibbie sono tutte in
`buckles`: tolta la tracolla, si toglie anche la sua (blocco METALLO, o `where` della ricetta), sennò resta a mezz'aria sul petto.

**Portarne uno in un altro outfit:**
1. **Forma**: si tiene (o si copia) il suo blocco nel generatore nuovo. Se il capo sotto è più spesso o più stretto si cambia ciò
   a cui il pezzo si appoggia (sezione, `WAIST`, `STRAP`), non il pezzo. Senza rigenerarlo, solo se quello che ha sotto è
   identico: si copiano STL, voci e linee (qui sotto).
2. **Ricetta**: la sua voce di `PIECES`, con `on` e `under` che nominano pezzi presenti nell'outfit nuovo, e il nome in `ITEMS`.
3. **Colore**: le sue righe nella funzione del capo e le tinte che usa in `TINT`: di solito è qui che cambia.

```bash
python - art/wear_bases/hunter/leather/sculpt art/wear_bases/<base>/<outfit>/sculpt <<'E'
import json,shutil,sys
SRC,DST=sys.argv[1:]; PIECES,LINES={"belt","bags","knees"},{"KNEE","CUP"}      # STL da portare, linee che usa il loro colore
rd=lambda d,n:json.load(open(d+"/"+n)); wr=lambda n,x:json.dump(x,open(DST+"/"+n,"w"))
for p in PIECES: shutil.copy(SRC+"/"+p+".stl",DST)
wr("low.json",[q for q in rd(DST,"low.json") if q["piece"] not in PIECES]+[q for q in rd(SRC,"low.json") if q["piece"] in PIECES])
wr("lines.json",{**rd(DST,"lines.json"),**{k:v for k,v in rd(SRC,"lines.json").items() if k in LINES}})
E
```

### Pelliccia ai bordi (outfit dell'esploratore, 2026-12-23)

Per orli, polsini e risvolti. Un capo tutto di pelo si fa in un altro modo: sezione dopo questa. Nella forma il pelo è scolpito a ciocche; nel gioco quelle ciocche costerebbero migliaia di triangoli e si impasterebbero, quindi
ogni bordo di pelo si rifà con frange e ciuffi ritagliati (`fur_cards.py`), circa 270 triangoli al metro, 390 col rotolo.

1. **Forma**: il generatore lascia in `low.json` una voce `fur` per ogni bordo: la linea (punto, verso il fuori, verso del pelo),
   `L` lunghezza, `roll` spessore, `lift` alzata.
2. **Ricetta**: `FUR` in `outfit_<outfit>.py` dice da quale pezzo nasce ogni bordo (ne prende i pesi); `roll=True` dove il bordo si
   vede da dietro (cappello attorno al viso): sotto le frange anche un rotolo pieno che fa da fodera. In `ITEMS` la chiave `fur`.
3. **Texture**: un atlante comune, `art/wear_bases/fur/fur_color.png`, da `make_fur_atlas.py`; un outfit può avere il suo
   (`<ID>_fur_color.png` lì accanto, `fur_godot.py` lo prende da solo). Le punte di una
   fascia toccano le punte dell'altra: se toccano una radice, da lontano attorno al pelo compaiono puntini scuri. Stesso difetto se
   la carta continua oltre le punte: finisce dove finiscono loro (`BANDS` in `fur_cards.py`).
4. **Materiale**: uno per outfit (`<ID>_fur.tres`, ritagliato, due lati), condiviso dai capi. Nel `.glb` c'è solo il nome; lo
   collegano `to_godot.py` nel viewer e `finish_wear.py` nel gioco (`fur_godot.py`). La tinta si cambia lì, con `albedo_color`.
5. Si giudica solo nel viewer: in ombra il pelo neutro vira al grigio freddo, quindi si tiene chiaro e caldo.
6. `wear_check.py` salta il pelo (materiali che finiscono in `_fur`): le punte sporgono dal bordo e falserebbero le lunghezze.

Scartate: texture di pelo tileabile su un guscio («per niente naturale»), ciuffi da TRELLIS.

### Pelo che copre un capo intero (outfit del signore dei lupi, 2026-12-24)

Mantello, cappuccio, gambali. A frange non funziona: di lato e da dietro se ne vede il rovescio, nero o blu. Qui il pelo è fatto di
**ciuffi appoggiati su un guscio scuro**, presi dalle ciocche della scultura.

1. **Forma** (`pelt.py`, richiamato dal generatore): si pettina il pezzo già costruito, `comb(Skin(…), semi, verso)`, e ci si posano le
   ciocche, `locks(…)`, una STL per tinta. Sono mesh scritte dallo script, quasi istantanee: niente costruttore.
2. **Ciuffi per il gioco**: `cards(count, wide, least, up, tone, need)` tiene, tra quelle ciocche, le `count` che coprono meglio la
   superficie e le scrive in `low.json`. La riga `COPERTURA` dice quanta pelle resta nuda. `need` = dove ne servono di più (il mantello
   sulle spalle, che a braccia giù si stira), `tone` = quanto è chiaro il pelo in quel punto, `least` = lunghezza minima.
   Usati: mantello 330, cappuccio 269, viso 72, pelle dietro 110, gambali 84 l'uno, polsini 40–46.
3. **Guscio in ombra**: il pezzo sotto porta cotte le ciocche scolpite (`over=FURS(…)`, `reach=.045`) ed è dipinto a due terzi della luce
   (`paint_wolf.py`). Tra un ciuffo e l'altro si vede profondità, non una chiazza liscia.
4. **Ciuffi a embrice sopra il guscio ridotto**: `above()` in `outfit_weights.py` li alza dove il guscio starebbe più in fuori (radice a
   filo, punta 17 mm), meno dove la superficie è tonda. I pesi si prendono riga per riga: rigido con la radice, il ciuffo affondava dove
   la pelle si stira.
5. **Atlante dell'outfit**, ciuffi a fiamma e punte chiare:
   `python tools/wear_3dbuilds/make_fur_atlas.py <cartella> --seed 9 --point --size 2048 --tone 0.78,0.92,1.24 --vary 1.3 --root 1.0 --tips .34`,
   poi `fur_color.png` diventa `art/wear_bases/fur/<ID>_fur_color.png`. Tinta di ogni ciuffo nel colore dei vertici.
6. **Frange solo dove non se ne vede il rovescio**: qui le caviglie. Il resto dei bordi è a ciuffi, più corti e larghi 1,8.
7. **Si giudica nel viewer** davanti, dietro, dalla vista di gioco e dall'alto dietro (`--views=head_game_back`), **a braccia giù**: in
   T-pose il mantello è disteso e le chiazze non si vedono.

Costo: 4.680 triangoli di pelo su 17.200 (meno delle frange provate prima, 5.396); l'atlante a 2048 occupa circa 2,7 MB di memoria
video invece di 0,7. La giacca supera la guida del 38%, gli stivali del 17%: detto all'utente, approvati così.

## Problemi noti

**Forma (3D Builds)**
- **`too many steps`**: il programma ha un tetto ai punti di tutto il disegno. Pesano gli angoli tondi (`corner:`) delle sagome
  ripetute, non il numero dei pezzi: per le scaglie sagome a punti, senza `corner:`. Con ricami e pelo si supera comunque: i pezzi si
  costruiscono uno per uno (`build.sh`) e nell'artefatto quelli pesanti vanno già fatti (`lite.py`).
- **Il bordo di un rilievo fa i denti**: `blend` più largo del `detail`. Se il bordo rialzato finisce sul taglio, si fa uscire di
  6 mm (`rim_`). Sul ferro: `detail` 1–1,1 e `blend` da 4,4 in su, 3,4 per il taglio di un orlo svasato.
- **`The CAD kernel crashed`**: memoria finita, su un pezzo da 450–530 mila triangoli o col PC carico (Blender e artefatto aperti
  insieme). `build.sh` riprova solo quel pezzo: si rilancia da solo, poi `detail` più largo.
- **La maglia di ferro sembra un muro di mattoni**: buchi rettangolari. File e colonne si incrociano con `blend: 10` (`links` in
  `gen_bulwark.py`) e resta una rete di fili a rombi. Colonne ad almeno 14 mm, o le sfumature si coprono; due trame mai sulla stessa
  fila, o i buchi si sommano e passano da parte a parte.
- **Un capo resta aperto dove il corpo è più largo della sua sezione** (colletto del guerriero, 3 cm per lato): `cut(import: "body.stl")` toglie il
  capo dove la pelle gli esce davanti. Non si rattoppa nella ricetta: si allarga il capo nel generatore, con un `limb` che segue il
  muscolo (`NAPE` in `gen_bulwark.py`), solo in quel pezzo, così le piastre non cambiano. Prima si misurano i raggi di pelle e capo per
  angolo e quota; poi almeno 8 mm di aria. Segnale nel costruttore: «The finished part is 2 separate pieces» su un capo che dovrebbe essere uno.
- **Fessura sottile in una piastra tonda** (`steel.py`: guancia dell'elmo, ginocchiera): la griglia di `disk` fa il giro, quindi
  `plate(…, True)` e `normals(…, True)`; sennò la prima e l'ultima colonna non si toccano.
- **Spigoli aperti di un millesimo dopo aver girato un pezzo** (teste del jarl, 16): `clean()` di `steel.py` saldava i punti ma ne
  restituiva le copie non arrotondate, e la rotazione le separava. Ora li restituisce arrotondati a 0,001 mm.
- **Spigoli con più di due facce in un pezzo specchiato** (scaglie sulla nuca, 1.984): una foglia che cade sul piano di mezzo si
  schiaccia e si somma alla gemella. Quelle che non toccano la superficie si scartano (`drago.py`, `riga`).
- **Facce girate al contrario**: le foto sembrano giuste, ma il costruttore svuota dove due gusci si coprono e la cottura del rilievo fa
  macchie. Le conta `build.sh` («girate» in `bordi.txt`, dev'essere 0). In una mesh scritta da noi il verso si controlla pezzo per
  pezzo: tappi, punte e fondi compresi. `lite.py` rovesciava i gusci che si attraversano: ora ricalcola le normali solo se ha chiuso un buco.
- **Pezzi vicini che si fondono**: il `blend` del gruppo li unisce. Il ferro va in un gruppo suo; le scaglie si posano una per una
  (`plates`), `on_surface` le impasta.
- **Spessori sotto i 6 mm che spariscono** togliendo il capo sotto: `cut(…, blend: 0)`.
- **Pellicina attorno al puntale**: era sfumato con lo stivale, poi tolto; sta in un gruppo dentro un gruppo con `blend: 0`.
- **Punti d'appoggio** (`WAIST`, `STRAP`, lacci, placchette): si misurano sul capo costruito, non sul corpo.
- **Berretto a secchio**: il cranio è più stretto di quanto pare. A 1–2 cm dalla pelle (qui 192×232 mm al massimo), orlo più basso sulla nuca.
- **Buco sulla spalla tra smanicato e manica**: alla stessa altezza il taglio del giro manica si mangia la spalla. Lo smanicato sale di 9 mm lì.
- **Fessure nere** (spacchi laterali): sotto c'è la parte spenta. Senza un capo dietro, niente spacco.
- **Capo appoggiato che non segue uno spostamento** (cuciture, lacci): `build.sh` confronta il testo del pezzo, non quello sotto. Si cancella il suo STL.
- **Capo riaperto dopo un aggiornamento del costruttore**: dal 2026-12-23 vuole `project/manifest.txt` (lo scrive `build.sh`) e altri file
  accanto a `cli.mjs` (README, «Forma»).

**Pelo**
- **Pelo blu o nero da dietro**: era il rovescio delle frange. Ciuffi appoggiati, frange solo dove il retro non si vede.
- **Chiazze lisce tra i ciuffi**: il guscio ridotto sta a tratti più in fuori delle radici → `above()`; se resta nudo un punto preciso,
  `need` lì, e guscio più scuro.
- **Punte tagliate dritte**: la punta affonda nel ciuffo dopo. L'alzata cresce sempre dalla radice alla punta (`up`).
- **Frange nere insieme ai ciuffi**: non avevano il colore per vertice. `outfit_export.py` lo scrive bianco.
- **Pelo marrone nell'icona e grigio in gioco**: la tinta calda del `.tres` compensa il celeste delle ombre del gioco, nel set delle icone
  no → `render_icon.py --grey-fur` per il pelo grigio.

- **Bordo di pelo piatto e scuro** (berretto): ciuffi all'insù. Pettinati in giù, in tre giri uno sull'altro.
- **Pelo nero nell'icona**: niente tinta per ciuffo nel capo. `render_icon.py` ora lo riconosce.

**Riduzione e UV**
- **Ascella scura nella picconata**: la manica non seguiva lo smanicato. `like="jerkin"` con `near` nella ricetta.
- **Parti coperte che si scoprono muovendosi** (la maglia sotto le ascelle): la riduzione toglie ciò che a riposo non si vede. `keep`
  nella ricetta le tiene, `ends` le fa rientrare di un centimetro perché non buchino il capo sopra.
- **Dati sugli angoli che spariscono** al secondo giro di `outfit_uv.py`: in Blender un attributo `FLOAT2` sugli angoli è una mappa
  UV e viene cancellato con le altre. Si usa `FLOAT_VECTOR`.
- **Buco sotto l'ascella nei colpi**: di un capo coperto da un altro si toglie la parte che non si vede, ma a braccia avanti si
  scopre. `keep` nella ricetta la tiene. Ha l'ombra del capo sopra e resterebbe nera: nel colore la si schiarisce (`q.ao`).
- **Punte di scaglie che bucano le falde**: `under` nella ricetta delle scaglie toglie quelle coperte e accorcia le altre fin
  sotto il bordo.
- **Scaglie di taglie diverse nello stesso `stack`**: prendono tutte il disegno della prima, sennò la texture si stira.
- **Pezzo imbottito che nel foglio diventa un disco** (maniche del guerriero): resta la sua faccia interna, che ha triangoli lunghi
  quanto il pezzo, e il margine contato in giri se la porta dietro tutta. `TIGHT=True` nella ricetta conta il margine in metri; se non
  basta, `clip` toglie la faccia interna (per raggio dall'asse del braccio).
- **Cinghiette che scavalcano un'apertura** (bracciali): sono manici, e il foglio diventa un disco anche lì. Si mettono in `over`, nella
  texture, e la fodera che si vede sotto diventa un pezzo suo.
- **Maniche e busto in un'isola sola**: si incastra male (46% pieno). `cut="shirt"` apre in tre teli, petto, schiena e manica (64%).
- **Texture riempita poco** (cappuccio al 36%): un'isola sola a L; un secondo taglio, sotto il mento, l'ha portata al 43%.
- **Orlo a denti dopo la riduzione** (fasce alla caviglia, a quote diverse di 2 cm): lo si riporta su un arco con `worn`.
- **La pelle buca un capo portato da solo** (caviglia senza stivali): il capo si allarga lì, dentro lo stivale non si vede.
- **Una testa che entra nel collo del capo sotto** (cappello e mantella): il collo segue la testa in parte (`fix`, qui 20%); di più
  esce dal cappello, di meno lo buca la nuca.
- **Stemma doppio** (il corvo sul petto aveva due teste): destra e sinistra usano gli stessi pixel. `whole=True` sul pezzo.
- **Ricamo a chiazze su un orlo a pieghe**: il capo ridotto taglia dritto sulle pieghe e la cottura cerca solo entro 9 mm. `reach=.018`.
- **Rombetti scuri su una piastra**: un vertice della faccia interna buca quella fuori. La interna rientra di 4 mm (`tucked` in `outfit_raven.py`).
- **Macchia chiara che sembra pelle**: prima di spostare la stoffa si rifà la foto con la pelle verde acceso. Era bronzo in luce.
- **`nan` nelle mappe**: schegge di area nulla nate saldando le due metà. `outfit_low.py` ora le toglie da sé.
- **Spicchi scuri su una lastra liscia**: l'ombra si calcola ai vertici, e lì la scultura ne ha pochi. `FINE=.008` nella ricetta divide i lati lunghi.
- **Fessura sulla linea di mezzo** di un pezzo scritto dal generatore: mezza griglia, specchiata e saldata (`bassa_specchio`), non due copie.
- **Corazza che buca lo stemma chinandosi**: si toglie il guscio dietro la lastra, tranne 14 mm lungo il bordo (`behind`); il pezzo col buco si
  apre con `cut="ring"`.
- **Riga chiara puntinata su un pezzo scritto dal generatore** (calotta del jarl): triangoli girati, perché dove le scaglie
  finiscono ad arco l'anello di mezzo cadeva dentro l'arco. I suoi punti si scelgono nella mappa del pezzo (gradi, mm dal colmo), fuori dall'arco e
  in ordine; ogni quadrato si taglia sulla diagonale corta (`corte`). Prima di ricuocere tutto si cuoce il solo pezzo e si guarda
  la mappa (`outfit_piece.py`, 25 s): una mesh sbagliata dà strisce che nella riduzione non si vedono.
- **`low` che non finisce in 10 minuti** (62 sculture): un capo per volta, tre insieme, poi `unisci` (README, sezione 3).
- **Capo fuori dalle linee del gioco di qualche cm** (orlo del corvo, 2,4): `worn` lo fa salire lungo la sua superficie, col profilo della gonna
  (`short`), insieme ai pezzi appoggiati sopra; la cottura resta buona.
- **Capo fuori dalle linee del gioco di qualche mm** (inizio dei guanti, fondo delle braghe): `ends` nella ricetta, 7 mm bastano.

**Colore**
- **La gente non prende la tinta** (`tints` in `folk_*.tscn`): vale solo per materiali che cominciano per `wear` → `MAT="wear_<nome>"` nella ricetta.
- **Osso che pare metallo**: ruvidità almeno .86.
- **Dentini lungo i solchi**: spigoli e cavità venivano dalla scultura, che ha triangoli grossi. Si ammorbidiscono (`Worn.soft`,
  circa 3 mm); vicino al bordo di una pezza li disegna la sua linea (`panel`), non la scultura.
- **Chiazze e puntini scuri** su spalle e solchi: la fodera scura era scelta con la normale coi rilievi. Dentro e fuori si leggono da
  quella liscia del modello da gioco (`lined`), saltando ciò che guarda in alto.
- **Gradini che il disegno non dice**: dove due rialzi si sommano (spalle) la scultura ha uno spigolo in più. Si vede in piano: gli
  si dipinge sopra una lama con la sua linea.

- **Trama regolare** (anelli della maglia): scolpita si perde nella riduzione, dipinta sul foglio si vedono le giunture. Il capo si cuoce
  liscio (`*_plain.stl`) e la trama si avvolge alle sue sezioni (`wrap` e `rings` in `paint_bulwark.py`), con un numero intero di
  anelli a giro. I cambi di passo stanno dove un altro pezzo li copre: cintura, collare, spallacci.
- **Punte di piastra nere a braccia giù**: a braccia aperte le copre lo spallaccio, e resta la sua ombra. Lì si alza `q.ao`.
- **Suola a chiazze nere**: la cottura vede il fondo dello stivale dentro la suola. Sotto si azzerano ombra, spigoli e cavità (`under`).
- **Ruggine e graffi a specchio** sulla linea di mezzo (elmo, schiena): destra e sinistra hanno gli stessi pixel. Si spengono verso il
  centro (`side` in `War.plate`).
- **Martellato che sembra una rete**: ogni colpo è una conca che sale verso il bordo (`blows`), non un filo tra una cella e l'altra.
- **Bronzo a chiazze nere** (bordi tondi, cordoni): ridotti a pochi triangoli, la cottura ci mette ombre a caso. Lì `q.ao` alto e metà cavità
  (`smooth_` in `paint_raven.py`).
- **Pezzi neri solo dietro** (piume della gonna sotto la cintura): usano gli stessi pixel di quelli davanti, che lì stanno sotto le piastre, in
  ombra piena. Un minimo di `q.ao` sul pezzo (0,58) e metà cavità. Le foto da dietro si guardano ingrandite.
- **Dentini lungo un bordo** (bracciali): tra due sculture accostate spunta lo spessore di una terza. La zona si decide a maggioranza (`soft`), poi
  `mend` in `paint_raven.py` spiana ombra e rilievo.
- **Acciaio che sembra vernice bianca**: tinta troppo chiara. Lucido (`polished` in `paint_jarl.py`): non oltre `#8b8276`, metallo .76, ruvidità
  .31, media del capo sotto .60 (`WEAR`). Si giudica accanto al corvo.
- **Pezzo nero in gioco**: gli manca un minimo di `q.ao`. Ne ha uno ogni pezzo coperto a riposo o piccolo e attaccato a un altro (.40–.74).
- **Lembo chiaro che spunta da sotto una piastra nei gesti**: la parte coperta si dipinge come il pezzo accanto, con un orlo dritto (maniche del
  jarl, rosse sotto le lame fino a 44,2 cm). Costa un giro di colore, spostare la stoffa una cottura.
- **Ferro e maglia che dal gioco si confondono**: la piastra va più chiara della maglia. Si giudica nella vista `game`, accanto agli
  altri outfit, non da vicino.

**Comandi**
- **`python -` con heredoc vuoto** apre l'interprete interattivo e resta appeso (10 minuti persi, e di nuovo il 2026-12-24: script sempre
  in un file, lanciato con `timeout`). Negli argomenti di `python`, che qui è un `.bat`, niente `|`, `&`, `<`, `>`, `^`, `%`. `python -c` con parentesi o
  virgolette si rompe: heredoc pieno, o un file nello scratchpad.
- **`grep -r` dalla radice** resta appeso: ripgrep (Grep) su cartelle precise.
- Ogni comando con un limite di tempo; quelli oltre il minuto in background, e intanto si fa altro. Mai più di tre Blender o
  costruzioni insieme: la memoria (32 GB) non li regge.
- **Accenti rovinati** in un file scritto da Python: `PYTHONUTF8=1`, o `encoding="utf-8"` in ogni `open`.
