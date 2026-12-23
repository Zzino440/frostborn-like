# Alternativa con crediti: outfit intero da Tripo o Meshy, i comandi passo per passo

Dal 2026-12-23 la strada principale è un'altra: base e outfit da 3D Builds, senza crediti (`3dbuilds.md`, scelta
dell'utente). Questa si usa per pezzi più decorati o se l'utente la chiede. Una sola generazione 3D dà tutti i capi, coerenti
tra loro e già in pezzi; dal 2026-12-16 genera la sola base, gli accessori si aggiungono dopo (regola qui sotto).

| Passo | Cosa | Scelta da chiedere all'utente |
|---|---|---|
| 1 | viste dell'outfit e dei capi da soli (Klein, gratis), controllo delle misure (`view_check.py`) | correggere le viste o annotare per il passo 4 |
| 2 | forma 3D dell'outfit intero, già in pezzi | **Tripo** (consigliato) o Meshy; crediti |
| 3 | sul corpo e diviso nei 5 capi (`tripo_outfit.py`, gratis) | — |
| 4 | ritocchi di forma capo per capo (Blender dell'utente, MCP) | ogni modifica di forma |
| 5 | nel gioco senza colore (`export_wear` → `finish_wear.py`) | — |
| 6 | colore + PBR | **Tripo da testo** (consigliato) o Tripo da immagini; poi **rifinitura** `wear_tex_finish.py` (occlusione, spigoli, normal e ruvidità di Tripo), o PBR nostro senza mappe |

Poi «Finitura» e passi 7–8 di `SKILL.md`. Dopo ogni passo mostra il risultato all'utente (viste, immagine dei gruppi, capo nel
viewer) prima di andare avanti.

Provato end-to-end su `seidr` (2026-12-15: 5 capi colorati, nel gioco,
icone; storia e numeri in `docs/meshy.md` → «Prova Tripo: outfit `seidr` intero in un colpo»). Cartella di lavoro
`art/_inbox/wear_outfit_<outfit>_tripo/` (sotto: `views/`, `check/`, `per_tripo/`). Prompt Klein usati:
`art/blender/items/wear/seidr/wear_outfit_seidr_tripo_views/edit_*.txt`.

Comandi: `<B>` = `"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"`, `<G>` = Godot console, percorsi assoluti `Z:/...`
per Blender.

> **Corpo v09.** Questi script lavorano ancora sul v09 (`char_body_base_male_v09.blend`, mesh `char_body_base_male_v09_game`),
> mentre in gioco c'è il v10 e `finish_wear.py` controlla su quello: prima del prossimo outfit vanno portati sul v10. Viste base
> tarate su Klein in `art/blender/characters/body_views_v09/` (copiate in ComfyUI come `v09_*.png`): `warp_upper.py` non
> serve più. Linee delle giunture ricalcolate sul v09 (`wear_rules.py`) e `SKIN_OUT` verificata col `runekeeper`; il resto dei
> controlli da ritarare è in `TODO.md` → «Urgente». Le quote nei diari dei capi (`seidr`, `raider`, tabella del passo 4) sono
> del v07: in dubbio valgono le linee stampate da `wear_check.py` (`LINES`).

**Regola: outfit in due tempi** (decisa dall'utente il 2026-12-16, dopo il `raider`: generati tutti insieme, cintura, cinghie, polsini e spallaccio si fondevano nella stoffa, storti e di spessore irregolare, e sembravano «andare per i fatti loro»). Dal prossimo outfit:
1. **Concept intero** con tutti i pezzi (l'aspetto si decide subito), poi con Klein Edit due viste: **base** (capi semplici e continui, senza accessori) e **accessori**.
2. **Forma 3D della sola base** (Tripo/Meshy), sul corpo, nei 5 capi, `finish_wear.py`.
3. **Accessori come pezzi separati sopra la base** (cosa rende unico l'outfit): rigidi su un osso (spallaccio, fibbia, bande dell'elmo, come bracciale, schiniere e ginocchiera del `runekeeper`, fatti da script in Blender attorno a un osso: «Pezzo rigido semplice senza generazione» nei Problemi noti), morbidi appoggiati sulla superficie del capo coi pesi presi dal capo (cinghie, cintura: provarli in corsa). Ogni accessorio **appartiene a un capo** (es. la cintura al corpetto): slot e `.tres` restano quelli.
4. **Texture alla fine, una per capo** con gli accessori dentro (un materiale per capo: niente chiamate di disegno in più sul telefono).
La rarità si legge soprattutto dagli accessori: la stessa base può servire a più outfit. Il `raider` resta fatto tutto insieme.

**Prima di partire: c'è già una base?** (tabella in `3dbuilds.md`, passo 0)
- **Stesso taglio di `warden`** (giaco trapuntato lungo, guanti a polsino lungo, braghe aderenti, stivali alti; corpo v09, senza
  colore): si saltano i passi 1–4 e si parte dal colore (README della base). Proponilo all'utente col risparmio: niente
  viste, forma Tripo né ritocchi.
- **Ogni altro taglio**: prima si propone la strada principale, un outfit disegnato sopra la base `hunter` (corpo v10), senza crediti.

## 1. Viste dell'outfit (Klein, gratis)

Sul render del corpo (`tools/blender/body_views.py`, scrive anche `body_views.txt` con le misure), con l'outfit intero:
- **davanti** = concept approvato col corpo tolto;
- **dietro** = vestito col prompt di `edit_dress_back`;
- poi `edit_ghost` su tutte e due: corpo, viso e mani tolti, cappuccio vuoto (se no Tripo genera una testa).
- **Dietro, posa e pezzi da un lato** (`raider`): senza la posa scritta in testa al prompt Klein abbassa le braccia
  (2 seed su 2) e copia lo spallaccio su tutte e due le spalle. Apri con «seen from behind in a T pose, with both arms
  stretched straight out horizontally… never lowered» e di' quale lato dell'immagine **non** ha il pezzo. Controlla che i
  colori di un capo non passino a un altro (righe delle braghe sulla camicia: edit a parte «plain, no stripes»).
- **Dietro più lungo del davanti** (`runekeeper` sul v09, 2026-12-16: gonna 6 cm sotto la linea dell'orlo, stivali 4 cm più
  bassi): Klein **non accorcia** (3 prompt, 6 seed: orlo fermo, o un mantello aggiunto). Si taglia coi pixel:
  `python tools/views/skirt_cut.py <dietro> <out> --cut C --rows D --hem <fondo orlo> --boot-in <cima> --boot-out <cima davanti>`
  (righe lette sulla vista ingrandita con la griglia; orlo e stivali alla stessa riga del davanti), poi `outline.py` e controllo a 3x del taglio.
- **Ghost con pelle scoperta** (avambracci, collo: `raider`): `edit_ghost` toglie il viso ma lascia gli avambracci (4 seed
  su 4), e sulla vista dietro apre la calotta come se fosse vista davanti. Una pulizia Klein dopo li **rimette** color
  pelle. Si fa con i pixel: `tools/views/erase_forearm.py` (colonne tra manica e polsino a
  fondo, `--rect` per i monconi, `--neck` sotto la calotta), il ghost dietro dalla vista col corpo.
- **Segmentazione SAM3** (provata sul `raider`, 2026-12-15, ~10 s a maschera, pesi
  `checkpoints/sam3.1_multiplex_fp16.safetensors`): `python comfy/tools/sam3_mask.py <img in ComfyUI-Shared/input>
  "<testo>" <prefisso> <out.json> [--threshold 0.4]` → `validate_workflow` → `run_workflow`; la maschera esce in
  `ComfyUI-Shared/output/`. Per capo («leather helmet:1», «scarf:1», «leather vest, shirt, shoulder pad, belt, rope»,
  «leather glove:2», «striped trousers:1», «boots:2») le maschere sono pulite e separate: base delle viste dei capi
  singoli. «face, neck, bare forearm:2» prende la pelle; i polsini dei guanti vanno chiesti a parte. Controllo a colori:
  `tools/views/mask_overlay.py`.
- **Controlla il contorno del corpo sulle viste** (`python tools/views/outline.py body_front.png <vista> <out>`).
  Sul corpo v09 testa e spalle restano a misura (prova Klein del 2026-12-16, 4 viste del runekeeper sulle viste base v09 (`art/blender/characters/body_views_v09/prova_klein/`)): testa dentro l'elmo, spalle sotto gli spallacci, maniche +1..3 cm sopra e
  −3 cm sotto il braccio, suola −3..4 cm; i gambali degli stivali sono larghi 2–4 cm per lato e a volte spostati in fuori
  di ~2 cm (si corregge nel fit). Sul v07 Klein alzava testa e spalle e serviva `warp_upper.py` (ora in `tools/_archivio/views/`).
- **Viste senza corpo, passi fissi** (`raider`, approvate dall'utente il 2026-12-15; comandi esatti in
  `art/blender/items/wear/raider/.../dress_back.txt` una volta archiviate):
  1. `tools/views/erase_forearm.py` (avambracci, collo, monconi) sul ghost di Klein davanti e sulla vista col corpo dietro,
     solo se il capo lascia pelle scoperta;
  2. `tools/views/clean_ghost.py` (fondo di un solo grigio, via i gruppetti < 400 px) e `tools/views/floor_shadow.py`
     (ombra a terra di Klein sotto i piedi, che diventerebbe una pedana), poi di nuovo `clean_ghost.py`;
  3. controllo finale col contorno (`outline.py`) e a 3x sulle spalle: frange delle maniche intere, niente briciole.
- **Vista di lato**: non si dà al generatore. Klein mette il braccio teso in avanti, maniche che pendono e niente guanti
  (posa diversa da davanti e dietro). Con SAM3 («arm, hand, face, neck, ear») e la scala sul corpo
  (`tools/views/side_fit.py`) serve solo a `tripo_outfit.py`, che ne usa la larghezza per la profondità.
- **Attenzione allo spessore del corpo** (regola dell'utente, 2026-12-15): con davanti e dietro soli il generatore non
  sa quanto è spesso il corpo avanti-dietro e lo inventa. Sul `raider` (Meshy) l'outfit è uscito 1–2 cm più sottile
  del corpo su circa un quinto della pelle (petto, braccia, cosce, polpacci), uguale nell'alta e nella low-poly. Nel
  gioco lo coprono i capi (`hides`), ma dove la pelle resta visibile (collo, avambracci scoperti, orli) si vede. Quando
  si preparano le viste, fai in modo che lo spessore del corpo sia chiaro: cerca una vista di lato **nella stessa posa
  a T** (braccia verso la camera, maniche non pendenti, guanti), controllata col contorno di `body_side.png`
  (`tools/views/outline.py`), e dalla al generatore (Meshy ha le caselle Sinistra/Destra, Tripo `left`/`right`). Se
  Klein non la fa giusta, dillo all'utente prima di generare: con solo davanti e dietro mettere in conto 1–2 cm di
  corpo che esce, da correggere dopo.
- **Il lato non riesce**: sul corpo senza braccia Klein disegna sempre un braccio lungo il fianco (3 seed su 3). Si va
  con **davanti e dietro soli**.
- **Viste dei singoli capi, sempre** (regola dell'utente): davanti, dietro, lato di ogni capo da solo, in primo piano
  (riempie l'immagine, 1024 px), fondo grigio, senza altri capi né corpo. Con Klein Edit dalle viste dell'outfit (stesso
  disegno), non con un concept nuovo. Servono al colore da immagini e all'icona di confronto. Controllale: nel dietro
  del `seidr` il cappuccio aveva l'apertura nera del viso, e Tripo l'avrebbe dipinta sulla nuca.

**Controllo delle misure** (gratis, prima dei crediti), sul concept col corpo e sul ghost davanti:
```
<B> --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/view_check.py -- \
    <vista.png> <dir>/views/body_views.txt <dir>/check/view_check_<nome>.png [--body <dir>/views/body_front.png]
```
(`--body` se la vista ha ancora il corpo). Disegna le linee delle «Regole dei capi» (blu vita e orlo, verde manica corta
0,518, arancio inizio guanto 0,563–0,583 e cima stivale 0,452–0,472 (quote v09), grigio gomito, polso, caviglia) e misura sulle
braccia fine della manica e inizio del guanto (righe `ARM`, `OK`/`FUORI`). Vita, orlo, fondo delle braghe e cima degli
stivali si guardano sull'immagine. Quello che è fuori si corregge sulle viste con Klein (gratis) o si annota per il
passo 4. Provato sul `seidr` (segnala la cima degli stivali alta che poi si è corretta a mano) e sul `raider` (guanti
che partono a 0,45–0,47, quasi al gomito).

Mostra le viste e il controllo all'utente prima di spendere crediti.

**Pezzo da un lato solo** (spallaccio del `raider`): con `symmetry` true Tripo lo copia anche sull'altro lato. Tieni la
simmetria (forme pulite) e cancella la copia al passo 3, se è un'isola a sé.

## 2. Forma 3D (a crediti: ok dell'utente)

**Tripo** (consigliato, ~45 s): `tripo_multiview_to_model` con `front` e `back`, `family` `smart_mesh`, `quad` true,
`face_limit` 10000, `symmetry` true, `texture` false (oppure lo stesso dalla web app). Export FBX →
`comfy/output/tripo/tripo_outfit_<outfit>_quad.fbx`. Il `seidr` è arrivato in 54 isole già separate (cappuccio con
mantellina, tunica con maniche, braghe fino alla vita, stivali con risvolti e cinghie, bracciali, cintura, medaglioni):
niente segmentazione a pagamento.
**Tripo HD con le parti** (`raider`, 2026-12-15, dalla web app; annotato il 2026-12-16): multi-vista HD con la generazione
delle parti, senza texture → GLB con **105 oggetti `tripo_part_N`** (113 isole: gusci aperti, non solidi chiusi come
le parti di Meshy), 28.734 triangoli, niente quad; `tripo_outfit.py` lo legge così com'è. Listino Tripo: HD 15 + parti 30
(+5 se quad) ≈ 45–50 crediti, contro 100 di Smart Mesh P2 quad. Più triangoli: la riduzione si fa in Blender (gratis).
- L'export di Tripo può restare in coda da 15 minuti a oltre un'ora e poi scadere (`expire` dopo 30 min): oltre 20
  minuti annulla e rilancia, o esporta dalla web app. I modelli fatti via MCP possono non comparire nella web app.

**Meshy** (alternativa, provata sul `raider` il 2026-12-15 dalla web app: Meshy 7.5, multi-vista davanti + dietro,
Ultra 2K, low-poly «meno facce», Dividi, senza texture né posa, ~45 crediti). Escono 3 modelli (via MCP `list_tasks`,
stesso nome): intero alto (~1,8 M tris), **diviso** in 4 parti (testa; torso con spallaccio, cintura, corda e fazzoletto;
braccia = maniche + guanti; gambe = braghe + stivali; più un bottoncino) e **low-poly** (10.082 tris, un solido unico,
UV e normal map 2048 cotta dall'alto: con la normal map regge quasi tutto il dettaglio delle lamelle e dei rivetti; la
sua anteprima su Meshy è quella dell'alto, non fidarti). Download gratis col piano Pro. Diversamente da Tripo **ogni
parte è un solido chiuso** (nessuno strato sotto, niente isole separate): la divisione per isole di `tripo_outfit.py`
non serve, va fatta per parte del corpo (etichette prese dal diviso). Dove la vista senza corpo ha un vuoto (nuca tra
calotta e fazzoletto, mento dentro la calotta) Meshy lo riempie con una specie di cuffia: va tagliata. Se si prova, il
passo 3 va adattato (`tripo_outfit.py` legge l'FBX di Tripo girato di -90° su Z) e l'esito si scrive qui. Esperienza Meshy sui capi
singoli: `archivio/meshy.md`.

## 3. Sul corpo e diviso nei 5 capi (headless, ~1 min, gratis)

```
<B> art/blender/characters/char_body_base_male_v09.blend --background --python tools/blender/tripo_outfit.py -- \
    comfy/output/tripo/tripo_outfit_<outfit>_quad.fbx <dir>/views/ghost_front.png <dir>/views/ghost_side.png \
    <dir>/views/body_views.txt <dir>
```
→ `<dir>/tripo_outfit_groups.blend` con `tripo_head`, `tripo_chest`, `tripo_legs`, `tripo_feet`, `tripo_hands`, e
`tripo_outfit_groups.png` (davanti, lato, dietro, un colore per capo): **mostralo all'utente**. Righe: `PLACE` (scala
uniforme dalla larghezza della vista davanti, cima alla cima), `GROUP` (isole e triangoli per capo), `SHIFT_Y`
(avanti-dietro).
Outfit senza copricapo (`runekeeper` base, 2026-12-16): l'isola più alta va nella testa solo se il suo centro è sopra
il collo, altrimenti `GROUP head vuoto` (prima il giaco finiva nella testa e non veniva agganciato al busto). Il blend
del v09 contiene ancora i corpi vecchi (1,74 m): il render di controllo mostra solo `char_body_base_male_v09_game` e i capi.

Cosa fa: legge l'FBX dell'MCP (girato di -90° su Z) o il **GLB della web app** (davanti già verso -y, i pezzi uniti e poi ridivisi per isole; l'FBX della web app è uguale al GLB ma non va girato: usa il GLB); scala e posizione dall'ingombro delle viste; isole assegnate per altezza e ossa
(cappuccio = isola più alta e tutto sopra il collo, tunica = isola più grande e il resto sopra l'orlo, bracciali oltre il
gomito, stivali sotto il ginocchio, braghe tra orlo e anca); avanti-dietro dal centro delle braghe sul centro delle
cosce (senza vista di lato non si ricava: il `seidr` era 23,5 cm avanti). Poi ogni capo si aggancia in avanti-dietro
alla sua parte del corpo con uno spostamento rigido, forma invariata (righe `SNAP`): calotta sulla cima della testa,
torso sul busto, guanti sull'avambraccio e stivali sullo stinco, per lato. Sul `seidr`: bracciali +5,4 cm (i 4–6 cm
corretti allora a mano), torso +2,0, cappuccio e stivali sotto 1 cm. Dillo all'utente coi numeri. Un'isola finita nel
capo sbagliato si sposta a mano via MCP. Dal `raider` (2026-12-15): braghe solo i pezzi che scendono sotto il
ginocchio (camicia sotto il corpetto, cintura e corda finivano nelle braghe), pezzi sopra il collo lontani dal centro
(rivetti dello spallaccio) nel torso, e stivali con la suola sulla pianta del piede (`SNAP feet in altezza`: sul
`raider` Tripo aveva le gambe 8 cm più lunghe e gli stivali sotto il pavimento; dopo, cima a 0,449–0,452).

**Da Meshy** (`raider`, 2026-12-15): `tools/blender/meshy_outfit.py -- <low.glb> <split.glb> <ghost_front> <ghost_side>
<body_views.txt> <out_dir>` (stesso blend del corpo) → `meshy_outfit_groups.blend` con gli stessi nomi `tripo_<capo>`
più `tripo_fill`. Ogni faccia della low-poly prende la parte del diviso più vicina; braccia tagliate all'inizio del
polsino e gambe alla cima degli stivali **misurati sulla versione alta** (salto del raggio, righe `PROFILE`: sul
`raider` polsini a 0,527/0,537, cioè 1–2 cm prima della regola, stivali a 0,436); tra fine della manica corta e polsino
Meshy riempie l'avambraccio scoperto (`tripo_fill`, da togliere). Il corpo esce dal capo di 1–2 cm su circa un quinto
della pelle (alta e low-poly uguali: Meshy non conosce lo spessore del corpo), ma busto, braccio, cosce e stinchi li
nascondono i capi (`hides`): giudica il render con il solo corpo visibile nel gioco (testa, avambracci). Il fazzoletto
il diviso lo mette metà nella testa (dietro) e metà nel torso (davanti): essendo fuso sulla superficie, staccarlo
lascia un buco sotto.

## 4. Ritocchi di forma, capo per capo (Blender dell'utente, via MCP)

Regola dell'utente: **non rovinare il capo**. Nessuna riduzione, levigatura o spinta senza averla detta e approvata,
una alla volta. Per ogni capo:
1. copia `tripo_<capo>_orig` nascosta;
2. `export_wear` (passo 5) e `wear_check.py --slot …`;
3. di' all'utente cosa esce dalle regole e cosa proponi; tocca solo col suo ok, poi `look` a riposo e in posa.

La pelle che esce dove un altro capo la nasconde (`hides`) non conta. Tripo non conosce le lunghezze fisse alle
giunture: correzioni servite sul `seidr` (forma delle sezioni sempre invariata):

| Capo | Problema | Correzione |
|---|---|---|
| Braghe | finivano a 0,441, sotto il ginocchio | fondo di ogni gamba (sotto 0,46) portato alla caviglia (0,068), stretto alla sezione della caviglia ma non troppo: tubo troppo stretto davanti-dietro = tallone e collo del piede fuori in corsa |
| Stivali | cima troppo alta; polpaccio fuori | risvolto e dischi abbassati interi (3,5 cm), gambale e cinghie accorciati solo in altezza tra 0,15 e la cima (cima 0,448, regola 0,435–0,455), piede invariato; dietro il polpaccio spinto in fuori di max 9,4 mm sfumando a zero entro 4 cm |
| Tunica | manica a 0,534 (deve arrivare al polso, 0,699); spalle e colletto a 1,62–1,66 (corpo 1,50), colletto nel mento | manica allungata come le braghe (fine a 0,701); abbassata in modo continuo solo la parte sopra il petto. Non allargata: in profondità copriva già il corpo |
| Bracciali | troppo lunghi verso il gomito; 4–6 cm avanti rispetto all'asse del braccio | lato del gomito compresso lungo il braccio (inizio 0,552, regola 0,545–0,565), polso invariato; ogni sezione spostata indietro dello scarto misurato (retta per lato), borchie spostate intere. Lo spostamento in blocco ora lo fa `SNAP` al passo 3 |
| Guanti (`raider`) | polsino da 0,535 (1 cm prima della finestra); avambraccio nudo che buca il dorso del polsino fino a 12 mm; **dita storte in corsa**: mano del guanto 4–6,5 cm avanti e 2,3 cm sotto quella del corpo (`SNAP` allinea sull'avambraccio, non sulla mano), così `export_wear` dà a ogni dito i pesi del dito vicino sbagliato | lato del gomito compresso lungo il braccio (inizio 0,552), polso fermo; spinta guidata dalla pelle visibile (raggio dalla pelle dell'avambraccio → faccia del guanto bucata, +4 mm, 3 giri, sfumata 2,5 cm), mai dalla mano spenta; borchie (isole < 300 vertici) rimesse alla loro altezza sopra il polsino; mano dal polso in poi rigida (ICP sulla pelle della mano, ~9°) sopra quella del corpo, sfumata su 9 cm (0,64–0,73: con 4 cm il bordo dell'anello si stirava in una punta). Controllo: render in trasparenza mano del guanto su mano del corpo, poi pugni in corsa da vicino |
| Corpetto, maniche (`raider`) | la manica finisce sfrangiata a 0,46 m (lo strappo è il carattere del capo), il polsino parte da 0,552: tra i due l'avambraccio nudo | **tenere la manica originale con gli strappi** (gonfiarla o stirarla la appiattisce: prova scartata dall'utente); sotto, **sotto-manica liscia aderente** da 0,21 a 0,585 (anelli da 32 punti ogni 1,5 cm, raggio dalla pelle con raggi dall'asse, offset 8 → 18 mm), l'inizio nascosto sotto la manica (se parte dove la manica è aperta si vede il bordo); normali del lato −x da invertire (altrimenti in Godot macchie scure); pesi ricalcati da `export_wear` |
| Braghe e stivali (`raider`) | le braghe larghe stavano davanti al gambale (stivale dietro, bucato davanti) | braghe aderenti alla gamba sotto la cima degli stivali: da 0,46 a 0,38 m i vertici vanno verso la pelle (punto più vicino + 6 mm), sfumato; ora entrano negli stivali; dai buchi del gambale si vedono le braghe, non la pelle |
| Braghe (`runekeeper`, corpo v09) | 39% della pelle sotto il giaco fuori fino a 2,8 cm, quasi tutta dietro: braghe 1,5 cm troppo avanti e sottili | indietro di 1,5 cm (sfumato a 0 tra 0,70 e 0,80, così la parte sotto il giaco non lo buca), poi ogni vertice portato a 1 cm dalla pelle (normale del corpo), sfumato su 2,5 cm; restano punti in pieghe della stoffa: lisciatura locale (raggio 4,5 cm, 12 mm). Controllo con punti fitti sulle facce del corpo, non solo sui vertici. **Non ripetere spinte a raggio largo in loop**: rendono il capo bitorzoluto (ripartire da `_orig`) |
| Torso (`runekeeper`) | due rigonfiamenti a forma di seno a x ±0,12, z 1,37 (3–4 cm sopra la forma liscia), più una gobba davanti | sporgenza misurata come (vertice − lisciatura a 30 giri) lungo la normale; nel cerchio di ~10 cm attorno: forma liscia + dettaglio fine (vertice − lisciatura a 3 giri), poi 1 cm dalla pelle. La sola riduzione dell'aria davanti (gobba) non bastava |
| Guanti (`runekeeper`) | mano del guanto 1,5 cm sotto e ruotata di 7–9° rispetto a quella del corpo | ICP rigido della parte oltre il polso sulla mano del corpo, sfumato 0,64–0,73 (come il `raider`); la mano del corpo che resta fuori non conta (`hides = hands`) |
| Polsino dei guanti (`runekeeper`) | guanto da 0,61 (orlo obliquo, dorso ~0,62): con i guanti la manica oltre `sleeve_cut` (0,583) si spegne → anello di pelle fino a 11 cm, che in Blender non si vede (la manica intera lo copre) | controlla sempre con la manica tagliata a `sleeve_cut`; polsino allungato verso il gomito **per angolo** attorno all'asse dell'avambraccio (inizio di ogni spicchio portato a ~0,564, dentro 0,563–0,583), aria dalla pelle tenuta (min 4 mm), bordo escluso dalla lisciatura (sennò rientra di ~1 cm). Uno stiramento unico lungo l'asse non basta: l'orlo obliquo resta corto sul dorso |
| Braghe corte sotto gli stivali (`runekeeper`) | braghe fino a 0,416 con `hides` `shin` (obbligatorio per `check_character.gd`): senza stivali dalla caviglia a 0,416 la gamba non c'è (`wear_check`: «nasconde shin ma finisce…») | **calza aderente** aggiunta alla mesh delle braghe: anelli da 16 punti, 14 tra 0,47 (dentro l'orlo) e 0,085 (≤ caviglia + 1,5 cm), raggio dall'asse ginocchio→caviglia fino alla pelle + 4 mm, normali verso fuori; sotto `leg_cut` finisce in `wear_part_leg_end` e con gli stivali non si disegna. 32 punti ogni 1,5 cm pesavano 3.300 triangoli per niente: ne bastano ~830 |
| Bocca degli stivali (`runekeeper`) | nel viewer, dentro il risvolto largo si vedeva il terreno: con gli stivali le braghe sotto `leg_cut` e lo stinco non si disegnano. In Blender non si vede (braghe intere): **guarda sempre i piedi nel `character_viewer` (`--views=feet`)** | fodera negli stivali: anello piatto a z 0,445 (sotto `leg_cut`), da pelle + 2 mm alla parete dello stivale − 2 mm, 24 spicchi per lato, normali in su |
| Stivali di altezza diversa (`runekeeper`) | Tripo li fa diversi (sinistro 0,500, destro 0,467): abbassarli tutti e due della stessa misura ha portato il destro a 0,432, sotto il taglio delle braghe | meglio ancora: **tieni lo stivale più vicino alla regola e specchialo al posto dell'altro** (paio uguale, meno ritocchi); `wear_lengths.py` ora controlla la cima di ogni stivale (prima solo la più alta). Poi braghe dentro: sotto la cima ogni vertice a 3 mm dentro lo stivale (non sotto la pelle + 1 mm), e dove lo stivale è più stretto della gamba (polpaccio esterno) gambale allargato a pelle + 8 mm, sfumato 2,5 cm |
| Stivali (`runekeeper`) | cima a 0,500 | risvolto (sopra 0,42) abbassato intero, gambale ×0,87 tra 0,15 e il risvolto → cima 0,465; fondo delle braghe sopra 0,43 portato a 0,425 (la V del fondo usciva sopra lo stivale). Nella vista di Blender le «schegge» in cima agli stivali erano le ossa: nascondi `Armature` |
| Cuffia (`raider`) | alta e inclinata indietro sulla testa | `tripo_head` abbassata di 1,3 cm e inclinata di 1° avanti attorno a (0, −0,04, 1,60); 4 cm e 6° coprivano gli occhi |
| Cappuccio | troppo profondo (bordo del viso 6–9 cm avanti), punta 19 cm sopra la testa, buco dietro | rimpicciolito e chiuso dall'utente a mano: la stretta da script lo rendeva sproporzionato. Abbassato 3 cm perché la mantellina appoggi sulla tunica |

**Fondi di maniche e braghe: sempre aperti, con orlo.** Tripo chiude manica e gamba con un tappo (anello piatto con un
buco per polso o caviglia): visto senza bracciali o stivali sembra un tubo squadrato (`seidr` v04, rifatto nella v05).
Dal vivo, sul glb colorato (`wear_<capo>_<outfit>_color_vN.glb`), per ogni lato:
1. piano dal bordo esterno del tappo (vertici oltre il polso o sotto 9 cm, raggio > 3,4 cm per le maniche e > 5 cm
   per le braghe; normale dalla SVD) spostato di 8–10 mm verso il capo, `bmesh.ops.bisect_plane(clear_outer=True)`.
   Non cancellare i vertici del buco: i triangoli lunghi del tappo arrivano a metà avambraccio e si apre il fianco;
2. dal bordo sul piano, `extrude_edge_only` tre volte: prolungamento di 3 cm con 3 mm di svasatura (senza, la manica
   finiva a 0,682 e `WEAR` la scartava: deve arrivare al polso 0,699), orlo di 4 mm verso l'asse, fodera di 3 cm verso
   l'interno fino al raggio del polso (2,6 cm) o della caviglia (4,2 cm), così dal buco non si vede il vuoto. Pesi e UV
   vengono dal bordo (il colore del capo, a tinta unita lì);
3. esporta capo + scheletro, con lo scheletro chiamato **`Armature`** (importando due capi nella stessa scena diventa
   `Armature.001`: nel gioco il capo non si aggancia e resta enorme, anche con `WEAR ok`), poi `finish_wear.py --v NN`.
Costa ~170 triangoli a manica, ~200 a gamba.

Spallacci rigidi e manica fuori asse (torso `huscarl`): stesse correzioni di `capo-singolo.md`, punti 4 e 5.

## 5. Nel gioco, capo per capo

Nel Blender dell'utente via MCP:
```
exec(open(r"<progetto>/tools/blender/tripo_outfit.py", encoding="utf-8").read())
export_wear("tripo_chest", "wear_tunic_<outfit>", r"<dir>/check")
```
(copia del capo coi pesi copiati dalla pelle, forma invariata, sullo scheletro) → `wear_check.py` →
`tools/finish_wear.py <dir>/check/wear_<capo>_<outfit>.glb wear_<capo>_<outfit>` (`SKILL.md`, «Finitura»).
- Cappuccio con mantellina: dopo `export_wear` togli dalla mantellina i pesi delle braccia e ridistribuiscili su petto,
  collo, testa e spalle, se no in corsa si stira.
- `hides` del `seidr`: cappuccio `hair` (il cappuccio piccolo copre la fronte, la testa non sembra pelata), bracciali
  solo `sleeve_end` (mani nude come nel concept).

Il set entra prima **senza colore** (forma e pesi provati nel viewer), poi si colora: il colore si copia sui capi senza
toccarne forma e pesi.

## 6. Colore + PBR

Il colore viene da Tripo (A o B, da scegliere con l'utente: tabella in testa); poi, sempre, parte coperta col colore
giusto (dopo A) e **rifinitura** con `tools/wear_tex_finish.py` (sotto). Su `warden` e `runekeeper` la rifinitura è stata
`--clean`: quella piena del `raider` (v02) l'utente l'ha scartata per il warden (sporcava il capo).

**A. Da testo sul set intero (consigliata, `seidr`)**. Esporta il set sul corpo senza UV né materiali
(`<outfit>_set_da_colorare.glb`): l'utente nella web app di Tripo lo dà al generatore di texture, scheda testo, con una
descrizione del set (materiali e tinte dal concept) e «Rimuovi illuminazione». Il glb che torna ha forma identica (stessi
triangoli in altro ordine, scala ×0,558 e spostato: rimesso a posto combacia entro 0,06 mm), nomi dei capi tenuti,
1024 px a capo (512 i bracciali), nitido. **Solo colore** anche col PBR scelto (ruvidità 0,5 e metallo 0 fissi: la
stoffa sembra plastica) → rifinitura (sotto), o PBR nostro se mancano le mappe.

**B. Da immagini, capo per capo** (~10 crediti + ~5 PBR a capo). Esporta il **solo capo, senza UV né materiali** (un
layer UV rimasto viene tenuto da Tripo e la texture esce a macchie: successo al cappuccio), `tripo_import_model` (upload
grant + PUT, `skip_normalization`, gratis), `tripo_texture_model` con le viste del capo (`left` = lato), 2K, delight,
`original_image`; `tripo_generate_pbr`; `tripo_export_model` GLB 2048. Le immagini devono essere nette e del capo solo:
sul set intero (tunica ~250 px su 1024) le texture uscivano sfocate.

Vecchia strada, in locale: `archivio/colore-ultratex.md` (capi `base` e `huscarl`, script in `tools/_archivio/`).

**Tripo dà un atlante solo per tutto il set** (`raider`, 2026-12-15: 1 materiale, texture 2048 condivisa dai 5 capi, nomi dei capi persi in `Mesh_0..4`): `tripo_uv_transfer.py` (TN di `seidr`, `raider` e `runekeeper`) sul glb di `export_wear` di ogni capo, poi **`tools/blender/tripo_atlas_split.py <capo_col.glb> <out.glb> --size 1024 --maps <cartella>`** (UV del capo reimpacchettate, albedo cotta dall'atlante, un materiale per capo, solo colore; con `--maps` anche normal, ruvidità/metallo di Tripo e occlusione sulle stesse UV, per la rifinitura sotto); la qualità: a 512 lamelle, corda e lacci si impastano, 1024 sì (scelta dell'utente: texture 1024 anche per i non comuni, `wear_rules.py`). Poi `tripo_set_fix_covered.py` (TN di `seidr`, `raider` e `runekeeper`; LAYER e GROW_FROM con `coat`, `cap`, `gloves`) su un set unito dei capi già divisi (identità al posto del json); **la manica del corpetto sotto il polsino va tenuta com'è** (la tinta dominante era il cuoio: sbagliata per la lana), si usa solo l'albedo delle braghe. Poi la **rifinitura** (sotto) al posto del PBR nostro (la v01 del raider, con `wear_zone_pbr.py --dark` e `--normal-from-color`, era slavata e piatta).

**Parte coperta col colore giusto** (dopo A, **sempre, prima del PBR**): Tripo colora il set come lo vede indossato,
quindi la manica sotto i bracciali, il fondo delle braghe negli stivali e la cima sotto la tunica prendono il cuoio del
capo che le copre, e si vedono appena il capo si porta con altri bracciali o stivali o senza (tunica e braghe `seidr`
v03, corrette nella v04):
```
<B> --background --factory-startup --python tools/blender/tripo_set_fix_covered.py -- <set_colorato.glb> \
    <set_to_body.json> <cartella> --max-dist 0.12
```
Esce `<capo>_albedo.png` (da dare a `wear_zone_pbr.py` al posto dell'albedo di Tripo) e la maschera `<capo>_coperto.png`.
Coperto = punto della texture che lungo la normale (avanti o indietro, entro 12 cm) trova un capo più esterno (`LAYER`:
braghe < tunica < stivali, bracciali, cappuccio); da bracciali e stivali la zona si allarga sul loro colore dipinto
(collegato, ed entro 15 cm: fascia staccata dietro il gomito); dal cappuccio no, il suo rosso è anche della tunica.
Triangoli dei capi (`TN`, anche in `tripo_uv_transfer.py`) e strati ci sono per `seidr`, `raider` e `runekeeper`: per un outfit nuovo aggiungi i suoi. Controlla nel viewer ogni capo senza
quelli che lo coprono (`--wear=wear_tunic_<outfit>,wear_trousers_<outfit>`).

**Rifinitura (sempre dopo il colore di Tripo, dal 2026-12-16; piena sul `raider` v02, `--clean` su `warden` e `runekeeper`: vedi sotto)**: profondità e
materiali dalle mappe di `tripo_atlas_split.py --maps`, capo per capo:
```
python -I tools/wear_tex_finish.py <cartella mappe> <capo> <prefisso> [--albedo <coperto>/<capo>_albedo.png]
<B> --background --factory-startup --python tools/blender/ultratex_apply_color.py -- "<capo diviso.glb>" <oggetto> \
    "<prefisso>_color.jpg" "<out.glb>" --orm "<prefisso>_roughness.png" "<prefisso>_metallic.png" --normal "<prefisso>_normal.png"
```
Colore × occlusione (0,30 + 0,70 AO), fessure −30% e spigoli +14% dalla curvatura della normal map, saturazione +15%,
toni allargati tra 0,02 e 0,48; normal vera di Tripo; ruvidità di Tripo ma mai sotto 0,62 (stoffa e cuoio Tripo li dà
lucidi: guanti di plastica); metallo solo dove Tripo lo segna oltre 0,30, cioè quasi mai (il suo metallo è sbagliato:
metà dei guanti sì, bande del casco no; il ferro vero va indicato a mano, da fare). Percorsi assoluti tra virgolette.
- **L'occlusione solo dal capo stesso** (distanza 12 cm): col corpo tra gli occlusori i pettorali facevano macchie nere
  piene sul corpetto; con gli stivali il fondo delle braghe veniva nero e nell'icona (o con altri stivali) sembrava un
  gambale (braghe raider v03). I capi si mischiano tra outfit: niente ombre di un capo sull'altro.
- **Capo di un materiale solo con macchie di Tripo** (guanti raider: dorso ruggine, dita grigio chiaro, nell'icona
  stonavano): `wear_tex_finish.py … --uniform 0.7` porta tinta e luce verso quelle medie del capo, borchie e pieghe restano.
- Se rifai le mappe di un capo, le UV reimpacchettate restano identiche (stesso `pack_islands`): l'albedo di
  `tripo_set_fix_covered.py` resta valida.
- Prima stesura troppo spinta (toni fino a 0,62, saturazione +25%, spigoli +22%): maniche argentate, tutto slavato.
- Guadagno: da vicino netto (lamelle, sciarpa, cintura si staccano); dalla camera di gioco modesto. Per l'«epico» in
  gioco contano di più luce di contorno e disegno (sagoma, colore d'accento).
- **Outfit pulito e nobile (`runekeeper`, 2026-12-16): `--clean`**, scelta dell'utente (v03 al posto della v02 rifinita).
  La rifinitura è tarata su un outfit consumato: su capi scuri di un colore solo (braghe, guanti) l'allargamento dei toni
  triplica gli spigoli della normal map in chiazze chiare «mimetiche», e sporca dove il concept è pulito. Confronta
  sempre le due nel viewer, stessa luce, prima di scegliere. Con `--clean` il colore di Tripo resta com'è (solo parti
  coperte e macchie già sistemate), normal di Tripo, ruvidità ≥ 0,62.
- **Strisce nere sulle cuciture** (giaco `runekeeper`): l'atlante di `tripo_atlas_split.py` sfuma nel nero sul bordo
  delle isole, e nel gioco i bordi diventano tratti neri lungo le cuciture. `--clean` rifà i 4 px di bordo dall'interno
  e allarga il colore fuori dall'isola. Tripo aveva anche dipinto dei tratti neri dentro le isole del giaco: tolti a parte
  (pixel sotto metà della luminosità mediana del capo, colore dal blu normale vicino, senza argento né nero).

**PBR nostro** (vecchia strada, se non ci sono le mappe di Tripo; gratis, dopo A, o dopo B se il PBR di Tripo non convince), capo per capo:
```
python -I tools/wear_zone_pbr.py <albedo del capo> <prefisso> [--base-leather]   # stivali e bracciali: --base-leather
<B> --background --factory-startup --python tools/blender/ultratex_apply_color.py -- <set.glb> <oggetto> \
    <prefisso>_color.png <out.glb> --orm <prefisso>_roughness.png <prefisso>_metallic.png --normal-from-color 1.5
```
Zone dal colore (`<prefisso>_zone.png` per controllarle): stoffa 0,86, bordo rosso 0,82, cuoio 0,62, metallo chiaro →
bronzo con ruvidità 0,38. Senza `--base-leather` il cuoio scuro poco saturo degli stivali finiva stoffa. Le soglie sono
tarate sul `seidr`: con colori nuovi guarda `_zone.png` prima di andare avanti.

**Sui capi del gioco** (headless, forma e pesi invariati): `tools/blender/tripo_set_align.py` (set sul corpo, set
colorato, json; atteso `SETALIGN` < 0,1 mm), poi per ogni capo `tools/blender/tripo_uv_transfer.py` sul glb di
`export_wear` in `check/` (atteso 0 angoli senza faccia esatta) → `finish_wear.py`. Un allineamento unico per tutto il
set: capo per capo l'ICP sbagliava fino a 26 mm (forme simmetriche).

## Problemi noti
- **PG che cade dalla mappa con un capo indossato** (elmo `runekeeper` v01, 2026-12-16): la mesh nel `.glb` si chiamava
  `wear_helmet_runekeeper_col` (dal file `_col` colorato di Tripo) e Godot, coi suffissi dei nomi attivi, crea uno
  `StaticBody3D` per i nomi che finiscono in `_col`; attaccato alla testa, la capsula del PG ci si incastra e viene spinta
  sotto il terreno. Nessun nome di mesh o nodo del capo deve finire in `_col`, `-col`, `_colonly`, `_convcol`, `_rigid`,
  `_navmesh`, `_noimp`, `_occ` (togli il suffisso prima dell'export); per un `.glb` già approvato basta
  `nodes/use_name_suffixes=false` nel suo `.import`. Controllo: nel viewer non deve esserci nessun `StaticBody3D` sotto il PG.

- **Braghe di Tripo strappate in vita sotto il giaco** (braghe `warden` v02, 2026-12-16): Tripo fa la parte coperta dal giaco con lembi, buchi e colori a caso; indossate da sole si vedono. Rifatte come guscio dal corpo (bacino, coscia, stinco) portato sopra la forma delle braghe di Tripo, con il raggio preso solo dalla gamba dello stesso lato (sennò l'interno coscia si aggancia alla gamba opposta), sopra il cavallo una fascia ad anelli col massimo sui vicini (passa sopra la riga tra i glutei), poi colore e normal cotti dalle braghe di Tripo su un UV nuovo. Dettagli nel `.txt` di `wear_trousers_warden_male_model_v03`.

- **Ritocco di forma dopo il colore** (guanti e braghe `warden` v02, 2026-12-16): non si rifà il colore. Ritocca il capo
  nel blend via MCP tenendo la mesh vecchia (`<capo>_v01_mesh`, fake user), salva dal Blender dell'utente le posizioni
  mondo vecchie e nuove e le normali nuove (`.npy`), `export_wear` della forma nuova, poi
  `tools/blender/wear_reshape_colored.py -- <capo colorato.glb> <vecchio.npy> <nuovo.npy> <normali.npy> <check nuovo.glb> <out.glb>`
  (abbina i vertici per posizione, atteso «0 senza abbinamento»; pesi dei vertici spostati dal check nuovo) →
  `finish_wear.py --v NN`. Aggiorna anche `art/wear_bases/<base>/` (capi e set da colorare, che deve combaciare col check).
- **Guanto che sporge dalla manica** (blocco nero al taglio della manica nel gioco): il polsino era più largo della manica
  sotto e dietro (7 contro 4,5 cm). Raggio della manica al taglio su 64 direzioni dall'asse dell'avambraccio, polsino
  riportato 4 mm dentro fino al taglio e raccordato in 5 cm verso il polso, mai sotto pelle + 3 mm.
- **Braghe senza stivali a forma di gambale** (squadrate, punta sul collo del piede, motivo dello stivale): sotto
  `leg_cut` (0,452) le braghe con gli stivali non si vedono, quindi lì sono libere. Raggio dal fondo del ginocchio alla
  pelle + 14 mm verso la caviglia, mai più larghe della fascia visibile dentro lo stivale (0,452–0,467, 4 mm dalla
  parete: con un vincolo solo nella fascia restava una tacca, anello chiaro nel gioco), 6 giri di lisciatura, normali
  lisce (Tripo le dà a facce piatte). Colore: `tools/blender/wear_repaint_below.py -- <in> <out> --below 0.49`
  (colore, normal e ruvidità dalle braghe viste, anche nei margini delle isole: sotto il ginocchio le UV sono isolette
  di un quadrato e col margine nero nel gioco si vede una griglia).
- Uno script che importa due glb con scheletro e ne esporta uno: lo scheletro resta `Armature.001` e nel gioco il capo
  esplode in triangoli enormi, con `WEAR ok` e `CHECK ok` (successo con `wear_reshape_colored.py`, ora lo rinomina).

- `ultratex_apply_color.py --orm` su un glb che ha già la sua ORM (PBR rifatto sul set già con PBR): l'export glTF fonde
  le ORM vecchie e nuove in un PNG (tunica `seidr` v04: «orm-orm.002-orm», 0,5 MB invece di 65 kB). Riparti sempre dal set
  colorato di Tripo senza PBR (`seidr_set_text.glb`).
- Importare un glTF con scheletro nel Blender dell'utente mentre un capo è in modalità modifica: l'importatore aggiunge
  la sua sfera per le ossa (42 vertici, 1 m) **dentro la mesh** del capo e lo sposta nella collezione nascosta
  `glTF_not_exported`; resta anche il suo layer UV. Importa solo in modalità oggetto, e controlla vertici e UV del capo.
- Già descritti nei passi: export di Tripo fermo in coda (passo 2), texture a macchie per un layer UV rimasto (passo 6 B).
- **Pezzo rigido da Tripo (elmo `runekeeper`, 2026-12-16)**: multi-vista HD v3.1 quad senza texture (~20 crediti) dalle
  viste Klein sulla testa v09 (`art/blender/items/wear/runekeeper/elmo/README.txt`); Tripo lo fa guardare verso +X e
  l'importatore glTF di Blender usa `rotation_mode` QUATERNION: impostare `rotation_euler` non fa nulla finché non passi
  a `XYZ`. Scala uniforme e posizione misurate sulla testa (raggi dalla testa: nessuna parte fuori, salvo le fessure),
  Decimate con normali trasferite dall'originale, peso tutto su `B-head`. Colore: strada B (mesh senza UV, face +X,
  `skip_normalization`), torna con la stessa mesh: si rimette a posto con l'ingombro. Elmo chiuso: `hides` solo `hair`
  (il collo sta in `body_head` e scende sotto l'elmo: con `head` si apre un buco).
- **`Image.reload()` di un'immagine venuta da un glb** ricarica quella impacchettata (2048 di Tripo), non il file che hai
  riscritto: carica il file nuovo con `bpy.data.images.load` e mettilo nel nodo.
- **Rune luminose**: maschera di emissione dai glifi già dipinti da Tripo sulla fascia (pixel con blu−rosso > 52 e
  verde−rosso > 30 dentro le facce della fascia), colore azzurro ghiaccio, nodo Emission Color, forza 3.
- **Pezzi rigidi sopra un capo da Tripo (giaco `runekeeper`, 2026-12-16)**: viste Klein dei soli pezzi (poi senza
  manichino), Tripo HD v3.1 **con le parti e senza quad** (parti + quad: il task fallisce), Decimate con normali dalla
  versione alta (10.170 tris, sotto si vedevano bozzi), colore Tripo da immagini, capo unito con **due materiali**
  (scelta dell'utente: niente atlante). Cosa ha dato problemi:
  - pesi copiati **vertice per vertice** dai pezzi grigi a quelli colorati: qualche vertice dello spallaccio prende il
    peso del collo e la faccia si allunga in una fascia. Copiali **per faccia** (ogni faccia al pezzo più vicino, i
    vertici prendono i pesi di quel pezzo);
  - spallaccio rigido al 65% sul braccio: Tripo lo fa arrivare sul petto e a braccia giù si alza «a tenda». Pesi
    sfumati lungo x: dentro (|x| < 0,15 m) petto + spalla, fuori (|x| > 0,25 m) 65% braccio + 35% spalla;
  - facce del giaco sotto i pezzi: toglile solo sotto quelli che stanno col busto (corazza, cintura, collo), non sotto
    gli spallacci (a braccia giù resta il buco nella manica);
  - collo di pelliccia a denti di sega (forma di Tripo): lisciatura Taubin (10 passi, 0,5/−0,53) dei soli vertici del
    collo, il pelo resta nella texture;
  - metallo di Tripo 0,79 sui pezzi: scalato a 0,60 (`WEAR` legge solo il primo materiale e stampa 0,00);
    ruvidità minima 0,5 sull'acciaio (era uno specchio); fasce grigio chiaro dei fianchi scurite in texture;
  - rune: maschera stretta (blu−rosso > 120, verde−rosso > 70, niente sfocatura), forza 1,5: con la maschera larga
    e forza 3 in Godot erano macchie bianche.
- **Pezzo rigido semplice senza generazione (bracciali `runekeeper`, 2026-12-16)**: se nelle viste Klein il pezzo è un
  solido semplice (cono, anello, fascia), costruirlo in Blender da script costa zero crediti e viene più pulito di
  Tripo (pezzo piccolo nelle viste, ~120 px). Anelli attorno all'osso (`B-forearm`), raggio per angolo con raycast
  **dall'esterno verso l'asse** sui capi sotto (coi vertici soli i buchi erano tanti: mesh rade), solo sulla parte
  visibile in gioco (manica senza `wear_part_sleeve_end`), mai più stretto verso il gomito, orli rialzati alle
  estremità, interno chiuso; UV cilindrica, texture disegnata coi colori campionati dagli altri pezzi; peso rigido
  sull'osso. L'orlo di sopra va fin sotto la fine della manica, sennò resta una fessura di pelle.
  L'interno va ad anelli sotto l'esterno, non a cono dritto (usciva dove il braccio si allarga); il polsino del capo
  sotto, coperto dal bracciale, si toglie (spuntava dalla cima nell'icona `--pair`).

