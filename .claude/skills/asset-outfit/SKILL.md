---
name: asset-outfit
description: Crea il modello 3D da gioco di un capo d'abbigliamento del PG (tunica, braghe, stivali, guanti/fasce, cuffia, mantello…) dal suo concept approvato - TRELLIS.2 fa da "scultura", la mesh vera è ricavata dal corpo (pesi come la pelle, uno strato di base), i dettagli del concept che sporgono o si sovrappongono (piastre, spallacci, cinture, borse, bordi) diventano pezzi di geometria separati sopra lo strato di base, le pieghe le arrivano col bake delle normali e il colore lo dipinge UltraTex dal concept, fino alla prova nel sandbox, all'approvazione e al .tres. Usala ogni volta che si parla di modellare un vestito o un pezzo di un outfit, "fai il 3D della tunica", "passiamo alle braghe", "modella gli stivali", "prossimo pezzo dell'outfit", "rifai il capo, è brutto/bucato/a chiazze", "il vestito si buca nella corsa", "nuovo outfit", "il capo è piatto", "mancano i rilievi", "più dettagli/profondità al capo", anche senza nominare la skill. Vale anche per il concept del capo singolo ("fammi il concept della cuffia"): regole di prompt e scarto per il 3D al passo 0, comandi di asset-concept. Per armi, attrezzi e oggetti rigidi usa asset-3d; per il concept dell'outfit intero asset-concept; per l'icona asset-icon.
---

# asset-outfit

Da `art/concept/items/wear/<outfit>/wear_<capo>_<outfit>_concept_vNN.png` a
`assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb`, indossato dal PG nel gioco.

## Perché questo metodo (non cambiarlo senza motivo)

TRELLIS.2 fa capi belli da vedere ma con una mesh da scultura: chiusa a **doppia parete** (sotto l'orlo e nei
polsini si vede l'interno, che in gioco esce nero), bozzi e orli frastagliati quando la si riduce a ~2000 triangoli,
e si deforma male nelle animazioni. I capi ricavati dal corpo (`tools/blender/make_wear.py`) invece si deformano come
la pelle ma sono tinta unita. Quindi (deciso con l'utente il 2026-12-11, tunica `base`):

1. la **forma** e i **pesi** vengono dal corpo (mesh pulita di `make_wear.py`);
2. la mesh pulita si **preme** sulla parete esterna di TRELLIS e ne prende la sagoma;
3. le **normali** di TRELLIS (versione ad alta risoluzione) si **cuociono** sulla mesh pulita (pieghe);
4. il **colore** lo dipinge **UltraTex** sulla mesh pulita guardando il concept (passo 4b, **sempre**): il colore
   cotto da TRELLIS si butta.

Risultato tunica: 1730 tris, uno strato solo, nessun interno nero, pieghe dalla normal map, cintura e fibbia dal
bake, gonna che segue le gambe nella corsa.

**Strato di base + pezzi in rilievo (deciso con l'utente il 2026-12-12, torso `huscarl`):** il guscio ricavato dal
corpo sta a ~1 cm dalla pelle, quindi da solo ogni capo ha la sagoma del corpo e i dettagli restano dipinti: i capi
sembravano «tutti lo stesso pezzo con un colore diverso, senza profondità». Il guscio resta, ma è solo lo **strato di
base**. Tutto ciò che nel concept sporge, si sovrappone o è un pezzo a sé si fa come **geometria separata e ben
visibile** sopra il guscio, nello stesso `.glb` (come il collo di pelliccia): è questo che dà profondità e carattere
all'outfit. Si decide **prima del 3D**, con l'elenco del passo 1b, e non è facoltativo: un capo consegnato con un
dettaglio di tipo A solo dipinto non è finito.
Vale **da qui in poi**, per i capi nuovi e per ogni versione nuova di un capo: quelli già approvati restano approvati
(outfit `base`; torso `huscarl` v01, che ha fatti solo gli spallacci: le voci ancora dipinte sono nella riga
`dettagli:` del suo `.txt` e vanno in una v02, perché aggiungere pezzi cambia UV e texture).

**Colore sempre da UltraTex (deciso con l'utente il 2026-12-12, tunica v06):** il colore cotto da TRELLIS esce
scurito e a chiazze nere sulle maniche (serviva `--lift`); quello dipinto da UltraTex sulla mesh pulita è fedele al
concept (verde, cintura, fibbia), senza chiazze, in ~2 minuti. Per ogni capo nuovo il flusso è: 0 → 1 → 2 → 3 → 4 →
5.1 (slim) → **4b** → 5.2 e seguenti. Non proporre il colore di TRELLIS come risultato.

**Stato:** provato end-to-end su **tunica, braghe, stivali, fasce/guanti e cuffia** (`--item tunic|trousers|boots|gloves|cap`).
Per un capo nuovo (mantello, cappuccio…) `tools/blender/bake_wear.py` va esteso (sezione "Capi nuovi"), e quello che si scopre va scritto qui, nella stessa chat (regola di
auto-aggiornamento di CLAUDE.md). Se un passo qui sotto non funziona per un capo, non aggirarlo in silenzio:
correggi lo script e la skill.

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
  "No feet" non basta, i piedi nudi escono lo stesso: va bene (vedi braghe al passo 3).
- `data/items/wear/wear_<capo>_<outfit>.tres` (lo fa la parte dati/gioco; qui si collegano `wear_male` e `hides`).
- Blend del corpo: `art/blender/characters/char_body_base_male_v07.blend` (corpo `char_body_base_male_v07_game`,
  `Armature`, metri, braccia in T). I capi `base` sono nati sul corpo v04; sul v07 ci sono arrivati con `refit_wear.py`
  (vedi "Problemi noti"). **Quote sul corpo v04**: tutte le quote fisse di `make_wear` / `fit_wear` / `bake_wear` e i
  `--top`, `--hem`, `--waist`, `--cut-below` dei comandi si scrivono sul corpo v04 (come nei `.txt` dei capi `base`);
  `tools/blender/body_marks.py` (`Z()` altezze, `X()` lungo il braccio in T) le porta sullo stesso punto anatomico del
  corpo aperto, per tratti tra le giunture. Le maniche della scultura si allungano col braccio (`FIT manica … ×1,135`).
  Per un capo nuovo misura quindi le quote sul v04 (o converti all'inverso); spessori e distanze dalla pelle restano in m.
- ComfyUI avviato dall'utente (`server_info` di comfy-mcp prima di tutto).
- Regole dei nomi, slot e rarità: `docs/character.md` → "Outfit: capi, nomi e rarità".

## 1b. Elenco dei dettagli (sempre, prima di TRELLIS)

Guarda il concept del capo **e** quello dell'outfit (fronte e retro) e scrivi l'elenco di tutti i dettagli, ognuno con
il suo tipo. Mostralo all'utente insieme al concept prima di partire col 3D: è il momento in cui si decide cosa darà
profondità al capo.

| Tipo | Cosa ci rientra | Come si fa |
|---|---|---|
| **A. Pezzo in rilievo** | ogni elemento che nel concept è un pezzo a sé appoggiato su un altro, o sporge dalla superficie di circa 1 cm o più, o fa ombra su ciò che ha sotto: spallacci, piastre del petto, scarselle, bracciali, ginocchiere, cintura e fibbia, borse e foderi, colli e bordi di pelliccia, rinforzi di cuoio spessi | **geometria separata** sopra il guscio, con bordo di spessore, scostata dal guscio **quanto nel concept** (misura lo sporto sul concept rispetto alla larghezza del corpo e riportalo in cm; 1,5 cm è il minimo, non il riferimento), pesi quasi rigidi; nello stesso `.glb` → "Pezzi in rilievo" in "Capi nuovi" |
| **B. Bordo tra due strati** | dove uno strato finisce sopra un altro: orlo, polsini, scollo, maglia che esce da sotto la piastra, risvolti | **spessore vero** sul bordo (lo strato sopra più fuori di quello sotto, con la sua costa), non una riga dipinta |
| **C. Rilievo fine** | sotto il centimetro: cuciture, borchie, incisioni, trama della maglia, graffi, pieghe | normal map e colore (bake + UltraTex), come sempre |

Regole:
- Nel dubbio tra A e C, è **A**: dalla camera di gioco conta la sagoma, e nello Zaino il PG si guarda da vicino.
- Ogni pezzo A sta nel capo dello slot che copre quella parte del corpo («Regole dei capi» in `docs/character.md`):
  schinieri e gambali negli stivali, bracciali nelle mani, scarselle e piastre del petto nel torso. Se il concept lo
  disegna su un altro capo (schinieri sulle braghe), si sposta nel capo giusto.
- Ogni voce A ha: nome, dove sta sul corpo, osso o ossa a cui si lega, quanto sporge (stima dal concept), triangoli
  previsti. I triangoli dei pezzi contano nel budget del PG vestito (passo 3): se serve, si tolgono al guscio con
  `--tris` (torso `huscarl` v01: guscio ridotto con `--tris 850`, 1769 triangoli in tutto di cui 248 di spallacci, come
  la tunica `base`). Budget: tabella «Triangoli: guida per slot» qui sotto.

**Triangoli: guida per slot** (decisa con l'utente il 2026-12-13: «attenti alle prestazioni ma senza sacrificare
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
  passo 4.
- Sotto l'elenco, la riga **Limiti**: dove il capo inizia e finisce alle giunture che tocca (avambraccio, vita,
  stinco, collo), letto sul concept, e se rispetta `docs/character.md` → «Regole dei capi». Se no, si corregge il
  concept con `asset-edit` prima del 3D.

Inbox di lavoro: `art/_inbox/wear_<capo>_<outfit>_3d/`. Comandi Blender:
`"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"`; Godot:
`"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe"`. Percorsi
assoluti `Z:/...` per i file passati a Blender.

## 2. TRELLIS.2: scelta della scultura

1. `upload_file` del concept del capo (overwrite), poi per i seed 100 e 200, uno dopo l'altro:
   `python comfy/tools/prep3d.py --image <nome caricato>.png --prefix frostborn-like/wear_<capo>_<outfit>_3d_c<N> --seed <S> --tris 3000 --tex 1024`
   e subito `run_workflow` di comfy-mcp su `comfy/workflows/trellis2_i2m.json` con `wait=False` (non blocca; prep3d
   riscrive lo stesso file). Non `comfy run` da terminale: dopo un login a Comfy Cloud punta al cloud (Problemi noti).
   `job` action=wait (timeout 900: ComfyUI è condiviso).
2. Copia da `Z:\Comfy-Desktop\ComfyUI-Shared\output\frostborn-like\` in inbox come `raw_c<N>.glb` e fai
   l'anteprima di ognuno con `tools/blender/preview_model.py` (`--factory-startup`, percorsi assoluti).
3. Scegli il candidato con orli puliti e forma più fedele al concept (tunica: il c1 aveva l'orlo sfrangiato) e
   dillo all'utente. Questa è solo la scultura: i difetti di mesh non contano, contano sagoma, colori e pieghe.
4. **Versione alta** dello stesso seed, quella che si usa davvero:
   `prep3d.py … --prefix frostborn-like/wear_<capo>_<outfit>_3d_c<N>_hires --seed <S> --tris 60000 --tex 2048`
   → `raw_c<N>_hires.glb` (~12 MB). Pochi minuti se la forma è in cache.

## 3. Mesh pulita + bake (`tools/blender/bake_wear.py`)

```
blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/bake_wear.py -- \
    Z:/…/art/_inbox/wear_<capo>_<outfit>_3d/raw_c<N>_hires.glb Z:/…/art/_inbox/wear_<capo>_<outfit>_3d/wear_<capo>_<outfit>_male_model_cand<N>.glb \
    --name wear_<capo>_<outfit> --lift 1.7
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

**Pezzi in rilievo (voci A del passo 1b)**: si aggiungono qui, **dopo** `press` e **prima** di UV e bake, così UV,
normal map e UltraTex li prendono insieme al resto. Oggi c'è `--pauldrons` (spallacci, log `BAKE spallacci: N
triangoli`); per ogni altro pezzo si aggiunge una funzione in `tools/blender/armor_plates.py` e la sua opzione in
`bake_wear.py` ("Pezzi in rilievo" in "Capi nuovi"). Non rimandarli a dopo l'approvazione: aggiunti dopo, cambiano UV e
texture e il capo va rifatto.

Parametri (default = tunica `base`): `--top 1.56` colmo delle spalle, `--hem 0.72` orlo della scultura,
`--waist 1.02`, `--hips 0.5` peso del bacino all'orlo, `--clearance 0.012`, `--lift 1.0` (tunica: 1.7),
`--tris 1000`, `--rings 8`, `--reach 0.10`, `--tex 1024`, `--item tunic`, `--cut-below 0` (toglie la scultura sotto
quell'altezza). Braghe: `--top` = bordo della vita, `--hem 0` = suola (TRELLIS le fa coi piedi nudi, che danno il
pavimento per la scala), `--waist -1` (niente logica della gonna), `--tris 1300` (con 900 lo sbuffo era a faccette),
`--cut-below 0.30` (via i piedi: sennò il bake mette la loro pelle sotto il polsino).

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
- `BAKE <name>: N triangoli` → tunica 1730. Budget del PG vestito: sotto ~10k tris in tutto (testa ~2000, mani ~2000).

## 4. Controllo in Blender

```
blender.exe --background <…_cand<N>.blend> --python tools/blender/preview_wear.py -- <capo> <hides_csv> <out.png>
```
(`<hides_csv>` = le regioni del corpo che il capo nasconde, es. `torso,upperarm`.) Griglia 3×4: riposo, corsa ×2,
fermo, da davanti/lato/dietro. Controlla, in quest'ordine:
1. **Chiazze** gialle o verdi a "mimetica" → normali prese dalla parete interna (vedi log, passo 3).
2. **Fasce nere** (polsini, scollo) → buchi del bake: rete di sicurezza assente o polsino oltre l'apertura.
3. **Cintura o dettagli a chiazze** su un lato → due superfici coincidenti o rete troppo vicina (Problemi noti).
4. **Pelle che buca** e **gonna strappata** nella corsa → `--clearance`, `--hips`.
5. Sagoma e colore rispetto al concept.
6. **Elenco del passo 1b, voce per voce**: ogni pezzo A si deve distinguere **dalla sagoma** (vista di lato o di 3/4:
   il profilo del capo non è più quello del corpo) e avere il bordo in ombra sullo strato sotto; ogni bordo B deve
   avere la sua costa. Un pezzo A che si vede solo perché è dipinto è da rifare (più scostamento o più spessore). Poi
   lo stesso controllo in Godot al passo 5, con `--views=threequarter,game`: nella vista `game` gli A devono ancora
   cambiare la sagoma. In corsa e nei colpi i pezzi non devono entrare nel guscio né nel corpo.
Guarda anche la normal map (`<name>_normal.png`): deve essere quasi tutta lilla uniforme con pieghe; macchie gialle
e verdi = errore. Controllo rapido: blu medio > 0,9 sui pixel usati.

## 4b. Colore con UltraTex (sempre: dopo lo slim del passo 5.1, prima della prova in gioco)

Si fa sul `_slim.glb` (capo da gioco, 512) e sul `cand<N>.glb` del bake (versione alta, 1024): stessa mesh, stesse UV.
`--lift` nel bake non serve più (il colore di TRELLIS si butta).

Template ComfyUI `3d_ultratex_texture_3d_model` (FLUX.2 Klein base 9B + LoRA UltraTex, in locale, gratis), salvato in
`comfy/workflows/ultratex_texture_mesh.json` (formato UI). Renderizza la mesh in 6 viste (4 attorno + sopra e sotto),
le dipinge come il concept e le cuoce **sulle UV della mesh**: la texture si mette sul capo da gioco senza bake.
Modelli (13 GB, cartelle condivise di ComfyUI): elenco e link nella nota del template; alla prima apertura del
template Comfy Desktop offre il download.

1. `upload_file` del concept del capo (`wear_<capo>_<outfit>_concept_vNN.png`).
2. Copia `comfy/workflows/ultratex_texture_mesh.json` nello scratchpad, poi
   `blender.exe --background --factory-startup --python tools/blender/ultratex_prep_mesh.py -- <capo da gioco.glb> wear_<capo>_<outfit> Z:/Comfy-Desktop/ComfyUI-Shared/input/3d/<nome nuovo>.glb <copia del workflow> <concept.png>`
   → mesh in metri senza materiali e workflow con mesh, concept e camera frontale da +Z sul centro del capo.
3. `validate_workflow` e `run_workflow` (`wait=False`, poi `job wait`): ~2 min sulla 5070. Uscite in
   `output/ultratex/<nome>_albedo_*.png` (4096), `_roughness_`, `_metallic_` e il `.glb` dipinto.
4. Anteprima: `preview_model.py` sul `.glb` dipinto e sulla versione attuale ridotta alla sola mesh del capo (stessa
   inquadratura) → confronto con il concept.
5. Albedo ridotta a 512 JPEG q85 (PIL, LANCZOS), poi
   `blender.exe --background --factory-startup --python tools/blender/ultratex_apply_color.py -- <capo da gioco.glb> wear_<capo>_<outfit> <colore.jpg> <out.glb>`;
   per la versione alta lo stesso su `…_hires.glb` con l'albedo a 1024 PNG. Normal map e ORM restano quelle del capo.
   **Capi con pezzi sovrapposti (lame, fasce, piastre, alette): sempre `--fill-hidden`** (problema noto «Macchie chiare
   sotto i pezzi sovrapposti»); il log `HIDDEN facce coperte N su M` dice quante ne ha riempite.
6. Prova in gioco come al passo 5 (punti 2-5), poi approvazione al passo 6: le mappe UltraTex 4K vanno accanto alla
   versione alta in `art/blender/…` (`wear_<capo>_<outfit>_ultratex_albedo_vNN_4k.png`).

Tinta: UltraTex può saturare troppo (stivali: cuoio s 0,73 contro 0,47 del concept, arancione accanto a guanti e
cintura). Confronta la tinta media (pixel con rosso > blu + 0,12) dell'albedo con quella del concept e correggi in HSV
sull'albedo 4K prima di ridurla (stivali: s ×0,71, v ×0,85); giudica nel viewer con l'outfit intero, non in
`preview_model`.

**Stivali: punta accartocciata** (c'era dalla v01: le dita del corpo in `make_wear`, ~470 vertici in 5 cm). Prima di
UltraTex: `tools/blender/boots_toe_fix.py -- <stivali.glb> <out.glb> <uv_mask.json>` (levigatura + proiezione radiale
sull'inviluppo convesso della punta, 8,5 cm sfumati in 3,5) e `tools/blender/boots_toe_maps.py -- <out.glb>
<uv_mask.json> <out_maps.glb>` (normal map piatta e occlusione uniforme sulla punta, sennò le vecchie grinze tornano).
Stessi due passi sulla versione alta. Poi UltraTex sulla mesh corretta (nome nuovo in `input/3d/`).

Attenzione: la passata di colore dell'outfit (passo 8, `shade_outfit.py` senza `--rough-only`) ricolora verso le
tinte comuni e sovrascriverebbe il colore UltraTex.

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
stivali, che hanno la zona nei `hides`). Poi `LENGTHS ok` di
`blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/wear_lengths.py -- <capo.glb> --slot <slot> [--hides a,b]`
(lunghezze alle giunture, «Regole dei capi»), come `CHECK ok` di `check_character.gd`. `LENGTHS` fallisce anche se
la parte oltre il taglio non è in `wear_part_<zona>`; `CHECK` se guanti o stivali non hanno la zona nei `hides`.
Per slot:
- torso: manica corta (fino a 0,50) o almeno fino a 0,545; oltre il taglio forma libera; poi `split_wear --slot chest`;
- braghe: sotto il taglio (0,435), poi `split_wear --slot legs`;
- guanti, bracciali: partono tra 0,545 e 0,565; `.tres` con `hides` "sleeve_end";
- stivali: cima tra 0,435 e 0,455; `.tres` con `hides` "feet", "leg_end".

Usa `asset-approve` (parte "Modelli 3D") con queste differenze per i vestiti:
- file finale `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb` (il `_slim`); v01 anche se il
  segnaposto aveva lo stesso nome (non era approvato; resta nella storia di git). `.txt` accanto con: origine, seed,
  prompt_id e file grezzi (bassa e alta), comando di finitura con i parametri, risultato (tris, texture, KB, polsini,
  orlo, hides), percorsi della versione alta e della scultura.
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
- Questa skill: ogni problema nuovo e la sua soluzione in "Problemi noti"; per un capo nuovo, la sua riga in
  "Capi nuovi" passa da "piano" a "fatto" con i parametri veri.

## 8. Passata finale dell'outfit (quando tutti i capi sono approvati)

Ogni capo è cotto da solo: sembra appoggiato sugli altri e le tinte non si parlano. `tools/blender/shade_outfit.py`
(deciso con l'utente il 2026-12-11, outfit `base` v02) riparte dalle `_vNN_hires.glb` **senza toccarle**:
1. tutti i capi sul corpo, AO a distanza corta (5 cm) cotta due volte per capo: da solo con la pelle scoperta e con
   gli altri capi; l'ombra che arriva dagli altri capi è tenuta leggera (`CROSS_FLOOR` 0,80);
2. ricolore per materiale (maschere in `masks`) verso le tinte comuni dell'outfit (`PALETTES[<outfit>]`, sRGB HSV,
   decise con l'utente) + sporcizia che cresce verso terra (`DIRT`);
3. AO nel canale R di una texture ORM (G ruvidità): Godot la importa come AO con `ao_light_affect` 0, cioè scurisce
   solo la luce ambiente. Scelta dell'utente dopo la prova A/B: col colore moltiplicato (`--ao-in color`) di giorno è
   uguale, ma in pieno sole sembra dipinto e al buio non cambia.

```
blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/shade_outfit.py -- \
    Z:/…/art/blender/items/wear/<outfit> Z:/…/art/_inbox/wear_outfit_<outfit>_shade [--outfit <outfit>] [--ver v02]
# poi, per ogni capo: slim_model.py <…_v02_hires.glb> <…_v02_slim.glb> --tex 512
```
~1,5 min la prima volta (AO e quote in `_work/`), poi `--compose-only` rifà tinte e intensità in ~20 s. Il log
`SHADE <capo> tinte: <materiale> %…% h…→… s…→… v…→…` dice quanta texture è finita in ogni materiale: se un materiale
prende la parte sbagliata (es. cintura dentro la lana) correggi `masks`. Controllo in Godot con `character_viewer`
(`--outfit=<outfit>` e un capo da solo con `--wear=…`, viste `front,threequarter,back` e `game`), confronto
col prima. Poi approvazione come al passo 6 (vNN nuova), e le icone vanno rifatte dalle `_v02_hires.glb`.
Per un outfit nuovo: aggiungi la sua voce in `PALETTES`, i suoi materiali in `masks` e i suoi `HIDES`.

**Attenzione al corpo:** la passata completa riparte da `--src-ver` (default `v01`), cioè dalle hires dei capi **sul
corpo per cui sono nate** (`base`: v04). Se nel frattempo i capi sono stati portati su un altro corpo con
`refit_wear.py` (`base`: v02 sul v07), la passata completa rifarebbe la forma vecchia: o rifai prima il refit delle
hires v01, o usa una passata solo-texture come quella qui sotto.

**Ruvidità per materiale (canale G della ORM):** `ROUGH` (lana/feltro 0,95, lino 0,90, cuoio 0,62, altro 0,80) e
`LEATHER_WORN` (cuoio più chiaro = consumato = più lucido, fino a −0,12), dalle stesse `masks`. Nella passata completa
è già dentro. Su capi già passati (e già portati sul corpo nuovo) si rifà solo il G:
```
blender.exe --background --factory-startup --python tools/blender/shade_outfit.py -- \
    Z:/…/art/blender/items/wear/<outfit> Z:/…/art/_inbox/wear_outfit_<outfit>_material --rough-only --src-ver v02 --ver v03
```
Le maschere si calcolano sul colore **prima** del ricolore (`--mask-ver v01`, stesse UV): sul colore già ritinto la
tunica risultava per metà cuoio. In Godot il materiale importato deve avere `roughness` 1 con la texture sul canale G.

**Capelli e barba** non passano da `bake_wear.py`: `tools/blender/bake_hair.py` (concept unico su testa-manichino grigia,
allineamento a punti fissi, gusci dalla testa densa tagliati lungo una curva, `skin_stubble.npy` per la pelle). Comandi,
numeri e problemi nella skill `asset-hair`.

## Capi nuovi: come estendere `bake_wear.py`

`--item` sceglie tutto il resto. Per un capo nuovo:
1. `fit_wear.ITEMS[<capo>]`: regioni del corpo sotto il capo (`covered`) e fascia di altezze (`band`) per centro e
   profondità/larghezza; in `fit` l'allineamento proprio (maniche per la tunica, caviglie per le braghe).
2. `fit_wear.cloth_mask`: quali pixel sono stoffa (per `--lift` e per il colore della rete): tunica = verde dominante,
   gli altri = tutti i non neri. Se serve schiarire un capo non verde, decidi qui la maschera.
3. `bake_wear.py`: una funzione `<capo>(make_wear, …)` che restituisce la mesh pulita e i `caps` (dove resta vicino
   alla pelle perché sopra c'è un altro capo), e il ramo in `main`.
4. Rifai girare la tunica (`art/blender/items/wear/base/wear_tunic_base_trellis_v01.glb`, `--lift 1.7`) e controlla
   che il log dia gli stessi numeri (1730 tris, polsini 0,535, 73 vertici senza TRELLIS): così sai di non averla rotta. Piano per i capi
dell'outfit `base` (**da verificare**: aggiorna la riga quando il capo è fatto):

| Capo | Mesh pulita (`make_wear.py`) | Allineamento della scultura | Attenzioni |
|---|---|---|---|
| tunica | `build_tunic` | `--top` spalle, `--hem` orlo, maniche misurate | **fatto** (2026-12-11), hides torso, upperarm |
| braghe | `build_trousers(tris)` (vita 1,085, caviglia 0,14) | `ITEMS["trousers"]` in `fit_wear`: fascia dei fianchi 0,85–1,0 per centro e stretta (×x e ×y), gambe spostate sulle caviglie del corpo (scorrimento dal cavallo alla caviglia) | **fatto** (2026-12-11): `caps` = max 1,5 cm dalla pelle sopra 0,76 (sotto la gonna) e 1,2 cm sotto 0,44 (negli stivali); sotto 0,85 un vertice non prende impatti dall'altra gamba; hides pelvis, thigh, shin |
| stivali | `build_boots(tris)` (suola a z ≥ 0,004, gambale fino a 0,47) | `ITEMS["boots"]`: `legs="shift"`, ogni stivale (lato per segno di x) spostato **intero** in pianta finché il centro del gambale (fascia 0,15–0,35) sta sullo stinco; niente stretta | **fatto** (2026-12-11): `--item boots --top 0.47 --hem 0 --waist -1 --clearance 0.02 --tris 1100 --lift 2.0`, 1650 tris; dopo la pressione la suola torna a 0,004 (la pelle sotto il piede la spingeva giù); `legs_below` 0.85 come le braghe; hides feet |
| fasce/guanti | `build_gloves` (avambraccio da 0,53 a nocche 0,735, pollice fino alla prima piega coi suoi ossi; pesi delle dita e di `thumb03` sulla mano) | `ITEMS["gloves"]` `arms=True` → `_place_gloves`: per lato scala sul palmo (15–30% dal basso) e rotazione su asse avambraccio→mano e pollice; poi la fascia si centra e si stringe sull'avambraccio a 2 cm (`GLOVE_GAP`) sezione per sezione, sfumando verso la mano | **fatto** (2026-12-11): `--item gloves --hem 0.745 --clearance 0.006 --lift 2.0` (`--hem` = taglio della scultura oltre le nocche), niente `caps`, 742 tris; hides vuoto |
| cuffia | `build_cap(hem, slope, tris)` (tutta su `B-head`) | `ITEMS["cap"]`: rigida (`rigid`), scala tra `--top` e `--hem`, stretta sulla testa nella fascia sopra l'orlo, inclinata di `--tilt` | **fatto** (2026-12-11): `--item cap --top 1.77 --hem 1.655 --tilt 8 --waist -1 --lift 1.4 --tris 2400`, 272 tris; `caps` 3 cm e vertici sotto l'orlo riportati sull'orlo; hides `hair` (i capelli spariscono, obbligatorio per lo slot testa) |
| torso d'armatura (`huscarl`) | `build_tunic` (come la tunica) + `armor_plates.pauldrons` | come la tunica; `--cuff`/`--hem-at` a mano (maglia bucata) | **fatto** (2026-12-12, `wear_mail_huscarl` v01): `--cuff 0.655 --hem-at 0.74 --pauldrons --tris 850`, slim `--tex 1024`, UltraTex + `hem_tone.py` + `--orm`; hides torso, upperarm, forearm |
| braghe d'armatura (`huscarl`) | `build_trousers` (come le braghe base) + `armor_plates.leg_plates` | concept **senza piedi** (orlo aperto alle caviglie): `--hem 0.10` (caviglia sul v04) invece di `--hem 0`, niente `--cut-below` | **fatto** (2026-12-12, `wear_trousers_huscarl` v01): `--item trousers --top 1.11 --hem 0.10 --waist -1 --tris 1100 --knees --greaves`, 1914 tris, slim `--tex 1024`, UltraTex + `--orm`; hides pelvis, thigh, shin |
| bracciali e guanti a dita coperte (`huscarl`) | `build_gloves(fingers=True)`: mano intera coi pesi delle dita (a 3 mm sulle dita), niente taglio alle nocche + `armor_plates.arm_plates` | come i guanti; `--hem 0.735` taglia la scultura alle nocche: le dita di TRELLIS non stanno sulle nostre (pose diverse), dopo `press` i vertici delle dita tornano al loro posto (`BAKE dita: N vertici`) e il colore delle dita lo fa UltraTex | **fatto** (2026-12-13, `wear_bracers_huscarl` v01): `--item gloves --hem 0.735 --clearance 0.006 --fingers --bracers`, 2983 tris (bracciale e piastre 892), slim `--tex 1024`, UltraTex + `--orm`; hides hands, sleeve_end (il corpo non ha più le mani da mostrare) |

`--lift` schiarisce i pixel di `cloth_mask`: per i capi non verdi sono tutti i non neri, quindi funziona anche sul
cuoio (stivali: `--lift 2.0`). Per decidere il valore confronta la tinta media della texture cotta con quella del capo
nel concept (pixel con rosso > blu + 0,12 per il cuoio): stivali 0,19 contro 0,42 → ×2.

### Pezzi in rilievo sopra il guscio (voci A e B del passo 1b)

Due strade, a seconda della forma:
- **Lame e piastre che seguono il corpo** (spallacci, bracciali, scarselle, ginocchiere, fasce di cintura): costruite
  da script in `tools/blender/armor_plates.py`, come griglie proiettate sul guscio da un asse (del braccio, della
  gamba, del busto), scostate verso fuori, con un bordo di spessore rivolto verso il corpo e pesi copiati dal guscio e
  livellati sulla lama (si muove quasi rigida). Entrano nella mesh del capo, stesso materiale.
- **Oggetti con una forma loro** (borsa, fodero, fibbia grande, corno, cresta dell'elmo): modello a parte da `asset-3d`
  (TRELLIS come oggetto rigido, budget degli oggetti piccoli), legato a un osso e unito al `.glb` del capo come il
  collo di pelliccia. **Da verificare** alla prima volta: scrivi qui comandi e numeri.

Per un pezzo nuovo da script: costanti in testa (dove inizia e finisce, scostamento dal guscio, arco, griglia), una
funzione `<pezzo>(obj)` che restituisce i triangoli aggiunti, opzione `--<pezzo>` in `bake_wear.py` chiamata dopo
`press`. Scostamento e spessore si leggono dal concept, non al minimo. Gli spallacci `huscarl` v01 (1,6 cm la lama
vicina, 2,8 quella sopra) da vicino si leggono, ma sono più piccoli di quelli del concept e nella vista `game` non
cambiano la sagoma: per i prossimi pezzi parti dallo sporto del concept e controlla nella vista `game`.

| Pezzo | Come | Stato |
|---|---|---|
| spallacci | `--pauldrons`: due lame per lato (spalla, poi braccio più fuori e sovrapposta), `LAMES`, griglia 4×6, bordo 1,2 cm, +248 tris | **fatto**: torso `huscarl` v01, approvato il 2026-12-12 (da rifinire: lama vicino al collo un po' alzata in corsa) |
| piastra del petto, scarselle | lame sul busto e sulla gonna, legate a petto e bacino/cosce | piano |
| ginocchiere, schinieri | `--knees --greaves` (`armor_plates.leg_plates`): lame davanti alla gamba sull'asse ginocchio→caviglia (davanti = -y), scostate ai bordi (`off`) più una cupola al centro (`dome`); ginocchiera a contorno tondo 5×5, 2,4 cm ai bordi + 2,4 di cupola, pesi `KNEE_FLAT` 0,3 (0,6 la staccava dal ginocchio in corsa); schiniere 5×6, ±60° (a ±75° dietro sporgevano alette), da sotto la ginocchiera a ~0,13 m, quasi rigido sullo stinco | **fatto**: braghe `huscarl` v01, approvate il 2026-12-12, 128 + 152 tris (schinieri solo davanti) |
| bracciali, piastre delle dita | `--bracers` (`armor_plates.arm_plates(obj, fingers)`): lama sulla metà bassa dell'avambraccio (`BRACER_LAME`, davanti = +z, il dorso in T), bordo all'inizio (`BRACER_RIM`), piastra del dorso dal polso alle nocche (`HAND_PLATE`); con `--fingers` una piastra per falange (`FINGER_PLATE`, frazioni dell'osso; dita 01–03, pollice 02–03), rigida sul suo osso (`bone=`) | superato dalla mesh di base (riga sotto); v01 dei bracciali `huscarl`, approvati il 2026-12-13, 892 tris in tutto; piastre delle dita basse (da vicino si leggono poco) |
| bracciali, guanti d'arme (**da usare**) | **mesh di base** `tools/blender/gauntlet_base.py` (non `bake_wear`): sottoguanto dalla mano del corpo, polsino rigido a ≥ 1 cm dalla pelle, orlo arrotolato, lama diagonale con aletta, fascia del polso, piastra del dorso a campana, una piastra per falange, rivetti; UltraTex sulla coppia in piedi (`tools/blender/ultratex_pair.py`), poi `ultratex_apply_color.py --orm … --metal-gain 0.6 --rough-floor 0.35 --normal-from-color 2`. Forme nuove = costanti in testa allo script | **fatto**: bracciali `huscarl` v03, approvati il 2026-12-13 (2.938 tris) |
| cintura e fibbia | fascia con spessore vero, scostata dal guscio (**non** a filo né a 4 mm: Problemi noti, "Cintura a chiazze") + fibbia | piano |
| orli, polsini, scollo (B) | costa di spessore sul bordo del guscio | piano |

### Pelliccia: guscio + carte di ciuffi (fatto: collo di pelliccia `base`, tunica v04, 2026-12-11)
1. Atlante dei ciuffi: `blender.exe --background --factory-startup --python tools/blender/make_fur_tufts.py -- <atlante.png>`
   (4 ciuffi da veri peli, 1024×512 RGBA, radice in alto; toni in `RAMP`/`TONES`). Si tiene in `art/blender/items/wear/<outfit>/`.
2. Collo: `blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/make_collar.py
   -- <tunica>_hires.glb <out.glb> --tufts <atlante.png>`: guscio sul corpo sopra la tunica (tono medio del pelo) + carte in
   `CARD_ROWS` (una fila verso il collo, l'ultima ricade sulla tunica), più un bordo che sale attorno al collo (`RISE_*`:
   senza, tra barba e pelo restava pelle scoperta e il collo «sembra fatto per nulla»; cima sotto nuca e mento, verso la
   cima pesa su `B-neck`), pesi del guscio sotto, normali del guscio,
   materiale delle carte con alpha a ritaglio e due lati (glTF `MASK`). L'atlante resta PNG (non passare da
   `slim_model.py`, il JPEG perde l'alpha).
3. Il collo fa parte della tunica: nuova versione della tunica = Armature + tunica da gioco + collo in un solo `.glb`
   (vedi `wear_tunic_base_male_model_v04.txt`); la versione alta per l'icona = tunica hires + collo.
4. Prova nel viewer con un `.tres` di prova che punta al `.glb` (via prima di ogni commit): fermo, corsa, piccone, testa.

## Problemi noti

Tutti dalla tunica `base` (2026-12-11). Causa → soluzione, già nello script salvo dove detto.

- **Piedi nudi sotto le suole, pelle che esce da braghe e tunica, corpo «vecchio» sotto i capi** (2026-12-11): non è
  la mesh. L'editor Godot, aperto mentre i `.tres` venivano scritti da fuori, li ha risalvati con la sua copia in
  memoria: spariti `hides` dai capi, profilo del corpo tornato al v04, misure dei colpi vecchie. Controlla
  `git diff` di `data/items/wear/` e di `char_body_base_male_profile.tres`; ripristina e fai ricaricare il progetto
  (regola in `CLAUDE.md` → "Editor Godot aperto").
- **Al centro delle braghe un pezzo «non si muove col resto», schegge al cavallo e sul sedere** (2026-12-11): la
  stoffa gonfiata di una gamba sconfina nell'altra (braghe `base`: 201 vertici, fino a 10,5 cm) e il solco dei glutei
  resta nel capo. Ora lo fa da solo `bake_wear.py --item trousers` dopo il bake (`separate_legs.py`: comprime
  l'interno gamba dalla sua parte tenendo la curva, perché schiacciarlo su un piano dava gambe «segate», e leviga
  cavallo, sedere e patta; il bake si ferma se restano vertici oltre la mezzeria). `refit_wear.py` misura e avvisa
  (`REFIT … gambe incrociate`): in quel caso, o su un glb già fatto, lancia
  `blender.exe --background --factory-startup --python tools/blender/separate_legs.py -- <capo.glb>` (`--check` solo
  per misurare: deve dare `0 vertici oltre la mezzeria`). Un capo nuovo con le gambe (calze, gambali) va aggiunto alla
  riga `if a.item == "trousers"` di `bake_wear.main`. Controlla sempre a corpo nascosto (`--body=hidden`) in corsa e
  nel colpo di piccone, fronte e retro.
- **Il corpo si vede sotto i capi** (2026-12-11, corpo v08): le mesh devono chiamarsi `body_<regione>` esatte; se nel
  `.blend` restano le parti di un export precedente, le nuove uscivano `body_feet.001` e `CharacterModel.set_wear` non
  le trovava. `split_body.split` ora toglie le vecchie prima di dividere. L'altra causa è `hides` vuoto nel `.tres`
  del capo. Tutte e due le prende `tools/godot/check_character.gd` (deve dare `CHECK ok`): lancialo a fine capo e a
  fine corpo. Slot → parti obbligatorie: torso → `torso`; gambe → `pelvis`, `thigh`, `shin`; piedi → `feet`.
- **Il corpo cambia forma o proporzioni** (stessa mesh MPFB, es. v04 → v07): non rifare i capi da TRELLIS. Si portano
  sul corpo nuovo con `tools/blender/refit_wear.py` (Surface Deform dal corpo vecchio al nuovo, stesso scheletro del
  file aperto; UV, texture, ORM e pesi restano), sia i `.glb` di `assets/` sia le `_hires.glb` (con `--png`). Poi
  import di Godot e controllo nel viewer (fermo, corsa, colpi). Fatto il 2026-12-11 per i 5 capi `base` (v04 → v07).
  Verifica: rifatti da TRELLIS sul v07 con gli stessi comandi, scarto mediano dai trasferiti 1-5 mm. Il primo
  trasferimento portava la suola degli stivali fino a 5 cm sotto terra (piede v07 più basso): ora `refit_wear` riporta a
  4 mm da terra tutto ciò che sta sotto, come `bake_wear`.

- **TRELLIS usato direttamente come mesh**: interno nero sotto l'orlo, chiazze scure a scalini (ombra su sé stesso e
  faccette dei bozzi), orli a denti a 2000 tris → per questo il metodo mesh pulita + bake. Non tornare indietro.
- **Crepe chiare su tutto il capo** dopo l'adattamento: TRELLIS divide i vertici lungo le cuciture UV e spingendoli
  si staccano → saldatura (`remove_doubles`) in `fit`.
- **Capo scuro e lucido**: TRELLIS stima il metallo dalla texture → metallo 0 in `fit`.
- **Verde quasi nero in gioco**: TRELLIS scurisce i colori del concept → `--lift 1.7` (solo stoffa verde).
- **Maniche al contrario** (braccia ruotate verso l'alto): segno della rotazione. Ora la rotazione è
  `rotation_difference` tra direzione dell'osso e asse misurato della manica: niente segni a mano.
- **Retro delle maniche scoperto** (fasce nere dietro ai polsini): TRELLIS fa le maniche giù ~28° **e avanti**
  ~11°; correggendo solo il "giù" la scultura restava davanti al braccio → direzione piena.
- **Manichino di TRELLIS più piatto del PG**: profondità del petto scalata (`FIT profondità ×1.2`).
- **Orli frastagliati spingendo fuori dalla pelle**: spinta levigata sulla mesh, poi quella netta.
- **Normal map a chiazze gialle/verdi** ("mimetica"): il bake prendeva la parete interna → `drop_inner_wall`. Il test
  "lungo la normale incontro ancora il capo" è **sbagliato** (dalla parete interna si vede l'altro lato della cavità):
  usare "rivolta verso la pelle", con la sola pelle del braccio per le maniche.
- **Fasce nere ai polsini**: l'apertura della manica di TRELLIS è obliqua (tunica: da 0,39 a 0,57 m); tagliando al
  5° percentile la manica diventava cortissima → polsino a metà apertura + **rete di sicurezza** (copia della mesh
  pulita col colore medio e normali piatte) dove TRELLIS manca.
- **Cintura a chiazze dietro, due volte, per due cause diverse:**
  1. la fascia separata della cintura e la tunica sotto erano premute sulla stessa superficie (coincidenti); alzare
     la fascia di 4 mm la faceva galleggiare verde → **niente fascia separata**, colore e rilievo dal bake;
  2. con la rete a 5 mm: Blender in "selected to active" prende l'impatto **più vicino alla superficie**, non il
     primo, e la rete batteva la cintura → **rete a 25 mm**.
  Per capire quale delle due: rifai il bake senza la rete (se la cintura torna intera è la rete).
- **Gonna strappata davanti nella corsa**: il peso saltava da una coscia all'altra → quota del bacino (`--hips`)
  e pesi levigati lungo la mesh sotto la vita.
- **Nome `wear_<…>.001`** nel glb: la scultura nella scena aveva lo stesso nome → rinomina dopo averla tolta.
- **Texture estratte da Godot dei candidati vecchi** accanto al glb (`_Image_0/1/2.jpg`): cancellarle.
- **Prove automatiche nel sandbox**: in headless `Input.action_press` non muove il PG (resta a ~0,6 m): per provare
  una funzione chiamala direttamente (es. `_surface_at`); il movimento lo prova l'utente.
- **Zone in ombra quasi nere in gioco** anche col capo giusto: luce ambiente bassa della scena, non è un problema
  del capo (da guardare a parte).
- **Braghe enormi e a faccette** (sbuffo a 11 cm dalla pelle): la scultura di TRELLIS era larga 1,5× i nostri
  fianchi e `fit` allargava soltanto → per le braghe si stringe anche (`FIT larghezza`).
- **Fascia rossastra sotto il polsino delle braghe**: TRELLIS fa i piedi nudi e il bake ne prendeva la pelle →
  `--cut-below 0.30`; lì il colore viene dalla rete (colore medio della stoffa).
- **Telo tra le gambe fino al polpaccio**: l'interno coscia guardava l'altra gamba e la pressione prendeva la sua
  stoffa → sotto 0,85 m niente impatti dall'altra parte (`press(..., legs_below)`). Da dietro lo sbuffo sopra il
  ginocchio si tocca ancora tra le gambe: è normale per braghe larghe, approvato.
- **Capi uno sopra l'altro**: braghe sotto la gonna della tunica e dentro gli stivali le bucavano → `caps` (distanza
  massima dalla pelle dove un altro capo copre). Il lavoro "vero" dello sbuffo sta solo nella fascia che si vede.
- **Per misurare dove il capo si allontana dalla pelle**: distanza dalla pelle per fasce di 10 cm sui vertici del
  capo (find_nearest sul BVH delle regioni coperte); è il modo più rapido per capire se un difetto è forma o bake.
- **Cuoio degli stivali quasi nero** (tinta media 0,19 contro 0,42 del concept): TRELLIS scurisce anche il cuoio →
  `--lift 2.0` sui capi non verdi (vedi "Capi nuovi").
- **Seconda TRELLIS fallita per memoria GPU** (`torch.OutOfMemoryError` in `VaeDecodeTextureTrellis`, mesh da 45M
  facce) con altre sessioni sulla GPU: se il primo candidato è già fedele al concept chiedi all'utente se basta quello
  (stivali: sì) invece di rifarla.
- **Pelliccia: TRELLIS non ce la fa** (collo di pelliccia `base`, 2026-12-11): il concept a ciuffi sfrangiati fa
  `torch.OutOfMemoryError` in `VaeDecodeShapeTrellis` (14 GB allocati su 12) e con l'upsample a 1024 invece di 1536
  dopo 7 minuti non aveva ancora finito. Ogni ciuffo diventa geometria. Per i capi di pelliccia niente TRELLIS: vedi
  "Pelliccia: guscio + carte di ciuffi" in "Capi nuovi".
- **Pelo in una texture tileabile (AI) sul guscio**: scartato dall'utente, «per niente naturale». Il pelo va fatto con le
  carte di ciuffi resi da peli veri (`make_fur_tufts.py`).
- **Ciuffi scuri sulle punte + guscio scuro** → in Godot il collo sembrava fatto di scaglie, con buchi neri tra i ciuffi
  (in Blender non si vedeva). Punte poco più scure del corpo, guscio del tono medio del pelo, carte strette e ruotate a
  caso (±18°): giudica sempre negli screenshot del viewer, non nell'anteprima di Blender.
- **`.import` copiato senza `path`/`dest_files`** → «Failed loading resource» sul `.glb` anche dopo l'import. Cancella
  il `.import` e i file in `.godot/imported/`, fai generare il `.import` a Godot con `--import`, poi aggiungi il
  `_subresources` col `bone_map` (come negli altri capi) e reimporta.
- **«material is null» (4 righe) nel viewer** quando si cambia un capo già indossato nello stesso slot (anche coi capi
  approvati): difetto del cambio capo, non del modello. Per giudicare un capo nuovo, indossalo direttamente.
- **Job TRELLIS "cancelled" senza errore** e nessun file in output: ComfyUI è stato fermato o riavviato (dopo,
  `comfy run` dà `server_not_running`). Chiedi all'utente di riavviarlo da Comfy Desktop; appena acceso la porta 8188
  può non rispondere ancora per qualche secondo (`Get-NetTCPConnection -State Listen` per vederla), poi rimetti in coda.
- **Screenshot di `shot_wear.gd`**: `SHOT_OUT=<dir>/shot` scrive `<dir>/shot_a.png` (è un prefisso, non una cartella).
- **Fascia dei guanti a tinta unita** (bake senza scultura, 155 vertici su 493): TRELLIS fa il polso piegato e la fascia, piazzata
  scalando sul palmo, restava 4 cm sotto l'avambraccio. Stringerla soltanto non basta: va **centrata** sulla pelle sezione per
  sezione (`_place_gloves`), poi i vertici senza scultura scendono a ~50, solo ai bordi delle nocche.
- **Fascia del guanto e manica della tunica che si incrociano**: la fascia partiva a 0,50, dentro la manica (orlo 0,535) →
  parte a 0,53. Misura la distanza dalla pelle dei due capi per fasce di x (`find_nearest`) prima di guardare le immagini.
- **"Buchi" nelle viste ravvicinate in Blender**: nel blend del corpo ci sono altri corpi nascosti (v02, v03, `HumanM_BodyMesh`…)
  che il render mostra lo stesso → nelle viste di controllo tieni visibili solo `char_body_base_male_v07_game` e `wear_*`.
- Il log `BAKE senza TRELLIS per zona` usa nomi di zona della tunica: per gli altri capi conta solo il totale.
- **Cuffia: punte sotto l'orlo alle tempie** (la pressione prendeva un impatto lontano lungo la normale obliqua
  dell'orlo) → per `--item cap` `caps` = max 3 cm dalla pelle ovunque e i vertici sotto la linea dell'orlo inclinato
  (`--hem`, `--tilt`) tornano sull'orlo (`BAKE cuffia: N vertici riportati sull'orlo`).
- **Cuffia a 272 tris anche con `--tris` alto**: la mesh pulita non può avere più facce della testa del corpo da gioco
  sopra l'orlo; il dettaglio arriva dalla normal map.
- `python -c` su più righe in Git Bash fallisce: `python - <<'EOF' … EOF`.
- **Texture cambiata in Blender ma glb esportato con quella vecchia** (ORM v03, 2026-12-11): un'immagine importata da
  un glb è impacchettata e l'export riusa quei byte anche dopo `pixels[:] = …` e `save()` → salva il PNG, ricaricalo con
  `bpy.data.images.load`, `pack()` e `user_remap` sulla vecchia (`shade_outfit.rough_only`). Controllo: leggi il canale
  dalla texture estratta da Godot (`…_orm.jpg`), non dal PNG salvato.
- **Passata finale (`shade_outfit.py`), braghe da sole scure sopra e sotto**: l'AO con tutti i capi metteva l'ombra
  della tunica e degli stivali anche quando non ci sono → AO divisa (capo su sé stesso forte, dagli altri capi leggera).
  Il davanti scuro negli scatti del viewer è il lato in ombra rispetto al sole, non l'AO: confronta col retro.
- **Texture estratta da Godot col nome sbagliato** (`…_cap_color.jpg` invece di `…_wear_cap_base_color.jpg`): l'export
  glTF prende il nome dell'immagine dal file, non da `image.name` → il PNG si chiama `wear_<capo>_<outfit>_color.png`.
- **`STATS` di `slim_model.py` con 80 triangoli in più** rispetto al log del bake: è la forma d'osso (Icosphere) che
  Blender importa; il glb ha la stessa mesh.
- **UltraTex: 5 viste su 6 vuote** (tunica, 2026-12-12): la mesh era uscita in **centimetri** (scheletro con scala
  0,01; togliendo il genitore senza applicarla) e la camera, in metri, mirava nel vuoto. `ultratex_prep_mesh.py`
  applica la scala ai vertici; il log `SIZE` deve dare misure in metri (tunica 1,16 × 0,37 × 0,83).
- **UltraTex: senza camera nessuna vista**: da riga di comando il `viewport_state` di Load 3D (Advanced) è vuoto e
  `Create Camera Orbit` non ha la prima camera. Lo script la scrive nel `viewport_state` (`camera_info`).
- **UltraTex: stesso risultato di prima** dopo aver cambiato la mesh: ComfyUI tiene in cache per nome di file. Ogni
  prova con un nome nuovo in `input/3d/`.
- **UltraTex: job «completed» senza file in `output/ultratex/`** (2026-12-12, braghe huscarl): a
  `ultratex_prep_mesh.py` era stato passato il percorso completo del concept; ComfyUI scarta tutte le uscite
  (`Invalid image file` in `get_logs`) e il job finisce lo stesso in un secondo. L'ultimo argomento è il **nome** del file
  caricato con `upload_file` (es. `wear_trousers_huscarl_concept_v01.png`).
- **UltraTex: licenza** di FLUX.2 Klein 9B non commerciale: prima di un rilascio a pagamento va verificato l'uso delle
  immagini generate (Klein 4B dei concept non ha il vincolo).

- **Cotta di maglia: `IndexError` in `tunic` su `cuffs`** (2026-12-12, torso huscarl): TRELLIS fa maniche e gonna di
  maglia piene di buchi, le aperture non si trovano (le maniche diventano un unico bordo lungo 20 m). Si passano a mano:
  `--cuff 0.60` (polsini al polso, quota sul v04) e `--hem-at 0.74` (orlo a metà coscia). Il bake sulle maniche viene
  grigio piatto: il colore della maglia lo mette UltraTex.
- **Buco al polso con le maniche lunghe** (2026-12-12, torso huscarl): se il capo nasconde `forearm`, la manica deve
  arrivare fin dove finisce l'avambraccio del corpo (v08 in T: avambraccio fino a x 0,722, mano da 0,683). Con
  `--cuff 0.60` finiva a 0,664 e tra manica e mano si vedeva attraverso; con `--cuff 0.655` arriva a 0,722.
- **Orlo schiarito da UltraTex** (torso huscarl: frangia biancastra in fondo alla gonna): sull'albedo 4K, prima di
  ridurla, `tools/blender/hem_tone.py -- <capo.glb> <oggetto> <albedo.png> <out.png> [--band 0.04]` porta la fascia
  dell'orlo a media e contrasto della fascia sopra.
- **Capi di metallo opachi**: `ultratex_apply_color.py … --orm <roughness.png> <metallic.png> --metal-gain 1.2
  --rough-floor 0.35` (mappe UltraTex 4K) aggiunge l'ORM. Con `--metal-gain 2` e senza `--rough-floor` il metallo
  sembrava bagnato.
- **Armature: piastre piatte e dettagli impastati** (2026-12-12, torso huscarl; da qui la regola dei pezzi in rilievo,
  passo 1b). Il guscio nasce dalla pelle e non ha piastre che sporgono; a 512 con le UV di smart_project (36% della texture) restavano ~2,5 px/cm. Ora `bake_wear`
  reimpacchetta le UV (`pack_islands` CONCAVE, 63%) e per i capi rari si fa lo slim a `--tex 1024` (~6 px/cm).
  `--pauldrons` aggiunge spallacci rigidi a due lame (`tools/blender/armor_plates.py`: griglie proiettate dall'asse del
  braccio sul guscio, bordo di spessore, pesi livellati) dopo `press` e prima di UV e bake: UltraTex li dipinge col
  resto. Griglia 4×6: +248 triangoli (5×8 ne faceva 400); con `--tris 850` il torso huscarl sta a 1769 come la
  tunica base. L'ORM di `--orm` si salva in JPEG (impacchettata finiva PNG nel .glb: 1,2 MB su 1,74).
- **Guanti dalla scultura di TRELLIS usata direttamente** (2026-12-12, bracciali `huscarl`): la versione alta ridotta si rompe in schegge, quella bassa si accartoccia stretta sul braccio, senza stringerla non sta allineata. Le dita coperte si fanno dal corpo (`--fingers`), con le piastre come pezzi rigidi.
- **Guanti che partono 1 mm oltre il taglio della manica** (`LENGTHS … parte a 0.566`): la mesh dei guanti si taglia a `X(0.53)` del v04, che sul v07 cade al limite della finestra 0,545–0,565. Bracciali v01: primo anello spostato di 1,2 cm verso il gomito sul glb finito (sfumato su 2,5 cm, UV invariate). Per il prossimo guanto conviene tagliare a `X(0.52)` in `build_gloves`.
- **`comfy run` va sul cloud** (2026-12-12): dopo un `auth_login` a Comfy Cloud il `comfy run` da terminale manda il
  workflow al cloud (`"where": "cloud"`, lì i modelli TRELLIS non ci sono e fallisce in validazione; potrebbe anche
  spendere crediti). Si lancia sempre con `run_workflow` di comfy-mcp, che punta a `127.0.0.1:8188`.

- **Un capo esce da quello sopra (manica dal guanto, braghe dallo stivale)** (2026-12-12): non si stringe il capo
  sotto per farlo stare dentro (la cotta `huscarl` stretta a 6 mm sotto i guanti `base` a mani nude sembrava «a
  calza»). La parte coperta si mette in `wear_part_<zona>` con `split_wear.py` e il capo sopra la spegne (`hides`);
  basta che rispetti le lunghezze delle «Regole dei capi».

- **Pelle che esce dall'orlo di un polsino rigido** (2026-12-13, guanto d'arme sulla base): non erano i pesi (pelle e
  polsino tutti su `B-forearm`) ma la forma. Il polsino era un'ellisse grande quanto il riquadro della sezione del
  braccio: l'ellisse sta dentro il riquadro, la pelle no, e sulle diagonali usciva. Ora ogni vertice dell'anello sta
  ad almeno `MIN_CLEAR` (1 cm) dalla pelle nella sua direzione. Controllo numerico: raggio dall'asse dell'avambraccio
  per ogni vertice della pelle sotto il polsino contro la parete (0 vertici fuori).
- **Polsino a zig-zag** (stesso capo): profilo preso stazione per stazione dalla sezione del corpo, che è rumorosa
  (polso, pollice). Centro e raggi si levigano con una retta sulle stazioni; la parete interna va fatta anello per
  anello (dritta tra il primo e l'ultimo sbucava dove il polsino si stringe).

- **Macchie chiare sotto i pezzi sovrapposti** (2026-12-13, bracciali `huscarl` v03 con la tunica): UltraTex dipinge
  solo ciò che vede dalle sue 6 viste; sotto lame, alette e fasce lascia strisce chiare a caso, che si intravedono
  dove il pezzo sopra si stacca (sotto l'aletta, al bordo delle lame). `ultratex_apply_color.py --fill-hidden`: le
  facce che lungo la normale incontrano un altro pezzo entro 3 cm prendono la tinta scura delle parti viste (come in
  ombra). Controllo: facce col colore molto più chiaro della media (v03: da 31 a 8).

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
