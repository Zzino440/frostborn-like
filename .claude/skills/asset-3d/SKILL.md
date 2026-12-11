---
name: asset-3d
description: Crea il modello 3D da gioco mobile di un asset partendo dal suo concept approvato (TRELLIS.2 in ComfyUI → finitura in Blender headless), nel budget di triangoli e texture della sua categoria, e lo mette in art/_inbox per la revisione (anteprima in chat + prova in Godot). Usala quando l'utente dice "fai il 3D del piccone", "crea il modello dell'accetta", "passiamo al 3D", "modello 3D di …", "genera la mesh", anche senza nominare la skill. Per approvare il modello scelto usa asset-approve.
---

# asset-3d

Da `art/concept/<cartella>/<oggetto>/<id>_base_concept_vNN.png` a 2 candidati `.glb` pronti per il gioco in `art/_inbox/<id>_3d/`.

## 1. Cosa serve
- **id** (es. `tool_pickaxe`), concept approvato (riga in `art/catalog.md` con Concept `vNN`). Senza concept approvato: prima `asset-concept`.
- **Budget** dalla categoria: `art/style-guide.md` → "Budget modelli 3D" (oggetti piccoli: `--tris 800 --tex 256`).
- **Dimensione reale**: lato lungo in metri (piccone 0,7; accetta ~0,7; lancia 1,7, a una mano, `--grip 0.35`). Se non è ovvia, chiedila.

## 2. Generazione (ComfyUI)
1. `server_info` di comfy-mcp: ComfyUI Desktop deve essere avviato dall'utente.
2. `upload_file` del concept (va nella cartella input di ComfyUI).
3. Per ogni candidato (seed 100 e 200):
   `python comfy/tools/prep3d.py --image <nome del file caricato, senza percorso>.png --prefix frostborn-like/<id>_3d_c<N> --seed <S> --tris <T> --tex <X>`
   poi `validate_workflow` e `run_workflow` (wait=false) sul file stampato, `job` action=wait. Un candidato alla volta: prep3d riscrive lo stesso workflow. Prima esecuzione ~2–4 min.
4. **Versione alta per le icone**: stesso seed con `--tris 5000 --tex 1024` e prefisso `<id>_3d_c<N>_hires`. Se cambiano solo tris/tex, ComfyUI riusa la forma in cache e ci mette pochi secondi.
5. Output in `Z:\Comfy-Desktop\ComfyUI-Shared\output\frostborn-like\<prefisso>_00001.glb`: copia da lì. Non usare `fetch_outputs` con le immagini inline.

## 3. Finitura e anteprima (Blender headless, ~15 s l'una)
Blender: `"Z:\Zzino\Programs\Game Dev\Blender\blender.exe" --background --factory-startup --python <script> -- <args>`
1. `tools/blender/finish_model.py -- <grezzo>.glb art/_inbox/<id>_3d/<id>_base_model_cand<N>.glb <dimensione_m>` (un oggetto, scala reale, origine al centro della base). Anche per la versione alta (`…_cand<N>_hires.glb`). Percorsi **assoluti** (`Z:/...`) per input e output.
   Se l'oggetto esce sdraiato lo script lo raddrizza da solo (riga `UPRIGHT`); guarda l'anteprima: se è capovolto (testa in basso) rifai con `--flip` (lancia: sempre `--flip`).
   Oggetti da impugnare (strumenti, armi): aggiungi `--grip <altezza_m>` = dove sta il centro del pugno, misurato lungo il manico dalla sua estremità bassa (piccone 0,12). Crea il punto `Grip` sull'asse del manico e stringe il manico a 5 cm (`--handle <diametro_m>` per cambiarlo): controlla la riga `GRIP` (inclinazione, diametro prima → dopo, dove inizia la testa). Il gioco allinea `Grip` alla mano e chiude le dita in base al diametro. Oggetti a due mani (chiedi all'utente quali sono): aggiungi `--grip2 <altezza_m>` = mano sinistra, 10–11 cm sotto `--grip` (piccone `--grip 0.21 --grip2 0.10`); con `Grip2` il personaggio lo prende a due mani da solo. Regole: `art/style-guide.md` → "Oggetti da impugnare".
   Peso: passa sempre da `tools/blender/slim_model.py -- <cand>.glb <cand>.glb --tex <budget>` (texture JPEG, punti vuoti intatti): il PNG da TRELLIS pesa ~15× di più senza differenze in Godot.
2. `tools/blender/preview_model.py -- <cand>.glb <cand>_preview.png` (6 viste: fronte, lato, retro, 3/4, visuale di gioco, wireframe).
3. Controlla le righe `STATS`: tris e texture nel budget, dimensioni giuste.
4. Scrivi `art/_inbox/<id>_3d/params.txt`: origine (concept), workflow e parametri, finitura, e per ogni candidato `candN: seed S, prompt_id <8 caratteri>, file: <nome grezzo>.glb` (anche le hires). La skill `pulizia` tiene i file citati qui.

## 4. Revisione
1. Mostra le anteprime in chat (Read del png) con le STATS, e di' quale preferisci e perché.
2. Prova in gioco: copia il candidato scelto dall'utente in `playground/model_review/candidate.glb` (prima togli i `candidate*` vecchi, anche i png estratti da Godot). L'utente apre `playground/model_review/model_review.tscn` con F6: Tab cambia camera (orbita / gioco), F wireframe.
   Oggetti da impugnare (strumenti, armi): proponi anche `playground/sandbox/sandbox.tscn` (F6) mettendo nell'Inspector del nodo `Sandbox` `held_item` = `playground/model_review/candidate.glb`, per vederlo in mano al personaggio in movimento. Se è impugnato male si corregge `--grip`/`--grip2` (altezza) o, se il lato che colpisce è al contrario, si ruota `Grip` di 180° su Y: mai offset nel sandbox.
   Vegetazione (alberi, cespugli, erba, felci): all'approvazione imposta nel `.glb.import` `import_script/path="res://tools/godot/import_vegetation.gd"`, così prende il materiale col vento (`wind_sway.gdshader`); la rigidità si regola nella scena con `instance_shader_parameters/wind_weight` sulla mesh (vedi `game/world/tree_pine/`).
3. Se va rifatto: cambia seed (forma) o tris/tex (dettaglio). Niente approvazione senza ok esplicito: poi `asset-approve`.

## Problemi noti
- Gli output di ComfyUI Desktop stanno in `Z:\Comfy-Desktop\ComfyUI-Shared\output`, non nella cartella dell'installazione.
- `fetch_outputs` con immagini inline può chiudere la connessione ("Connection closed") anche se i file arrivano: copia i .glb direttamente dalla cartella condivisa.
- `python -c` su più righe in Git Bash fallisce: usa `python - <<'EOF' … EOF`.
- Godot estrae le texture del `.glb` in `candidate_*.png` accanto: sono ignorate da git (`candidate*`) ma vanno tolte quando cambi candidato.
- Vegetazione bianca (senza texture) dopo l'import: lo shader del vento usa parametri globali (`shader_globals` in `project.godot`); se l'editor è stato aperto prima che esistessero non li conosce, lo shader non compila e il materiale si salva senza parametri. Riavvia l'editor e reimporta il `.glb` (o `touch` del `.glb` e `--headless --import`).
- Errore di copia della DLL di Terrain3D in esecuzione headless di Godot: succede con l'editor aperto, non dipende dal modello.
- TRELLIS fa manici spessi il doppio del pugno (piccone: 9,4 cm): le dita entravano nel legno. `--grip` li stringe a 5 cm (4 cm sembrava uno stecco); se la testa risulta "strozzata" o il manico si allarga prima della testa, controlla nella riga `GRIP` dove ha trovato la testa.
- TRELLIS fa spesso il manico inclinato (piccone: 28°) e l'origine "centro della base" non sta sul manico: per questo `--grip` ricava l'asse del manico dal 40% basso del modello invece di mettere `Grip` in verticale sull'origine.
- TRELLIS sdraia gli oggetti lunghi (lancia: asse lungo orizzontale, 90°): lo script assumeva l'oggetto in piedi, quindi asse del manico sbagliato e calcio deformato dallo stringimento. Ora `finish_model.py` raddrizza lungo l'asse principale; quale estremità va in alto non si capisce in automatico (la lancia è uscita sempre capovolta): `--flip`.
- `preview_model.py` con percorsi relativi fallisce (`FileNotFoundError …_tmp_0.png`: Blender scrive i render altrove): usa percorsi assoluti.
- Lancia (punta non più larga di 2× il manico): la "testa" trovata da `--grip` è la legatura sotto la punta (~1,07 m), va bene così: si stringe solo l'asta sotto.
- Alberi e chiome sottili (pino, 2026-12-09): TRELLIS fa i palchi di aghi come lamine sottili e la riduzione a 4000 tris le spezza in schegge (due seed, stesso difetto); persi anche radici e rami secchi. Semplificare il concept con Klein Edit non aiuta: "palchi pieni" esce a nuvole cartoon o più frangiato. Per il fogliame serve un'altra via (vedi `docs/` o la decisione presa con l'utente), non un altro seed.
- ComfyUI è condiviso con altre sessioni: i lavori finiscono in coda dietro ai loro (una TRELLIS ~5 min) e `prep.py`/`prep3d.py` riscrivono lo stesso workflow JSON. Lanciare `run_workflow` subito dopo `prep*`, senza altri passi in mezzo.
- Alberi e fogliame: non TRELLIS ma `tools/blender/make_pine_cards.py` (rami = cards con alpha a ritaglio da una texture di ramo t2i su fondo bianco, corteccia tileabile con `tile.py`, normali della chioma verso l'esterno). Pino base v01 fatto così, poi superato dal v02 a rami veri (nota sotto); la punta a croce di cards in piedi è stata scartata dall'utente.
- Alberi radi "a rami veri" (2026-12-09, pino base v02: è la tecnica da usare per gli alberi): `tools/blender/make_pine_boughs.py -- <out.glb> --sprig <ciuffo.png> --twig <ramo_secco.png> --bark <corteccia.png> [--height 6] [--seed N]`. Tronco e rami portanti in geometria, ciuffi di aghi e rametti secchi come cards in un solo atlante (2 materiali, ~1000 tris). Varianti con `--variant dead` (secco: senza aghi, legno sbiancato, cima spezzata) e `--variant broken` (tronco spezzato a metà); per queste `--sprig` non serve e il legno nudo è ricavato dalla corteccia. Piede: solo l'allargamento del tronco; le radici a tubo sporgenti (provate il 2026-12-09) sono state scartate dall'utente. Taratura: con ciuffi fino a 1,25 m e 4-5 rami per palco la chioma torna un blocco pieno e il tronco sparisce; con ciuffi da 0,9 m e 3 rami è spelacchiata. Si giudica dalla vista "camera di gioco" dell'anteprima, non da quella di lato. Forma del ciuffo: deve essere un ventaglio di 10-12 rametti stretti con vuoti in mezzo, più largo in punta (prompt in `art/concept/environment/trees/pine/tree_pine_sprig_texture_v01.png.txt`); con pochi lobi larghi sembrano foglie, e una fronda fine a sagoma ovale da lontano diventa una foglia unica seghettata (i dettagli fini spariscono, resta la sagoma).
- Rocce e giacimenti (2026-12-09): oggetti più larghi che alti, `finish_model.py` li "raddrizzava" di 63° (lato lungo orizzontale preso per sdraiato): usare sempre `--no-upright`. Roccia 1,6 m: TRELLIS `--tris 3000 --tex 1024`, poi `tools/blender/slim_model.py -- <finito>.glb <snello>.glb --tex 512` (JPEG: 2,8 → 0,18 MB; `--tris 2000` fa spigoli schizzati), poi `tools/blender/split_deposit.py -- <snello>.glb <cand>.glb --whole` aggiunge 6 punti `Ore_NN` (figli di `Boulder`) in fila lungo una crepa della metà alta su facce rivolte in alto (visibili con qualunque rotazione; in fondo alla crepa l'utente li trovava poco visibili), con `--ores 8 --socket 0.16` scava attorno a ognuno una cavità a pareti ripide con bordo rialzato e un solco stretto tra i punti: il minerale sembra incastonato (l'utente voleva i grumi "incastonati, parte della roccia"; conche morbide e grumi tondi sembravano appoggiati). Infittisce la mesh lì: 3000 → ~4600 tris (con 2 passate di suddivisione erano 7000). Per giudicare servono grumi finti in anteprima (lenti piatte nella cavità + pezzetti nel solco, alone dipinto nella texture, con `tools/blender/preview_deposit_ore.py`): i soli punti non dicono niente, per i grumi di minerale (`docs/gameplay.md` → "Rocce = giacimenti"). Senza `--whole` divide masso e rocce piccole lungo gli spigoli concavi (`--angle 35`): funziona, ma l'utente ha scelto il pezzo unico. TRELLIS sotto carico di altre sessioni: una roccia ~12 min (mesh intermedia da 40M facce), `job` wait con timeout ≥900.
- `run_workflow` fallisce senza dettagli ("Error executing tool") se `--image` di `prep3d.py` è un percorso: `LoadImage` vuole solo il nome del file caricato con `upload_file` (es. `res_wood_base_concept_v01.png`). Per leggere il motivo vero di un rifiuto: `comfy run --workflow <file>` da terminale (`node_errors`).
- Più candidati di fila: dopo ogni `prep3d.py` si può mettere subito in coda (`comfy run --workflow …`, non blocca) e preparare il successivo; ComfyUI tiene la copia già inviata.
- Oggetti piccoli (ramo, sasso, 2026-12-09): con `--tex 256` diretto da TRELLIS la texture esce sfocata e, sotto ~1500 tris, a macchie nere (la mesh ridotta resta in parte dentro il volume e il bake lì non trova colore). Generare con `--tex 1024` e il numero di triangoli finale, poi `slim_model.py --tex 256 --fill` (pietra chiara: `--fill 0.19`, i buchi hanno il bordo grigio scuro; corteccia e materiali scuri: `--fill` senza numero, solo nero puro). Non ricavare la versione da gioco decimando quella alta (`slim_model.py --tris`): a 800-1200 tris strappa la superficie lungo i bordi UV.
- L'output grezzo di TRELLIS (700k tris, texture 4096, ~40 MB) non va mai nel gioco: passa sempre da `--tris/--tex` + `finish_model.py`.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
