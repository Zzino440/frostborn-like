# Bozza per la skill asset-outfit: metodo Meshy

Da applicare in `.claude/skills/asset-outfit/` (questa sessione non può scrivere in `.claude`). Tre modifiche:
1. nuovo file `references/meshy.md` = la sezione «references/meshy.md» qui sotto, così com'è;
2. in `SKILL.md`, **prima** di «## Scegli il percorso (prima di tutto, e dillo all'utente)», la sezione «Scegli il
   metodo» qui sotto; il titolo esistente diventa «## Scegli il percorso (metodo standard; dillo all'utente)»;
3. in `SKILL.md`: nella tabella dei percorsi, riga «torso misto», colonna Stato → «**manca il comando** (vedi sotto);
   **col metodo Meshy si fa** (torso `huscarl` v04)»; nella `description` del frontmatter, dopo «controllo unico
   `WEAR ok`,» aggiungere «oppure, a scelta dell'utente col consiglio della skill, il metodo Meshy (concept disegnato
   sul render del corpo, capo intero da Meshy multi-vista, messo sul corpo da script, crediti con ok),» e tra le frasi
   di attivazione «"fallo con Meshy", "metodo Meshy o TRELLIS?"».

---

## Sezione per SKILL.md

## Scegli il metodo: standard (TRELLIS e basi) o Meshy (chiedilo sempre, prima di tutto)

Dal 2026-12-13 c'è un secondo metodo, **Meshy** (`references/meshy.md`): il concept si disegna sul render del corpo,
Meshy ne fa il capo intero già della misura del PG, uno script lo mette sul corpo. **Prima di partire chiedi
all'utente quale usare**, con un consiglio motivato da questa tabella e i costi; decide lui.

| Il capo è… | Consiglio | Perché |
|---|---|---|
| torso o braghe **misti** (maglia o stoffa + pettorale, spallacci, falde, ginocchiere) | **Meshy** | lo standard non ha ancora il comando del capo misto; Meshy dà volumi e rilievi veri (torso `huscarl` v04) |
| raro o più, con molto rilievo (piastre, rivetti, incisioni) | **Meshy** | il rilievo viene dalla versione alta di Meshy; con TRELLIS esce rotto o piatto |
| morbido semplice e comune (tunica, braghe di stoffa, cuffia) | **standard** (morbido) | gratis, collaudato su tutti gli slot; Meshy non aggiunge molto |
| mani, piedi, testa a pezzi rigidi (bracciali, stivali a piastre, elmo) | **standard** (rigido) | pezzi su un osso solo dalle basi; Meshy lì non è provato e fa una superficie sola |
| il concept non si può disegnare sul corpo (mantello che pende, oggetti lontani dal corpo) | **standard** | il metodo Meshy vive del concept bloccato sul corpo |

Costi da dire: Meshy **20 crediti** a capo (più eventuali rigenerazioni, sempre con ok: regole in `TODO.md` →
«Urgente» e `references/meshy.md`), ~10 minuti di macchina; standard gratis, più lungo se manca la base dello slot.
Col metodo Meshy l'ordine dei passi è in `references/meshy.md` (M1–M7); poi taglio, prova, controlli e approvazione
sono quelli del metodo standard.

---

## references/meshy.md

# Metodo Meshy: capo intero da viste disegnate sul corpo

Provato end-to-end il 2026-12-13 sul torso `huscarl` (v04, `WEAR ok`, viewer). Storia delle prove, numeri e scarti:
`docs/meshy.md`. Quando sceglierlo: `SKILL.md` → «Scegli il metodo».

L'idea: il concept si disegna **sopra il render del nostro corpo**, senza che la figura si muova. Così il modello di
Meshy nasce della misura del PG: basta una scala e uno spostamento, i pesi si copiano dalla pelle. Niente scultura
premuta, niente pezzi cercati uno per uno (i due modi provati prima, che rovinavano Meshy o non convergevano).

## Crediti (regola dell'utente, sempre)

Prima di ogni chiamata a pagamento: input (immagini), parametri e costo, e si aspetta l'ok. Mai rigenerare senza aver
capito cosa è andato storto; mai un `request_id` nuovo per una generazione dall'esito incerto. Un capo costa **20
crediti** (multi-vista meshy-7.5 senza texture); il remesh di Meshy (+5) non serve. Tutto il resto è gratis (Klein,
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
→ `meshy_front/back/side.png` (mani tolte oltre i polsini) e `meshy_inputs_sheet.png`: **mostralo all'utente**. Le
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
    <dir>/<c>.glb --name wear_<capo>_<outfit> [--tris 5000] [--tex 1024]
```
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

- Provato solo sul **torso**. Braghe: dovrebbe funzionare uguale (da verificare i pesi tra le gambe). Mani, piedi,
  testa: non provati; lì i pezzi rigidi su un osso solo contano di più e il metodo standard ha già le basi.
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
