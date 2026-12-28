---
name: asset-icon
description: Crea l'icona inventario di un oggetto (strumento, arma, risorsa, consumabile) renderizzando in Blender headless la versione alta del suo modello 3D approvato con il set fisso del progetto (diagonale, camera ortografica, sfondo trasparente, 256 px), la controlla a 256 e 64 px e la mette in art/_inbox per l'ok. Usala quando l'utente dice "fai l'icona della lancia", "icona inventario di …", "render dell'icona", "icona del piccone", "icona del capo", "icone dell'outfit", "mancano le icone", anche senza nominare la skill. Per approvarla usa asset-approve.
---

# asset-icon

Da `art/blender/<cartella>/<oggetto>/<id>_<variante>_model_vNN_hires.glb` all'icona `<id>_<variante>_icon_cand1.png` in `art/_inbox/<id>_icon/`.
Regole di stile: `art/style-guide.md` → icone inventario. Mai dal concept, tranne gli oggetti senza modello che stanno solo nei contenitori (sotto, "Oggetti senza modello").

## 1. Cosa serve
- Modello approvato: riga in `art/catalog.md` con Modello `vNN`. Senza modello: prima `asset-3d`.
- Versione alta: `art/blender/<cartella>/<oggetto>/<id>_<variante>_model_vNN_hires.glb` (stessa `vNN` del modello). Se manca, rigenerala con `asset-3d` passo 2.4 (stesso seed del `.txt` del modello, `--tris 5000 --tex 1024`) e finiscila con gli **stessi** argomenti di `finish_model.py` del modello (`--flip`, `--grip`…, scritti nel `.txt`).
  Se il modello è una rifinitura di una versione precedente (es. piccone v03 = v01 + `--grip`), basta passare la hires di quella versione a `finish_model.py` con gli argomenti della nuova (piccone: `v01_hires` → `0.7 --grip 0.21 --grip2 0.10` → `v03_hires`); controlla che la riga `GRIP` coincida con quella del `.txt`.
- Una icona per variante di materiale.

## 2. Render (Blender headless, ~10 s)
```
"Z:\Zzino\Programs\Game Dev\Blender\blender.exe" --background --factory-startup --python tools/blender/render_icon.py -- <hires.glb> <inbox>/<id>_<variante>_icon_cand1.png --check <inbox>/check_cand1.png
```
Percorsi **assoluti** (`Z:/...`). Il set è fisso nello script (asse lungo a 45°, testa in alto a destra, rollio 30°, camera ortografica frontale 15° dall'alto, luce key/fill/rim, senza contorno, 256 px): non cambiarlo per un singolo oggetto. Se va cambiato, vale per tutte le icone: chiedilo all'utente, aggiorna la style guide e rifai le icone esistenti.
Scrivi `<inbox>/params.txt`: origine (hires), script, eventuali note.

## 3. Revisione
1. Mostra all'utente `check_cand1.png` con `SendUserFile` (sfondo scuro e chiaro, a 256 e a 64 px): a 64 px l'oggetto si deve riconoscere.
2. Se la testa finisce in basso a sinistra, la versione alta è capovolta: va rifinita con `--flip` (passo 1), non si ruota l'icona.
3. Niente approvazione senza ok esplicito: poi `asset-approve` (sezione "Icone").

## Oggetti senza modello (solo nei contenitori)
Pelle e carne del lupo (2026-12-16) e minerali di ferro e rame (2026-12-17, vanno dritti nello zaino): niente 3D, l'icona viene dal concept approvato. Minerali: pezzo unico del colore del minerale (ferro spigoloso con ruggine, rame a lobi con poco verderame); la roccia con i cristalli sopra è stata scartata dall'utente.
1. `upload_file` del concept in ComfyUI; workflow API `LoadImage` → `LoadBackgroundRemovalModel` (ingresso `bg_removal_name` = `birefnet.safetensors`; in `RemoveBackground` va su `bg_removal_model`, l'unica uscita è la maschera) → `RemoveBackground` → `MaskToImage` → `SaveImage`; la maschera esce in `Z:/Comfy-Desktop/ComfyUI-Shared/output/frostborn-like/`.
2. `python tools/icon_from_concept.py <concept.png> <maschera.png> art/_inbox/<id>_icon/<id>_base_icon_cand1.png` (scrive anche `_check.png` a 256 e 64 px su fondo scuro).
3. Approvazione come le altre (`asset-approve`, colonna Modello `n/a`), poi `icon` nel `.tres`.

## Problemi noti
- **Vestiti** (glb di `asset-outfit`, capo in posa a braccia in T con lo scheletro): col set diagonale la tunica finiva
  storta → `--wear`: capo dritto girato di 3/4 (-25°), camera, luci e 256 px uguali; esclude le forme delle ossa
  (Cube, Icosphere) che nel glb allargavano l'inquadratura (capo minuscolo). Paio separato per lato (fasce/guanti):
  `--wear --pair` (i due pezzi in piedi, mano in basso, dorso verso la camera, affiancati): un guanto senza dita da solo
  sembrava un sacco. Tunica, braghe, stivali, cuffia: solo `--wear`.
- **Torso a maniche lunghe** (armatura `huscarl`): in T le maniche dritte facevano l'icona larga e il capo piccolo
  → `--wear --arms-down 50` (ruota le ossa `B-upperArm.L/R` di 50° verso il basso prima del render; il resto del set
  non cambia).
- **Riga rosata in cima alle fasce** (pelle presa dal bake sull'orlo, in gioco sotto la manica): con `--pair` l'ultimo
  cm e mezzo della fascia prende un cuoio medio (attributo `rim`); con `--wear` le facce interne sono cuoio scuro.
  Tagliare la cima invece lasciava l'orlo frastagliato.
  Capi con l'orlo di metallo in cima (bracciali `huscarl` v03, mesh di base): `--pair --no-rim`, sennò l'orlo d'acciaio
  e la fascia incisa diventano cuoio.
- **Parte coperta dipinta come l'altro capo** (braghe `seidr` v03: il fondo dentro gli stivali, colorato da Tripo come lo
  stivale, nell'icona sembrava un gambale): `--wear --hide-covered` toglie i pezzi `wear_part_*` (di `split_wear.py`).
- **Polsino del guanto sotto la manica dipinto come la manica** (guanti `warden`, 2026-12-16): con `--pair` si vedeva un manicotto blu e arancio. Per l'icona si usa una copia del guanto senza le facce oltre il 9% dell'avambraccio (da `B-hand` verso il gomito); il modello del gioco non si tocca.
- Oggetti che si riconoscono dalla faccia in testa (tronchetto: sezione tonda con gli anelli): col set fisso la faccia quasi non si vede. `render_icon.py … --toward 40` inclina la testa verso la camera; il resto del set non cambia. Non usarlo per attrezzi e armi.
- **Lame e oggetti piatti** (spada, 2026-12-14): il set ruota di 30° sul proprio asse dando per scontato che la faccia larga stia lungo X; la spada aveva il piatto della lama a 43° e usciva di taglio (una linea a 64 px). Gira la versione alta sul suo asse (Z) finché la faccia larga sta lungo X, poi rifai il render: il set non si cambia.
- **Lame scure o con un disegno in mezzo** (spada del corvo, 2026-12-28): col rollio fisso di 30° il disegno del piatto si perde e la lama sembra più sottile delle altre. `--turn -35`: il piatto guarda la camera, il set non cambia.
- **Archi** (2026-12-25): il set mostra solo il lato della corda (del tasso si vedeva il rosso e non il crema). `--turn 120`, per tutti gli archi: corda in basso a destra come nei concept, dorso e ventre insieme.
- **Arredi della base** (banco, fucina, baule, 2026-12-18): col set diagonale venivano storti e la fucina coricata → `--prop` (oggetto dritto girato di 3/4, -35° di default o `--prop <gradi>`, camera a 30° dall'alto per vedere il piano; luci e 256 px uguali). Versione alta in `art/blender/environment/buildings/<oggetto>/`; il baule (TRELLIS, senza hires) usa il glb del gioco.
- **Pezzi del kit dei muri** (pavimenti, muri, porte, finestre; `assets/environment/buildings/wall/`, 2026-12-21): i glb hanno solo UV e vertex color, le texture le mettono i `.tres` di Godot agganciati per nome del materiale → l'icona usciva bianca. `--prop --kit`: `build_kit_textured.py` rifà in Blender i materiali dai `.tres` (albedo × colore × vertex color, normal, roughness). Si usa il glb del gioco (niente hires). Icona nel campo `icon` del `BuildPieceData` (`data/build/`).
- **Capi col pelo** (esploratore, 2026-12-23): nel `.glb` del pelo c'è solo il nome del materiale (`<outfit>_fur`), quindi usciva a strisce bianche. `render_icon.py` gli mette atlante, tinta e ruvidità letti da `assets/items/wear/<outfit>/<outfit>_fur.tres`, e la tinta di ogni ciuffo se il pelo ce l'ha: **prima `finish_wear.py`, poi le icone**. Pelo grigio (signore dei lupi, 2026-12-24): anche `--grey-fur`, sennò la tinta calda del `.tres`, che in gioco compensa il celeste delle ombre, qui lo fa marrone. Vestiti da 3D Builds: dal `.glb` intero, `--wear --no-rim` (cinque icone in 8 s, tutte insieme).
- **Piume e lamine sottili** (elmo, corazza e stivali del corvo, 2026-12-24): il rovescio usciva marrone, perché `--wear` dipinge di cuoio le facce di dietro. `--dark-back` lascia il colore vero, in ombra. Solo per questi capi: stoffa, cuoio e guanti restano senza.
- **Oggetti che stanno solo nello zaino** (piatti, bende, pozioni): niente concept né modello del gioco, si fa un modello da script (`tools/blender/make_dishes.py`, `make_cures.py -- <cartella>`) e poi `render_icon.py … --prop`. **Stoffa** (bende, 2026-12-27): un rotolo liscio e chiaro sembra carta igienica anche a 64 px. Serve la trama dipinta nella texture (colore e normal), lino grigio-bruno con le macchie, bordi strappati (`torn`), spire non tonde (`oval`) e un legaccio di un altro colore.
- **Cibo e cose con dettagli fini** (arrosto e affumicata, 2026-12-28): `python tools/sculpt/meats.py <cartella>` scolpisce coi volumi di `tools/sculpt/sdf.py` e dipinge i vertici (20 s, niente UV né texture), poi `render_icon.py … --prop 0`, perché l'oggetto è già in posa. Prove veloci con passo `0.01`. Un oggetto nuovo riusa `still.py` (colori, resa dei pezzi, riga di comando); esempi con stoffa, cuoio cucito e ferro in `bags.py` (zaino, tessuto spesso, anelli, 2026-12-28): ferro = `(ruvidità, metallo)` al posto della ruvidità; un oggetto sottile a 64 px sparisce, meglio pochi pezzi grossi. Le luci del set schiariscono di circa due volte: i colori passano da `lin()`, che li dimezza.
- **Senza Blender installato** (sessione cloud, Linux): `pip install bpy==5.3.1 numpy scipy scikit-image pillow` con Python 3.13, `apt-get install libegl1 libegl-mesa0 libgl1-mesa-dri`, poi `python tools/blender/render_icon.py -- <glb> <icona> --prop`. Il render è uguale a quello del PC (differenza massima 1 su 255). `make_dishes.py` e `make_cures.py` importano `bmesh` prima di `bpy`: col modulo si lanciano da `python -c "import bpy, runpy, sys; sys.argv=['x','--','<cartella>']; runpy.run_path('tools/blender/make_dishes.py')"`.
- **Armi alte quanto una persona** (bastoni, 2026-12-28): intere, a 64 px la testa è un puntino. L'icona si fa con l'asta sotto il pugno accorciata (`make_staff.py … --icon`), solo nella foto.
- Percorsi relativi a Blender: i render finiscono altrove (`FileNotFoundError`): usa percorsi assoluti.
- Due render dello stesso modello hanno pixel identici ma file diversi (metadati PNG): per confrontarli usa PIL (`ImageChops.difference`), non `cmp`.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
