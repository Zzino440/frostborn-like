---
name: asset-outfit
description: Crea il modello 3D da gioco di un capo d'abbigliamento del PG (tunica, braghe, stivali, guanti/fasce, cuffia, mantello, e armature - bracciali e guanti d'arme, schinieri, elmo, piastre) dal suo concept approvato, seguendo lo standard dei capi - strato sotto ricavato dal corpo (pesi come la pelle), pezzi rigidi su un osso solo dalla mesh di base dello slot più la ricetta del capo (se la base dello slot manca, prima la costruisce), TRELLIS.2 solo come "scultura" per sagoma e pieghe dei capi morbidi, colore dipinto da UltraTex dal concept, controllo unico `WEAR ok`, fino alla prova nel viewer, all'approvazione e al .tres. Usala ogni volta che si parla di modellare un vestito o un pezzo di un outfit, "fai il 3D della tunica", "passiamo alle braghe", "modella gli stivali", "prossimo pezzo dell'outfit", "rifai il capo, è brutto/bucato/a chiazze", "il vestito si buca nella corsa", "la pelle esce dal capo", "nuovo outfit", "il capo è piatto", "mancano i rilievi", "più dettagli/profondità al capo", "nuova base per lo slot", "ricetta del capo", "armature più larghe o più aderenti", "cambia lo standard dei capi", anche senza nominare la skill. Vale anche per il concept del capo singolo ("fammi il concept della cuffia"): regole di prompt e scarto per il 3D al passo 0, comandi di asset-concept. Per armi, attrezzi e oggetti rigidi usa asset-3d; per il concept dell'outfit intero asset-concept; per l'icona asset-icon.
---

# asset-outfit

Da `art/concept/items/wear/<outfit>/wear_<capo>_<outfit>_concept_vNN.png` a
`assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb`, indossato dal PG nel gioco.

## Standard: com'è fatto ogni capo

Deciso con l'utente il 2026-12-13, dopo i bracciali `huscarl`. C'è **un metodo solo**, con un passo che serve solo ai
capi morbidi. Ogni capo è:

1. **Strato sotto morbido**, ricavato dal corpo: stessa pelle, stessi pesi, quindi si piega come il corpo e non si buca.
2. **Sagoma e pieghe da TRELLIS.2** — solo per i capi morbidi (stoffa, lana, cuoio morbido, maglia): la scultura si
   preme sullo strato e se ne cuociono le normali. Mai usata come mesh, mai per i pezzi rigidi.
3. **Pezzi rigidi**: tutto ciò che nel concept è rigido o sporge (voci A del passo 1b). Da script, **ognuno su un osso
   solo**, dalla **mesh di base dello slot** più la **ricetta** del capo.
4. **Colore** dipinto da UltraTex dal concept, sulle UV del capo finito.
5. **Controlli** che stampano `ok` (sezione «Controlli»): senza, il capo non si propone per l'approvazione.

Regole che valgono sempre:
- **I numeri comuni stanno in un posto solo**: `tools/blender/wear_rules.py` (linee delle giunture, distanze dalla
  pelle dei pezzi rigidi e del loro strato sotto, guida dei triangoli, lato delle texture, tetto del metallo). Lo
  leggono le basi, `split_wear.py`, `wear_lengths.py` e `wear_check.py`: non si copiano in script nuovi né nei
  comandi. Restano per capo, perché sono la forma di quel capo: la distanza dalla pelle dei capi morbidi (`PARAMS` di
  `make_wear.py`) e gli scostamenti dei pezzi del metodo di prima (`armor_plates.py`). Per cambiare uno standard (es.
  armature più larghe sul PG: `ARMOR_CLEAR`) si cambia lì, si rilanciano le ricette dei capi di quelle basi e si
  ridipingono (le UV cambiano): è una versione nuova di ogni capo, da decidere con l'utente. Cosa segue oggi
  `ARMOR_CLEAR` e cosa no: `references/pezzi-rigidi.md` → «Com'è fatta una base».
- **Capo nuovo = ricetta nuova**, non script nuovo (`tools/blender/wear_recipes/<id>.py`). Uno script nuovo si scrive
  solo per una base che manca.
- **Base mancante → si costruisce prima del capo** (`references/pezzi-rigidi.md` → «Base mancante»). Non si aggira con
  la scultura usata come mesh né con piastre che hanno i pesi della pelle: sono i due modi che hanno dato buchi.
- **La parte coperta da un altro capo non si disegna** (`split_wear.py`, passo 6): nessun capo si stringe per stare
  sotto un altro. Contano i centimetri alle giunture, non i millimetri degli strati.
- **I capi approvati restano approvati**: lo standard vale per i capi nuovi e per ogni versione nuova.
- Se un passo non funziona per un capo, non aggirarlo in silenzio: correggi lo script e questa skill nella stessa chat
  (regola di auto-aggiornamento di `CLAUDE.md`).

## Scegli il percorso (prima di tutto, e dillo all'utente)

| Il capo (o la sua parte) è… | Percorso | Con cosa | Stato |
|---|---|---|---|
| morbido: tunica, braghe, stivali di cuoio, guanti e fasce di cuoio, cuffia, cotta di maglia senza piastre | **A** `references/strato-morbido.md` | `make_wear.py` (`build_tunic`, `build_trousers`, `build_boots`, `build_gloves`, `build_cap`) + `bake_wear.py --item …` | fatto per tutti e 5 gli slot |
| mani a pezzi rigidi: bracciali, guanti d'arme | **B** `references/pezzi-rigidi.md` | base `gauntlet_base.py` + ricetta | **base fatta** (bracciali `huscarl` v03) |
| piedi a pezzi rigidi: scarpe a piastre, schinieri, gambali | **B** | base da costruire (il gambale è un anello come il polsino) | **base mancante** (prossima: stivali `huscarl`) |
| testa rigida: elmo | **B** | base da costruire (tutto su `B-head`; prima va fissata la linea del collo, `docs/character.md` → «Regole dei capi») | **base mancante** |
| torso misto: maglia o stoffa + pettorale, spallacci, falde, cintura | **A** per lo strato, **B** per i pezzi | pezzi rigidi da costruire come base del torso; oggi solo spallacci col metodo di prima (`armor_plates.py`) | **parziale** |
| gambe miste: braghe + ginocchiere | **A** + **B** | ginocchiere oggi col metodo di prima (`armor_plates.py`); gli schinieri sono degli stivali | **parziale** |
| schiena: mantello | — | da decidere al primo mantello (stoffa che pende: né A né B com'è oggi) | **mancante** |
| pelliccia (colli, bordi) | carte di ciuffi | `references/strato-morbido.md` → «Pelliccia» | fatto (collo della tunica) |

Un capo misto fa prima lo strato morbido (A) e aggiunge i pezzi rigidi **prima** di UV, bake e UltraTex, così il colore
li prende insieme. Leggi per intero il riferimento del tuo percorso prima di lanciare comandi.

## Passi

| Passo | Percorso A (morbido) | Percorso B (pezzi rigidi) |
|---|---|---|
| 0. Concept del capo | qui sotto | qui sotto (più la nota sul concept sopra la base) |
| 1. Cosa serve · 1b. Elenco dei dettagli | qui sotto | qui sotto |
| 2. TRELLIS · 3. Mesh pulita + bake · 4. Controllo in Blender | `references/strato-morbido.md` | B1 ricetta · B2 forma in grigio · B3 ok sulla forma: `references/pezzi-rigidi.md` |
| 4b. Colore con UltraTex | `references/colore-ultratex.md` | B4 (`references/pezzi-rigidi.md`, poi `colore-ultratex.md`) |
| Controlli | qui sotto | qui sotto |
| 5. Prova in gioco · 6. Approvazione · 7. Documenti | qui sotto | qui sotto |
| 8. Passata finale dell'outfit | `references/passata-finale.md` | — (il colore UltraTex non va ricolorato) |

Errori e soluzioni già trovate: `references/problemi-noti.md`. Cercaci il sintomo **prima** di provare una soluzione
nuova, e aggiungi lì quello che scopri.

Inbox di lavoro: `art/_inbox/wear_<capo>_<outfit>_3d/`. Comandi Blender:
`"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"`; Godot:
`"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe"`. Percorsi
assoluti `Z:/...` per i file passati a Blender.

## Controlli (ognuno stampa la sua riga: riportala all'utente)

| Quando | Comando | Deve dare |
|---|---|---|
| Costruendo un capo del percorso B | la base (`gauntlet_base.py -- <ricetta> <out.glb>`) | `BASE pezzi rigidi: N vertici, ognuno su un osso solo` |
| Dopo aver toccato una base, un modulo comune o `wear_rules.py` | rilancia la ricetta di ogni capo **approvato** di quella base, poi `blender.exe --background --factory-startup --python tools/blender/wear_same.py -- <nuovo.glb> <approvato.glb> <oggetto>` | `SAME ok` (stesse posizioni e UV: la texture vale ancora). Se è voluto che cambi, è una versione nuova del capo |
| Prima di proporre l'approvazione | `blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/wear_check.py -- <capo.glb> --slot <slot> [--hides a,b]` (o `-- --all`) | `WEAR ok`: lunghezze alle giunture, pelle che non esce dal capo (riposo e corsa), metallo sotto `METAL_MAX`; `!` = triangoli sopra la guida, da dire all'utente col numero |
| Dopo aver toccato un capo o il suo `.tres`, e prima di ogni commit | `timeout 60 Godot…console.exe --headless --path . --script tools/godot/check_character.gd` | `CHECK ok` |
| Sempre | viewer del personaggio (passo 5): fermo, corsa, colpo a metà, da vicino; da solo, con il suo outfit e con i capi di un altro outfit | nessun buco, niente pelle, i pezzi rigidi cambiano la sagoma |

`wear_check.py` non vede l'aspetto, i colpi con gli attrezzi né due capi insieme: quelli si guardano nel viewer.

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
la scelta seguono queste regole, perché il concept è l'input di TRELLIS e del bake: un concept "bello" ma sbagliato
per il 3D costa giri di aggiustamenti dopo.

**Prompt** = descrizione del capo + `STYLE_OBJECT` + `FRAMING_WEAR_PIECE` adattato al capo. Nella descrizione:
1. **Forma come indossata** dal PG massiccio a riposo, con lunghezze riferite al corpo ("reaching mid-thigh",
   "gathered tightly at mid-calf", "comes down over the ears"), e **tinta precisa** ("warm oatmeal beige", "muted
   dark green"). Materiali e colori dal concept dell'outfit. Dove il capo incontra gli altri (polsi, vita, stinco)
   le lunghezze sono quelle delle **regole dei capi**: frasi `WEAR_LIMITS` di `art/style-guide.md`, solo degli slot
   che il capo tocca.
2. **Epoca esplicita**: "medieval nordic …", "hand-sewn", "homespun". Vieta per nome i dettagli moderni che il
   modello tende a mettere (cuffia: "no ribbed knit, no rolled brim, no cuff, not a modern beanie"; in generale
   niente zip, bottoni moderni, loghi, cuciture industriali).
3. **Niente parti molli che pendono o sventolano**: coprirecchie a punta, frange, lacci o cinghie pendenti, cappucci,
   tese larghe. Non hanno pesi buoni e TRELLIS le fa a pareti sottili. Se servono, si scrivono "sewn flat", "tight".
   **I pezzi sovrapposti, invece, si vogliono e si chiedono nel prompt**: piastre, spallacci, bracciali, cintura con
   fibbia, borse, bordi spessi, toppe e rinforzi di cuoio. Scrivili come pezzi distinti, spessi, appoggiati sopra lo
   strato sotto, con il bordo che si legge: frase `WEAR_LAYERS` di `art/style-guide.md`, adattata ai pezzi del capo.
   Saranno i pezzi in rilievo del passo 1b. Un concept dove
   tutto è allo stesso livello dà un capo piatto.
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

Prompt approvati da cui partire: i `.txt` accanto ai concept in `art/concept/items/wear/base/`.

**Capi a pezzi rigidi (percorso B): concept sopra la base — da provare col prossimo capo, poi confermare o togliere
questa nota.** La forma di fondo la dà la base dello slot, quindi un concept libero finisce con differenze che restano
(bracciali `huscarl` v03: aletta, campana e polsino diversi dal concept). Prova: render grigio della base (ricetta con
solo `NAME`, stessa vista della tabella sopra) come immagine di partenza di `asset-edit`, chiedendo materiali, pezzi
sovrapposti e ornamenti del concept dell'outfit sopra quella sagoma. La fantasia resta su materiali, numero e forma
dei pezzi, bordi, incisioni, rivetti; cambiano poco ingombro e proporzioni, che sono dello standard.

**Prima di mostrare i candidati** scarta (e dillo all'utente con il motivo) quelli con: manichino, testa finta o
supporto visibili; ombra o base sotto il capo; capo tagliato dall'inquadratura o più oggetti; parti molli che pendono
(punto 3); nessun pezzo sovrapposto che si legga (capo liscio, tutto allo stesso livello) quando il concept dell'outfit
ne ha; aspetto moderno; sagoma lontana dal corpo (cuffia a secchio, braghe dritte se il concept
dell'outfit le vuole a sbuffo); tinta diversa dal concept dell'outfit; lunghezze fuori regola (manica che finisce a
metà avambraccio fuori dal guanto, torso sotto il ginocchio, stivali bassi, schinieri sulle braghe). Se meno di due candidati passano, rigenera con
un seed nuovo correggendo il prompt invece di proporli. Poi `asset-approve` (concept).

## 1. Cosa serve

- Concept dell'**outfit** approvato (`wear_outfit_<outfit>_concept_vNN.png`) e concept del **capo da solo**
  approvato (`wear_<capo>_<outfit>_concept_vNN.png`): si fa come al passo 0. Il capo da solo serve perché TRELLIS da
  un'immagine col PG intero non separa i pezzi. Nel prompt scrivi **la forma che il capo ha nell'outfit** (braghe: "balloon
  outward over the knees … gathered tightly at mid-calf … end at mid-calf with nothing below") e **la tinta precisa**
  ("warm oatmeal beige"): con descrizioni generiche il primo giro di braghe è uscito dritto e grigio, da rifare.
  "No feet" non basta, i piedi nudi escono lo stesso: va bene (`references/strato-morbido.md`, passo 3, braghe).
- `data/items/wear/wear_<capo>_<outfit>.tres` (lo fa la parte dati/gioco; qui si collegano `wear_male` e `hides`).
- Blend del corpo: `art/blender/characters/char_body_base_male_v07.blend` (corpo `char_body_base_male_v07_game`,
  `Armature`, metri, braccia in T). I capi `base` sono nati sul corpo v04; sul v07 ci sono arrivati con `refit_wear.py`
  (`references/problemi-noti.md`). **Quote sul corpo v04**: tutte le quote fisse di `make_wear` / `fit_wear` / `bake_wear` e i
  `--top`, `--hem`, `--waist`, `--cut-below` dei comandi si scrivono sul corpo v04 (come nei `.txt` dei capi `base`);
  `tools/blender/body_marks.py` (`Z()` altezze, `X()` lungo il braccio in T) le porta sullo stesso punto anatomico del
  corpo aperto, per tratti tra le giunture. Le maniche della scultura si allungano col braccio (`FIT manica … ×1,135`).
  Per un capo nuovo misura quindi le quote sul v04 (o converti all'inverso); spessori e distanze dalla pelle restano in m.
- ComfyUI avviato dall'utente (`server_info` di comfy-mcp prima di tutto).
- Regole dei nomi, slot e rarità: `docs/character.md` → "Outfit: capi, nomi e rarità".

## 1b. Elenco dei dettagli (sempre, prima di TRELLIS)

Guarda il concept del capo **e** quello dell'outfit (fronte e retro) e scrivi l'elenco di tutti i dettagli, ognuno con
il suo tipo. Mostralo all'utente insieme al concept prima di partire col 3D: è il momento in cui si decide cosa darà
profondità al capo, e quale percorso segue ogni parte («Scegli il percorso»).

| Tipo | Cosa ci rientra | Come si fa |
|---|---|---|
| **A. Pezzo in rilievo (rigido)** | ogni elemento che nel concept è un pezzo a sé appoggiato su un altro, o sporge dalla superficie di circa 1 cm o più, o fa ombra su ciò che ha sotto: spallacci, piastre del petto, scarselle, bracciali, ginocchiere, cintura e fibbia, borse e foderi, colli e bordi di pelliccia, rinforzi di cuoio spessi | **geometria separata** sopra il guscio, con bordo di spessore, scostata dal guscio **quanto nel concept** (misura lo sporto sul concept rispetto alla larghezza del corpo e riportalo in cm; 1,5 cm è il minimo, non il riferimento), ognuno rigido su un osso solo; nello stesso `.glb` → percorso B, `references/pezzi-rigidi.md` |
| **B. Bordo tra due strati** | dove uno strato finisce sopra un altro: orlo, polsini, scollo, maglia che esce da sotto la piastra, risvolti | **spessore vero** sul bordo (lo strato sopra più fuori di quello sotto, con la sua costa), non una riga dipinta |
| **C. Rilievo fine** | sotto il centimetro: cuciture, borchie, incisioni, trama della maglia, graffi, pieghe | normal map e colore (bake + UltraTex), come sempre |

Regole:
- Nel dubbio tra A e C, è **A**: dalla camera di gioco conta la sagoma, e nello Zaino il PG si guarda da vicino.
- Ogni pezzo A sta nel capo dello slot che copre quella parte del corpo («Regole dei capi» in `docs/character.md`):
  schinieri e gambali negli stivali, bracciali nelle mani, scarselle e piastre del petto nel torso. Se il concept lo
  disegna su un altro capo (schinieri sulle braghe), si sposta nel capo giusto.
- Ogni voce A ha: nome, dove sta sul corpo, osso o ossa a cui si lega, quanto sporge (stima dal concept), triangoli
  previsti. I triangoli dei pezzi contano nel budget del PG vestito: se serve, si tolgono al guscio con
  `--tris` (torso `huscarl` v01: guscio ridotto con `--tris 850`, 1769 triangoli in tutto di cui 248 di spallacci, come
  la tunica `base`). Budget: tabella «Triangoli: guida per slot» qui sotto.

**Triangoli: guida per slot** (numeri in `wear_rules.py` → `TRIS`, li controlla `wear_check.py`; decisa con l'utente il 2026-12-13: «attenti alle prestazioni ma senza sacrificare
troppo l'aspetto»). È una guida, non un tetto: un capo può sforare fino a ~20% se l'aspetto lo richiede (sagoma,
pezzi A che si leggono, giunture senza buchi), dicendolo all'utente con il numero. Prima di tagliare guarda dove
stanno i triangoli: si tolgono dove non si vedono (parti coperte, interno dei polsini, sottoguanto semplificato),
non ai pezzi che danno carattere.

| Slot | Guida | Esempio |
|---|---|---|
| torso | ≤ 5.000 | cotta `huscarl` v01: 1.769 |
| braghe | ≤ 3.000 | braghe `huscarl` v01: 1.914 |
| stivali | ≤ 2.500 | stivali `base`: 1.650 |
| mani (guanti, bracciali) | ≤ 2.500 | bracciali `huscarl` v03 (base + lame, campana, rivetti): 2.938, approvato |
| testa (cuffia, elmo) | ≤ 2.500 | cuffia `base`: 272 |
| PG raro vestito (corpo visibile, testa, capelli, barba) | ≤ ~22.000 | — |

Texture dei capi rari 1024 (colore e ORM, normal map se c'è), comuni 512. Un materiale per capo.
- Se l'elenco A è **vuoto** dillo all'utente prima di procedere: o il capo è davvero liscio (succede nei `common`), o
  il concept è troppo piatto e conviene ritoccarlo (`asset-edit`) o rifarlo col punto 3 del passo 0.
- L'elenco va nel `.txt` del modello approvato (riga `dettagli:` con tipo e stato di ogni voce) e si ricontrolla al
  passo 4 (percorso B: B3).
- Sotto l'elenco, la riga **Limiti**: dove il capo inizia e finisce alle giunture che tocca (avambraccio, vita,
  stinco, collo), letto sul concept, e se rispetta `docs/character.md` → «Regole dei capi». Se no, si corregge il
  concept con `asset-edit` prima del 3D.

## 5. Peso e prova in gioco

1. `blender.exe --background --factory-startup --python tools/blender/slim_model.py -- <cand>.glb <cand>_slim.glb --tex 512`
   (JPEG 512: tunica 152 KB). Verifica che pelle e nome siano intatti: importa il `_slim.glb` e controlla che ci
   sia l'oggetto `wear_<capo>_<outfit>` con modificatore `ARMATURE` e i gruppi delle ossa.
   Poi il colore con UltraTex (**passo 4b**) sul `_slim.glb` e sul `cand<N>.glb`: da qui in poi si prova quello.
2. Per la prova copia il `_slim.glb` **sopra** `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_v01.glb`
   (il segnaposto di `make_wear.py` si rigenera; tienine comunque una copia nello scratchpad). Al primo capo il
   `.import` si copia da un altro capo **senza la riga uid**. Collega `wear_male` e `hides` nel `.tres`.
3. Godot importa: `Godot…console.exe --headless --path . --import`. Godot estrae le texture del glb accanto
   (`…_model_v01_<nome>.jpg`): quelle dei candidati vecchi (`_Image_0/1/2.jpg`) vanno cancellate, quelle del modello
   finale vanno su git come per le rocce.
4. Screenshot automatico: `$env:SHOT_OUT = "<scratchpad>/shot"; Godot…console.exe --path . --script tools/godot/shot_wear.gd --resolution 2560x1440`
   → `shot_a.png` e la riga `VISIBLE [...]` (il capo deve esserci, le parti nascoste no). Ritaglia attorno al PG
   (circa x 1180-1380, y 600-830 a 2560×1440) e confronta prima/dopo affiancati.
   Da vicino e in posa: viewer del personaggio `Godot…console.exe --path . res://playground/character_viewer/character_viewer.tscn -- --shot=<scratchpad>/v.png --outfit=base [--wear=…] [--hold=<id>] [--clip=<nome> --time=<s>] [--views=front,right,back,head] [--body=visible|hidden] [--studio]` (es. `--views=front,right,back,head`, poi una clip di colpo a metà con `--views=threequarter,hands`; `--body=visible` mostra dove la pelle buca il capo).
5. Mostra all'utente griglia di Blender e ritaglio di Godot, poi chiedigli di provarlo lui: viewer `playground/character_viewer/character_viewer.tscn` (F6: capo per capo, clip ferma o al rallentatore) e sandbox
   `playground/sandbox/sandbox.tscn` (F6, **O** veste/sveste, WASD, 1 piccone, 3 accetta, Spazio colpo, R raccolta)
   e gioco (F5, dallo zaino). Il colpo di piccone e accetta va guardato a mano: lo screenshot non lo prova.

## 6. Approvazione (solo con ok esplicito)

**Flusso fisso dei capi (regola dell'utente, 2026-12-12: «il risultato migliore finora»).** Nessun capo si stringe o
si deforma per stare sotto un altro: la parte coperta si spegne. Il taglio è **l'ultimo passo** prima dell'ok, dopo
bake, UltraTex, `shade_outfit` e slim (quegli script riesportano il capo e non conoscono la mesh separata). Se un capo
già tagliato va riesportato, si rifà il taglio sul file nuovo.

Prima dell'ok, torso e braghe si tagliano dove un altro capo li copre:
`blender.exe --background --factory-startup --python tools/blender/split_wear.py -- <in.glb> <out.glb> --slot chest|legs`
(fine della manica → `wear_part_sleeve_end`, fondo delle braghe → `wear_part_leg_end`: in gioco la spengono guanti e
stivali, che hanno la zona nei `hides`). Poi il **controllo unico** («Controlli», sopra): `wear_check.py` deve dare
`WEAR ok` e `check_character.gd` `CHECK ok`; senza i due ok non si chiede l'approvazione. `WEAR` comprende le
lunghezze alle giunture («Regole dei capi») e fallisce anche se la parte oltre il taglio non è in `wear_part_<zona>`;
`CHECK` fallisce se guanti o stivali non hanno la zona nei `hides`. Per slot:
- torso: manica corta (fino a 0,50) o almeno fino a 0,545; oltre il taglio forma libera; poi `split_wear --slot chest`;
- braghe: sotto il taglio (0,435), poi `split_wear --slot legs`;
- guanti, bracciali: partono tra 0,545 e 0,565; `.tres` con `hides` "sleeve_end";
- stivali: cima tra 0,435 e 0,455; `.tres` con `hides` "feet", "leg_end".

Usa `asset-approve` (parte "Modelli 3D") con queste differenze per i vestiti:
- file finale `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb` (il `_slim`); v01 anche se il
  segnaposto aveva lo stesso nome (non era approvato; resta nella storia di git). `.txt` accanto con: origine, seed,
  prompt_id e file grezzi (bassa e alta), comando di finitura con i parametri, risultato (tris, texture, KB, polsini,
  orlo, hides), percorsi della versione alta e della scultura. Percorso B: base, ricetta, prompt_id di UltraTex,
  opzioni di `ultratex_apply_color.py`, riga `WEAR ok`, differenze dal concept rimaste.
- In `art/blender/items/wear/<outfit>/` (solo locale): `…_male_model_vNN_hires.glb` (il `cand` col bake 1024, per
  l'icona), `wear_<capo>_<outfit>_trellis_vNN.glb` (la scultura alta, per rifare il bake), il `.blend` di lavoro
  come `wear_<capo>_<outfit>_vNN.blend`.
- `art/catalog.md`, tabella dei capi: Modello `vNN` con il metodo in breve, Stato `modello ok`.
- Svuota l'inbox (`Get-ChildItem -LiteralPath … -File | Remove-Item`).
- Prossimo passo: l'icona con `asset-icon` dalla versione alta (per i vestiti ancora da provare: il glb ha lo
  scheletro e il capo è in posa a braccia in T; se l'icona non regge, va adattato `render_icon.py` e annotato qui).

## 7. Documenti (stessa chat)

- `docs/character.md`: paragrafo del capo (metodo, parametri, hides) al posto di quello del segnaposto.
- `CLAUDE.md` → "Stato del lavoro": solo il rimando.
- Questa skill: ogni problema nuovo e la sua soluzione in `references/problemi-noti.md`; per un capo nuovo, la sua
  riga in "Capi nuovi" (`references/strato-morbido.md`) o nella tabella dei pezzi (`references/pezzi-rigidi.md`) passa
  da "piano" a "fatto" con i parametri veri; base nuova → riga di «Scegli il percorso».
- Uno standard cambiato (numero di `wear_rules.py`, regola, percorso): `docs/character.md` → «Standard dei capi» e una
  riga nello Storico di `art/style-guide.md`.

Se qualcosa va in errore e trovi la soluzione, scrivila in `references/problemi-noti.md` (vedi CLAUDE.md).
