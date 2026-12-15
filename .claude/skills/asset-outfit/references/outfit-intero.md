# Outfit intero in un colpo: i comandi passo per passo

Riferimento del flusso principale di `SKILL.md`. Provato end-to-end su `seidr` (2026-12-15: 5 capi colorati, nel gioco,
icone; storia e numeri in `docs/meshy.md` → «Prova Tripo: outfit `seidr` intero in un colpo»). Cartella di lavoro
`art/_inbox/wear_outfit_<outfit>_tripo/` (sotto: `views/`, `check/`, `per_tripo/`). Prompt Klein usati:
`art/blender/items/wear/seidr/wear_outfit_seidr_tripo_views/edit_*.txt`.

Comandi: `<B>` = `"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"`, `<G>` = Godot console, percorsi assoluti `Z:/...`
per Blender.

## 1. Viste dell'outfit (Klein, gratis)

Sul render del corpo (`tools/blender/body_views.py`, scrive anche `body_views.txt` con le misure), con l'outfit intero:
- **davanti** = concept approvato col corpo tolto;
- **dietro** = vestito col prompt di `edit_dress_back`;
- poi `edit_ghost` su tutte e due: corpo, viso e mani tolti, cappuccio vuoto (se no Tripo genera una testa).
- **Il lato non riesce**: sul corpo senza braccia Klein disegna sempre un braccio lungo il fianco (3 seed su 3). Si va
  con **davanti e dietro soli**.
- **Viste dei singoli capi, sempre** (regola dell'utente): davanti, dietro, lato di ogni capo da solo, in primo piano
  (riempie l'immagine, 1024 px), fondo grigio, senza altri capi né corpo. Con Klein Edit dalle viste dell'outfit (stesso
  disegno), non con un concept nuovo. Servono al colore da immagini e all'icona di confronto. Controllale: nel dietro
  del `seidr` il cappuccio aveva l'apertura nera del viso, e Tripo l'avrebbe dipinta sulla nuca.

Mostra le viste all'utente prima di spendere crediti.

## 2. Forma 3D (a crediti: ok dell'utente)

**Tripo** (consigliato, ~45 s): `tripo_multiview_to_model` con `front` e `back`, `family` `smart_mesh`, `quad` true,
`face_limit` 10000, `symmetry` true, `texture` false (oppure lo stesso dalla web app). Export FBX →
`comfy/output/tripo/tripo_outfit_<outfit>_quad.fbx`. Il `seidr` è arrivato in 54 isole già separate (cappuccio con
mantellina, tunica con maniche, braghe fino alla vita, stivali con risvolti e cinghie, bracciali, cintura, medaglioni):
niente segmentazione a pagamento.
- L'export di Tripo può restare in coda da 15 minuti a oltre un'ora e poi scadere (`expire` dopo 30 min): oltre 20
  minuti annulla e rilancia, o esporta dalla web app. I modelli fatti via MCP possono non comparire nella web app.

**Meshy** (alternativa, **outfit intero non ancora provato**): `multi_image_to_3d` con le stesse viste, meshy-7.5 senza
texture (~20 crediti), poi Auto Split via REST (`tools/meshy/meshy_api.py`). Se si prova, il passo 3 va adattato
(`tripo_outfit.py` legge l'FBX di Tripo girato di -90° su Z) e l'esito si scrive qui. Esperienza Meshy sui capi
singoli: `archivio/meshy.md`.

## 3. Sul corpo e diviso nei 5 capi (headless, ~1 min, gratis)

```
<B> art/blender/characters/char_body_base_male_v07.blend --background --python tools/blender/tripo_outfit.py -- \
    comfy/output/tripo/tripo_outfit_<outfit>_quad.fbx <dir>/views/ghost_front.png <dir>/views/ghost_side.png \
    <dir>/views/body_views.txt <dir>
```
→ `<dir>/tripo_outfit_groups.blend` con `tripo_head`, `tripo_chest`, `tripo_legs`, `tripo_feet`, `tripo_hands`, e
`tripo_outfit_groups.png` (davanti, lato, dietro, un colore per capo): **mostralo all'utente**. Righe: `PLACE` (scala
uniforme dalla larghezza della vista davanti, cima alla cima), `GROUP` (isole e triangoli per capo), `SHIFT_Y`
(avanti-dietro).

Cosa fa: FBX girato di -90° su Z; scala e posizione dall'ingombro delle viste; isole assegnate per altezza e ossa
(cappuccio = isola più alta e tutto sopra il collo, tunica = isola più grande e il resto sopra l'orlo, bracciali oltre il
gomito, stivali sotto il ginocchio, braghe tra orlo e anca); avanti-dietro dal centro delle braghe sul centro delle
cosce (senza vista di lato non si ricava: il `seidr` era 23,5 cm avanti). Un'isola finita nel capo sbagliato si sposta
a mano via MCP.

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
| Bracciali | troppo lunghi verso il gomito; 4–6 cm avanti rispetto all'asse del braccio | lato del gomito compresso lungo il braccio (inizio 0,552, regola 0,545–0,565), polso invariato; ogni sezione spostata indietro dello scarto misurato (retta per lato), borchie spostate intere |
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

Tre strade, da scegliere con l'utente (`SKILL.md`, passo 6):

**A. Da testo sul set intero (consigliata, `seidr`)**. Esporta il set sul corpo senza UV né materiali
(`<outfit>_set_da_colorare.glb`): l'utente nella web app di Tripo lo dà al generatore di texture, scheda testo, con una
descrizione del set (materiali e tinte dal concept) e «Rimuovi illuminazione». Il glb che torna ha forma identica (stessi
triangoli in altro ordine, scala ×0,558 e spostato: rimesso a posto combacia entro 0,06 mm), nomi dei capi tenuti,
1024 px a capo (512 i bracciali), nitido. **Solo colore** anche col PBR scelto (ruvidità 0,5 e metallo 0 fissi: la
stoffa sembra plastica) → PBR nostro (sotto).

**B. Da immagini, capo per capo** (~10 crediti + ~5 PBR a capo). Esporta il **solo capo, senza UV né materiali** (un
layer UV rimasto viene tenuto da Tripo e la texture esce a macchie: successo al cappuccio), `tripo_import_model` (upload
grant + PUT, `skip_normalization`, gratis), `tripo_texture_model` con le viste del capo (`left` = lato), 2K, delight,
`original_image`; `tripo_generate_pbr`; `tripo_export_model` GLB 2048. Le immagini devono essere nette e del capo solo:
sul set intero (tunica ~250 px su 1024) le texture uscivano sfocate.

**C. In locale con UltraTex** (gratis, più lavoro): `archivio/colore-ultratex.md`. Usata sui capi `base` e `huscarl`
prima di Tripo.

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
Triangoli dei capi (`TN`) e strati sono del `seidr`: per un outfit nuovo aggiornali. Controlla nel viewer ogni capo senza
quelli che lo coprono (`--wear=wear_tunic_<outfit>,wear_trousers_<outfit>`).

**PBR nostro** (gratis, dopo A, o dopo B se il PBR di Tripo non convince), capo per capo:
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

- `ultratex_apply_color.py --orm` su un glb che ha già la sua ORM (PBR rifatto sul set già con PBR): l'export glTF fonde
  le ORM vecchie e nuove in un PNG (tunica `seidr` v04: «orm-orm.002-orm», 0,5 MB invece di 65 kB). Riparti sempre dal set
  colorato di Tripo senza PBR (`seidr_set_text.glb`).
- Importare un glTF con scheletro nel Blender dell'utente mentre un capo è in modalità modifica: l'importatore aggiunge
  la sua sfera per le ossa (42 vertici, 1 m) **dentro la mesh** del capo e lo sposta nella collezione nascosta
  `glTF_not_exported`; resta anche il suo layer UV. Importa solo in modalità oggetto, e controlla vertici e UV del capo.
- Export di Tripo fermo in coda: passo 2.
- Texture a macchie: layer UV rimasto nel glb dato a Tripo (passo 6 B).
