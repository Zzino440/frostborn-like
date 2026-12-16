# Capo singolo con Tripo: un capo nuovo o rifatto, forma da Tripo messa sul corpo senza deformarla

Per un capo solo (aggiungere un pezzo a un outfit, rifarne uno). Per un outfit nuovo si usa `outfit-intero.md`.

Provato end-to-end sul torso `huscarl` (v06, poi v07 con spallacci e manica corretti, 2026-12-15), sul corpo v07.
**Sul v09 `tripo_fit.py` non è ancora provato**: l'elmo `runekeeper` è stato messo sulla testa via MCP
(`outfit-intero.md` → Problemi noti → «Pezzo rigido da Tripo»). Crediti dell'abbonamento Tripo: ok dell'utente
prima di ogni operazione a pagamento (costi in `credit-rules.md` di `github.com/Tripo-Developer/Tripo-Studio-MCP`).
Storia della prova e numeri: `docs/meshy.md` → «Prova Tripo P2.0 quad».

## Capo intero

Forma più pulita e simmetrica di Meshy (scarto destra-sinistra 0,9 mm contro 11), pezzi già staccati, ma più triangoli
(9.800 contro la guida di 5.000, tenuti dall'utente). Regola dell'utente: **non rovinare il capo**, nessuna riduzione,
levigatura o spinta; ogni modifica di forma va detta e approvata prima, e si fa nel suo Blender via MCP.
1. Viste (Klein, gratis) come al passo 1 di `outfit-intero.md`, sul corpo v09: `tools/blender/body_views.py` (`--legs`
   per gli stivali, `--head` per i copricapi), il capo disegnato sul render con Klein Edit, controllo con
   `tools/views/outline.py` e `view_check.py`, corpo tolto (`edit_ghost`), poi `clean_ghost.py` e `floor_shadow.py`.
   Il lato serve a `tripo_fit.py` solo per la profondità: render `--no-arms` vestito da Klein senza le frasi delle
   maniche lunghe, o come «Vista di lato» di `outfit-intero.md` (`tools/views/side_fit.py`).
   Forma: l'utente genera con Tripo (web app o MCP, P2.0 Smart Mesh, quad, multi-vista; crediti con ok) ed esporta FBX
   in `comfy/output/tripo/`.
2. Colore: `tripo_import_model` (upload grant + PUT, `skip_normalization`, gratis), `tripo_texture_model` con davanti,
   dietro e lato (`left` = vista di lato), 2K, delight, `original_image` (~10 crediti); `tripo_generate_pbr` (~5
   crediti: metallo/ruvidità e normal); `tripo_export_model` GLB 2048 (gratis). La mesh non cambia.
3. Sul corpo, un comando (`tools/blender/tripo_fit.py`, fa da solo i punti 4 e 5):
   ```
   <B> --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/tripo_fit.py -- \
       <tripo.glb> <ghost_front.png> <ghost_side.png> <body_views.txt> <out_dir> --name wear_<capo>_<outfit> [--sleeve-axis] [--tex 1024]
   ```
   Scala uniforme e spostamento dall'ingombro delle viste del passo 1, pesi copiati dalla pelle,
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
