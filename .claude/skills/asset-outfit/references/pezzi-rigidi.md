# Percorso B: mesh di base a pezzi rigidi + ricetta

Per le armature e per ogni pezzo che nel concept è rigido (voci A del passo 1b): guanti d'arme, schinieri, scarpe a
piastre, elmo, pettorale, spallacci, falde, ginocchiere. Deciso con l'utente il 2026-12-13 (bracciali `huscarl`):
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
  2 cm l'orlo scivola al limite della finestra dei guanti (0,545: `WEAR` lo segnala, va ritoccato `GLOVE_START`). Da
  sistemare quando l'anello passa nel modulo comune (base dei piedi).
- **`DEFAULTS`**: i valori che una ricetta può cambiare, ognuno col suo commento. I pezzi che non tutti i capi hanno
  valgono `None` (assenti) finché la ricetta non li chiede.

## La ricetta di un capo

`tools/blender/wear_recipes/<id del capo>.py`: `NAME` e le forme lette dal concept, niente altro. Esempio:
`wear_recipes/wear_bracers_huscarl.py` (orlo arrotolato, lama diagonale con aletta, fascia del polso, campana, rivetti).

```
blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/gauntlet_base.py -- tools/blender/wear_recipes/<id>.py Z:/…/art/_inbox/<id>_3d/<id>_male_model_cand1.glb
```

- Un nome che la base non conosce ferma lo script (`BASE ricetta …: nomi sconosciuti`).
- Ogni voce A dell'elenco del passo 1b diventa un pezzo della base con i suoi numeri. Se la base non ha quel pezzo, lo
  si aggiunge **alla base** come pezzo facoltativo (non uno script a parte), e lo si scrive nella tabella qui sotto.
- Le misure si leggono dal concept (sporto rispetto alla larghezza dell'arto, in cm), non al minimo.
- Cambiare un numero della ricetta di un capo approvato cambia le UV: è una versione nuova, con texture da ridipingere.

## Passi (al posto di 2, 3 e 4 del percorso A)

- **B1. Ricetta** dal concept e dall'elenco 1b. Mostra all'utente elenco e ricetta in parole (quali pezzi, quanto
  sporgono) prima di costruire.
- **B2. Forma in grigio**: lancia la base con la ricetta. Leggi `BASE … triangoli (… guida …)`.
- **B3. Controllo della forma, prima della texture**: `wear_check.py` (passo «Controlli» di `SKILL.md`), poi il viewer
  del personaggio con le viste da vicino della parte (mani: `hand_back`, `hand_low`), fermo, colpo a metà, corsa, da solo
  e con i capi di un altro outfit; confronto col concept affiancato. Mostra il foglio all'utente e chiedi l'ok sulla
  forma: la texture si fa dopo.
- **B4. Colore**: `colore-ultratex.md`, con queste differenze:
  - guanti e bracciali: prima `tools/blender/ultratex_pair.py -- <capo.glb> <coppia.glb>` (i due pezzi, che nel corpo
    stanno sulle braccia in T, messi in piedi affiancati come nel concept, UV invariate), e UltraTex sulla coppia. Lo
    script ruota attorno all'asse del braccio: per gli stivali non serve (sono già in piedi affiancati) — **da
    verificare** col primo paio a pezzi rigidi;
  - `ultratex_apply_color.py … --orm <roughness> <metallic> --metal-gain 0.6 --rough-floor 0.35 --normal-from-color 2
    --fill-hidden` (metallo moderato: col metallo pieno il capo riflette il cielo ed esce slavato; normal map dalla
    luminosità del colore; tinta d'ombra sotto i pezzi sovrapposti);
  - niente slim separato se la base esce già al budget: il `.glb` della base col colore è anche la versione alta.
- Poi i passi 5, 6 e 7 di `SKILL.md`.

## Base mancante: costruirla prima del capo

Se per lo slot del capo non c'è una base (tabella in `SKILL.md` → «Scegli il percorso»), **non** ripiegare sul percorso
A né su `armor_plates.py` con i pesi della pelle: dillo all'utente e costruisci la base, che poi serve a tutti i capi
di quello slot.

1. Guarda il concept del capo e quello dell'outfit: quali pezzi rigidi, su quali ossa, dove iniziano e finiscono
   rispetto alle «Regole dei capi».
2. Script `tools/blender/<pezzo>_base.py` fatto come `gauntlet_base.py` (sezione «Com'è fatta una base»). Quello che
   un'altra base ha già (anello attorno a un arto, orlo arrotolato, rivetto, fascia, piastra a griglia con bordo) **non
   si copia**: si sposta in un modulo comune caricato da tutte e due, e poi `wear_same.py` deve dare `SAME ok` sui capi
   approvati della base esistente.
3. Prima in **grigio**, con la ricetta più semplice (solo `NAME`). Criteri di riuscita, da dire all'utente prima di
   mostrargliela:
   - nessun buco né pezzo stirato a riposo, in corsa e nei colpi, da vicino e da ogni lato;
   - ogni pezzo rigido su un osso solo, strato sotto con i pesi del corpo;
   - `wear_check.py` → `WEAR ok` (lunghezze, pelle che non esce);
   - si porta con i capi degli altri outfit (viewer: base nuova + capi `base`, base nuova + capi `huscarl`);
   - si costruisce da script, senza ritocchi a mano.
4. Ok dell'utente sulla forma grigia → ricetta del capo vero → B4.
5. Aggiorna la tabella «Scegli il percorso» di `SKILL.md`, la tabella dei pezzi qui sotto e `docs/character.md` →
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

## Pezzi rigidi sopra uno strato morbido (capi misti, metodo di prima)

Spallacci, ginocchiere e schinieri dei capi `huscarl` approvati sono fatti con `armor_plates.py` dentro `bake_wear.py`:
restano validi, ma hanno i pesi «livellati» del guscio, non un osso solo. Per una versione nuova di quei capi, o per un
pezzo nuovo (pettorale, falde, cintura), il pezzo va fatto come sopra: rigido su un osso, da ricetta.

### Storico: pezzi in rilievo sopra il guscio (com'erano fatti fino al 2026-12-13)

Serve a capire e a rigenerare i capi approvati, **non** a fare pezzi nuovi: quelli seguono «Com'è fatta una base» e
«Base mancante». Le strade erano due, a seconda della forma:
- **Lame e piastre che seguono il corpo** (spallacci, bracciali, scarselle, ginocchiere, fasce di cintura): costruite
  da script in `tools/blender/armor_plates.py`, come griglie proiettate sul guscio da un asse (del braccio, della
  gamba, del busto), scostate verso fuori, con un bordo di spessore rivolto verso il corpo e pesi copiati dal guscio e
  livellati sulla lama (si muove quasi rigida). Entrano nella mesh del capo, stesso materiale.
- **Oggetti con una forma loro** (borsa, fodero, fibbia grande, corno, cresta dell'elmo): modello a parte da `asset-3d`
  (TRELLIS come oggetto rigido, budget degli oggetti piccoli), legato a un osso e unito al `.glb` del capo come il
  collo di pelliccia. **Da verificare** alla prima volta: scrivi qui comandi e numeri.

I pezzi da script erano: costanti in testa (dove inizia e finisce, scostamento dal guscio, arco, griglia), una
funzione `<pezzo>(obj)` che restituisce i triangoli aggiunti, opzione `--<pezzo>` in `bake_wear.py` chiamata dopo
`press`. Resta vero per ogni metodo: scostamento e spessore si leggono dal concept, non al minimo. Gli spallacci `huscarl` v01 (1,6 cm la lama
vicina, 2,8 quella sopra) da vicino si leggono, ma sono più piccoli di quelli del concept e nella vista `game` non
cambiano la sagoma: per i prossimi pezzi parti dallo sporto del concept e controlla nella vista `game`.

| Pezzo | Come | Stato |
|---|---|---|
| spallacci | `--pauldrons`: due lame per lato (spalla, poi braccio più fuori e sovrapposta), `LAMES`, griglia 4×6, bordo 1,2 cm, +248 tris | **fatto**: torso `huscarl` v01, approvato il 2026-12-12 (da rifinire: lama vicino al collo un po' alzata in corsa) |
| piastra del petto, scarselle | lame sul busto e sulla gonna, legate a petto e bacino/cosce | da fare col percorso B (base del torso) |
| ginocchiere, schinieri | `--knees --greaves` (`armor_plates.leg_plates`): lame davanti alla gamba sull'asse ginocchio→caviglia (davanti = -y), scostate ai bordi (`off`) più una cupola al centro (`dome`); ginocchiera a contorno tondo 5×5, 2,4 cm ai bordi + 2,4 di cupola, pesi `KNEE_FLAT` 0,3 (0,6 la staccava dal ginocchio in corsa); schiniere 5×6, ±60° (a ±75° dietro sporgevano alette), da sotto la ginocchiera a ~0,13 m, quasi rigido sullo stinco | **fatto**: braghe `huscarl` v01, approvate il 2026-12-12, 128 + 152 tris (schinieri solo davanti) |
| bracciali, piastre delle dita | `--bracers` (`armor_plates.arm_plates(obj, fingers)`): lama sulla metà bassa dell'avambraccio (`BRACER_LAME`, davanti = +z, il dorso in T), bordo all'inizio (`BRACER_RIM`), piastra del dorso dal polso alle nocche (`HAND_PLATE`); con `--fingers` una piastra per falange (`FINGER_PLATE`, frazioni dell'osso; dita 01–03, pollice 02–03), rigida sul suo osso (`bone=`) | superato dalla mesh di base (riga sotto); v01 dei bracciali `huscarl`, approvati il 2026-12-13, 892 tris in tutto; piastre delle dita basse (da vicino si leggono poco) |
| bracciali, guanti d'arme (**da usare**) | **mesh di base** `tools/blender/gauntlet_base.py` (non `bake_wear`): sottoguanto dalla mano del corpo, polsino rigido a ≥ 1 cm dalla pelle, orlo arrotolato, lama diagonale con aletta, fascia del polso, piastra del dorso a campana, una piastra per falange, rivetti; UltraTex sulla coppia in piedi (`tools/blender/ultratex_pair.py`), poi `ultratex_apply_color.py --orm … --metal-gain 0.6 --rough-floor 0.35 --normal-from-color 2 --fill-hidden`. Forme nuove = ricetta in `tools/blender/wear_recipes/` | **fatto**: bracciali `huscarl` v03, approvati il 2026-12-13 (2.938 tris) |
| cintura e fibbia | fascia con spessore vero, scostata dal guscio (**non** a filo né a 4 mm: `problemi-noti.md`, "Cintura a chiazze") + fibbia | da fare col percorso B (base del torso) |
| orli, polsini, scollo (B) | costa di spessore sul bordo del guscio | da fare (percorso A: bordo dello strato morbido) |
