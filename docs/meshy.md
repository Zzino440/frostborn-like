# Meshy nel flusso degli asset: piano di prova

Le prove su `huscarl` e `seidr` riguardano outfit fuori dal gioco dal 2026-12-16 (corpo v07) e tolti dal progetto il 2026-12-28 (storia di git); i percorsi in `art/_inbox/` citati qui non esistono più (inbox vuota).

> Script e riferimenti dei metodi vecchi (`tools/_archivio/`, `references/archivio/`, `tools/blender/meshy_outfit.py`, UltraTex) eliminati il 2026-12-23: dove sono citati qui sotto è storia, i file si ritrovano in git al commit `ac24ba46`.

Iniziato il 2026-12-13. Abbonamento Pro dell'utente, server MCP remoto `meshy` in `.mcp.json` (login con `/mcp`). Voci aperte in `TODO.md` → «Urgente»; standard attuale dei capi in `docs/character.md` → «Standard dei capi».

**Obiettivo**: usare tutto quello che Meshy dà di più, senza che i passi del flusso attuale lo peggiorino.

**Crediti**: ogni passo a pagamento si mostra prima (input, parametri, costo) e parte solo con l'ok dell'utente; niente rigenerazioni senza aver capito il difetto. Gli input si preparano gratis in locale (Klein, Blender).

**Metodo riproducibile (2026-12-13)**: concept bloccato sul corpo → Meshy multi-vista → `meshy_fit_simple.py` → UltraTex →
taglio e controlli. Passi M1–M7 (capo intero) e P1–P5 (pezzo rigido), prompt, parametri e problemi: skill `asset-outfit` →
`references/archivio/meshy.md`, scelta «standard o Meshy» in `SKILL.md` (copiati il 2026-12-14 dalla bozza, ora tolta). Strumenti: `tools/blender/body_views.py`,
`tools/_archivio/meshy/clean_views.py`, `tools/_archivio/blender/meshy_fit_simple.py`, `tools/_archivio/blender/pose_check.py`. Risultato: torso
`huscarl` v04 (`assets/items/wear/huscarl/wear_mail_huscarl_male_model_v04.glb`, `WEAR ok`, 5.057 tris, metallo
0,52), nel `.tres` al posto della v03, **approvato dall'utente il 2026-12-13** (record in `wear_mail_huscarl_male_model_v04.txt`, versione alta e mappe 4K in `art/blender/items/wear/huscarl/`). Secondo capo intero: braghe `huscarl` v03 (2026-12-14, 20 crediti, `meshy_fit_simple.py --slot legs`, record in `wear_trousers_huscarl_male_model_v03.txt`).

## Cosa offre Meshy (dal server MCP, 2026-12-13)

| Strumento | Costo | Uso per noi |
|---|---|---|
| `image_to_3d` | 20 forma (+5 geometria 2k/4k), +10 texture | scultura o pezzo da un'immagine |
| `multi_image_to_3d` | come sopra | 2–4 viste: retro e lati fedeli |
| smart topology (`meshy-t3-preview`, `t2.5`) | 10 / 5 | mesh già bassa (quad o tri) a un numero di facce scelto, senza remesh |
| `texture_model` | 10 (2k/4k), 15 (8k) | texture PBR su un modello Meshy o su un **nostro GLB caricato** (da verificare se tiene le UV) |
| `remesh_model` | 5 | porta un modello a budget e topologia scelti, tiene la texture |
| `rig_model` / `animate_model` | 5 / 3 | scheletro suo: non per i capi; da valutare per il PG |
| `create_upload`, `get_task`, `download_model`, `get_balance` | gratis | download illimitati sul Pro |

Non nel server MCP (solo API web): `add_low_poly`, `remove_lighting`.

## Prova 1: torso `huscarl` come scultura (fatta, 25 crediti)

`image_to_3d` dal concept approvato `wear_mail_huscarl_concept_v01.png`, meshy-7.5, geometria 4k, senza texture (task `01a27119-c35f-77dc-9b21-cd8fb3f5f2d3`, file in `comfy/output/meshy/`).
- Molto meglio di TRELLIS seed 100: niente buchi, maglia ad anelli, nodi incisi, rivetti, retro credibile da una sola vista.
- Mesh: un blocco unico **pieno** e chiuso, pezzi fusi, 3,7 M tris → ottima come scultura per il bake, non come mesh da gioco.
- Difetto: pettorale con forme un po' femminili.

## Prova 2: lo stesso torso nel nostro flusso (gratis, in corso)

- **Variante A**: `bake_wear.py` con la scultura Meshy ridotta al posto di TRELLIS, parametri della v01 (`--cuff 0.655 --hem-at 0.74 --pauldrons --tris 850`), poi UltraTex, taglio e `WEAR ok`. Confronto con la v03 approvata.
- **Variante B**: strato morbido solo per la maglia; pettorale, spallacci, falde e cintura presi dalla geometria di Meshy, ridotti al budget, rilievi cotti dalla 4k.
- **Scala della qualità**: stessa inquadratura e luce dopo ogni passo (Meshy grezzo → adattato al corpo → guscio premuto → bake 2048 / 1024 → slim JPEG → UltraTex → gioco), per vedere quale passo perde dettaglio.
- Nota: con la scultura da 400 k tris `bake_wear.py` impiega minuti (Python vertice per vertice). Per una texture 1024 ne bastano ~150 k.

Dove il flusso attuale può perdere qualità di Meshy:
1. il guscio dal corpo (~850 tris) si preme sulla scultura: il volume di pettorale, falde e cintura finisce solo nella normal map;
2. texture a 1024 (budget mobile dei rari): limite di risoluzione del dettaglio.

**Risultato variante A (2026-12-13)**: `art/_inbox/wear_mail_huscarl_meshy/` (`candA.glb`, `candA.log`, scala `ladder_A.png`). Scultura ridotta a 150 k (`comfy/output/meshy/huscarl_mail_meshy_sculpt_150k.glb`); con 400 k il bake non finiva in 10 minuti. 1.689 tris; 219 vertici su 774 senza scultura vicina (maniche in alto). **Due passi pensati per TRELLIS rompono Meshy**:
- `fit_wear.fit` (scultura deformata verso proporzioni e posa del corpo): il pettorale si accartoccia, le piastre si storcono;
- `drop_inner_wall` (toglie la parete interna di TRELLIS): Meshy ha una superficie sola, così toglie 36.093 facce vere e le maniche escono sfilacciate.
Il guscio premuto poi copia questi difetti nella normal map. Conclusione: la scultura Meshy non va passata da `bake_wear.py` così com'è; meglio farla nascere della nostra misura (sotto).

**Concept sulla sagoma (2026-12-13, gratis)**: render del corpo v07 a riposo (T) davanti e dietro → Klein lo veste col torso huscarl → Klein toglie il corpo → mani tolte riempiendo il fondo. File e catena in `art/_inbox/wear_mail_huscarl_meshy/silhouette/` (`edit_log.txt`, `meshy_front.png`, `meshy_back.png`). Problemi trovati: il retro va descritto esplicitamente (sennò Klein rifà il davanti); «hollow inside / interior» nel prompt di rimozione apre un buco tra le falde del retro (toglierlo); Klein allunga la figura in verticale (~10%), da correggere in Blender con punti misurati. `multi_image_to_3d` dal server MCP non ha `geometry_resolution`: geometria standard.

**Prova 2b: Meshy dalla sagoma (2026-12-13, 20 crediti)**: `multi_image_to_3d` fronte + retro, meshy-7.5, senza texture (task `01a27136-3fd1-71ba-9145-4e0184d33f78`, `comfy/output/meshy/huscarl_mail_silhouette_meshy75_shape.glb`, confronto `huscarl_mail_compare2.png`). Petto maschile e piatto, maniche dritte a T come il corpo a riposo, retro fedele al disegno (schienale liscio, due falde, rivetti); maglia meno fine (geometria standard); ancora un blocco unico pieno (3,3 M tris).
Messo sul corpo **senza deformarlo** (solo scala per asse + spostamento da punti misurati: polsi, spalle, orlo; `align_*.png`/`.glb` in `art/_inbox/wear_mail_huscarl_meshy/`): pelle fuori dall'armatura 31% dei vertici coperti (prova 1: 26%). Cause: Klein aveva allungato il busto, quindi a spalle e orlo giusti le maniche restano ~8 cm sotto le braccia; profondità troppo stretta dietro (la schiena esce dallo schienale). Una trasformazione sola non basta: i pezzi rigidi (pettorale, spallacci, falde, cintura) si possono mettere a posto ognuno col suo spostamento, le maniche di maglia no.
**Remesh e ritaglio (2026-12-13, 5 crediti)**: `remesh_model` a 30.000 tris (task `01a2713b-298e-7140-85aa-674e8a1d6006`, `comfy/output/meshy/huscarl_mail_silhouette_30k.glb`). Il GLB ha i vertici divisi alle cuciture UV (478 pezzi): saldati è ancora **un pezzo solo chiuso**, piastre fuse con la maglia. Ritaglio lungo gli spigoli vivi (> 45°, `seg_45.png`): escono separati cintura, parte bassa del pettorale, falde, schienale e uno spallaccio; parte alta del pettorale e l'altro spallaccio restano attaccati alle maniche. Strumento adatto: **Auto Split** di Meshy (`by_parts` con i nomi dei pezzi, 10 crediti, modelli Meshy 6/7), che il server MCP remoto non ha: serve l'API REST o il server locale (con chiave API).

**Auto Split (2026-12-13, 10 crediti)** via REST (`tools/meshy/meshy_api.py`, chiave in `MESHY_API_KEY` dell'utente; il server MCP remoto non ha lo split, il locale è deprecato): `POST openapi/v1/print/split` con `input_task_id` = remesh 30k, `mode: by_parts`, prompt «breastplate, backplate, left pauldron, right pauldron, belt, front fauld plates, back fauld plates, chainmail shirt» (task `01a27141-0043-724f-9835-cbcc386df609`, `comfy/output/meshy/huscarl_mail_silhouette_30k_split.glb`, `art/_inbox/wear_mail_huscarl_meshy/split_parts.png`). Accetta modelli meshy-7.5 (il server locale diceva solo 6/7/7.1). Esce in **15 pezzi chiusi**: 2 spallacci, 2 maniche di maglia, pettorale + schienale in un pezzo, cintura, 7 falde, gonna di maglia; ~34.000 tris in tutto. Superfici bitorzolute e spigoli ammorbiditi (lo split è pensato per la stampa e richiude ogni pezzo): la forma c'è, il dettaglio va cotto dalla versione alta.

**Pezzi sul corpo (2026-12-13, gratis)**: `tools/_archivio/blender/meshy_wear.py` (generico: allineamento globale con profondità dal petto, pezzi morbidi tolti, pezzi rigidi ridotti con normali sistemate e cotte dalla versione alta su GPU, poi ogni pezzo spostato ±6 cm e scalato attorno al suo osso finché la pelle vicina — entro 5 cm — sta ad ARMOR_CLEAR, al 90° percentile; strato dal corpo con `make_wear.build_tunic`) e `tools/_archivio/blender/pose_check.py` (riposo e posa di corsa, Workbench o EEVEE con normal map). Risultato `art/_inbox/wear_mail_huscarl_meshy/plates/candB_*` : 5.440 tris (strato 1.441 + pezzi 3.999), un minuto di macchina. Funziona in posa (pezzi rigidi sull'osso, strato con i pesi della pelle). Correzioni del 2026-12-13 (sera): la ricerca premiava «più pelle vicina», cioè il pezzo sepolto nel corpo (spallacci dentro il deltoide, scala 1,5): ora vince meno scala e meno spostamento (`MOVE_COST`), griglia ±12 cm poi fine; i pezzi che girano attorno all'osso (cintura, pettorale, collarino) sono «anelli» e si allargano solo in orizzontale; distanza minima dalla pelle = strato morbido + 5 mm (la cintura finiva sotto la maglia); scala minima 0,97 (le falde si stringevano). Risultato: scale 0,97–1,19, spallacci proporzionati, cintura sopra la maglia (`candB_pose_eevee.png`). Restano: falde a cuscino (split sul remesh), spazio di maglia tra pettorale e cintura (allineamento globale in altezza, dall'allungamento di Klein). Prima di queste correzioni: Problemi: spallacci scalati ~1,5 (finivano dentro il braccio: l'allineamento globale li porta ~8 cm troppo bassi), falde «a cuscino» (lo split, fatto sul remesh da 30k, rende spesse le piastre sottili), cintura e collarino senza adattamento (nessuna posizione valida), colore ancora da fare (UltraTex o texture Meshy). Errori trovati e corretti nello script: scala gonfiata contando pelle lontana dal pezzo; normali dello split verso l'interno (rilievo cotto al contrario); facce piatte (rilievo a triangoloni).

**Fino in fondo (2026-12-13, sera, gratis)**: candidato `art/_inbox/wear_mail_huscarl_meshy/plates/candB_ut_fill.glb` (5.440 tris, colore UltraTex 1024 dal concept sulla sagoma, ORM `--metal-gain 1.2 --rough-floor 0.35 --fill-hidden`), nel character viewer con braghe e bracciali `huscarl` (`viewer_candB_vs_v03.png`). **Esito: peggio della v03.** Diagnosi rivista: (1) `global_align` scala per asse (x 0,736, z 0,539): il capo esce schiacciato del ~27% in altezza, da qui pettorale «a botte» e maniche basse; Meshy era fedele alle viste (bbox 1,90 × 1,48 come l'immagine), è il disegno di Klein che non stava su spalle e orlo del corpo. Un pezzo Meshy va messo con **una scala uniforme** e uno spostamento presi dalla scala nota del render, mai per asse; se il concept non sta sulle linee del corpo si corregge l'immagine, non la mesh. (2) Strada sbagliata per un pezzo da gioco: 7.5 → remesh 30k → Auto Split (fatto per la stampa) → riduzione in Blender → `smart_project` danno isole UV a pezzetti e piastre molli; le istruzioni di Meshy dicono smart topology (`meshy-t2.5`/`t3-preview` con `target_polycount`) per un asset con budget di facce. Quindi la prova dice che **questa** catena non va, non che i pezzi di Meshy non arrivano in gioco. Maglia buona (UltraTex la dipinge bene sullo strato dal corpo); piastre lisce e quasi nere, senza ruggine, bordi e rivetti, pettorale «a botte», bordi degli spallacci rotti. Il dettaglio di Meshy non arriva in gioco: lo split sul remesh da 30k ammorbidisce tutto, il rilievo cotto non si vede alla distanza del viewer, UltraTex sulle piastre dà un grigio piatto.
Correzioni trovate per strada (nello script, valgono per ogni capo):
- pezzi ad anello (cintura, pettorale, collarino) messi a posto confrontando per spicchi il contorno esterno del pezzo e quello della pelle (`fit_ring`), anche stringendoli: con i raggi la geometria lasciata dallo split dentro i pezzi falsava le misure e la cintura scivolava sui fianchi;
- normali dei pezzi girate verso fuori col test di parità (`outward_normals`, 407 facce): `normals_make_consistent` lasciava ~1.400 facce verso dentro, dipinte come «coperte» da `--fill-hidden` e invisibili in Godot;
- colori dei vertici tolti (Auto Split colora ogni pezzo per la stampa, lo strato eredita quelli del corpo): il glTF li moltiplica col colore (piastre viola e marroni, maglia nera);
- UV unica per strato e pezzi e un materiale solo con colore base su immagine, come vuole `ultratex_apply_color.py`;
- un `.glb` di capo nuovo in Godot vuole nel `.import` la `retarget/bone_map` `humanpack_bone_map.tres` come gli altri capi, sennò le ossa non si legano e il capo esce enorme.
Prova nel viewer: `data/items/wear/wear_mail_huscarl_meshy_candB.tres` e `assets/items/wear/huscarl/wear_mail_huscarl_male_model_meshy_candB.glb` (+ texture), solo locali, da togliere.
Prossimi tentativi possibili, a pagamento: split sulla versione alta (10 crediti, forma delle falde) e colore dalla texture di Meshy (`texture_model` sul modello multi-vista, ~10 crediti) cotto sui pezzi al posto di UltraTex. Strada alternativa: Meshy per le **mesh di base** degli slot (`TODO.md` → "Urgente"), lasciando dettaglio e colore al flusso attuale.

**Indicazione**: modello ibrido = strato di maglia dal corpo (come oggi, maniche comprese) + pezzi rigidi ritagliati dal modello Meshy, ognuno messo a posto senza deformarlo e su un osso solo, rilievi cotti dalla versione alta. Per i passi in Python usare la versione leggera di Meshy (`remesh_model`, 5 crediti); la versione alta solo per il bake (codice C di Blender, veloce anche con milioni di triangoli).

## Prova 3: primo pezzo rigido «pronto da Meshy», elmo `wear_helmet_huscarl` (piano)

Pezzo rigido su un osso solo (`B-head`), ancora da fare: il caso più semplice per misurare quanto di Meshy si usa direttamente.

1. **Sagoma della testa del PG** (gratis): render ortografici della testa del corpo v07 a riposo, davanti / lato / dietro, grigio neutro, sfondo chiaro, scala in metri nota.
2. **Concept dell'elmo sulla nostra testa** (gratis, Klein, skill `asset-edit`): l'elmo del concept dell'outfit (calotta tonda, fascia della fronte coi nodi, nasale, paraguance) disegnato sopra i tre render; poi la testa tolta («ghost mannequin», interno vuoto). Le viste hanno così misura e posizione della nostra testa. Approvazione dell'utente.
3. **Meshy, forma** (~25 crediti, ok dell'utente): `multi_image_to_3d` con le viste, meshy-7.5, geometria 4k, senza texture. Controllo: pezzi, pareti, cavo/pieno, sagoma contro le viste.
4. **Meshy, colore** (~10 crediti, ok dell'utente, solo se la forma va): `texture_model` meshy-7 PBR con il concept come riferimento; confronto con UltraTex sulla stessa mesh.
5. **Budget** (~5 crediti o gratis): `remesh_model` a ~1.500–2.500 tris (guida testa 2.500, `wear_rules.py`) tenendo la texture, oppure riduzione in Blender + bake dalla 4k; si sceglie con la scala della qualità.
6. **Nel gioco** (gratis): posizionato con la scala dei render del passo 1, peso 1 su `B-head`, `hides` dei capelli, `wear_check.py` → `WEAR ok`, viewer (fermo, corsa, colpi).
7. **Esito**: se il pezzo arriva al passo 6 senza ritocchi a mano, i pezzi rigidi passano a Meshy (spallacci, pettorale, falde, stivali a piastre), uno per generazione; si aggiornano la skill `asset-outfit` e `docs/character.md` → «Standard dei capi». Poi le basi degli slot e il rig del PG.

Costo stimato della prova 3: ~40 crediti.

**Avanzamento (2026-12-13, sera)**: scelta come prima **base di slot con Meshy** (testa = un pezzo, un osso, niente split). Passi 1–2 fatti, gratis: elmo sulla testa del PG e testa tolta (`art/_inbox/wear_helmet_huscarl/`, `edit_log.txt`, `helmet_inputs_front.png`). Linea del collo proposta: bordo basso dell'elmo sopra il mento (prompt: paraguance fino alla mandibola, retro fino alla base del cranio, niente paranuca). Misure sul render (0,410 mm/px): 210 × 276 mm, centrato (0,6 mm), 61 mm sopra il cranio, paraguance 8 mm sopra il mento. Strada cambiata dopo la prova 2: **smart topology** da una vista (`meshy-t2.5`, `target_polycount` vicino alla guida della testa, senza texture, 5 crediti) invece di 7.5 + remesh; versione alta solo per il bake se manca il rilievo. In gioco: una scala uniforme e uno spostamento dalla scala del render, peso 1 su `B-head`. Limite da sapere: un elmo da Meshy è una mesh fissa, non segue `ARMOR_CLEAR` né i numeri delle ricette come `gauntlet_base.py`.

**Elmo generato (2026-12-13, 5 crediti)**: `image_to_3d` `meshy-t2.5` da `helmet_ghost_front_s101.png`, `target_polycount` 2.500, senza texture (task `01a27191-ae9e-73c5-a0e8-46596240d3a8`, `comfy/output/meshy/helmet_huscarl_t25_2500.glb`): 2.580 tris, un pezzo, pulito; calotta con cresta, fascia, paraguance; il retro scende alla nuca (non nel concept). Metodo nuovo per i pezzi rigidi: niente fit da script, **ritocco a mano** dopo una posa automatica. `tools/_archivio/blender/meshy_rigid_place.py` pulisce (normali, colori dei vertici, doppi), scala uniforme dalla larghezza del concept (210 mm → scala 0,294; pezzo 210 × 267 × 279 mm) e posa sull'osso (cima 61 mm sopra la testa) → `art/blender/items/wear/huscarl/wear_helmet_huscarl_fit.blend` + render `_front`/`_side`. Prima posa: fascia all'altezza degli occhi (~2 cm bassa), punte dei paraguance davanti al mento: da sistemare a mano.

**Elmo fino al viewer (stessa sera, gratis)**: la posa automatica andava già bene all'utente (nessun ritocco). `tools/_archivio/blender/meshy_rigid_export.py` (trasformazione applicata, UV a isole, tutti i vertici con peso 1 su `B-head`, export con l'armatura) → `art/_inbox/wear_helmet_huscarl_3d/…_candA.glb`. Concept del colore senza la ruggine più marcata: Klein edit, seed 101 (`helmet_ghost_norust_s101.png`; il seed 202 con istruzione più netta usciva nero plastica). UltraTex da quel concept, `ultratex_apply_color.py --orm … --metal-gain 0.8 --rough-floor 0.35 --fill-hidden --normal-from-color 2` (metallo 0,46). File di prova `assets/items/wear/huscarl/wear_helmet_huscarl_male_model_v01.glb`, `data/items/wear/wear_helmet_huscarl.tres` (`hides` capelli): `WEAR ok` (2.580 tris, +3% sulla guida della testa, pelle fuori 0), `CHECK ok`. Nel viewer calza con l'outfit huscarl e con quello base, anche a metà picconata. Totale prova 3: 5 crediti contro i ~40 stimati. Trovato in prova: cambiare copricapo nel viewer (cuffia ↔ elmo) dà `Parameter "material" is null` nel RenderingServer; non dipende dall'elmo.

**Colore troppo chiaro (stessa sera)**: all'icona l'elmo v01 usciva argento con ruggine in vista. UltraTex aveva dipinto l'acciaio a luminanza 0,34 contro 0,17 del concept (bracciali 0,14): in gioco sembrava più chiaro e azzurrino del torso. Corretto sull'albedo 4K in HSV (saturazione ×0,7, valore ×0,5 → 0,175), riapplicato con le stesse opzioni: v02, `WEAR ok`, `CHECK ok`. Regola: dopo UltraTex confrontare anche la luminanza dell'albedo con quella del concept, non solo la tinta.

## Qualità in gioco: dove si perde (2026-12-14, gratis)

Scala della qualità sul torso `huscarl` v04 (stessa camera e luce a ogni passo, poi Godot): Meshy grezzo buono; la
riduzione a 5.000 tris + levigatura toglie bordi e spessori (tornano solo come normal map); in Godot il capo esce
piatto perché **l'ORM non aveva AO** (canale R ≈ 1 su tutti i capi Meshy: `ultratex_apply_color.py --orm` scrive R = 1;
il Mobile non ha SSAO) e perché ruvidità e metallo stimati da UltraTex non separano i materiali (ruvidità ~0,45
ovunque, cintura di cuoio con metallo 0,8, braghe di stoffa con metallo 0,2).
- `meshy_fit_simple.py` ora cuoce anche `<name>_ao.png` dalla versione alta (raggio 6 cm, 64 campioni; dove l'alta è
  staccata vale l'AO della mesh da gioco su sé stessa) e ha `--smooth forza,passate` (default `0.4,4` come prima).
  **Problema trovato**: l'AO di Cycles vede tutta la scena e il `.blend` del corpo contiene anche i corpi vecchi: le
  loro braccia oscuravano le maniche a chiazze nere; nel render ora restano solo capo e versione alta.
- `tools/_archivio/blender/wear_transfer.py`: riporta colore/ruvidità/metallo di un capo approvato su una mesh nuova dello
  stesso capo (copia per punto più vicino, non bake a raggi: con i raggi prendeva la superficie sbagliata), con
  `--zones` (materiali per zona dal colore: piastra, maglia, bronzo, ruggine, cuoio), `--ao-in-color`, `--metal-lift`.
  Il `.glb` di prova va importato in Godot col bone map dei capi (`.import` come la v04), sennò si sfascia.
- Confronto in Godot (`art/_inbox/wear_mail_huscarl_quality/`, viste busto e retro): A +AO, B AO anche nel colore
  (0,6), C +zone e metallo schiarito (0,6), D come C con mesh senza levigatura a 6.000 tris. Scelta: **C**.
- Sbavature da vicino (render con triangoli e cuciture): la causa principale è la riduzione di Blender (i triangoli
  tagliano i bordi dei pezzi, cuciture UV a zig-zag), poi il colore di UltraTex sbavato dove la camera non vedeva
  (sotto gli spallacci) e il trasferimento al pixel più vicino (bordi a scalini: ora bilineare).
- Prova `remesh_model` di Meshy (5 crediti, task `01a273e0-eb11-73c3-ac9e-4e81a44f54ec`, 6.000 facce triangolari
  dalla forma v04) usata con `meshy_fit_simple.py --game-mesh <remesh.glb> --smooth 0,0`: triangoli e cuciture
  seguono i bordi dei pezzi (cintura, fibbia, falde, piastra bassa), spallacci a blocco come la v04. In attesa
  dell'ok dell'utente (oggi la versione alta della v05 in `art/blender/items/wear/huscarl/`).
- Spallacci «ad ala» col braccio giù: era rigida solo la parte staccata più di 2,5 cm dalla pelle, il bordo seguiva la
  pelle del braccio e il pezzo si piegava. Ora `meshy_fit_simple.py` allarga il pezzo rigido sulla mesh (vertici
  staccati più di 1,2 cm, entro 20 cm dalla spalla, al più 3 cm verso il centro), sfuma il bordo in 2 anelli e dà
  0,65 al braccio e 0,35 alla spalla (`PAULDRON_GROW_OFF`, `PAULDRON_ARM`). Provato da fermo e in corsa.
- Direzione scelta dall'utente (2026-12-14): **stile pulito a blocchi**, meno dettagli ma ben fatto. Prova con la
  scacchiera: le UV non stirano; lo stirato e il «fatto a caso» vengono dalla pittura di UltraTex (proiettata da poche
  viste: tirata sui fianchi, ruggine e bordi inventati) e dalla forma molle di Meshy. `wear_transfer.py --zones --clean`:
  un materiale per triangolo (maggioranza coi vicini), colori fissi `CLEAN_COL`, sfumatura in altezza, AO, maglia ad
  anelli da 1,2 cm. Prova (cancellata): l'utente la trova ancora «storta e non ben disegnata» (la forma di Meshy non è simmetrica).
- Prova «costruito» (2026-12-14, scartata): pezzi semplici costruiti da script attorno al corpo, Meshy solo come
  riferimento. Forma pulita e si muoveva bene in Godot, ma il risultato era peggio della v05: aspetto generico a
  scatole e tubi, maglia troppo fitta, acciaio troppo chiaro, spallacci senza disegno, 9.239 triangoli. Script e file
  di lavoro cancellati. Si riprende solo se una prova piccola sullo stesso capo batte la v05 affiancata in luce studio.
  Il punto debole del flusso Meshy resta il colore dipinto da UltraTex (stirato sui fianchi e sotto gli spallacci).
- **Esito (2026-12-14)**: approvato il torso `huscarl` **v05** = variante C su mesh `remesh_model` con spallacci rigidi
  interi (6.120 tris, `WEAR ok` con avviso triangoli +22%, `CHECK ok`); `.tres` sulla v05.

## Dopo, se Meshy diventa il flusso

- Adattamento al corpo con strumenti nativi di Blender (Data Transfer per i pesi, Shrinkwrap per premere il guscio) o numpy: da minuti a secondi.
- Concept di ogni capo disegnato sulla sagoma del nostro PG, così i modelli nascono della misura giusta.
- Skill: aggiornare `asset-outfit` (o una skill `asset-meshy` se il flusso diventa a sé), con i parametri che hanno funzionato.

**Concept bloccato sul corpo (2026-12-13, 20 crediti)**: render del corpo **intero** nell'inquadratura (`body_views.py` con ortografica 2,2 m, centro z 1,0; coi piedi tagliati Klein reinquadrava e allungava la figura) e prompt «la figura non si muove» (`art/_inbox/wear_mail_huscarl_meshy/silhouette/full/edit_dress_*_lock.txt`): mani e piedi coincidono col render al pixel. Retro: chiedere la gonna «tubo chiuso, non pantaloncini» e lo schienale fino alla cintura. Lato: con la posa a T Klein gira il braccio in avanti (due seed); funziona dal render **senza braccia** (resta una manichetta pendente). Tre viste a `multi_image_to_3d` meshy-7.5 senza texture (task `01a27170-83ba-704e-aadc-ad4e6fbbbd41`, `comfy/output/meshy/huscarl_mail_locked3_shape.glb`).
Messo sul corpo con `tools/_archivio/blender/meshy_fit_simple.py`: una scala uniforme (0,76) e uno spostamento presi dall'ingombro delle viste, pelle che buca spinta fuori a 1,2 cm (721 vertici su 4.002), pesi copiati dalla pelle; nessuna ricerca per pezzi, un minuto. A riposo calza (`locked/candC_pose.png`). In posa: spallacci e piastre si piegano coi pesi della pelle (servono rigidi su un osso: ritaglio dei soli spallacci), gonna che si apre tra le gambe, maniche voluminose.
Migliorie di `meshy_fit_simple.py` (stessa sera, gratis): tolti i tappi che Meshy mette ai capi pieni (pavimento sotto la gonna, polsi, collo: 41 facce), maniche di maglia al più 3 cm dalla pelle (482 vertici; Meshy arrivava a 13), spallacci rigidi (metà spalla, metà braccio), gonna sotto l'anca col peso al bacino, 5.959 tris (guida 5.000 +20%), normali cotte su GPU dalla versione alta (mezzo milione di tris, raggio 12 cm). Colore UltraTex dal concept bloccato davanti (`ultratex_apply_color.py --orm … --metal-gain 1.2 --rough-floor 0.35`: metallo 0,56, sotto `METAL_MAX`): `locked/wear_mail_huscarl_male_model_candC_ut.glb`, `locked/candC_ut_pose.png`. Resta: nella posa di prova (coscia 40° avanti) la coscia esce davanti dalla gonna; da vedere con le animazioni vere nel viewer.
`ultratex_apply_color.py` ora trova l'immagine del colore anche con un nodo MIX in mezzo (colori dei vertici del glTF).
Spigoli e strappi (stessa sera): venivano dalla riduzione in un salto solo (500 k → 6 k: punte e triangoli rotti) e dalle maniche tirate al braccio anche sotto gli spallacci (strappo alla giunzione). Ora riduzione a scalini (60 k, 15 k, 6 k), via i triangoli degeneri, levigatura Laplaciana che conserva il volume; maniche tirate con attenuazione, spallacci esclusi, vertici mossi levigati (`locked/candC_close2.png` contro `candC_close.png`). Poi: niente spinta fuori dalla pelle sopra la base del collo (punte del collarino) e pavimento tolto fino all'orlo. L'«orlo doppio» visto sotto la gonna è il retro, più lungo di ~5 cm come nel concept.

## Prova Tripo P2.0 quad (2026-12-15, piano free)

Stesse tre viste della v04 (`art/blender/items/wear/huscarl/wear_mail_huscarl_v04_meshy_views/meshy_*.png`), web app Tripo, Smart Mesh P2.0, topologia quad, senza texture → `comfy/output/tripo/knight armor 3d model.fbx` (+ `tripo_torso_huscarl_quad.glb`). Il server MCP ufficiale `tripo-mcp` è fermo ad aprile 2025 (niente P2.0, quad, multi-vista): non usato. Il GLB salva solo triangoli: per giudicare i quad serve FBX o OBJ.
- Topologia: 4.009 quad + 1.667 tri = 9.685 tris (v05: 6.120), 71 pezzi separati (spallacci, cintura con fibbia, falde con spessore, rivetti), griglia regolare; senza UV.
- Simmetria destra-sinistra: scarto mediano 0,9 mm (v05: 11,4 mm). Spigoli delle piastre netti, niente forma molle.
- Difetti: pettorale ancora con forme femminili, gonna di maglia divisa in due gambe (pantaloncini), maniche a forma di braccio muscoloso, niente maglia ad anelli (va nel colore), sopra il budget (rivetti come geometria).
- Confronto di forma: `art/blender/items/wear/huscarl/wear_mail_huscarl_v06_tripo/tripo_vs_v05.png`. Esito a vista: forma e topologia molto meglio della v05; da provare sul corpo, nel colore e in posa.
- Passo 1 sul corpo (stesso giorno, gratis, forma non toccata): solo scala uniforme 1,4435 e spostamento dall'ingombro delle viste (come `meshy_fit_simple.py`), `art/blender/items/wear/huscarl/wear_mail_huscarl_v06_tripo/step1_placed.blend`. Calza a riposo. La pelle esce solo in zone che il torso già nasconde (`hides` torso, braccio, avambraccio: dietro le braccia fino a 5,5 cm, maniche più sottili del braccio); con quelle zone spente, come in gioco, niente buchi né pelle in vista (`step1_game_*.png`). Nessuna spinta o correzione necessaria.
- Passo 2 nel viewer (stesso giorno, gratis, forma non toccata: spostamento massimo 0,000 mm): pesi copiati dalla pelle, materiale grigio piatto provvisorio, `assets/items/wear/huscarl/wear_mail_huscarl_male_model_tripo_cand1.glb` + `data/items/wear/wear_mail_huscarl_tripo_cand1.tres` (solo locali, da togliere), `CHECK ok`; `wear_check`: manca `wear_part_sleeve_end` (taglio per i guanti), 9.685 tris. Confronto `art/blender/items/wear/huscarl/wear_mail_huscarl_v06_tripo/step2_viewer_vs_v05.png`: si muove senza strappi né pelle in vista; spallacci gonfi che si piegano col braccio (servono rigidi), maniche muscolose e voluminose, sagoma più massiccia della v05.
- Colore da Tripo (stesso giorno): MCP `tripo` (Tripo Studio, in `.mcp.json`). Il modello generato dalla web app non era nell'account Studio: importato dal FBX (`tripo_import_model`, `skip_normalization`, gratis), poi `tripo_texture_model` con le tre viste (davanti, dietro, sinistra = `meshy_side.png`), qualità standard 2K, `delight`, allineamento `original_image` (~10 crediti; task `01a27932-d846-7474-a16d-e9111f42a541`, modello `01a27933-b086-7505-a697-95d935c77b2c`), export GLB 2048 gratis → `comfy/output/tripo/tripo_torso_huscarl_tex2k.glb`. Mesh identica (stessa posa sul corpo), un solo materiale con colore su immagine, metallo 0 e ruvidità 0,9 (niente PBR). Maglia ad anelli su maniche e gonna, piastre scure con poca ruggine, rivetti di bronzo, cintura con fibbia: coerente col resto dell'outfit. Passi 1–2 rifatti col colore nello stesso `wear_mail_huscarl_male_model_tripo_cand1.glb`; confronto `art/blender/items/wear/huscarl/wear_mail_huscarl_v06_tripo/tex_viewer_vs_v05.png`. Piastre opache (senza PBR).
- PBR da Tripo (stesso giorno): `tripo_generate_pbr` sul modello con texture (~5 crediti; task `01a27939-ef06-70f0-9275-f3b31a15bc8a`, modello `01a2793a-6992-736c-8554-d5acb5a9140e`), export GLB 2048 → `comfy/output/tripo/tripo_torso_huscarl_pbr2k.glb`: stessa mesh, colore + metallo/ruvidità + normal map (tre texture come la v05). Piastre lucide d'acciaio, maglia e cuoio opachi, coerente con elmo e bracciali. Nel viewer: `art/blender/items/wear/huscarl/wear_mail_huscarl_v06_tripo/pbr_viewer_vs_v05.png`. Texture del candidato estratte da Godot in `assets/items/wear/huscarl/…tripo_cand1_*` (da togliere se non approvato).
- Correzioni della v06 → v07 (2026-12-15, nel Blender dell'utente via MCP, braccia giù di 75° per vedere come in gioco). **Spallacci che si stiravano**: il capo è pesato in posa a T e i pesi copiati dalla pelle andavano da 0 a 1 dentro la stessa piastra; alternative provate: tutto sul braccio (la piastra gira in verticale come uno scudo e scopre la spalla), tutto sulla spalla (resta ad ala, scartata a priori), pesi uniformi per **pezzo** 0,65 braccio / 0,35 spalla (scelta: compatto come il modello di Tripo, segue il braccio alzato). Con Tripo i pezzi sono già staccati (71, dopo aver unito le cuciture UV per posizione): il pezzo intero è rigido senza la crescita «finché resta staccato dalla pelle» di `meshy_fit_simple.py`. **Mano staccata dal braccio**: la manica di Tripo era fuori asse in avanti (25 mm sul braccio, 73 mm al polso, avambraccio piegato di ~10°); spostata indietro per sezioni (pezzo staccato, forma invariata), ora entro 4 mm. Record: `assets/items/wear/huscarl/wear_mail_huscarl_male_model_v07.txt`.
- Comando `tools/blender/tripo_fit.py` (2026-12-15): posa, pesi, spallacci rigidi per pezzo e manica in asse (`--sleeve-axis`, due rette braccio/avambraccio) in un passo; rifà la v07 con pesi identici e manica entro 15 mm da quella fatta a mano (scarto residuo dal gomito al polso 5 e 11 mm). Uso: skill `asset-outfit` → `references/capo-singolo.md`.

## Prova Tripo: outfit `seidr` intero in un colpo (2026-12-15)

Una generazione per tutto l'outfit: viste davanti e dietro dell'outfit intero sul corpo, col corpo tolto (Klein; il lato non riesce, Klein aggiunge un braccio lungo il fianco), `tripo_multiview_to_model` Smart Mesh quad, 10.000 facce, simmetria, senza texture → `comfy/output/tripo/tripo_outfit_seidr_quad.fbx`, 54 isole. `tools/blender/tripo_outfit.py` lo mette sul corpo (FBX girato di -90° su Z, scala dalla vista davanti, avanti-dietro dalle cosce: era 23,5 cm avanti) e lo divide nei 5 capi. Forme più pulite e coerenti dei capi Meshy v01, ma fuori dalle lunghezze fisse alle giunture: braghe allungate, stivali accorciati, manica allungata, spalle e colletto abbassati, bracciali accorciati e in asse (nel Blender dell'utente via MCP, ognuna approvata), cappuccio troppo profondo rimpicciolito a mano dall'utente. Nel gioco senza colore: tunica, braghe, stivali v02, cappuccio e bracciali v01, `WEAR ok` (cappuccio: pelle fuori alle tempie, accettata), `CHECK ok`, viewer fermo, corsa, ascia, piccone. Colore: sul set intero (~15 crediti) texture sfocate e cappuccio a macchie (layer UV rimasto da un import glTF); si passa a un capo alla volta con viste del solo capo. Poi texture da testo del set intero nella web app di Tripo: nitida, forma identica (solo riscalata), ma solo colore; PBR nostro con `tools/wear_zone_pbr.py` (zone dal colore, medaglioni in bronzo metallico) → `art/_inbox/wear_outfit_seidr_tripo/pbr_tunica/seidr_set_pbr.glb`, da portare sui capi del gioco. Metodo: skill `asset-outfit` → `references/outfit-intero.md`.

## Via Meshy per armi e oggetti (2026-12-15, ascia rara weapon_axe_war)

Flusso a due passi, 20 crediti totali, per un oggetto singolo a budget di facce (arma doppia lama weapon_axe_war):
- forma: `image_to_3d` `meshy-t3-preview`, `topology: quad`, `target_polycount: 750` (≈1500 tris), `should_texture: false`, `geometry_resolution: standard` → 10 crediti, task `01a279b5-67d9-7513-944e-565ec8bfda09`, `comfy/output/meshy/axe_war_t3quad750_shape.glb`. Mesh pulita in un pezzo, 1486 tris, punte e anelli leggibili.
- texture: `texture_model` `meshy-7`, PBR 2k, concept come riferimento (stesso upload della forma, `texture_image_upload_id`; niente `texture_prompt` insieme all'immagine) → 10 crediti, task `01a279b8-0249-7649-9f2f-6fe2c276e451`, `comfy/output/meshy/axe_war_tex7_pbr2k.glb`. Colore/metallo/ruvidità/normali coerenti col concept (acciaio scuro, filo chiaro, bronzo, cuoio).
- gratis: Meshy tiene l'oggetto diagonale come nel concept (35°) → raddrizzato con l'asse principale dei vertici, poi `finish_model.py 1.7 --grip 0.30 --grip2 0.19` (manico 8,4 → 5 cm) e `slim_model.py --tex 256` (0,16 MB). Versione alta per l'icona = glb 2048 raddrizzato con Grip/Grip2.
- Gruppi di cristalli dei giacimenti (2026-12-17, `ore_iron`, `ore_copper`): stessi due passi con `target_polycount: 400` (≈1000 tris), 20 crediti l'uno; forma pulita al primo colpo per entrambi. TRELLIS in locale era andato in errore di memoria. Task e finitura nei `.txt` accanto ai modelli.
- Non serve `remesh_model`: la smart topology quad nasce già nel budget; `meshy-7.5` + remesh costerebbe di più per un oggetto lungo e sottile.

## Stazioni della base: banco e fucina (2026-12-18, 40 crediti)
- Flusso di «Via Meshy per armi e oggetti»: `image_to_3d` `meshy-t3-preview` quad senza texture (10 crediti l'una), anteprima della forma, poi `texture_model` `meshy-7` PBR 2k col concept (10 l'una). `finish_model.py <lato> --no-upright` + `slim_model.py --tex 512`.
- Banco: `target_polycount` 1000 → 1966 tris; fucina 1500 → 3761 tris (fornace a torre con mantice, incudine e ceppo: le parti separate costano triangoli). Forma presa al primo colpo per tutti e due.
- Meshy fa un pezzo unico: le braci da accendere si staccano dopo per colore e posizione con `tools/blender/add_embers.py`.

## Piccone e accetta di ferro (2026-12-18, 60 crediti)
- Forma `meshy-t3-preview` quad 450 dal concept (10 crediti l'uno), anteprima senza colore, poi `texture_model` meshy-7 PBR 2k dal concept (10 l'uno); finitura come gli attrezzi base (`finish_model.py` con `--grip 0.21 --grip2 0.10`, `slim_model.py --tex 256 --tris 800`). Forme fedeli al primo colpo.
- Per ricolorare (v02, bronzo e grip rosso) basta un nuovo `texture_model` sullo **stesso task della forma** con il concept ritoccato: la forma non si rifà (10 crediti l'uno).

## Notte del 2026-12-22: 219 crediti (181 per i primi asset, da 590 a 409, poi 38 per torcia e statua), via REST

Flusso di «Via Meshy per armi e oggetti», col concept fatto da Meshy (`image-to-image`, 4–6 crediti) partendo da asset approvati, perché ComfyUI non c'era. Tutto **da approvare**.

| Cosa | Crediti | Note |
|---|---|---|
| Conceria | 24 | concept, forma, texture |
| Focolare | 24 | cenere rifatta poi in Blender |
| Pietra incisa | 28 | due concept |
| Ingresso del tumulo | 28 | due concept |
| Re dei tumuli | 31 | con scheletro bipede e dita (5) |
| Torcia dei tumuli | 24 | concept da testo, forma quad 420, texture; `tools/blender/barrow_meshy_piece.py` |
| Statua dei tumuli | 14 | concept da testo e forma quad 900: niente texture, usa la pietra del kit |
| Orso | 46 | due concept, scheletro quadrupede (5), tre clip (9) |
