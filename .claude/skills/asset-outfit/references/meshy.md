# Metodo Meshy: capo disegnato sul corpo, modello da Meshy

Due percorsi, provati end-to-end: **capo intero** (torso `huscarl` v04/v05, braghe `huscarl` v03, stivali `huscarl` v01)
e **pezzo rigido su un osso** (elmo `huscarl` v02, cappuccio `berserker` v01, «Pezzo rigido» in fondo). I passi hanno
i numeri di `SKILL.md` (2 concept, 3 modello, 4 colore, 5 finitura). Storia delle prove, numeri e scarti:
`docs/meshy.md`. Il metodo lo sceglie l'utente ogni volta: `SKILL.md`, passo 1.

L'idea: il concept si disegna **sopra il render del nostro corpo**, senza che la figura si muova. Così il modello di
Meshy nasce della misura del PG: basta una scala e uno spostamento, i pesi si copiano dalla pelle. Niente scultura
premuta, niente pezzi cercati uno per uno (i due modi provati prima, che rovinavano Meshy o non convergevano).

## Crediti (regola dell'utente, sempre)

Prima di ogni chiamata a pagamento: input (immagini), parametri e costo, e si aspetta l'ok. Mai rigenerare senza aver
capito cosa è andato storto; mai un `request_id` nuovo per una generazione dall'esito incerto. Costi: capo intero **25 crediti**
(20 multi-vista meshy-7.5 senza texture + 5 remesh della mesh da gioco, passo 3c: di default dal 2026-12-14);
pezzo rigido **5** (smart topology da una vista); pezzo profondo **20** (due viste). Tutto il resto è gratis (Klein,
UltraTex, Blender). Saldo: `get_balance`, da mettere nella domanda del passo 1.

## Capo intero

Cartella di lavoro: `art/_inbox/wear_<capo>_<outfit>_meshy/` (sotto: `views/` per le immagini). `<B>` = Blender,
`<G>` = Godot console (percorsi in `SKILL.md`). Per i comandi di Klein: `asset-edit` (`upload_file`, `prep.py edit`,
`run_workflow`, `fetch_outputs`); ComfyUI deve essere acceso.

**2a. Render del corpo** (2 comandi, ~20 s):
```
<B> --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/body_views.py -- <dir>/views
<B> --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/body_views.py -- <dir>/views --no-arms
```
→ `body_front.png`, `body_back.png`, `body_side_noarms.png`, `body_views.txt` (scala, centro, polsi in pixel).
**Braghe**: usa i render `--no-arms` per tutte e tre le viste (`body_front_noarms.png`, …): le braccia non servono e Klein non aggiunge maniche.

**2b. Vestire il corpo** (Klein edit, una vista per volta, ~6 s l'una). Tre prompt in `views/edit_dress_<vista>.txt`:
la descrizione del capo è quella del concept approvato (frasi di `art/style-guide.md`), dentro queste cornici:
- **davanti**: «Put on this grey mannequin, as if it were a clothing layer painted directly onto the existing figure,
  <capo>. The mannequin must not move or change at all: the head stays exactly where it is with the same size, the
  arms stay exactly at the same height and length, the hands, legs and feet stay exactly in the same place, the whole
  figure keeps the same height and fills the frame exactly as now. Same orthographic view, same lighting, same plain
  light grey background.»
- **dietro**: «This grey mannequin is seen from behind. Put on it, seen from the back, as if it were … <capo visto da
  dietro>» + stessa frase finale. Dire cosa c'è dietro (schienale fino alla cintura, niente fibbia) e, per una gonna,
  «hangs straight … as one closed wide tube around both thighs, like a short tunic, not split between the legs and
  not shaped like shorts».
- **lato**, sul render **senza braccia**: «This armless grey mannequin is seen exactly from its left side, in profile.
  Put on it, seen from the side, …» con le maniche come «only a short round sleeve opening seen end-on at the
  shoulder, no arms» + frase finale con «it stays armless» al posto delle braccia. Nella descrizione del lato **non**
  copiare le frasi delle maniche lunghe («long sleeves reaching the wrists», polsini): Klein disegna un braccio intero
  che pende lungo il fianco (busto `seidr`, 3 seed su 3).
**Prompt corti e solo in positivo** (braghe `huscarl`): ogni divieto («no greaves», «no belt», «no plates on the shins») fa comparire proprio quella cosa e spostare la figura; descrivi cosa si vede («from behind only the plain quilted cloth is visible … the torso stays bare grey skin and the feet stay bare»). Prompt usati: `art/blender/items/wear/huscarl/wear_trousers_huscarl_v03_meshy_views/edit_*.txt`.
Controllo (obbligatorio, gratis): sovrapponi ogni vestito al suo render; mani e piedi devono coincidere al pixel
(la testa può salire di qualche cm: si toglie). Se la figura si sposta, cambia seed prima di cambiare prompt.
Prompt usati per il torso `huscarl`: `art/blender/items/wear/huscarl/wear_mail_huscarl_v04_meshy_views/edit_*_lock.txt`.

**2c. Togliere il corpo** (Klein edit sulle tre immagini vestite, stesso prompt `views/edit_ghost.txt`):
«Remove the grey mannequin completely: erase the bald grey head, the neck, both grey hands and both grey legs and
feet, and fill those areas with the same plain light grey as the rest of the background. Keep only the armor, worn by
an invisible mannequin so it keeps its full 3D volume; the chainmail skirt stays closed and continuous, with no hole
and no dark gap. Keep everything else exactly the same: same armor pieces, same shape, size and position, same
sleeves, same colors, same lighting, same orthographic view and same plain light grey background.»
Salva come `ghost_front.png`, `ghost_back.png`, `ghost_side.png`, poi:
```
python tools/meshy/clean_views.py <dir>/views <dir>/views/body_views.txt
```
→ `meshy_front/back/side.png` (mani tolte oltre i polsini) e `meshy_inputs_sheet.png`: **mostralo all'utente**.
**Braghe**: Klein lascia i monconi dei piedi (e davanti un'ombra a terra): riempi col fondo le righe sotto l'orlo (riga più bassa con più di 20 pixel scuri, luminanza < 95) prima di mandarle. Per il 3b, se la vista davanti ha il fondo sfumato (righe `VIEW` con `y` vicino a 0), salvane una copia col fondo uniformato (pixel a meno di 75 dal fondo = fondo) e passa quella a `meshy_fit_simple.py`: l'ingombro si legge con soglia 40 e il rumore falsa cima e larghezza. Le
righe `VIEW` danno l'ingombro: davanti e dietro devono avere la stessa larghezza (maniche).

**3a. Meshy** (20 crediti, ok dell'utente): per ogni immagine `create_upload` (purpose image, png, byte esatti con
`wc -c`) e PUT con `curl --fail -X PUT -T <file> -H "Content-Type: image/png" -H "If-None-Match: *" "<upload_url>"`;
poi `multi_image_to_3d` con `image_upload_ids` [davanti, dietro, lato], `ai_model` meshy-7.5, `should_texture`
false, `should_remesh` false, `request_id` nuovo (es. `<capo>-<outfit>-locked-001`); `get_task` con `wait_seconds` 45;
`download_model` glb → `comfy/output/meshy/<capo>_<outfit>_locked.glb`.

**3b. Sul corpo** (~1 min, GPU):
```
<B> --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/meshy_fit_simple.py -- \
    comfy/output/meshy/<…>.glb <dir>/views/meshy_front.png <dir>/views/meshy_side.png <dir>/views/body_views.txt \
    <dir>/<c>.glb --name wear_<capo>_<outfit> [--tris 5000] [--tex 1024] [--slot chest|legs]
```
`--slot legs` (braghe, `--tris 2850`: col taglio si arriva a 3.000): salta collarino, orlo, maniche, spallacci e gonna; toglie i tappi alla vita e alle caviglie; allunga la parte sotto il ginocchio fino alla caviglia (le braghe nascondono lo stinco: Meshy le fermava 3 cm sopra e `WEAR` dava «finisce sopra la caviglia»). I pesi della pelle tra le gambe vanno bene così (corsa nel viewer senza buchi).
Cosa fa (righe `SIMPLE` nel log): scala uniforme e spostamento dall'ingombro delle viste; pelle che buca spinta fuori
a 1,2 cm (gonna 2 cm); collarino al più 3 cm sopra la base del collo; gonna accorciata fino alla linea dell'orlo
(`wear_rules.HEM`); tappi di Meshy tolti (pavimento della gonna, polsi, collo); riduzione a scalini con levigatura;
maniche al più 3 cm dal braccio; pesi copiati dalla pelle; spallacci rigidi interi (0,65 braccio, 0,35 spalla, bordo
sfumato); gonna col
peso al bacino; UV e normali cotte dalla versione alta; colore grigio su immagine. Uscite: `<c>.glb`, `.blend`,
`_normal.png`, `_color.png`. Controllo veloce:
```
<B> --background <dir>/<c>.blend --python tools/blender/pose_check.py -- wear_<capo>_<outfit> <dir>/<c>_pose.png <hides> [eevee]
```

Numero di viste: 3 (davanti, dietro, lato sinistro). L'API ne prende al più 4: la quarta (lato destro) serve solo se
il capo non è simmetrico; sopra e sotto non aggiungono niente a un capo. Ogni vista in più è un disegno di Klein che
deve combaciare con gli altri, altrimenti Meshy fa la media e la forma peggiora.

**3c. Mesh da gioco dal remesh di Meshy (di default per ogni capo intero dal 2026-12-14; torso `huscarl` v05).**
Della versione alta di Meshy (milioni di triangoli) si usano solo le cotture: **normal map** (rilievo fine: trapunte,
rivetti, medaglioni, bordi) e **AO** (ombre negli incavi: il Mobile non ha SSAO, senza il capo è piatto). Non va
chiesto `should_remesh` nella generazione: senza versione alta si perdono le due cotture. La riduzione di Blender taglia i bordi dei pezzi e fa
cuciture UV a zig-zag (sbavature): per la mesh da gioco si usa `remesh_model` di Meshy sul task della forma (facce triangolari,
**5 crediti, con l'ok dell'utente**; torso: 5.800, col taglio resta sotto i 6.000 del margine; la v05 a 6.000 è uscita
a 6.120), e si rilancia il 3b con `--tris <stesso numero> --smooth 0,0 --game-mesh <remesh.glb>` (la forma alta resta per le cotture; esce
anche `<name>_ao.png`, l'AO dalla versione alta). Se il colore approvato esiste già (rifacimento di un capo), lo si
riporta senza ridipingere con `wear_transfer.py <fit.glb> <ao.png> <capo approvato.glb> <albedo4k> <rough4k> <metal4k>
<out> --name <capo> --zones --ao-in-color 0.6 --metal-lift 0.6` (variante «C» scelta dall'utente: AO anche nel
colore, materiali per zona, acciaio schiarito). Per un capo nuovo l'ORM di `ultratex_apply_color.py` non ha AO
(R = 1): usare comunque l'AO cotta. Il taglio del passo 5 aggiunge ~170 triangoli.

**Passo 4. Colore**: `references/colore-ultratex.md` sul `<c>.glb`, col **concept davanti senza corpo** (`meshy_front.png`)
come immagine. Capi di metallo: `--orm … --metal-gain 1.0 --rough-floor 0.35` e si abbassa il gain finché `WEAR`
dà il metallo sotto `METAL_MAX` (torso `huscarl`: 1.2 → 0,62 troppo, 1.0 → 0,52). Niente `--fill-hidden` (il capo è
una superficie sola).

**Passo 5 e seguenti**: come gli altri capi (`SKILL.md`): `finish_wear.py` (taglio, file `vNN`, import col
`bone_map`, `.tres`, `WEAR`, `CHECK`), viewer, approvazione, icona, documenti.

## Parametri (in cima a `meshy_fit_simple.py`)

| Nome | Valore | Cosa |
|---|---|---|
| `PUSH` / `SKIRT_PUSH` | 0,012 / 0,02 m | distanza minima del capo dalla pelle / dalle cosce |
| `COLLAR_UP` | 0,03 m | quanto il collarino sale sopra `B-neck` |
| `SLEEVE_MAX` | 0,03 m | maniche al più così dal braccio |
| `PAULDRON_R`, `PAULDRON_OFF` | 0,16 / 0,025 m | spallaccio: vicino all'omero e staccato dalla pelle (nucleo) |
| `PAULDRON_GROW_OFF`, `PAULDRON_ARM` | 0,012 m / 0,65 | dal nucleo il pezzo rigido si allarga ai vertici staccati più di 1,2 cm (entro 20 cm dalla spalla, al più 3 cm verso il centro), bordo sfumato in 2 anelli; quota del braccio (resto alla spalla): a 0,5 e col bordo sui pesi della pelle, col braccio giù lo spallaccio restava «ad ala» |
| `SKIRT_LEG`, `SKIRT_MIX` | 0,15 / 0,15 | gonna: quota della coscia propria e della media delle due |
| `HIGH_TRIS` | 500 000 | versione alta per il bake |

## Limiti noti (dirli all'utente quando scegli il metodo)

- Capo intero provato sul **torso**, sulle **braghe** (pesi tra le gambe dalla pelle: in corsa nessun buco) e sugli
  **stivali a piastre** (`huscarl` v01, passi «Stivali» qui sotto). Testa: col percorso del pezzo rigido.
  Mani: lo standard ha la base.
- Stivali: piastre, fascia e schiniere sono **fusi in una superficie sola** dal voxel remesh (sagoma della fascia e della
  punta sì, bordi delle piastre e rivetti solo dalla normal map e dal colore).
- Il capo è **una superficie sola**: i pezzi rigidi non sono separati. Gli spallacci si muovono in blocco ma restano
  grandi come li disegna il concept; nei colpi d'accetta il destro sale verso il mento. Se serve, si disegnano più
  piccoli nel concept.
- Nella posa di prova di `pose_check.py` (coscia 40° avanti) la coscia esce davanti dalla gonna; con le animazioni del
  gioco no.

## Problemi trovati e soluzioni

- **AO a chiazze nere sulle maniche**: l'AO di Cycles vede tutta la scena e il `.blend` del corpo contiene anche i
  corpi vecchi; ora nel render dell'AO restano solo capo e versione alta.
- **Stirato e «fatto a caso»**: le UV non stirano (prova a scacchiera); vengono dalla pittura di UltraTex proiettata
  da poche viste (fianchi, sotto gli spallacci) e dalla forma molle di Meshy. Il remesh aiuta i bordi, non la forma.

| Sintomo | Causa | Soluzione |
|---|---|---|
| figura vestita più alta del 10%, braccia più basse | render coi piedi tagliati: Klein reinquadra | `body_views.py` (corpo intero, ortografica 2,2 m) + frase «must not move» |
| vista di lato col braccio teso in avanti o vista di 3/4 | la posa a T vista di lato | render `--no-arms` |
| retro con la gonna a pantaloncini, schienale corto | Klein interpreta le gambe | dirlo nel prompt (2b) |
| buco tra le falde del retro | «hollow inside / interior» nel prompt di rimozione | prompt 2c senza «hollow» |
| capo colorato a macchie viola/marroni | colori dei vertici moltiplicati dal glTF | `meshy_fit_simple.py` li toglie |
| punte e triangoli rotti | riduzione 500 k → 6 k in un salto | scalini 60 k / 15 k / finale + levigatura |
| strappo tra spallaccio e manica | maniche tirate al braccio anche sotto lo spallaccio | spallacci esclusi, spinta attenuata e levigata |
| coscia che passa da un «pavimento» sotto la gonna | Meshy fa un pieno chiuso | tappi tolti |
| collo che buca il collarino (`WEAR`: pelle fuori, regione head) | collarino di Meshy fino al mento | `COLLAR_UP` |
| `WEAR`: orlo sotto la linea | retro di Meshy più lungo | gonna accorciata in proporzione |
| `ultratex_apply_color.py`: `IndexError` sul colore | nodo MIX dei colori dei vertici tra immagine e materiale | lo script ora segue qualsiasi ingresso |
| `meshy_fit_simple.py`: `No module named PIL` | Blender non ha PIL | immagini lette con `bpy.data.images` |
| braghe: Klein aggiunge schinieri, cintura, gilet e sposta la figura | divieti nel prompt («no greaves», «no belt») | prompt corti solo in positivo, seed nuovo |
| braghe: monconi dei piedi e ombra nelle viste per Meshy | Klein non toglie i piedi sotto l'orlo | righe sotto l'orlo riempite col fondo (2c) |
| strappi scuri a triangoli e colori a schegge su petto e maniche, `SIMPLE normali verso fuori` poco sopra la metà (tunica `seidr`: 3.497 su 5.733) | il `remesh_model` di un capo spesso (imbottito) è un guscio a due pareti; la parete interna, spinta fuori dalla pelle, attraversa l'esterna | `meshy_fit_simple.py` toglie la parete interna della mesh da gioco (riga `SIMPLE parete interna tolta`): interna = faccia il cui raggio lungo la normale ritrova il capo oltre 3 cm dal davanti (`INNER_GAP_RAY`), poi le isole sotto 40 facce prendono l'etichetta attorno (`INNER_ISLAND`). **Non usare la pelle come riferimento** (verso, posizione o coppie di pareti rispetto al corpo): dove il braccio sporge dalla manica toglieva pezzi d'esterna, buchi a macchia su maniche, polsini e gonna (tre prove, `seidr`). Per controllare: colora le facce da togliere senza cancellarle e guardale; poi render con le facce posteriori nascoste dopo aver saldato le cuciture UV (`remove_doubles`): i bordi veri devono essere solo collo, polsi, orlo e tasche. Restano ~2/3 dei triangoli chiesti: se servono, chiedi al remesh ~1,5 volte la guida. Il materiale della mesh da gioco è a due lati (dentro polsini e collo si vede la stoffa, non il vuoto) |
| maniche imbottite larghe con punte e lembi rotti al polso | il passo «maniche avvicinate al braccio» (`SLEEVE_MAX` 3 cm, tarato sulle maniche di maglia `huscarl`) tira a pezzi un polsino largo | `--sleeve-max 0` (tunica `seidr`) |
| polsino largo, svasato e incoerente (anello che non si lega né alla manica né al polso; nella corsa la mano piegata ne esce e si vede il vuoto) | Meshy fa la fine della manica larga e a pezzi; aggiustarla a passi (fodera, spinte, pesi) non converge | `--cuff-tube` (tunica `seidr`): taglia la manica 25 cm prima del fondo e la rifà, cono regolare fino a un polsino a fascia di 6,5 cm con orlo ripiegato e tratto interno, pesi della mano passati all'avambraccio; normal map piatta e AO propria sul tratto rifatto, sfumate su 5 cm (maschera cotta da \|x\|: tagliare l'alta lasciava puntini sul bordo). Il trapuntato finisce al gomito. Provato prima dal vivo con l'MCP di Blender (`look` in pose piegate), poi messo nello script. Costa ~1.300 triangoli |
| coscia che esce dal davanti della gonna da fermo (gambe aperte) e in corsa, gonna lunga e imbottita | le cosce pesano poco sulla gonna (`SKIRT_LEG` 0,15) e la gonna sta a 2 cm | `--skirt-leg 0.5 --skirt-push 0.04` (tunica `seidr`: `WEAR ok`, pelle fuori 4). In corsa la coscia avanza ancora un po' davanti: accettato dall'utente |
| icona marrone e piatta, luce invertita (braghe v03) | `normals_make_consistent` su mesh aperta gira tutte le normali verso dentro (84 su 2.766 fuori) | `meshy_fit_simple.py` misura il verso rispetto alla pelle e le gira (riga `SIMPLE normali verso fuori`): deve essere la maggioranza |
| `WEAR`: braghe «finiscono sopra la caviglia» | la vista di Meshy si ferma ~3 cm sopra | `--slot legs` allunga lo stinco fino alla caviglia |
| stivali: strappi ovunque dopo la riduzione | piastre e rivetti di Meshy sono 208 isole a parete doppia sottile | voxel remesh (`VOXEL` 4 mm) della mesh da gioco prima di ridurre |
| stivali: striscia rotta sul lato verso l'altra gamba | il raggio delle facce esterne colpiva l'altro stivale | contano solo i colpi sullo stesso stivale |
| stivali a forma di gamba, piastre sparite | stivale in scala più stretto della gamba: la spinta fuori dalla pelle lo gonfiava | allargamento a fette attorno allo stinco |
| stivali: tacche nel bordo in cima fino a 6 cm sotto (buco sopra il taglio delle braghe) | bordo di Meshy frastagliato, labbro del voxel tolto col raggio | taglio in piano all'anello intero, facce interne del voxel per distanza dalla versione alta, anello dell'apertura in piano |
| stivali: disco lucido dentro l'apertura, spigoli di 14 cm che la attraversano | tappo di Meshy (la vista disegnata aveva l'apertura «closed and dark») | tolto dalla versione alta (`CAP_DEPTH`, `CAP_R`); sulla mesh da gioco cade con `FAR`. Nel prompt 2c non chiedere l'apertura chiusa |
| stivali: voxel remesh a pezzi | remesh su una mesh già tagliata (aperta) | voxel prima del taglio in cima |
| stivali: cima del gambale accartocciata dietro il ginocchio | pesi della pelle (la coscia tira la cima) | gambale rigido sullo stinco |
| stivali «storti», cinghie doppie | UltraTex dipinge cinghie non allineate al rilievo; la spinta deformava il piede | `tools/wear_flat_albedo.py` (colore a zone, cinghie dalla normal map); niente spinta sotto la caviglia davanti |
| stivali: orlo in cima sfilacciato, schegge dentro l'apertura | labbro interno rimasto dopo la riduzione | `LIP_BAND`/`LIP_R` dopo la riduzione, buchetti chiusi |
| stivali: macchia chiara sul tallone, pelle fuori in corsa | triangoli larghi dentro il polpaccio; retro della caviglia sul piede | correzione sfumata `SKIN_FIX_*`; `ANKLE_LEN_BACK` 6 cm |
| icona: apertura del capo bianca | culling delle facce dietro dal glb | `render_icon.py --wear` spegne il culling |

- Copricapo che lascia la faccia scoperta (cappuccio a testa d'orso `berserker`): disegnarlo sul concept dell'outfit non funziona (il pezzo e la faccia stanno nello stesso punto, l'edit toglie l'uno o fonde i due): si fa solo sulla testa del PG («Pezzo rigido», passo 2). Nel prompt la faccia «unchanged … same calm expression» e niente parole feroci («snarling», «fierce»): Klein le mette sulla faccia.

### Stivali (`--slot feet`, stivali `huscarl` v01, 2026-12-14)

Come il capo intero, con queste differenze:
- **2a**: `body_views.py -- <dir>/views --legs` (solo stinchi e piedi, tagliati a 0,47 m, ortografica 0,7 m, 0,684
  mm/px). Con le cosce nell'inquadratura Klein allunga gli stivali fino alla coscia o aggiunge ginocchiere; con il corpo
  tagliato dal bordo dell'immagine reinquadra.
- **2b**: prompt «Put on this pair of grey mannequin legs … covering the whole lower legs up to their top edge». La
  vista davanti scelta si può ritoccare con un secondo edit sull'immagine vestita (schiniere aggiunto così). Dietro,
  se Klein stacca la fascia dal gambale: «the entire grey calf … disappears inside one smooth continuous black leather
  boot shaft». Prompt usati: `views/edit_*.txt` dei capi archiviati. Controllo di sovrapposizione: sagoma a righe fisse
  confrontata col render del corpo (entro pochi pixel).
- **2c**: Klein trasforma i monconi delle gambe in un tubo sopra la fascia: righe sopra la fascia riempite col fondo
  (riga per riga, mediana dei bordi). `clean_views.py` salta le mani con `polsi px 0 1024` (lo scrive `--legs`).
- **3a**: Meshy fa **uno stivale solo** di profilo dalle viste del paio: va bene, lo script lo specchia.
- **3b**: `meshy_fit_simple.py … --slot feet --tris 2000` (esce ~2.550). Righe `SIMPLE` in ordine: punta girata su -y,
  scala dalla vista di lato, suola a terra; gambale accorciato fino a `leg_cut` + `FEET_TOP`; destro sullo stinco e
  specchiato; pareti interne tolte col raggio (`INNER_GAP`, solo colpi sullo stesso stivale); **allargamento attorno
  allo stinco** a fette (lo stivale in scala è più stretto della gamba: con la sola spinta diventava a forma di gamba);
  voxel remesh della mesh da gioco (`VOXEL`) sul solido chiuso; **cima in piano** alla quota più alta dove il gambale è
  un anello intero (`RING_BINS`) e gambale riallungato; tappo dentro il gambale tolto dalla versione alta
  (`CAP_DEPTH`, `CAP_R`); pareti interne del voxel = facce lontane più di `FAR` dalla versione alta pulita; buchetti
  chiusi sotto la cima (`HOLE_SIDES`); anello dell'apertura portato in piano; gambale rigido sullo stinco sopra la
  caviglia (`SHAFT_FROM`, `SHAFT_FULL`). Controllo a vista da vicino (render del solo capo, davanti/lato/dietro/3/4):
  bordo in piano, niente buchi né tappo.
- **4**: UltraTex dipinge **scritte** sulla fascia dietro (3 volte su 6): trovale sull'albedo ridotta e copri i
  pixel chiari col colore mediano attorno (albedo 4K), prima di ridurla. Metallo: `--metal-gain 0.75` → 0,50–0,54 (lo stesso gain varia di ±0,05 tra un giro e l'altro: rileggi la riga `ORM`).
- **5**: niente taglio (piedi). `hides` `feet`, `leg_end`.
- **Stivali `seidr` v01 (2026-12-15): cosa è ora nello script.** Comando: `--slot feet --tris 2400 --smooth 0,0`.
  - Pesi: caviglia piede→stinco sfumata con smoothstep da 1,2 cm sotto la caviglia per 15 cm davanti e 6 cm dietro
    (`ANKLE_FROM`, `ANKLE_LEN`, `ANKLE_LEN_BACK`: dietro la pelle è all'83% sullo stinco, con 15 cm in corsa il polpaccio
    bucava), metà del peso di `B-toe` passato a `B-foot` (`TOE_KEEP`). Prima, coi pesi della pelle, in corsa la caviglia
    si accartocciava (bordi all'8%) e la punta si affilava.
  - Niente spinta fuori dalla pelle sotto la caviglia davanti (il piede del corpo è spento: deformava la scarpa a bozzi).
  - Labbro interno in cima tolto dopo la riduzione (`LIP_BAND`, `LIP_R`) e buchetti del risvolto chiusi.
  - Pelle che buca in mezzo ai triangoli sopra la caviglia: correzione sfumata (`SKIN_FIX_R`, `SKIN_FIX_GAP`).
  - `--keep-high` tiene la versione alta nel `.blend`; la riga `SIMPLE scostamento dalla versione alta` misura quanto la
    mesh da gioco si allontana dalla forma di Meshy (seidr: medio 2,8 mm, 95% 10 mm).
  - **Colore a zone** (`python tools/wear_flat_albedo.py <albedo UltraTex 4K> <ao.png> <colore_1024.jpg>`, tinte nello
    script): cuoio, risvolto e disco piatti con variazione larga, AO ×0,6. Le cinghie di UltraTex cadevano fuori posto
    rispetto a quelle in rilievo (righe doppie: l'utente vedeva gli stivali «storti»); con il colore a zone le cinghie
    vengono solo dalla normal map. Per un altro capo vanno cambiate le tinte e le soglie delle zone.
  - Provati e scartati: levigatura del voxel (laplaciano senza effetto, Smooth senza guadagno), QuadriFlow (orlo strappato,
    due stivali diversi).

## Pezzo rigido su un osso solo (elmo, cappuccio; anche spallaccio o piastra staccati)

Provato con l'elmo `huscarl` (v02, `WEAR ok`, viewer; 5 crediti). Un pezzo rigido non si deforma: il fit è solo
posizione e **scala uniforme**, cosa che a occhio è banale e da script si sbaglia (scala per asse, misure falsate dalla
geometria interna). Quindi: posa automatica, **ritocco a mano dell'utente** in Blender se serve, poi script per tutto
quello che è noioso e ripetibile (peso, export, colore, controlli). Non si scolpisce né si corregge la forma a mano:
se la forma non va, si rifà il concept e si rigenera (5 crediti).

**2. Concept sulla parte del corpo** (gratis, Klein edit, `asset-edit`): render ortografici della parte (testa:
davanti, lato, dietro, `head_views.txt` con scala e centro: `body_views.py --head`), il pezzo disegnato sopra («Keep everything else exactly
the same: same head size and position …»), poi la parte tolta («Remove the grey mannequin bust completely … the
helmet floats alone»). Misura sul render larghezza, altezza e distanza dalla cima della parte (elmo: 210 × 276 mm,
61 mm sopra il cranio). Prompt usati: `art/concept/items/wear/huscarl/wear_helmet_huscarl_concept_v01.txt`.

**3a. Meshy** (5 crediti, ok dell'utente): `create_upload` + PUT come nel 3a del capo intero, poi `image_to_3d` con l'immagine senza
corpo, `ai_model` meshy-t2.5 (smart topology), `target_polycount` = guida dello slot (`wear_rules.TRIS`),
`should_texture` false. Esce leggero e pulito (elmo: 2.580 tris, un pezzo, niente doppi). Una vista basta: retro e
profondità li inventa Meshy (l'elmo ha allungato il retro fino alla nuca); se la profondità non torna con la parte,
serve la vista di lato nel concept, non una scala per asse. `preview_model.py` per guardarlo.

**3a, pezzo profondo (cappuccio `berserker`, 2026-12-14)**: con una vista sola `meshy-t2.5` inventa la profondità e
la sbaglia (cappuccio profondo 49 cm, falde davanti alla faccia: 5 crediti persi). Per un pezzo che avvolge la parte
(cappucci, elmi con muso o creste) usa `multi_image_to_3d` [davanti, profilo] meshy-7.5 senza texture (20 crediti):
esce con ~8 milioni di triangoli (ciocche di pelo scolpite), da ridurre con
`<B> --background --factory-startup --python tools/blender/meshy_decimate.py -- <in.glb> <out.glb> --tris 2500 --voxel 0.008`
(~3 min; `--voxel` fonde le ciocche prima della riduzione: senza, restano schegge). Poi 3b come sempre.

**3b. Posa automatica + ritocco** (~10 s):
```
<B> --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/meshy_rigid_place.py -- \
    <meshy.glb> art/blender/items/wear/<outfit>/wear_<capo>_<outfit>_fit.blend wear_<capo>_<outfit> --bone B-head --width 0.210 --top 0.061
```
Pulisce (normali, colori dei vertici, doppi), scala uniforme dalla larghezza, centro sulla parte pesata su `--bone`,
cima a `--top` sopra di essa; salva il `.blend` col corpo del gioco e i render `_front`/`_side` (pezzo arancio
semitrasparente): **mostrali all'utente**. Lui apre il `.blend`, sistema con `G` e solo `S` senza assi (Alt+Z per
vedere attraverso), salva. Se va già bene (elmo), si va avanti senza ritocco.

**3c. Export** (~5 s):
```
<B> --background <fit.blend> --python tools/blender/meshy_rigid_export.py -- wear_<capo>_<outfit> art/_inbox/wear_<capo>_<outfit>_3d/<c>.glb --bone B-head
```
Trasformazione applicata, UV a isole, **tutti i vertici con peso 1 sull'osso** (`RIGID … tutti su B-head`),
Armature, immagine grigia del colore.

**4. Colore e resto**: `references/colore-ultratex.md` sul `<c>.glb`, con un concept del pezzo senza corpo e coi
toni dell'outfit (elmo: ruggine ridotta con Klein, seed 101; un'istruzione più netta lo faceva nero plastica).
Opzioni: `--orm … --metal-gain 0.8 --rough-floor 0.35 --fill-hidden --normal-from-color 2`. **Controlla la
luminanza dell'albedo col concept** (`colore-ultratex.md`): sull'elmo era il doppio. Poi `SKILL.md` dal passo 5
(`finish_wear.py` non taglia la testa; `.tres` con `hides`), icona `render_icon.py --wear`.

## Capo intero da Tripo (torso `huscarl` v07, 2026-12-15)

Forma più pulita e simmetrica di Meshy (scarto destra-sinistra 0,9 mm contro 11), pezzi già staccati, ma più triangoli
(9.800 contro la guida di 5.000, tenuti dall'utente). Regola dell'utente: **non rovinare il capo**, nessuna riduzione,
levigatura o spinta; ogni modifica di forma va detta e approvata prima, e si fa nel suo Blender via MCP.
1. Forma: l'utente genera nella web app di Tripo (P2.0 Smart Mesh, quad, multi-vista) con le viste del concept bloccato
   sul corpo (le stesse di Meshy) ed esporta FBX in `comfy/output/tripo/`.
2. Colore: `tripo_import_model` (upload grant + PUT, `skip_normalization`, gratis), `tripo_texture_model` con davanti,
   dietro e lato (`left` = vista di lato), 2K, delight, `original_image` (~10 crediti); `tripo_generate_pbr` (~5
   crediti: metallo/ruvidità e normal); `tripo_export_model` GLB 2048 (gratis). La mesh non cambia.
3. Sul corpo: scala uniforme e spostamento dall'ingombro delle viste (stessa logica di `meshy_fit_simple.py`), pesi
   copiati dalla pelle (Data Transfer, faccia più vicina), materiale di Tripo tenuto.
4. **Guarda il capo con le braccia giù di 75°** (il capo è pesato in posa a T): con i pesi della pelle gli spallacci si
   stirano a cupola. Rendili rigidi **per pezzo** (pezzi = isole con le cuciture UV unite per posizione): spallaccio
   0,65 `B-upperArm` + 0,35 `B-shoulder`, pezzo sotto lo spallaccio tutto sulla spalla, rivetti coi pesi del pezzo
   su cui stanno. Tutto sul braccio no: lo spallaccio gira in verticale e scopre la spalla.
5. Misura l'asse della manica contro le ossa del braccio (sezioni lungo x): Tripo può piegarla in avanti (v07: fino a
   73 mm al polso, la mano sembrava staccata). Se è un pezzo staccato, sposta le sezioni senza deformarle.
6. Texture a 1024, `tools/finish_wear.py`, viewer; versione alta = export a 2048 prima del taglio.

