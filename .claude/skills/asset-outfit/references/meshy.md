# Metodo Meshy: capo disegnato sul corpo, modello da Meshy

Due percorsi, provati end-to-end: **capo intero** (torso `huscarl` v04, 2026-12-13; braghe `huscarl` v03, 2026-12-14: passi M1–M7) e **pezzo rigido su un osso** (elmo `huscarl` v02, 2026-12-14: passi P1–P5, in fondo). Storia delle prove, numeri e scarti:
`docs/meshy.md`. Quando sceglierlo: `SKILL.md` → «Scegli il metodo».

L'idea: il concept si disegna **sopra il render del nostro corpo**, senza che la figura si muova. Così il modello di
Meshy nasce della misura del PG: basta una scala e uno spostamento, i pesi si copiano dalla pelle. Niente scultura
premuta, niente pezzi cercati uno per uno (i due modi provati prima, che rovinavano Meshy o non convergevano).

## Crediti (regola dell'utente, sempre)

Prima di ogni chiamata a pagamento: input (immagini), parametri e costo, e si aspetta l'ok. Mai rigenerare senza aver
capito cosa è andato storto; mai un `request_id` nuovo per una generazione dall'esito incerto. Un capo intero costa **20
crediti** (multi-vista meshy-7.5 senza texture), un pezzo rigido **5** (smart topology da una vista); il remesh di Meshy (+5) non serve. Tutto il resto è gratis (Klein,
UltraTex, Blender). Saldo: `get_balance`.

## Passi

Cartella di lavoro: `art/_inbox/wear_<capo>_<outfit>_meshy/` (sotto: `views/` per le immagini). `<B>` = Blender,
`<G>` = Godot console (percorsi in `SKILL.md`). Per i comandi di Klein: `asset-edit` (`upload_file`, `prep.py edit`,
`run_workflow`, `fetch_outputs`); ComfyUI deve essere acceso.

**M1. Render del corpo** (2 comandi, ~20 s):
```
<B> --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/body_views.py -- <dir>/views
<B> --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/body_views.py -- <dir>/views --no-arms
```
→ `body_front.png`, `body_back.png`, `body_side_noarms.png`, `body_views.txt` (scala, centro, polsi in pixel).
**Braghe**: usa i render `--no-arms` per tutte e tre le viste (`body_front_noarms.png`, …): le braccia non servono e Klein non aggiunge maniche.

**M2. Vestire il corpo** (Klein edit, una vista per volta, ~6 s l'una). Tre prompt in `views/edit_dress_<vista>.txt`:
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
  shoulder, no arms» + frase finale con «it stays armless» al posto delle braccia.
**Prompt corti e solo in positivo** (braghe `huscarl`): ogni divieto («no greaves», «no belt», «no plates on the shins») fa comparire proprio quella cosa e spostare la figura; descrivi cosa si vede («from behind only the plain quilted cloth is visible … the torso stays bare grey skin and the feet stay bare»). Prompt usati: `art/blender/items/wear/huscarl/wear_trousers_huscarl_v03_meshy_views/edit_*.txt`.
Controllo (obbligatorio, gratis): sovrapponi ogni vestito al suo render; mani e piedi devono coincidere al pixel
(la testa può salire di qualche cm: si toglie). Se la figura si sposta, cambia seed prima di cambiare prompt.
Prompt usati per il torso `huscarl`: `art/_inbox/wear_mail_huscarl_meshy/silhouette/full/edit_*_lock.txt`.

**M3. Togliere il corpo** (Klein edit sulle tre immagini vestite, stesso prompt `views/edit_ghost.txt`):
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
**Braghe**: Klein lascia i monconi dei piedi (e davanti un'ombra a terra): riempi col fondo le righe sotto l'orlo (riga più bassa con più di 20 pixel scuri, luminanza < 95) prima di mandarle. Per M5, se la vista davanti ha il fondo sfumato (righe `VIEW` con `y` vicino a 0), salvane una copia col fondo uniformato (pixel a meno di 75 dal fondo = fondo) e passa quella a `meshy_fit_simple.py`: l'ingombro si legge con soglia 40 e il rumore falsa cima e larghezza. Le
righe `VIEW` danno l'ingombro: davanti e dietro devono avere la stessa larghezza (maniche).

**M4. Meshy** (20 crediti, ok dell'utente): per ogni immagine `create_upload` (purpose image, png, byte esatti con
`wc -c`) e PUT con `curl --fail -X PUT -T <file> -H "Content-Type: image/png" -H "If-None-Match: *" "<upload_url>"`;
poi `multi_image_to_3d` con `image_upload_ids` [davanti, dietro, lato], `ai_model` meshy-7.5, `should_texture`
false, `should_remesh` false, `request_id` nuovo (es. `<capo>-<outfit>-locked-001`); `get_task` con `wait_seconds` 45;
`download_model` glb → `comfy/output/meshy/<capo>_<outfit>_locked.glb`.

**M5. Sul corpo** (~1 min, GPU):
```
<B> --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/meshy_fit_simple.py -- \
    comfy/output/meshy/<…>.glb <dir>/views/meshy_front.png <dir>/views/meshy_side.png <dir>/views/body_views.txt \
    <dir>/<c>.glb --name wear_<capo>_<outfit> [--tris 5000] [--tex 1024] [--slot chest|legs]
```
`--slot legs` (braghe, `--tris 2850`: col taglio si arriva a 3.000): salta collarino, orlo, maniche, spallacci e gonna; toglie i tappi alla vita e alle caviglie; allunga la parte sotto il ginocchio fino alla caviglia (le braghe nascondono lo stinco: Meshy le fermava 3 cm sopra e `WEAR` dava «finisce sopra la caviglia»). I pesi della pelle tra le gambe vanno bene così (corsa nel viewer senza buchi).
Cosa fa (righe `SIMPLE` nel log): scala uniforme e spostamento dall'ingombro delle viste; pelle che buca spinta fuori
a 1,2 cm (gonna 2 cm); collarino al più 3 cm sopra la base del collo; gonna accorciata fino alla linea dell'orlo
(`wear_rules.HEM`); tappi di Meshy tolti (pavimento della gonna, polsi, collo); riduzione a scalini con levigatura;
maniche al più 3 cm dal braccio; pesi copiati dalla pelle; spallacci in blocco (metà spalla, metà braccio); gonna col
peso al bacino; UV e normali cotte dalla versione alta; colore grigio su immagine. Uscite: `<c>.glb`, `.blend`,
`_normal.png`, `_color.png`. Controllo veloce:
```
<B> --background <dir>/<c>.blend --python tools/blender/pose_check.py -- wear_<capo>_<outfit> <dir>/<c>_pose.png <hides> [eevee]
```

**M6. Colore**: `references/colore-ultratex.md` sul `<c>.glb`, col **concept davanti senza corpo** (`meshy_front.png`)
come immagine. Capi di metallo: `--orm … --metal-gain 1.0 --rough-floor 0.35` e si abbassa il gain finché `WEAR`
dà il metallo sotto `METAL_MAX` (torso `huscarl`: 1.2 → 0,62 troppo, 1.0 → 0,52). Niente `--fill-hidden` (il capo è
una superficie sola).

**M7. Poi come gli altri capi**: 5.2 taglio (`split_wear.py`), 5.3 file di prova, `.tres` e import con il `bone_map`
(il blocco `_subresources` va copiato per intero, fino a `gltf/naming_version`), **Controlli** (`WEAR ok`,
`CHECK ok`), 5.4 viewer, 6 approvazione, 7 documenti.

## Parametri (in cima a `meshy_fit_simple.py`)

| Nome | Valore | Cosa |
|---|---|---|
| `PUSH` / `SKIRT_PUSH` | 0,012 / 0,02 m | distanza minima del capo dalla pelle / dalle cosce |
| `COLLAR_UP` | 0,03 m | quanto il collarino sale sopra `B-neck` |
| `SLEEVE_MAX` | 0,03 m | maniche al più così dal braccio |
| `PAULDRON_R`, `PAULDRON_OFF` | 0,16 / 0,025 m | spallaccio: vicino all'omero e staccato dalla pelle |
| `SKIRT_LEG`, `SKIRT_MIX` | 0,15 / 0,15 | gonna: quota della coscia propria e della media delle due |
| `HIGH_TRIS` | 500 000 | versione alta per il bake |

## Limiti noti (dirli all'utente quando scegli il metodo)

- Capo intero provato sul **torso**, sulle **braghe** (pesi tra le gambe dalla pelle: in corsa nessun buco) e sugli
  **stivali a piastre** (`huscarl` v01, passi «Stivali» qui sotto). Testa: col percorso del pezzo rigido (P1–P5).
  Mani: lo standard ha la base.
- Stivali: piastre, fascia e schiniere sono **fusi in una superficie sola** dal voxel remesh (sagoma della fascia e della
  punta sì, bordi delle piastre e rivetti solo dalla normal map e dal colore).
- Il capo è **una superficie sola**: i pezzi rigidi non sono separati. Gli spallacci si muovono in blocco ma restano
  grandi come li disegna il concept; nei colpi d'accetta il destro sale verso il mento. Se serve, si disegnano più
  piccoli nel concept.
- Nella posa di prova di `pose_check.py` (coscia 40° avanti) la coscia esce davanti dalla gonna; con le animazioni del
  gioco no.

## Problemi trovati e soluzioni

| Sintomo | Causa | Soluzione |
|---|---|---|
| figura vestita più alta del 10%, braccia più basse | render coi piedi tagliati: Klein reinquadra | `body_views.py` (corpo intero, ortografica 2,2 m) + frase «must not move» |
| vista di lato col braccio teso in avanti o vista di 3/4 | la posa a T vista di lato | render `--no-arms` |
| retro con la gonna a pantaloncini, schienale corto | Klein interpreta le gambe | dirlo nel prompt (M2) |
| buco tra le falde del retro | «hollow inside / interior» nel prompt di rimozione | prompt M3 senza «hollow» |
| capo colorato a macchie viola/marroni | colori dei vertici moltiplicati dal glTF | `meshy_fit_simple.py` li toglie |
| punte e triangoli rotti | riduzione 500 k → 6 k in un salto | scalini 60 k / 15 k / finale + levigatura |
| strappo tra spallaccio e manica | maniche tirate al braccio anche sotto lo spallaccio | spallacci esclusi, spinta attenuata e levigata |
| coscia che passa da un «pavimento» sotto la gonna | Meshy fa un pieno chiuso | tappi tolti |
| collo che buca il collarino (`WEAR`: pelle fuori, regione head) | collarino di Meshy fino al mento | `COLLAR_UP` |
| `WEAR`: orlo sotto la linea | retro di Meshy più lungo | gonna accorciata in proporzione |
| `ultratex_apply_color.py`: `IndexError` sul colore | nodo MIX dei colori dei vertici tra immagine e materiale | lo script ora segue qualsiasi ingresso |
| `meshy_fit_simple.py`: `No module named PIL` | Blender non ha PIL | immagini lette con `bpy.data.images` |
| braghe: Klein aggiunge schinieri, cintura, gilet e sposta la figura | divieti nel prompt («no greaves», «no belt») | prompt corti solo in positivo, seed nuovo |
| braghe: monconi dei piedi e ombra nelle viste per Meshy | Klein non toglie i piedi sotto l'orlo | righe sotto l'orlo riempite col fondo (M3) |
| icona marrone e piatta, luce invertita (braghe v03) | `normals_make_consistent` su mesh aperta gira tutte le normali verso dentro (84 su 2.766 fuori) | `meshy_fit_simple.py` misura il verso rispetto alla pelle e le gira (riga `SIMPLE normali verso fuori`): deve essere la maggioranza |
| `WEAR`: braghe «finiscono sopra la caviglia» | la vista di Meshy si ferma ~3 cm sopra | `--slot legs` allunga lo stinco fino alla caviglia |
| stivali: strappi ovunque dopo la riduzione | piastre e rivetti di Meshy sono 208 isole a parete doppia sottile | voxel remesh (`VOXEL` 4 mm) della mesh da gioco prima di ridurre |
| stivali: striscia rotta sul lato verso l'altra gamba | il raggio delle facce esterne colpiva l'altro stivale | contano solo i colpi sullo stesso stivale |
| stivali a forma di gamba, piastre sparite | stivale in scala più stretto della gamba: la spinta fuori dalla pelle lo gonfiava | allargamento a fette attorno allo stinco |
| stivali: tacche nel bordo in cima fino a 6 cm sotto (buco sopra il taglio delle braghe) | bordo di Meshy frastagliato, labbro del voxel tolto col raggio | taglio in piano all'anello intero, facce interne del voxel per distanza dalla versione alta, anello dell'apertura in piano |
| stivali: disco lucido dentro l'apertura, spigoli di 14 cm che la attraversano | tappo di Meshy (la vista disegnata aveva l'apertura «closed and dark») | tolto dalla versione alta (`CAP_DEPTH`, `CAP_R`); sulla mesh da gioco cade con `FAR`. Nel prompt M3 non chiedere l'apertura chiusa |
| stivali: voxel remesh a pezzi | remesh su una mesh già tagliata (aperta) | voxel prima del taglio in cima |
| stivali: cima del gambale accartocciata dietro il ginocchio | pesi della pelle (la coscia tira la cima) | gambale rigido sullo stinco |

- Copricapo che lascia la faccia scoperta (cappuccio a testa d'orso `berserker`): disegnarlo sul concept dell'outfit non funziona (il pezzo e la faccia stanno nello stesso punto, l'edit toglie l'uno o fonde i due): si fa solo sulla testa del PG (P1). Nel prompt la faccia «unchanged … same calm expression» e niente parole feroci («snarling», «fierce»): Klein le mette sulla faccia.

### Stivali (`--slot feet`, stivali `huscarl` v01, 2026-12-14)

Come M1–M7 con queste differenze:
- **M1**: `body_views.py -- <dir>/views --legs` (solo stinchi e piedi, tagliati a 0,47 m, ortografica 0,7 m, 0,684
  mm/px). Con le cosce nell'inquadratura Klein allunga gli stivali fino alla coscia o aggiunge ginocchiere; con il corpo
  tagliato dal bordo dell'immagine reinquadra.
- **M2**: prompt «Put on this pair of grey mannequin legs … covering the whole lower legs up to their top edge». La
  vista davanti scelta si può ritoccare con un secondo edit sull'immagine vestita (schiniere aggiunto così). Dietro,
  se Klein stacca la fascia dal gambale: «the entire grey calf … disappears inside one smooth continuous black leather
  boot shaft». Prompt usati: `views/edit_*.txt` dei capi archiviati. Controllo di sovrapposizione: sagoma a righe fisse
  confrontata col render del corpo (entro pochi pixel).
- **M3**: Klein trasforma i monconi delle gambe in un tubo sopra la fascia: righe sopra la fascia riempite col fondo
  (riga per riga, mediana dei bordi). `clean_views.py` salta le mani con `polsi px 0 1024` (lo scrive `--legs`).
- **M4**: Meshy fa **uno stivale solo** di profilo dalle viste del paio: va bene, lo script lo specchia.
- **M5**: `meshy_fit_simple.py … --slot feet --tris 2000` (esce ~2.550). Righe `SIMPLE` in ordine: punta girata su -y,
  scala dalla vista di lato, suola a terra; gambale accorciato fino a `leg_cut` + `FEET_TOP`; destro sullo stinco e
  specchiato; pareti interne tolte col raggio (`INNER_GAP`, solo colpi sullo stesso stivale); **allargamento attorno
  allo stinco** a fette (lo stivale in scala è più stretto della gamba: con la sola spinta diventava a forma di gamba);
  voxel remesh della mesh da gioco (`VOXEL`) sul solido chiuso; **cima in piano** alla quota più alta dove il gambale è
  un anello intero (`RING_BINS`) e gambale riallungato; tappo dentro il gambale tolto dalla versione alta
  (`CAP_DEPTH`, `CAP_R`); pareti interne del voxel = facce lontane più di `FAR` dalla versione alta pulita; buchetti
  chiusi sotto la cima (`HOLE_SIDES`); anello dell'apertura portato in piano; gambale rigido sullo stinco sopra la
  caviglia (`SHAFT_FROM`, `SHAFT_FULL`). Controllo a vista da vicino (render del solo capo, davanti/lato/dietro/3/4):
  bordo in piano, niente buchi né tappo.
- **M6**: UltraTex dipinge **scritte** sulla fascia dietro (3 volte su 6): trovale sull'albedo ridotta e copri i
  pixel chiari col colore mediano attorno (albedo 4K), prima di ridurla. Metallo: `--metal-gain 0.75` → 0,50–0,54 (lo stesso gain varia di ±0,05 tra un giro e l'altro: rileggi la riga `ORM`).
- **M7**: niente taglio (piedi). `hides` `feet`, `leg_end`.

## Pezzo rigido su un osso solo (elmo; anche spallaccio o piastra staccati): P1–P5

Provato con l'elmo `huscarl` (v02, `WEAR ok`, viewer; 5 crediti). Un pezzo rigido non si deforma: il fit è solo
posizione e **scala uniforme**, cosa che a occhio è banale e da script si sbaglia (scala per asse, misure falsate dalla
geometria interna). Quindi: posa automatica, **ritocco a mano dell'utente** in Blender se serve, poi script per tutto
quello che è noioso e ripetibile (peso, export, colore, controlli). Non si scolpisce né si corregge la forma a mano:
se la forma non va, si rifà il concept e si rigenera (5 crediti).

**P1. Concept sulla parte del corpo** (gratis, Klein edit, `asset-edit`): render ortografici della parte (testa:
davanti, lato, dietro, `head_views.txt` con scala e centro: `body_views.py --head`), il pezzo disegnato sopra («Keep everything else exactly
the same: same head size and position …»), poi la parte tolta («Remove the grey mannequin bust completely … the
helmet floats alone»). Misura sul render larghezza, altezza e distanza dalla cima della parte (elmo: 210 × 276 mm,
61 mm sopra il cranio). Prompt usati: `art/concept/items/wear/huscarl/wear_helmet_huscarl_concept_v01.txt`.

**P2. Meshy** (5 crediti, ok dell'utente): `create_upload` + PUT come in M4, poi `image_to_3d` con l'immagine senza
corpo, `ai_model` meshy-t2.5 (smart topology), `target_polycount` = guida dello slot (`wear_rules.TRIS`),
`should_texture` false. Esce leggero e pulito (elmo: 2.580 tris, un pezzo, niente doppi). Una vista basta: retro e
profondità li inventa Meshy (l'elmo ha allungato il retro fino alla nuca); se la profondità non torna con la parte,
serve la vista di lato nel concept, non una scala per asse. `preview_model.py` per guardarlo.

**P2b. Pezzo profondo (cappuccio `berserker`, 2026-12-14)**: con una vista sola `meshy-t2.5` inventa la profondità e
la sbaglia (cappuccio profondo 49 cm, falde davanti alla faccia: 5 crediti persi). Per un pezzo che avvolge la parte
(cappucci, elmi con muso o creste) usa `multi_image_to_3d` [davanti, profilo] meshy-7.5 senza texture (20 crediti):
esce con ~8 milioni di triangoli (ciocche di pelo scolpite), da ridurre con
`<B> --background --factory-startup --python tools/blender/meshy_decimate.py -- <in.glb> <out.glb> --tris 2500 --voxel 0.008`
(~3 min; `--voxel` fonde le ciocche prima della riduzione: senza, restano schegge). Poi P3 come sempre.

**P3. Posa automatica + ritocco** (~10 s):
```
<B> --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/meshy_rigid_place.py -- \
    <meshy.glb> art/blender/items/wear/<outfit>/wear_<capo>_<outfit>_fit.blend wear_<capo>_<outfit> --bone B-head --width 0.210 --top 0.061
```
Pulisce (normali, colori dei vertici, doppi), scala uniforme dalla larghezza, centro sulla parte pesata su `--bone`,
cima a `--top` sopra di essa; salva il `.blend` col corpo del gioco e i render `_front`/`_side` (pezzo arancio
semitrasparente): **mostrali all'utente**. Lui apre il `.blend`, sistema con `G` e solo `S` senza assi (Alt+Z per
vedere attraverso), salva. Se va già bene (elmo), si va avanti senza ritocco.

**P4. Export** (~5 s):
```
<B> --background <fit.blend> --python tools/blender/meshy_rigid_export.py -- wear_<capo>_<outfit> art/_inbox/wear_<capo>_<outfit>_3d/<c>.glb --bone B-head
```
Trasformazione applicata, UV a isole, **tutti i vertici con peso 1 sull'osso** (`RIGID … tutti su B-head`),
Armature, immagine grigia del colore.

**P5. Colore e resto**: `references/colore-ultratex.md` sul `<c>.glb`, con un concept del pezzo senza corpo e coi
toni dell'outfit (elmo: ruggine ridotta con Klein, seed 101; un'istruzione più netta lo faceva nero plastica).
Opzioni: `--orm … --metal-gain 0.8 --rough-floor 0.35 --fill-hidden --normal-from-color 2`. **Controlla la
luminanza dell'albedo col concept** (`colore-ultratex.md`): sull'elmo era il doppio. Niente taglio (5.2) per testa,
mani, piedi. Poi 5.3 (file di prova, `.tres` con `hides`, `bone_map`), Controlli, 5.4, 6, 7, icona `render_icon.py --wear`.
