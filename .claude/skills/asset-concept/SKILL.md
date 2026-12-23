---
name: asset-concept
description: Genera da zero i concept di un nuovo asset del gioco (strumento, arma, albero, roccia, minerale…) con ComfyUI/FLUX.2 Klein nello stile del progetto, e li mette in art/_inbox per la scelta. Usala quando l'utente dice "fammi un'accetta", "crea il concept di…", "genera una spada", "nuovo asset …", "proviamo a fare un albero", "concept dell'outfit", "concept della tunica", "concept del capo", "disegna i vestiti del PG", anche senza nominare la skill. Per modificare un'immagine che esiste già usa asset-edit.
---

# asset-concept

Crea 4 candidati di un oggetto nuovo e li mette in `art/_inbox/<categoria>_<oggetto>/`.

## 1. Capire cosa serve
Dalla richiesta ricava: **oggetto** (nome inglese, minuscolo: `axe`, `sword`, `pine_tree`), **categoria** e **variante** (default `base`).
Categoria → prefisso file e cartella (vedi `art/README.md`):

| Prefisso | Cartella |
|---|---|
| `tool` | `items/tools` |
| `weapon` | `items/weapons` |
| `tree` | `environment/trees` |
| `plant` | `environment/plants` |
| `rock` | `environment/rocks` |
| `ore` | `environment/ores` |
| `build` | `environment/buildings/<pezzo>` (pezzi della Costruzione, stesso id del `.tres` in `data/build/`: `build_chest_wood`; il baule ha il coperchio separato, da dire nel prompt con «separate part with a clear seam line»; primo: baule, 2026-12-16) |
| `ruin` | `environment/ruins` (rovine delle zone, 2026-12-18: `ruin_hut`, `ruin_palisade`, `ruin_cart`; si guardano dall'alto, quindi l'interno deve vedersi: niente tetto intero) |
| `creature` | `creatures/<animale>` (nemici e animali; prompt: «standing calmly on all four legs in a neutral pose, legs straight and slightly apart, all four paws … clearly visible, mouth closed» + `FRAMING` con «single creature, whole body visible from nose to tail tip … side view in three-quarter profile»: zampe separate per scheletro e 3D. «a few old scars» dà tagli rossi freschi: evitarlo o toglierli con `asset-edit`. Primo: lupo, 2026-12-15. **Bipedi** (rig umanoide Meshy): vista di fronte in A-pose, non di profilo: «standing upright in a relaxed A-pose, both arms held straight and slightly away from the body, hands open and clearly separated from the hips, legs straight and slightly apart, feet flat» + «front three-quarter view», niente borse o cinghie che pendono (vanno tolte con `asset-edit`). Primo: draugr, 2026-12-19, `art/concept/creatures/draugr/`) |
| `bag` | `items/bags` (zaini e sacchi che allargano lo Zaino; primo: `bag_backpack`, 2026-12-19; sacco morbido in piedi sul fondo, patta di cuoio, fune legata in vita, niente che penzola) |
| `ui` | `ui/<cosa>` (artwork non quadrati come quello di caricamento: `--width 1344 --height 768`; il PG va descritto capo per capo come nel concept dell'outfit, prima prova scartata perché era un vichingo qualsiasi) |
| `wear` | `items/wear/<outfit>` (vestiti e armature; concept = outfit intero sul PG con `FRAMING_WEAR`, fronte e retro; inbox `wear_outfit_<outfit>`, file `wear_outfit_<outfit>_concept_candN.png`; regole in `docs/character.md` → "Outfit: capi, nomi e rarità"; un capo singolo per il 3D: inbox `wear_<capo>_<outfit>`, `FRAMING_WEAR_PIECE`; prompt e scarto dei candidati: passo 2 qui sotto, «Capo singolo»; viste per il 3D: `asset-outfit`) |

Se la categoria non esiste ancora, chiedila all'utente e poi aggiungila qui, in `art/README.md` e in `art/style-guide.md`.
Chiedi solo se è davvero ambiguo; altrimenti procedi.

## 2. Scrivere il prompt
Leggi `art/style-guide.md` (sempre: può essere cambiata). Prompt = descrizione fisica dell'oggetto + `STYLE_OBJECT` + `FRAMING` (per `wear`: `FRAMING_WEAR`).
- La descrizione dice **la forma** in modo esplicito (parti, proporzioni, cosa c'è a destra e a sinistra): FLUX segue la forma solo se la descrivi. Es. per il piccone ha funzionato "T-shaped head, long curved double-ended pick, pointed spike on both sides".
- Oggetti da impugnare (strumenti, armi): aggiungi `long straight slender wooden handle` e descrivi la testa come parte separata e più larga; regole in `art/style-guide.md` → "Oggetti da impugnare".
- Materiale: per la variante `base` usa ferro/legno standard della style guide; per altre varianti la frase della tabella materiali.
- Vestiti (`wear`): il PG vestito, uomo atletico normale alto 1,85 m (corpo v09), con ogni capo descritto per parte del corpo (testa, torso, mani, gambe, piedi): forma, lunghezza, materiale, colore. Capi aderenti al corpo: si modellano dalla sua superficie. I pezzi che danno profondità (piastre, spallacci, bracciali, cintura con fibbia, borse, bordi spessi, pelliccia) si descrivono come pezzi distinti e spessi sopra lo strato sotto, con `WEAR_LAYERS` della style guide: diventano geometria separata nel 3D (skill `asset-outfit`); un outfit tutto allo stesso livello dà capi piatti.
- **Capo singolo** (`wear`, inbox `wear_<capo>_<outfit>`): solo per un capo **nuovo** da aggiungere a un outfit già fatto (o un capo a sé). I capi di un outfit col suo concept non passano da qui: le loro viste si ricavano dalle viste dell'outfit (`asset-outfit` → `references/outfit-intero.md`, passo 1). Descrizione del capo con le frasi `WEAR_LIMITS` degli slot che tocca + `STYLE_OBJECT` + `FRAMING_WEAR_PIECE` adattato al capo, e sempre «no mannequin, no stand, no head/body/skin», «floating, no shadow on the ground» (basi e ombre diventano geometria nel 3D). Vista per capo: tunica e giacche «sleeves stretched straight out horizontally to the sides, front view»; braghe «legs standing straight and slightly apart, front view»; stivali «the pair only … standing straight side by side slightly apart, toes pointing forward, front three-quarter view»; guanti «the pair only … standing upright side by side, open bracer end at the top and knuckles at the bottom, backs of the hands facing the viewer, front view»; copricapi «three-quarter front view slightly from above». Prompt approvati da cui partire: i `.txt` accanto ai concept in `art/concept/items/wear/`. Prima di mostrare, scarta (dicendo il motivo) i candidati con manichino, testa o supporto visibili, ombra o base sotto; capo tagliato o più oggetti; parti molli che pendono; capo liscio quando il concept dell'outfit ha pezzi sovrapposti; aspetto moderno; sagoma lontana dal corpo; tinta diversa dal concept dell'outfit; lunghezze fuori regola (manica che finisce fuori dal guanto, torso sotto il ginocchio, stivali bassi). Se ne passano meno di due, rigenera con seed nuovo correggendo il prompt. Le viste del capo per il 3D le fa `asset-outfit`.
- Mai nomi di giochi esistenti.
- Se esiste già un concept approvato della stessa categoria (`art/concept/...`), mantieni coerenti manico, materiali e inquadratura.

Scrivi il prompt in `art/_inbox/<prefisso>_<oggetto>/prompt.txt`.

## 3. Generare
1. `server_info` (comfy-mcp): `server.running` deve essere true. Se no, chiedi all'utente di avviare ComfyUI da Comfy Desktop e fermati.
2. Dalla radice del progetto:
   `python comfy/tools/prep.py t2i --prompt-file art/_inbox/<p>_<o>/prompt.txt --prefix frostborn-like/<p>_<o> --seed <seed> --batch 4`
   Seed: uno nuovo (es. numero a caso); annotalo.
3. `validate_workflow` su `comfy/workflows/klein4b_t2i.json` → deve essere `valid: true`.
4. `run_workflow` (wait, timeout 110). Il primo run dopo l'avvio carica i modelli (~40 s), poi ~10 s.
5. `fetch_outputs(prompt_id, out_dir=comfy/output, inline_images=true)`.
6. Copia i 4 file in inbox come `<p>_<o>_<variante>_concept_cand1..4.png` e aggiungi a `prompt.txt` le righe `seed: …`, `batch: 4`, `workflow: klein4b_t2i`, `prompt_id: …`.

## 4. Mostrare
Mostra le 4 immagini (SendUserFile, display render) con un giudizio breve per ognuna: forma giusta? leggibile? adatta al 3D?
Proponi la migliore e chiedi quale approvare (→ `asset-approve`) o cosa correggere (→ `asset-edit` se va ritoccata, nuova generazione se la forma è sbagliata in tutte).

## Problemi noti
- `set_workflow_slot` di comfy-mcp sfasa i valori dei subgraph Klein → usare solo `prep.py`.
- Cambiare il prompt con lo stesso seed produce immagini diverse: per ritoccare un'immagine scelta usare `asset-edit`, non rigenerare.
- **Capi dalle schermate dell'utente** (esploratore, 2026-12-23): l'utente vuole il suo riferimento seguito da vicino, con dettagli e colori cambiati. Le figure intere da testo (`t2i`) se ne allontanano; funziona `prep.py edit` su ogni schermata, un capo per volta: «Redraw this small blurry painted icon as one sharp detailed finished garment, keeping the same kind of garment, the same overall shape, the same proportions and the same three-quarter view. Remove [sfondo, contorno, simboli]. [capo com'è]. Changes: [dettagli e colori nuovi]», poi `STYLE_OBJECT` e la coda del capo singolo («The garment only, empty and hollow inside, floating, no body…»). Due giochi di colori per far scegliere. Un capo che nelle schermate manca (guanti) si fa col `t2i`, stesse tinte.
- Workflow t2i aperto nell'editor di ComfyUI con modelli "mancanti" e valori sfasati di uno (unet = qwen, clip = vae): l'editor legge `widgets_values` del subgraph nell'ordine di `proxyWidgets`, comfy-cli nell'ordine degli input. `prep.py` ora riallinea `proxyWidgets` all'ordine degli input; se si riscarica il template, rilanciare `prep.py` prima di aprirlo. Dal JSON è stato tolto anche il ramo "base" non distilled (modello `flux-2-klein-base-4b` non installato) e il link di download bf16 del caricatore UNET: in un template riscaricato vanno tolti di nuovo.
- Oggetti lunghi (lance, aste) escono corti e tozzi in 1024²: scrivere "very long thin … with very long slender proportions" e "placed diagonally from the bottom left corner to the top right corner of the image" (ha funzionato con la lancia).
- "charred"/"fire hardened" fa uscire braci accese e fuoco: evitarlo nel t2i; per una punta scurita meglio un `asset-edit` con "slightly darker brown … not black, no embers, no fire, no glow".
- Immagini che devono rispettare una disposizione (es. terreno del plastico della mappa del mondo, `ui/world_map`): il t2i inventa la sua (sempre simmetrica, un cerchio al centro). Fare una bozza a macchie di colore al posto giusto (`tools/world_map_guide.py`) e ridipingerla con `prep.py edit` + prompt che dice «keep the same layout» e cosa diventa ogni colore. Le linee dritte della bozza (sentieri) restano: meglio non disegnarle o toglierle dopo con un edit.
- Concept dell'outfit disegnato sul corpo (come `seidr`, `raider`, `runekeeper`): `prep.py edit` su `v09_body_front.png` (vista base del corpo v09, già in `ComfyUI-Shared/input/`; per il dietro `v09_body_back.png`), prompt del passo 1 di `art/concept/items/wear/runekeeper/wear_outfit_runekeeper_concept_v01.txt` (posa a T in apertura). Il corpo v09 è tarato sulla figura che Klein disegna: testa e spalle restano a misura (prova del 2026-12-16, `art/blender/characters/body_views_v09/prova_klein/`). Subito dopo, gratis: `python tools/views/outline.py Z:/Comfy-Desktop/ComfyUI-Shared/input/v09_body_front.png <cand> <out>` per vedere che testa, spalle e braccia stiano dentro i capi, e `view_check.py` per le lunghezze («Regole dei capi»): un candidato fuori misura si scarta qui, non dopo. Non usare più le viste del corpo v07 (`body_front.png`, `raider_body_*.png`). L'immagine va in `Z:/Comfy-Desktop/ComfyUI-Shared/input/` (nella cartella `input` dell'installazione dà «Invalid image file» e `run_workflow` fallisce senza dettagli: guardare `get_logs`). `edit` non ha `--batch`: un `prep.py` per seed, copia del workflow nello scratchpad e un `run_workflow(wait=False)` per copia.
- Concept dell'outfit sul corpo che perde la posa a T (`runekeeper`, armatura pesante, 2026-12-16: 2 seed su 2, braccia abbassate o doppie, T del manichino più braccia armate lungo i fianchi): aprire il prompt con «Keep this grey mannequin in exactly the same T pose, with both arms stretched straight out horizontally… the arms are never lowered and there are only two arms» e descrivere maniche e guanti «along the horizontal arms». Così 2 seed su 2 giusti.
- Ritocco Klein che toglie un pezzo dalla gonna o dalle gambe: può spianare anche la trapuntatura del capo vicino (`runekeeper`, 2 seed su 2). Si rimette con un secondo edit «add the same diamond quilting pattern of the sleeves…».
- `Remove-Item` con wildcard nel path è bloccato: per svuotare una cartella usa `Get-ChildItem -LiteralPath <dir> -File | Remove-Item`.
- Cespuglio basso (2026-12-18): «low dense round wild juniper bush … blue-green» dà 4 palle bluastre quasi sferiche con le radici scoperte sotto. Funziona «a low wide … shrub shaped like a flattened mound, twice as wide as it is tall … the foliage reaches all the way down to the ground and completely hides the base, no trunk, no roots … dull olive-green … not a sphere» (`art/concept/environment/plants/bush/`).
- Fucina (2026-12-18): «accordion leather bellows … resting on a trestle» dà una tenda in piedi dietro il focolare (8 su 8). Funziona «hand bellows shaped like a big teardrop, two flat pear-shaped wooden boards … lying horizontally … no curtain, no frame». L'incudine classica moderna esce col manico laterale o tozza; quella vichinga «squat squared block of dark iron with a short blunt beak, sunk into the top of a thick round tree stump» è piaciuta. Ingrandire una parte con `edit`: «twice as big» la trasforma in un cubo; «one and a half times bigger, keeping exactly its same shape … wider than it is tall … not a cube; the stump stays the same size» funziona.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md, regola di auto-aggiornamento).
