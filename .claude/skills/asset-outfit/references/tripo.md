# Metodo Tripo: capo intero, forma da Tripo messa sul corpo senza deformarla

Provato end-to-end sul torso `huscarl` (v06, poi v07 con spallacci e manica corretti, 2026-12-15). Stesse viste del
concept bloccato sul corpo del metodo Meshy (`meshy.md`, passi 2 e 3). Crediti dell'abbonamento Tripo: ok dell'utente
prima di ogni operazione a pagamento (costi in `credit-rules.md` di `github.com/Tripo-Developer/Tripo-Studio-MCP`).
Storia della prova e numeri: `docs/meshy.md` → «Prova Tripo P2.0 quad».

## Capo intero

Forma più pulita e simmetrica di Meshy (scarto destra-sinistra 0,9 mm contro 11), pezzi già staccati, ma più triangoli
(9.800 contro la guida di 5.000, tenuti dall'utente). Regola dell'utente: **non rovinare il capo**, nessuna riduzione,
levigatura o spinta; ogni modifica di forma va detta e approvata prima, e si fa nel suo Blender via MCP.
1. Forma: l'utente genera nella web app di Tripo (P2.0 Smart Mesh, quad, multi-vista) con le viste del concept bloccato
   sul corpo (le stesse di Meshy) ed esporta FBX in `comfy/output/tripo/`.
2. Colore: `tripo_import_model` (upload grant + PUT, `skip_normalization`, gratis), `tripo_texture_model` con davanti,
   dietro e lato (`left` = vista di lato), 2K, delight, `original_image` (~10 crediti); `tripo_generate_pbr` (~5
   crediti: metallo/ruvidità e normal); `tripo_export_model` GLB 2048 (gratis). La mesh non cambia.
3. Sul corpo, un comando (`tools/blender/tripo_fit.py`, fa da solo i punti 4 e 5):
   ```
   <B> --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/tripo_fit.py -- \
       <tripo.glb> <front.png> <side.png> <body_views.txt> <out_dir> --name wear_<capo>_<outfit> [--sleeve-axis] [--tex 1024]
   ```
   Scala uniforme e spostamento dall'ingombro delle viste (come `meshy_fit_simple.py`), pesi copiati dalla pelle,
   materiale di Tripo tenuto. Scrive `<name>_hires.glb` (texture intere, per l'icona), `<name>_1024.glb` (per
   `finish_wear.py`) e `<name>_fit.blend` (da aprire nel Blender dell'utente per i ritocchi via MCP).
4. **Spallacci rigidi per pezzo**, sempre (riga `PAULDRON`): il capo è pesato in posa a T e coi pesi della pelle la
   piastra si stira a cupola col braccio giù. Pezzi = isole con le cuciture UV unite per posizione; pezzo oltre la testa
   dell'omero 0,65 `B-upperArm` + 0,35 `B-shoulder`, pezzo verso il collo tutto sulla spalla, rivetti coi pesi del pezzo
   su cui stanno. Tutto sul braccio no: la piastra gira in verticale e scopre la spalla. Controlla nella riga che i
   pezzi trovati siano gli spallacci (numero di vertici, uno per lato oltre l'omero).
5. **Manica in asse** (riga `SLEEVE`: scarto in mm al braccio, gomito e polso): Tripo può piegarla in avanti (v07: 70 mm
   al polso, la mano sembrava staccata dal braccio). La correzione sposta la manica, quindi: prima lancia senza
   `--sleeve-axis`, di' all'utente i numeri e cosa farebbe, e rilancia con `--sleeve-axis` solo col suo ok. Sposta
   ogni sezione indietro lungo due rette (braccio e avambraccio, unite al gomito), da 0 in cima alla manica; forma
   delle sezioni invariata; riga `SLEEVE … dopo` entro ~10 mm.
6. Guarda il risultato con le braccia giù (`<name>_fit.blend` nel Blender dell'utente, braccia ruotate di 75°), poi
   `tools/finish_wear.py <name>_1024.glb wear_<capo>_<outfit>`, viewer; la versione alta per l'icona è `<name>_hires.glb`
   (rinominala `…_male_model_vNN_hires.glb` in `art/blender/items/wear/<outfit>/`).
   Prova del comando: rifà la v07 del torso `huscarl` con pesi identici e manica entro 15 mm da quella fatta a mano.

## Outfit intero in un colpo

Provato su `seidr` (2026-12-15) fino al set nel gioco senza colore: una sola generazione dà tutti i capi, coerenti tra
loro e già divisi in pezzi, senza la segmentazione a pagamento. Cartella di lavoro
`art/_inbox/wear_outfit_<outfit>_tripo/` (sotto: `views/`, `check/`, `per_tripo/`). Regola dell'utente come sopra:
nessuna modifica di forma senza averla detta e approvata, una alla volta, nel suo Blender via MCP.

**1. Viste dell'outfit intero** (Klein, gratis): passi 2a–2c di `meshy.md` sul render del corpo, con l'outfit intero al
posto del capo: davanti = concept approvato col corpo tolto; dietro vestito col prompt di `edit_dress_back`; poi
`edit_ghost` (corpo, viso e mani tolti, cappuccio vuoto: altrimenti Tripo genera una testa). Prompt usati:
`art/blender/items/wear/seidr/wear_outfit_seidr_tripo_views/edit_*.txt`.
- **Il lato non riesce**: sul corpo senza braccia Klein disegna sempre un braccio lungo il fianco (3 seed su 3; un secondo
  passaggio lo trasforma in una manica scura che pende). Si va con **davanti e dietro soli**.
- **Viste dei singoli capi, sempre** (regola dell'utente): per il colore servono anche davanti, dietro e lato di ogni
  capo da solo, in primo piano (il capo riempie l'immagine, 1024 px), fondo grigio, senza altri capi né corpo. Ricavale
  con Klein Edit dalle viste dell'outfit appena fatte (stesso disegno), non con un concept nuovo. Controllale: nel dietro
  del `seidr` il cappuccio aveva l'apertura nera del viso, e Tripo l'avrebbe dipinta sulla nuca.

**2. Forma su Tripo** (crediti: ok dell'utente; ~45 s): `tripo_multiview_to_model` con `front` e `back`, `family`
`smart_mesh`, `quad` true, `face_limit` 10000, `symmetry` true, `texture` false (o lo stesso dalla web app). Export FBX
→ `comfy/output/tripo/tripo_outfit_<outfit>_quad.fbx`. Il `seidr` è arrivato in 54 isole: cappuccio con mantellina,
tunica con maniche, braghe fino alla vita (anche sotto la tunica), stivali con risvolti e cinghie, bracciali, cintura,
medaglioni e fibbia a parte.

**3. Sul corpo e diviso nei 5 capi** (headless, ~1 min, gratis):
```
<B> art/blender/characters/char_body_base_male_v07.blend --background --python tools/blender/tripo_outfit.py -- \
    comfy/output/tripo/tripo_outfit_<outfit>_quad.fbx <dir>/views/ghost_front.png <dir>/views/ghost_side.png \
    <dir>/views/body_views.txt <dir>
```
→ `<dir>/tripo_outfit_groups.blend` con `tripo_head`, `tripo_chest`, `tripo_legs`, `tripo_feet`, `tripo_hands`, e
`tripo_outfit_groups.png` (davanti, lato, dietro, un colore per capo): **mostralo all'utente**. Righe:
`PLACE` (scala uniforme dalla larghezza della vista davanti, cima alla cima), `GROUP` (isole e triangoli per capo),
`SHIFT_Y` (avanti-dietro). Cosa fa: FBX girato di -90° su Z (Tripo lo dà col davanti verso +x); scala e posizione
dall'ingombro delle viste come `tripo_fit.py`; isole assegnate per altezza e ossa (cappuccio = isola più alta e tutto
sopra il collo, tunica = isola più grande e il resto sopra l'orlo, bracciali oltre il gomito, stivali sotto il
ginocchio, braghe tra orlo e anca); avanti-dietro dal centro delle braghe sul centro delle cosce del corpo (senza vista
di lato non si ricava: il `seidr` era 23,5 cm avanti). Prova: rifà il `seidr` con gli stessi numeri (triangoli 4.350,
6.038, 1.552, 5.197, 2.606).

**4. Ritocchi di forma, capo per capo** (il file aperto nel Blender dell'utente, via MCP). Per ogni capo: copia
`tripo_<capo>_orig` nascosta, poi `export_wear` (sotto) e `wear_check.py --slot …`; di' all'utente cosa esce dalle
regole e cosa proponi, e tocca solo col suo ok. La pelle che esce dove un altro capo la nasconde (`hides`) non conta.
Le correzioni servite sul `seidr` (Tripo non conosce le lunghezze fisse alle giunture):
| Capo | Problema | Correzione (forma delle sezioni invariata) |
|---|---|---|
| Braghe | finivano a 0,441, sotto il ginocchio | fondo di ogni gamba (sotto 0,46) portato alla caviglia (0,068), stretto alla sezione della caviglia ma non troppo: tubo troppo stretto davanti-dietro = tallone e collo del piede fuori in corsa |
| Stivali | cima troppo alta; polpaccio fuori | risvolto e dischi abbassati interi (3,5 cm), gambale e cinghie accorciati solo in altezza tra 0,15 e la cima (cima 0,448, regola 0,435–0,455), piede invariato; dietro il polpaccio spinto in fuori di max 9,4 mm sfumando a zero entro 4 cm |
| Tunica | manica a 0,534 (deve arrivare al polso, 0,699); spalle e colletto a 1,62–1,66 (corpo 1,50), colletto nel mento | manica allungata come le braghe (fine a 0,701); abbassata in modo continuo solo la parte sopra il petto. Non allargata: in profondità copriva già il corpo |
| Bracciali | troppo lunghi verso il gomito; 4–6 cm avanti rispetto all'asse del braccio | lato del gomito compresso lungo il braccio (inizio 0,552, regola 0,545–0,565), polso invariato; ogni sezione spostata indietro dello scarto misurato (retta per lato), borchie spostate intere |
| Cappuccio | troppo profondo (bordo del viso 6–9 cm avanti), punta 19 cm sopra la testa, buco dietro la testa | rimpicciolito e chiuso dall'utente a mano: la stretta da script sulla testa lo rendeva sproporzionato. Abbassato 3 cm perché la mantellina appoggi sulla tunica |

**5. Nel gioco, capo per capo**: nel Blender dell'utente via MCP
```
exec(open(r"<progetto>/tools/blender/tripo_outfit.py", encoding="utf-8").read())
export_wear("tripo_chest", "wear_tunic_<outfit>", r"<dir>/check")
```
(copia del capo coi pesi copiati dalla pelle, forma invariata, sullo scheletro) → `wear_check.py` → `tools/finish_wear.py
<dir>/check/wear_<capo>_<outfit>.glb wear_<capo>_<outfit>` → viewer. Cappuccio con mantellina: dopo `export_wear` togli
dalla mantellina i pesi delle braccia e ridistribuiscili su petto, collo, testa e spalle, sennò in corsa si stira.
`hides` del `seidr`: cappuccio `hair` (i capelli restano nascosti; il cappuccio rimpicciolito copre la fronte e la testa
non sembra pelata), bracciali solo `sleeve_end` (mani nude come nel concept).

**6. Colore, capo per capo**: si esporta il **solo capo, senza UV né materiali** (un layer UV rimasto viene tenuto da
Tripo e la texture esce a macchie: successo al cappuccio), import, texture con le viste del capo (~10 crediti), PBR
(~5), export GLB 2048; controllo davanti, dietro e lati in Blender prima del capo dopo. Sul set intero le texture
uscivano sfocate (la tunica occupa ~250 px su 1024 nelle viste del corpo intero, e Tripo dà 1024 px a capo, 512 ai
bracciali). Ripiego se mancano le viste dei capi: ritaglio ingrandito dalle viste dell'outfit con il resto dipinto di
grigio (maschera sul colore del capo), più morbido.
**Colore del set intero da testo** (strada preferita, `seidr` 2026-12-15): l'utente, nella web app di Tripo, dà il set
senza UV (`seidr_set_da_colorare.glb`) al generatore di texture nella scheda testo, con una descrizione del set e
«Rimuovi illuminazione». Il glb che torna: forma identica (stessi triangoli in altro ordine, scala ×0,558 e spostato:
rimesso a posto combacia entro 0,06 mm), nomi dei capi tenuti, 1024 px a capo (512 i bracciali), molto più nitido che
dalle viste; **solo il colore**, anche col PBR scelto (ruvidità 0,5 e metallo 0 fissi: la stoffa sembra plastica).
PBR nostro, gratis, capo per capo:
```
python -I tools/wear_zone_pbr.py <albedo del capo> <prefisso> [--base-leather]   # stivali e bracciali: --base-leather
blender.exe --background --factory-startup --python tools/blender/ultratex_apply_color.py -- <set.glb> <oggetto> \
    <prefisso>_color.png <out.glb> --orm <prefisso>_roughness.png <prefisso>_metallic.png --normal-from-color 1.5
```
Zone dal colore (`<prefisso>_zone.png` per controllarle): stoffa 0,86, bordo rosso 0,82, cuoio 0,62, medaglioni color
crema → bronzo, ruvidità 0,38 e metallici. Senza `--base-leather` il cuoio scuro poco saturo degli stivali finiva stoffa.
Sui capi del gioco (headless, forma e pesi invariati): `tools/blender/tripo_set_align.py` (set sul corpo
`seidr_set_da_colorare.glb`, set colorato, json; atteso `SETALIGN` < 0,1 mm), poi per ogni capo
`tools/blender/tripo_uv_transfer.py` sul glb di `export_wear` in `check/` (atteso 0 angoli senza faccia esatta) →
`finish_wear.py`. Un allineamento unico per tutto il set: capo per capo l'ICP sbagliava fino a 26 mm (forme simmetriche).

**Problemi noti**
- L'export di Tripo può restare in coda da 15 minuti a oltre un'ora e poi scadere (`expire` dopo 30 min): se è fermo
  oltre 20 minuti, annulla e rilancia, o esporta dalla web app. I modelli fatti via MCP possono non comparire tra gli
  asset della web app.
- Importare un glTF con scheletro nel Blender dell'utente mentre un capo è in modalità modifica: l'importatore aggiunge
  la sua sfera per le ossa (42 vertici, 1 m) **dentro la mesh** del capo e lo sposta nella collezione nascosta
  `glTF_not_exported`; resta anche il suo layer UV. Importa solo in oggetto, e controlla vertici e UV del capo dopo.
