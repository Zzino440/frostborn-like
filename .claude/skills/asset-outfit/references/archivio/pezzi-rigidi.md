# Metodo basi: mesh di base a pezzi rigidi + ricetta (gratis)

Qui ci sono i passi 3a–3c del modello, le differenze del colore (passo 4) e come si costruisce una base; gli altri
passi sono quelli di `SKILL.md`. Il concept si fa come per TRELLIS (`strato-morbido.md` → «Concept del capo»), con la
nota «Concept sopra la base» qui sotto.

**Se la base dello slot manca** l'inizio cambia: `.tres` (serve per provare il grigio) → «Base mancante» (la base si
progetta sul concept dell'**outfit** e si approva in grigio) → concept del capo → elenco dei dettagli → 3a.

Per le armature e per ogni pezzo che nel concept è rigido (voci A dell'elenco dei dettagli): guanti d'arme, stivali a piastre con
schinieri, elmo, pettorale, spallacci, falde, ginocchiere. Deciso con l'utente il 2026-12-13 (bracciali `huscarl`):
la geometria di TRELLIS adattata al corpo e animata si rompe (doppie pareti, rumore, pezzi rigidi con i pesi della
pelle → buchi sulle dita, braccio che esce, aspetto slavato). Quindi TRELLIS **non** entra in questo percorso.

## Com'è fatta una base

Uno script per slot (`tools/blender/gauntlet_base.py` è il modello da seguire), lanciato sul blend del corpo:

- **Strato sotto**: la pelle del corpo sotto il capo, con la sua topologia e i suoi pesi, scostata di `UNDER`
  (`wear_rules.py`) e semplificata. Si piega come il corpo: non può bucarsi. È quello che si vede tra un pezzo e l'altro.
- **Pezzi rigidi**: ognuno al **100% su un osso solo**, senza vertici in comune con gli altri pezzi, sovrapposti un po'
  alle giunture. Quando l'osso ruota il pezzo ruota intero: nessun triangolo si stira. Lo script si ferma se un vertice
  di un pezzo rigido ha più di un osso (`BASE pezzi rigidi: N vertici, ognuno su un osso solo`).
- **Anello attorno a un arto** (polsino, gambale): profilo levigato lungo l'osso, ogni punto ad almeno `ARMOR_CLEAR`
  dalla pelle **nella sua direzione** (un'ellisse grande come il riquadro della sezione lascia uscire la pelle sulle
  diagonali), parete interna anello per anello, orli con spessore.
- **Quote dalle ossa**, arrotondate al millimetro (`round(…, 3)`): seguono il corpo se cambia, e un micron di differenza
  basta a cambiare l'impacchettamento delle UV.
- **UV pulite**: gli anelli srotolati come cilindri, il resto a isole proiettate; più texture ai pezzi che si vedono
  (`UV_GAIN`), meno a interni e orli.
- **Distanze dalla pelle a partire da `ARMOR_CLEAR`**: nelle basi nuove ogni pezzo rigido sta a `ARMOR_CLEAR` più il suo
  di più (nella ricetta), così cambiando quel numero si allarga o si stringe tutta l'armatura. Nella base delle mani
  oggi lo seguono solo polsino, orlo, lama e fascia (prova del 2026-12-13 con 2 cm: avambraccio +1 cm, un osso solo,
  niente pelle fuori); campana del dorso e piastre delle dita hanno scostamenti propri (`BELL`, `FINGER_PLATE`), e a
  2 cm l'orlo scivola al limite della finestra dei guanti (0,545: `WEAR` lo segnala, va ritoccato `GLOVE_START`).
  Far seguire `ARMOR_CLEAR` anche a campana e dita cambia la mesh dei bracciali approvati (`SAME` non passerebbe):
  è una versione nuova, **da decidere con l'utente**, non parte dello spostamento dell'anello nel modulo comune.
- **`DEFAULTS`**: i valori che una ricetta può cambiare, ognuno col suo commento. I pezzi che non tutti i capi hanno
  valgono `None` (assenti) finché la ricetta non li chiede.

## La ricetta di un capo

`tools/blender/wear_recipes/<id del capo>.py`: `NAME` e le forme lette dal concept, niente altro. Esempio:
`wear_recipes/wear_bracers_huscarl.py` (orlo arrotolato, lama diagonale con aletta, fascia del polso, campana, rivetti).

```
blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/gauntlet_base.py -- tools/blender/wear_recipes/<id>.py Z:/…/art/_inbox/<id>_3d/<id>_male_model_cand1.glb
```

- Un nome che la base non conosce ferma lo script (`BASE ricetta …: nomi sconosciuti`).
- Ogni voce A dell'elenco dei dettagli diventa un pezzo della base con i suoi numeri. Se la base non ha quel pezzo, lo
  si aggiunge **alla base** come pezzo facoltativo (non uno script a parte), e lo si scrive nella tabella qui sotto.
- Le misure si leggono dal concept (sporto rispetto alla larghezza dell'arto, in cm), non al minimo.
- Cambiare un numero della ricetta di un capo approvato cambia le UV: è una versione nuova, con texture da ridipingere.

## Concept sopra la base (da provare col prossimo capo, poi confermare o togliere)

La forma di fondo la dà la base dello slot, quindi un concept libero finisce con differenze che restano (bracciali
`huscarl` v03: aletta, campana e polsino diversi dal concept). Ordine della prova: la base si progetta guardando il
concept dell'**outfit** (che c'è già) e si approva in grigio; poi il concept del **capo** si fa con `asset-edit`
partendo da un render grigio della base (ricetta con solo `NAME`, vista della tabella sopra), chiedendo materiali,
pezzi sovrapposti e ornamenti dell'outfit sopra quella sagoma; da quel concept la ricetta. Il comando del render
grigio non c'è ancora: scrivilo qui alla prima prova. La fantasia resta su materiali, numero e forma dei pezzi, bordi,
incisioni, rivetti; cambiano poco ingombro e proporzioni, che sono dello standard.
Per il concept chiedi all'utente se fare questa prova o un concept normale.

## Passi del modello (3a–3c) e del colore

- **3a. Ricetta** dal concept e dall'elenco dei dettagli. Mostra all'utente elenco e ricetta in parole (quali pezzi, quanto
  sporgono) prima di costruire.
- **3b. Forma in grigio**: lancia la base con la ricetta. Leggi `BASE … triangoli (… guida …)`.
- **3c. Controllo della forma, prima della texture**: `finish_wear.py` sul file grigio (`SKILL.md`, passo 5: file di
  prova e `WEAR`; col colore si rilancia con `--v NN` sulla stessa versione), poi il viewer del personaggio con le viste da vicino della parte
  (mani: `hand_back`, `hand_low`; piedi: `feet`), fermo, colpo a metà, corsa, da solo e con i capi di un altro outfit; confronto col
  concept affiancato. Mostra il foglio all'utente e chiedi l'ok sulla forma: la texture si fa dopo.
- **Colore** (passo 4): `colore-ultratex.md`, con queste differenze:
  - guanti e bracciali: prima `tools/_archivio/blender/ultratex_pair.py -- <capo.glb> <coppia.glb>` (i due pezzi, che nel corpo
    stanno sulle braccia in T, messi in piedi affiancati come nel concept, UV invariate), e UltraTex sulla coppia. Lo
    script ruota attorno all'asse del braccio: per gli stivali non serve (sono già in piedi affiancati) — **da
    verificare** col primo paio a pezzi rigidi;
  - `ultratex_apply_color.py … --orm <roughness> <metallic> --metal-gain <g> --rough-floor 0.35 --normal-from-color 2
    --fill-hidden`: ORM dalle mappe di UltraTex, normal map dalla luminosità del colore (la base non ha un bake),
    tinta d'ombra sotto i pezzi sovrapposti. `--metal-gain` si regola finché `WEAR` dà il metallo sotto `METAL_MAX`
    (bracciali `huscarl` v03: 0.6 → 0,44; col metallo pieno il capo riflette il cielo ed esce slavato);
  - un file solo: l'albedo si riduce al lato della rarità (1024 per i rari) in **JPEG** (bracciali v03: q88), ORM e
    normal map escono dallo script allo stesso lato, in JPEG. Niente slim: `<c>_ut.glb` è sia il capo da gioco sia
    la versione alta;
  - i ritocchi alla punta degli stivali di `colore-ultratex.md` (`boots_toe_fix.py`) valgono solo per gli stivali
    morbidi: in una base la forma si corregge nella base, prima dell'ok sulla forma.
- Poi `SKILL.md` dal passo 5 (per mani, piedi e testa `finish_wear.py` non taglia).
- Base, `armor_plates.py`, un modulo comune o `wear_rules.py` toccati: rilancia la ricetta di ogni capo **approvato**
  di quella base, poi `<B> --background --factory-startup --python tools/_archivio/blender/wear_same.py -- <nuovo.glb>
  <approvato.glb> <oggetto>` → `SAME ok` (stesse posizioni e UV: la texture vale ancora). Se è voluto che cambi, è una
  versione nuova del capo. Riga attesa della base: `BASE pezzi rigidi: N vertici, ognuno su un osso solo`.

## Base mancante: costruirla prima del capo

Se per lo slot del capo non c'è una base (tabella in `SKILL.md`, passo 1), **non** ripiegare sul percorso
morbido né su `armor_plates.py` con i pesi della pelle: dillo all'utente e costruisci la base, che poi serve a tutti i capi
di quello slot.

1. Guarda il concept dell'outfit (e quello del capo, se c'è già): quali pezzi rigidi, su quali ossa, dove iniziano e
   finiscono rispetto alle «Regole dei capi».
2. Script `tools/blender/<parte>_base.py` fatto come `gauntlet_base.py` (sezione «Com'è fatta una base»; il nome lo
   scegli tu e lo scrivi nella tabella dei pezzi qui sotto). Quello che un'altra base ha già (anello attorno a un
   arto, orlo arrotolato, rivetto, fascia, piastra a griglia con bordo) **non si copia**: si sposta in un modulo
   comune in `tools/blender/` caricato da tutte e due, **senza cambiarlo**, e poi `wear_same.py` deve dare `SAME ok`
   sui capi approvati della base esistente. Un numero nuovo che vale per tutti i capi dello slot (dove parte il
   gambale dentro la finestra delle «Regole dei capi», come `GLOVE_START` per i guanti) va in `wear_rules.py`.
3. Prima in **grigio**, con la ricetta più semplice (solo `NAME`). Criteri di riuscita, da dire all'utente prima di
   mostrargliela:
   - nessun buco né pezzo stirato a riposo, in corsa e nei colpi, da vicino e da ogni lato;
   - ogni pezzo rigido su un osso solo, strato sotto con i pesi del corpo;
   - `wear_check.py` → `WEAR ok` (lunghezze, pelle che non esce) sul file grigio messo come file di prova;
   - si porta con i capi degli altri outfit (viewer: base nuova + capi `base`, base nuova + capi `huscarl`);
   - si costruisce da script, senza ritocchi a mano.
4. Ok dell'utente sulla forma grigia → 3a, 3b, 3c con la ricetta del capo vero (nuovo ok sulla forma) → colore.
5. Aggiorna la tabella del passo 1 di `SKILL.md`, la tabella dei pezzi qui sotto e `docs/character.md` →
   «Standard dei capi».

## Pezzi che le basi hanno già

| Base | Pezzo (nome nella ricetta) | Cosa fa |
|---|---|---|
| `gauntlet_base.py` (mani) | sottoguanto, polsino (`CUFF_*`, `THICK`) | sempre: mano del corpo scostata; anello rigido su `B-forearm` dalla linea dei guanti a poco oltre il polso |
| | `BELL`, `BELL_GRID`, `BELL_RIVETS` | piastra del dorso a campana, rigida su `B-hand`, bordo in spessore |
| | `FINGER_PLATE`, `FINGER_GRID` | una piastra per falange, rigida sul suo osso (`None`: dita di solo sottoguanto) |
| | `ROLL` | orlo arrotolato in cima al polsino |
| | `LAME`, `WING`, `LAME_RIVETS` | lama diagonale sovrapposta, con aletta a punta sul lato del pollice |
| | `BAND`, `BAND_RIVETS` | fascia del polso sopra la lama |
| | `RIVET`, `CUFF_RIVETS` | rivetti a cupola |

Capi fatti: bracciali `huscarl` v03 (2.938 tris, approvati il 2026-12-13).

## Capo misto (strato morbido + pezzi rigidi): manca il comando

Torso con pettorale, spallacci, falde; braghe con ginocchiere. Lo standard li vuole così: strato morbido fino alla
pressione sulla scultura, poi i pezzi rigidi della base dello slot, poi UV, bake e colore tutti insieme. **Oggi non
si può fare**: una base è uno script a sé, con il suo strato sotto e le sue UV, e non c'è il modo di metterne i pezzi
sopra uno strato morbido. Va costruito insieme alla prima base del torso o delle gambe, decidendo con l'utente:
- da dove si misura la distanza dei pezzi (dal guscio premuto, non dalla pelle: la maglia sta già a 1 cm e più);
- come la base riceve lo strato morbido al posto del suo strato sotto, e in che punto di `bake_wear.py` entra;
- quando cade l'ok sulla forma grigia rispetto al bake.

Fino ad allora:
- i capi misti approvati (`wear_mail_huscarl`, `wear_trousers_huscarl`) restano com'è: spallacci, ginocchiere e
  schinieri fatti con `armor_plates.py` dentro `bake_wear.py` (`--pauldrons`, `--knees`, `--greaves`), con i pesi
  «livellati» del guscio, non un osso solo. Quelle opzioni servono **solo a rigenerare** quei capi;
- una versione nuova che toglie soltanto un pezzo vecchio (braghe `huscarl` senza schinieri: stesso comando senza
  `--greaves`) si può fare col metodo di prima, **chiedendolo all'utente**;
- un pezzo rigido nuovo su un capo misto (pettorale, falde) aspetta il comando: dillo all'utente, non aggiungere
  un'altra opzione a `bake_wear.py`.

Appunti per quando si farà:
- cintura e fibbia: fascia con spessore vero, scostata dal guscio (**non** a filo né a 4 mm: `problemi-noti.md`,
  «Cintura a chiazze»);
- oggetti con una forma loro (borsa, fodero, corno, cresta dell'elmo): mai provati; l'idea era un modello a parte da
  `asset-3d`, legato a un osso e unito al `.glb` del capo come il collo di pelliccia;
- bordi tra due strati dello strato morbido (orli, polsini, scollo: tipo B dell'elenco dei dettagli): lo strumento manca.

### Storico: pezzi in rilievo sopra il guscio (com'erano fatti fino al 2026-12-13)

Serve a capire e a rigenerare i capi approvati, **non** a fare pezzi nuovi: quelli seguono «Com'è fatta una base» e
«Base mancante».
- **Lame e piastre che seguono il corpo** (spallacci, bracciali, scarselle, ginocchiere, fasce di cintura): costruite
  da script in `tools/blender/armor_plates.py`, come griglie proiettate sul guscio da un asse (del braccio, della
  gamba, del busto), scostate verso fuori, con un bordo di spessore rivolto verso il corpo e pesi copiati dal guscio e
  livellati sulla lama (si muove quasi rigida). Entrano nella mesh del capo, stesso materiale.

I pezzi da script erano: costanti in testa (dove inizia e finisce, scostamento dal guscio, arco, griglia), una
funzione `<pezzo>(obj)` che restituisce i triangoli aggiunti, opzione `--<pezzo>` in `bake_wear.py` chiamata dopo
`press`. Resta vero per ogni metodo: scostamento e spessore si leggono dal concept, non al minimo. Gli spallacci `huscarl` v01 (1,6 cm la lama
vicina, 2,8 quella sopra) da vicino si leggono, ma sono più piccoli di quelli del concept e nella vista `game` non
cambiano la sagoma: per i prossimi pezzi parti dallo sporto del concept e controlla nella vista `game`.

| Pezzo | Come | Stato |
|---|---|---|
| spallacci | `--pauldrons`: due lame per lato (spalla, poi braccio più fuori e sovrapposta), `LAMES`, griglia 4×6, bordo 1,2 cm, +248 tris | **fatto**: torso `huscarl` v01, approvato il 2026-12-12 (da rifinire: lama vicino al collo un po' alzata in corsa) |
| ginocchiere, schinieri | `--knees --greaves` (`armor_plates.leg_plates`): lame davanti alla gamba sull'asse ginocchio→caviglia (davanti = -y), scostate ai bordi (`off`) più una cupola al centro (`dome`); ginocchiera a contorno tondo 5×5, 2,4 cm ai bordi + 2,4 di cupola, pesi `KNEE_FLAT` 0,3 (0,6 la staccava dal ginocchio in corsa); schiniere 5×6, ±60° (a ±75° dietro sporgevano alette), da sotto la ginocchiera a ~0,13 m, quasi rigido sullo stinco | **fatto**: braghe `huscarl` v01, approvate il 2026-12-12, 128 + 152 tris (schinieri solo davanti) |
| bracciali, piastre delle dita (v01, superati) | `--bracers` (`armor_plates.arm_plates(obj, fingers)`): lama sulla metà bassa dell'avambraccio (`BRACER_LAME`, davanti = +z, il dorso in T), bordo all'inizio (`BRACER_RIM`), piastra del dorso dal polso alle nocche (`HAND_PLATE`); con `--fingers` una piastra per falange (`FINGER_PLATE`, frazioni dell'osso; dita 01–03, pollice 02–03), rigida sul suo osso (`bone=`) | superato dalla base delle mani («Pezzi che le basi hanno già»); v01 dei bracciali `huscarl`, approvati il 2026-12-13, 892 tris in tutto; piastre delle dita basse (da vicino si leggono poco) |
