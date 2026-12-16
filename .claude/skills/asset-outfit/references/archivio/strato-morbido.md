# Metodo TRELLIS: strato dal corpo + scultura TRELLIS (gratis)

Per stoffa, lana, cuoio morbido e maglia: tunica, braghe, stivali, guanti e fasce, cuffia. Qui ci sono il concept del
capo per TRELLIS e per le basi (passo 2 di `SKILL.md`) e i passi 3a–3d del modello; colore, finitura e prova sono
quelli di `SKILL.md`. Per un capo misto (cotta di maglia sotto le piastre) leggi prima `pezzi-rigidi.md` → «Capo misto».

## Perché questo metodo (non cambiarlo senza motivo)

TRELLIS.2 fa capi belli da vedere ma con una mesh da scultura: chiusa a **doppia parete** (sotto l'orlo e nei
polsini si vede l'interno, che in gioco esce nero), bozzi e orli frastagliati quando la si riduce a ~2000 triangoli,
e si deforma male nelle animazioni. I capi ricavati dal corpo (`tools/_archivio/blender/make_wear.py`) invece si deformano come
la pelle ma sono tinta unita. Quindi (deciso con l'utente il 2026-12-11, tunica `base`):

1. la **forma** e i **pesi** vengono dal corpo (mesh pulita di `make_wear.py`);
2. la mesh pulita si **preme** sulla parete esterna di TRELLIS e ne prende la sagoma;
3. le **normali** di TRELLIS (versione ad alta risoluzione) si **cuociono** sulla mesh pulita (pieghe);
4. il **colore** lo dipinge **UltraTex** sulla mesh pulita guardando il concept (passo 4, `colore-ultratex.md`,
   **sempre**): il colore cotto da TRELLIS si butta.

Risultato tunica: 1730 tris, uno strato solo, nessun interno nero, pieghe dalla normal map, cintura e fibbia dal
bake, gonna che segue le gambe nella corsa.

**Strato di base + pezzi in rilievo (deciso con l'utente il 2026-12-12, torso `huscarl`):** il guscio ricavato dal
corpo sta a ~1 cm dalla pelle, quindi da solo ogni capo ha la sagoma del corpo e i dettagli restano dipinti: i capi
sembravano «tutti lo stesso pezzo con un colore diverso, senza profondità». Il guscio resta, ma è solo lo **strato di
base**. Tutto ciò che nel concept sporge, si sovrappone o è un pezzo a sé si fa come **geometria separata e ben
visibile** sopra il guscio, nello stesso `.glb` (come il collo di pelliccia): è questo che dà profondità e carattere
all'outfit. Si decide **prima del 3D**, con l'elenco dei dettagli (`SKILL.md`, passo 2), e non è facoltativo: un capo consegnato con un
dettaglio di tipo A solo dipinto non è finito.
Vale **da qui in poi**, per i capi nuovi e per ogni versione nuova di un capo: quelli già approvati restano approvati
(outfit `base`; torso `huscarl`, che ha fatti solo gli spallacci: le voci ancora dipinte sono nella riga `dettagli:`
del suo `.txt`). Dal 2026-12-13 i pezzi rigidi si fanno col percorso rigido (`pezzi-rigidi.md`), non più qui.

**Colore sempre da UltraTex (deciso con l'utente il 2026-12-12, tunica v06):** il colore cotto da TRELLIS esce
scurito e a chiazze nere sulle maniche (serviva `--lift`); quello dipinto da UltraTex sulla mesh pulita è fedele al
concept (verde, cintura, fibbia), senza chiazze, in ~2 minuti. Non proporre il colore di TRELLIS come risultato, e
non giudicarlo: nel bake serve solo da fondo.

**Stato:** provato end-to-end su **tunica, braghe, stivali, fasce/guanti e cuffia** (`--item tunic|trousers|boots|gloves|cap`).
Per un capo morbido nuovo (cappuccio, gonna…) `tools/_archivio/blender/bake_wear.py` va esteso (sezione «Capi nuovi» qui sotto; il mantello è da decidere: `SKILL.md`, passo 1), e quello che si scopre va scritto qui, nella stessa chat (regola di
auto-aggiornamento di CLAUDE.md). Se un passo qui sotto non funziona per un capo, non aggirarlo in silenzio:
correggi lo script e la skill.

## Concept del capo (TRELLIS e basi)

Si genera con i comandi di `asset-concept` (prep.py t2i, batch 4, inbox `wear_<capo>_<outfit>`). Il concept è l'input di TRELLIS, della ricetta e di UltraTex: un concept "bello" ma sbagliato per il 3D costa giri dopo. Il capo da solo serve perché TRELLIS e UltraTex da un'immagine col PG intero non separano i pezzi.

**Prompt** = descrizione del capo (regole 1–3 di `SKILL.md`, passo 2) + `STYLE_OBJECT` + `FRAMING_WEAR_PIECE` adattato al capo, e in più:

- **Supporto**: "worn by an invisible ghost mannequin … hollow inside", e sempre anche "no mannequin, no stand, no
   head/body/skin" e "floating, no shadow on the ground" (basi e ombre diventano geometria in TRELLIS).
- **Posa del corpo a riposo** e vista per capo:

| Capo | Posa / vista nel prompt |
|---|---|
| tunica, giacche | "sleeves stretched straight out horizontally to the sides, front view" |
| braghe | "legs standing straight and slightly apart, front view", "no feet, no shoes" (i piedi escono lo stesso: si tagliano col `--cut-below`) |
| stivali | "the pair only … standing straight side by side slightly apart, toes pointing forward, front three-quarter view" |
| guanti/fasce | "the pair only … standing upright side by side, open bracer end at the top and knuckles at the bottom, backs of the hands facing the viewer, front view" |
| cuffia, copricapi | "three-quarter front view slightly from above", "the cap only" |

Prompt approvati da cui partire: i `.txt` accanto ai concept in `art/concept/items/wear/`. Quelli dell'outfit `base`
sono nati prima delle regole dei capi: prendine forma e stile, le lunghezze alle giunture da `WEAR_LIMITS`.

**Prima di mostrare i candidati** scarta (e dillo all'utente con il motivo) quelli con:
- manichino, testa finta o supporto visibili; ombra o base sotto il capo;
- capo tagliato dall'inquadratura o più oggetti;
- parti molli che pendono (regola 3 di `SKILL.md`, passo 2);
- nessun pezzo sovrapposto che si legga (capo liscio) quando il concept dell'outfit ne ha;
- aspetto moderno;
- sagoma lontana dal corpo (cuffia a secchio, braghe dritte se l'outfit le vuole a sbuffo);
- tinta diversa dal concept dell'outfit;
- lunghezze fuori regola (manica che finisce a metà avambraccio fuori dal guanto, torso sotto il ginocchio, stivali
  bassi, schinieri sulle braghe).

Se meno di due candidati passano, rigenera con un seed nuovo correggendo il prompt invece di proporli. Poi
`asset-approve` (concept).

**Quote dei comandi.** Regole dei capi, `wear_rules.py`, basi e controlli parlano del corpo v07. Le quote fisse di
`make_wear` / `fit_wear` / `bake_wear` e i loro `--top`, `--hem`, `--waist`, `--cut-below`, `--cuff` si scrivono invece
sul corpo **v04** (come nei `.txt` dei capi `base`, nati su quel corpo e portati sul v07 con `refit_wear.py`):
`tools/_archivio/blender/body_marks.py` (`Z()` altezze, `X()` lungo il braccio in T) le porta sullo stesso punto anatomico del
v07. Spessori e distanze dalla pelle restano in metri. Blend del corpo: `art/blender/characters/char_body_base_male_v07.blend`
(corpo `char_body_base_male_v07_game`, `Armature`, metri, braccia in T).

**File dell'inbox** `art/_inbox/wear_<capo>_<outfit>_3d/` (`<c>` = `wear_<capo>_<outfit>_male_model_cand<N>`):

| File | Cos'è | Nasce al passo |
|---|---|---|
| `raw_c<N>.glb`, `raw_c<N>_hires.glb` | sculture di TRELLIS: bassa per scegliere, alta per il bake | 3a (solo morbido) |
| `<c>.glb` | morbido: uscita di `bake_wear.py` a 1024 (con `.blend`, `_color.png`, `_normal.png`); rigido: uscita della base, in grigio (con `.blend`) | 3b |
| `<c>_slim.glb` | capo da gioco, ridotto di peso (solo morbido) | 3d |
| `<c>_ut.glb`, `<c>_slim_ut.glb` | gli stessi col colore di UltraTex (uscite di `ultratex_apply_color.py`): da qui in poi si usano questi | 4 |
| `<c>_cut.glb` | torso e braghe dopo il taglio (`finish_wear.py` lo scrive accanto al file che gli dai) | 5 |

Versione da gioco = `<c>_slim_ut.glb` (morbido) o `<c>_ut.glb` (rigido), tagliata se è torso o braghe. Versione alta
(icona) = `<c>_ut.glb`.

## 3a. TRELLIS.2: scelta della scultura

1. `upload_file` del concept del capo (overwrite), poi per i seed 100 e 200, uno dopo l'altro:
   `python comfy/tools/prep3d.py --image <nome caricato>.png --prefix frostborn-like/wear_<capo>_<outfit>_3d_c<N> --seed <S> --tris 3000 --tex 1024`
   e subito `run_workflow` di comfy-mcp su `comfy/workflows/trellis2_i2m.json` con `wait=False` (non blocca; prep3d
   riscrive lo stesso file). Non `comfy run` da terminale: dopo un login a Comfy Cloud punta al cloud (`problemi-noti.md`).
   `job` action=wait (timeout 900: ComfyUI è condiviso).
2. Copia da `Z:\Comfy-Desktop\ComfyUI-Shared\output\frostborn-like\` in inbox come `raw_c<N>.glb` e fai
   l'anteprima di ognuno con `tools/blender/preview_model.py` (`--factory-startup`, percorsi assoluti).
3. Scegli il candidato con orli puliti e forma più fedele al concept (tunica: il c1 aveva l'orlo sfrangiato) e
   dillo all'utente. Questa è solo la scultura: i difetti di mesh e il colore non contano, contano sagoma e pieghe.
4. **Versione alta** dello stesso seed, quella che si usa davvero:
   `prep3d.py … --prefix frostborn-like/wear_<capo>_<outfit>_3d_c<N>_hires --seed <S> --tris 60000 --tex 2048`
   → `raw_c<N>_hires.glb` (~12 MB). Pochi minuti se la forma è in cache.

## 3b. Mesh pulita + bake (`tools/_archivio/blender/bake_wear.py`)

```
blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/_archivio/blender/bake_wear.py -- \
    Z:/…/art/_inbox/wear_<capo>_<outfit>_3d/raw_c<N>_hires.glb Z:/…/art/_inbox/wear_<capo>_<outfit>_3d/wear_<capo>_<outfit>_male_model_cand<N>.glb \
    --name wear_<capo>_<outfit>
# braghe:
    … --item trousers --name wear_trousers_base --top 1.11 --hem 0 --waist -1 --tris 1300 --cut-below 0.30
```

~45 s. Salva il `.glb`, il `.blend` accanto (serve al controllo) e le due texture cotte `<name>_color.png`,
`<name>_normal.png`. Cosa fa, in ordine (dettagli nel docstring dello script):

| Passo | Dove | Note |
|---|---|---|
| TRELLIS nella posa del corpo | `fit_wear.fit` | salda le cuciture UV, metallo 0, `--lift`, scala `--top`/`--hem`, profondità del petto, maniche nella direzione misurata (giù **e** avanti), pesi dal corpo in posa, "sposa" inversa fino alle braccia in T, distanza dalla pelle |
| Via la parete interna | `drop_inner_wall` | facce rivolte verso la pelle; per le maniche solo la pelle del braccio |
| Polsini e orlo | `_rim_loops` | dalle aperture rimaste di TRELLIS: polsino a metà dell'apertura obliqua, orlo dal lato più corto |
| Mesh pulita | `make_wear.build_tunic` | `--tris` (busto e maniche), `--rings` (gonna); la fascia separata della cintura si toglie |
| Pressione | `press` | ogni vertice sull'**ultimo** impatto lungo la normale entro `--reach`; spostamento levigato; distanza dalla pelle |
| Bake | `bake` | UV nuove (smart project), colore (DIFFUSE/COLOR) e normali (TANGENT) `--tex`, cage 3 cm, raggio 8 cm, rete di sicurezza 25 mm dietro |

**Pezzi rigidi in rilievo (voci A dell'elenco dei dettagli)**: nel disegno dello standard entrano qui, **dopo** `press` e
**prima** di UV e bake, così UV, normal map e UltraTex li prendono insieme al resto; aggiunti dopo l'approvazione
cambiano UV e texture e il capo va rifatto. Il comando per farlo con i pezzi di una base non c'è ancora
(`pezzi-rigidi.md` → «Capo misto»). Le opzioni `--pauldrons`, `--knees`, `--greaves`, `--fingers`, `--bracers` sono
il metodo di prima e servono solo a rigenerare i capi `huscarl` approvati.

Parametri (default = tunica `base`): `--top 1.56` colmo delle spalle, `--hem 0.72` orlo della scultura,
`--waist 1.02`, `--hips 0.5` peso del bacino all'orlo, `--clearance 0.012`, `--lift 1.0` (schiarisce il colore del
bake, che non si usa più),
`--tris 1000`, `--rings 8`, `--reach 0.10`, `--tex 1024`, `--item tunic`, `--cut-below 0` (toglie la scultura sotto
quell'altezza). Braghe: `--top` = bordo della vita, `--hem 0` = suola (TRELLIS le fa coi piedi nudi, che danno il
pavimento per la scala), `--waist -1` (niente logica della gonna), `--tris 1300` (con 900 lo sbuffo era a faccette),
`--cut-below 0.30` (via i piedi: sennò il bake mette la loro pelle sotto il polsino). Se la scultura esce **senza
piedi** (orlo aperto alle caviglie): `--hem 0.10` (caviglia sul v04) e niente `--cut-below`.

**Leggi le righe del log** prima di guardare le immagini:
- `FIT maniche: giù ~28° avanti ~11°` → valori così sono normali; se "avanti" è 0 e dietro le maniche escono nere, la
  misura dell'asse non ha trovato gli anelli (manica corta o capo senza maniche: adatta `fit`).
- `FIT larghezza ×… profondità ×…` (braghe) → quanto si stringe la scultura sui fianchi del corpo (braghe base ×0,69 e
  ×0,65: il manichino di TRELLIS le fa larghe una volta e mezza). `FIT gamba sx/dx: caviglia spostata` → pochi cm.
- `BAKE parete interna tolta: N facce` → tunica circa **metà** delle facce della scultura; braghe ~15% (TRELLIS le fa
  piene, con le gambe dentro). Se la normal map ha chiazze gialle/verdi il test non funziona per quel capo.
- `BAKE polsini a X (apertura A-B), orlo a Z` → apertura molto larga = orlo obliquo, normale; X deve stare dentro.
- `BAKE senza TRELLIS per zona: {…}` → qualche decina di punti su collo e scollo è normale (li copre la rete). Molti
  su "manica dietro" = maniche non allineate; su "gonna" = orlo troppo basso.
- `BAKE <name>: N triangoli` → tunica 1730. Guida dei triangoli per slot: `SKILL.md` → «Regole che valgono per ogni capo».

## 3c. Controllo in Blender

```
blender.exe --background <…_cand<N>.blend> --python tools/_archivio/blender/preview_wear.py -- <capo> <hides_csv> <out.png>
```
(`<capo>` è solo un'etichetta, es. `trousers`; `<hides_csv>` = le regioni del corpo che il capo nasconde, es. `torso,upperarm`.) Griglia 3×4: riposo, corsa ×2,
fermo, da davanti/lato/dietro. Controlla, in quest'ordine:
1. **Chiazze** gialle o verdi a "mimetica" → normali prese dalla parete interna (vedi log, passo 3b).
2. **Fasce nere** (polsini, scollo) → buchi del bake: rete di sicurezza assente o polsino oltre l'apertura.
3. **Cintura o dettagli a chiazze** su un lato → due superfici coincidenti o rete troppo vicina (`problemi-noti.md`).
4. **Pelle che buca** e **gonna strappata** nella corsa → `--clearance`, `--hips`.
5. Sagoma rispetto al concept (il colore arriva al passo 4).
6. **Elenco dei dettagli, voce per voce**: ogni pezzo A si deve distinguere **dalla sagoma** (vista di lato o di 3/4:
   il profilo del capo non è più quello del corpo) e avere il bordo in ombra sullo strato sotto; i bordi B dei pezzi
   hanno la loro costa (per quelli dello strato morbido lo strumento manca). Un pezzo A che si vede solo perché è dipinto è da rifare (più scostamento o più spessore). Poi
   lo stesso controllo in Godot al passo 6 (viewer), con `--views=threequarter,game`: nella vista `game` gli A devono ancora
   cambiare la sagoma. In corsa e nei colpi i pezzi non devono entrare nel guscio né nel corpo.
Guarda anche la normal map (`<name>_normal.png`): deve essere quasi tutta lilla uniforme con pieghe; macchie gialle
e verdi = errore. Controllo rapido: blu medio > 0,9 sui pixel usati.

## 3d. Slim

`blender.exe --background --factory-startup --python tools/blender/slim_model.py -- <c>.glb <c>_slim.glb --tex <lato>`
con `<lato>` 512 per i capi comuni e 1024 per i rari (JPEG; tunica a 512: 152 KB). Verifica che pelle e nome siano
intatti: importa il `_slim.glb` e controlla che ci sia l'oggetto `wear_<capo>_<outfit>` con modificatore `ARMATURE`
e i gruppi delle ossa. Poi il colore (`SKILL.md`, passo 4): da lì in poi si usano i file `_ut`.

## Capi nuovi: come estendere `bake_wear.py`

`--item` sceglie tutto il resto. Per un capo nuovo:
1. `fit_wear.ITEMS[<capo>]`: regioni del corpo sotto il capo (`covered`) e fascia di altezze (`band`) per centro e
   profondità/larghezza; in `fit` l'allineamento proprio (maniche per la tunica, caviglie per le braghe).
2. `fit_wear.cloth_mask`: quali pixel sono stoffa (per `--lift` e per il colore della rete): tunica = verde dominante,
   gli altri = tutti i non neri. Se serve schiarire un capo non verde, decidi qui la maschera.
3. `bake_wear.py`: una funzione `<capo>(make_wear, …)` che restituisce la mesh pulita e i `caps` (dove resta vicino
   alla pelle perché sopra c'è un altro capo), e il ramo in `main`.
4. Rifai girare la tunica (`art/blender/items/wear/base/wear_tunic_base_trellis_v01.glb`, `--lift 1.7`) e controlla
   che il log dia gli stessi numeri (1730 tris, polsini 0,535, 73 vertici senza TRELLIS): così sai di non averla rotta.

Capi fatti, con i parametri veri (quote dei comandi sul corpo **v04**, «Quote dei comandi» qui sopra; i `hides` sono quelli di
oggi nei `.tres`). Le ultime tre righe sono capi `huscarl` col **metodo di prima** per i pezzi rigidi: valgono per
rigenerarli, non come modello per capi nuovi.

| Capo | Mesh pulita (`make_wear.py`) | Allineamento della scultura | Attenzioni |
|---|---|---|---|
| tunica | `build_tunic` | `--top` spalle, `--hem` orlo, maniche misurate | **fatto** (2026-12-11), hides torso, upperarm |
| braghe | `build_trousers(tris)` (vita 1,085, caviglia 0,14) | `ITEMS["trousers"]` in `fit_wear`: fascia dei fianchi 0,85–1,0 per centro e stretta (×x e ×y), gambe spostate sulle caviglie del corpo (scorrimento dal cavallo alla caviglia) | **fatto** (2026-12-11): `caps` = max 1,5 cm dalla pelle sopra 0,76 (sotto la gonna) e 1,2 cm sotto 0,44 (negli stivali); sotto 0,85 un vertice non prende impatti dall'altra gamba; hides pelvis, thigh, shin |
| stivali | `build_boots(tris)` (suola a z ≥ 0,004, gambale fino a 0,47) | `ITEMS["boots"]`: `legs="shift"`, ogni stivale (lato per segno di x) spostato **intero** in pianta finché il centro del gambale (fascia 0,15–0,35) sta sullo stinco; niente stretta | **fatto** (2026-12-11): `--item boots --top 0.47 --hem 0 --waist -1 --clearance 0.02 --tris 1100 --lift 2.0`, 1650 tris; dopo la pressione la suola torna a 0,004 (la pelle sotto il piede la spingeva giù); `legs_below` 0.85 come le braghe; hides feet, leg_end |
| fasce/guanti | `build_gloves` (avambraccio da 0,53 a nocche 0,735, pollice fino alla prima piega coi suoi ossi; pesi delle dita e di `thumb03` sulla mano) | `ITEMS["gloves"]` `arms=True` → `_place_gloves`: per lato scala sul palmo (15–30% dal basso) e rotazione su asse avambraccio→mano e pollice; poi la fascia si centra e si stringe sull'avambraccio a 2 cm (`GLOVE_GAP`) sezione per sezione, sfumando verso la mano | **fatto** (2026-12-11): `--item gloves --hem 0.745 --clearance 0.006 --lift 2.0` (`--hem` = taglio della scultura oltre le nocche), niente `caps`, 742 tris; hides sleeve_end (guanto senza dita: le mani restano) |
| cuffia | `build_cap(hem, slope, tris)` (tutta su `B-head`) | `ITEMS["cap"]`: rigida (`rigid`), scala tra `--top` e `--hem`, stretta sulla testa nella fascia sopra l'orlo, inclinata di `--tilt` | **fatto** (2026-12-11): `--item cap --top 1.77 --hem 1.655 --tilt 8 --waist -1 --lift 1.4 --tris 2400`, 272 tris; `caps` 3 cm e vertici sotto l'orlo riportati sull'orlo; hides `hair` (i capelli spariscono, obbligatorio per lo slot testa) |
| torso d'armatura (`huscarl`) | `build_tunic` (come la tunica) + `armor_plates.pauldrons` | come la tunica; `--cuff`/`--hem-at` a mano (maglia bucata) | **fatto** (2026-12-12, `wear_mail_huscarl` v01): `--cuff 0.655 --hem-at 0.74 --pauldrons --tris 850`, slim `--tex 1024`, UltraTex + `hem_tone.py` + `--orm`; hides torso, upperarm, forearm |
| braghe d'armatura (`huscarl`) | `build_trousers` (come le braghe base) + `armor_plates.leg_plates` | concept **senza piedi** (orlo aperto alle caviglie): `--hem 0.10` (caviglia sul v04) invece di `--hem 0`, niente `--cut-below` | **fatto** (2026-12-12, `wear_trousers_huscarl` v01): `--item trousers --top 1.11 --hem 0.10 --waist -1 --tris 1100 --knees --greaves`, 1914 tris, slim `--tex 1024`, UltraTex + `--orm`; hides pelvis, thigh, shin |
| bracciali e guanti a dita coperte (`huscarl` v01, superati dalla base delle mani) | `build_gloves(fingers=True)`: mano intera coi pesi delle dita (a 3 mm sulle dita), niente taglio alle nocche + `armor_plates.arm_plates` | come i guanti; `--hem 0.735` taglia la scultura alle nocche: le dita di TRELLIS non stanno sulle nostre (pose diverse), dopo `press` i vertici delle dita tornano al loro posto (`BAKE dita: N vertici`) e il colore delle dita lo fa UltraTex | **fatto** (2026-12-13, `wear_bracers_huscarl` v01): `--item gloves --hem 0.735 --clearance 0.006 --fingers --bracers`, 2983 tris (bracciale e piastre 892), slim `--tex 1024`, UltraTex + `--orm`; hides hands, sleeve_end (il corpo non ha più le mani da mostrare) |

I `--lift` delle righe sopra schiarivano il colore cotto da TRELLIS, quando era il colore del capo: oggi il colore è
di UltraTex e `--lift` non serve (resta nei comandi per rigenerare quei file identici).

### Pelliccia: guscio + carte di ciuffi (fatto: collo di pelliccia `base`, tunica v04, 2026-12-11)
1. Atlante dei ciuffi: `blender.exe --background --factory-startup --python tools/_archivio/blender/make_fur_tufts.py -- <atlante.png>`
   (4 ciuffi da veri peli, 1024×512 RGBA, radice in alto; toni in `RAMP`/`TONES`). Si tiene in `art/blender/items/wear/<outfit>/`.
2. Collo: `blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/_archivio/blender/make_collar.py
   -- <tunica>_hires.glb <out.glb> --tufts <atlante.png>`: guscio sul corpo sopra la tunica (tono medio del pelo) + carte in
   `CARD_ROWS` (una fila verso il collo, l'ultima ricade sulla tunica), più un bordo che sale attorno al collo (`RISE_*`:
   senza, tra barba e pelo restava pelle scoperta e il collo «sembra fatto per nulla»; cima sotto nuca e mento, verso la
   cima pesa su `B-neck`), pesi del guscio sotto, normali del guscio,
   materiale delle carte con alpha a ritaglio e due lati (glTF `MASK`). L'atlante resta PNG (non passare da
   `slim_model.py`, il JPEG perde l'alpha).
3. Il collo fa parte della tunica: nuova versione della tunica = Armature + tunica da gioco + collo in un solo `.glb`
   (vedi `wear_tunic_base_male_model_v04.txt`); la versione alta per l'icona = tunica hires + collo.
4. Prova come ogni capo (`SKILL.md`, passi 5 e 6): fermo, corsa, piccone, testa.
