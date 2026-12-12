---
name: animazione-personaggio
description: Crea o rifinisce un'animazione del personaggio Godot con l'equipaggiamento del progetto e la rende provabile nel sandbox. Usala per «anima l'accetta», «fammi un affondo con la lancia», «spada e scudo», «dai più peso al gesto», «si deforma il braccio» o per adattare un riferimento video al rig attuale. Per creare la mesh dell'oggetto usa invece asset-3d.
---

# Animare il personaggio equipaggiato

Consegna una clip giocabile con **quel corpo e quegli oggetti**, il sorgente per ricuocerla e un'anteprima. La picconata è il caso verificato: riusa il metodo, non i suoi angoli, tempi o coordinate.

1. **Parti da ciò che esiste.** Leggi `docs/character.md` (base provvisoria e oggetti in mano), `art/catalog.md`, `game/player/character_model.gd` e `playground/sandbox/sandbox.gd`. Controlla il profilo attivo in `game/player/player.tscn` e i nodi dei GLB realmente disponibili. Se manca un modello approvato, dillo: un proxy può servire per studiare il gesto, non per dichiarare verificata la presa finale.

2. **Definisci il gesto in una riga.** Quale oggetto, quale mano fa cosa, posa iniziale, eventuale bersaglio, posa finale e come provarlo. Se c'è un video, guarda i fotogrammi del gesto richiesto e annota il timestamp; non dedurre le pose dal titolo. Cerca **prima** una clip adatta nei pacchetti "Human …" (`HUMAN PACK/`, inventario in `docs/character.md` → "Cosa prendere dai pacchetti Human"): sul corpo nuovo le clip di lavoro si usano così come sono (vedi "Clip dei pacchetti Human" sotto); la cottura a mano con l'IK dei passi 4–5 serve solo se la clip non esiste. Chiedi chiarimenti solo se cambia l'azione (ad esempio per «spada e scudo» senza indicazione di attacco, guardia o parata).

3. **Scegli i vincoli dall'asset.**

   | Configurazione | Impostazione della clip |
   |---|---|
   | Un oggetto con `Grip` | Attaccalo a `HandR` tramite il socket del `BodyProfile`. La sinistra è libera. La lancia attuale è a una mano: non imporre `Grip2`. |
   | Un oggetto con `Grip` e `Grip2` | La destra guida l'oggetto; calcola il bersaglio sinistro dal secondo grip e dal socket specchiato. Vincola la sinistra **solo** tra presa e rilascio. Per l'accetta scegli dal modello effettivo, non dal nome. |
   | Due oggetti, uno per mano | Due attacchi indipendenti. Lo scudo segue la sua mano o il suo punto di fissaggio e non è il `Grip2` della spada. Verifica prima il supporto allo slot sinistro: se manca, predisponi l'attacco minimo per la prova senza cambiare il significato di `hold()`. |

4. **Costruisci prima le pose leggibili.** Posa di trasporto reale → preparazione → punto di massima estensione o contatto → assorbimento → recupero. Guardale dalla camera isometrica: mani, attrezzo e busto devono distinguersi anche piccoli. Disegna il percorso delle mani **davanti** al torace e lascia spazio alla testa. Per un gesto pesante fai partire il bacino prima delle spalle e lascia che il busto prosegua dopo il contatto. Per una lancia cambia traiettoria e ritmo; non ruotare semplicemente la picconata. Blocca solo i piedi che devono restare in appoggio.

5. **Cuoci e integra.** Usa `tools/godot/bake_pickaxe_strike.gd` come esempio eseguibile: `Idle` retargettata su `%GeneralSkeleton`, `motion_scale` per le traslazioni, pose delle mani dai socket, IK a due segmenti durante la cottura, `Animation` senza IK continua sul telefono. Scrivi il nuovo `tools/godot/bake_<azione>.gd` con un proprio output; ricava diametro, offset, bordo o punta dal nuovo oggetto. Per la riproduzione riusa il `BlendTree` e il raccordo alla locomozione di `CharacterModel`; per un gesto singolo usa `OneShot`. Collega il comando PC/touch nel sandbox solo con l'equipaggiamento pertinente. Conserva le azioni già provabili.

   Dalla radice del progetto, in PowerShell (`$g` è l'eseguibile console indicato in `CLAUDE.md`):

   ```powershell
   & $g --headless --path . --script tools/godot/bake_<azione>.gd
   & $g --headless --path . --script .claude/skills/animazione-personaggio/check_rotations.gd -- res://game/player/<clip>.tres
   ```

6. **Correggi prima di presentare.** Il secondo comando segnala osso e istante dei maggiori scatti di braccia e mani a intervallo fisso (5 ms). È un indizio, non un voto estetico. Poi prova il vero `AnimationTree` con oggetto equipaggiato: avanzalo manualmente a passi di 1 ms attraverso presa, azione e recupero. Misura la distanza fra centro del pugno e grip **durante la presa**, la deriva dei piedi **durante l'appoggio** e, se previsto, la distanza tra geometria dell'oggetto e bersaglio all'impatto. Come riferimento per la picconata: scarti inferiori a 5 mm; non applicare questi vincoli alla mano libera o al piede in passo. Verifica che il comando possa essere ripetuto e che torni alla posa prevista.

7. **Guarda il modello renderizzato.** Cattura almeno preparazione, apice, discesa, contatto e recupero: una vista di gioco per la leggibilità, una ravvicinata di tre quarti o laterale per compenetrazioni e torsioni. Guarda anche in movimento il tratto indicato dallo scan. Se un controllo fallisce, correggi la causa e ricuoci; non presentare una buona misura di contatto come prova di naturalezza. Per le catture usa il viewer del personaggio: `Godot…console.exe --path . res://playground/character_viewer/character_viewer.tscn -- --shot=<scratchpad>/v.png --outfit=base [--wear=…] [--hold=<id>] [--clip=<nome> --time=<s>] [--views=front,right,back,head] [--body=visible|hidden] [--studio]` (una riga per istante; le viste `head`, `hands`, `feet` seguono le ossa). L'utente rivede la clip nel viewer (F6) fotogramma per fotogramma. Mostra l'anteprima, il comando F6 e cosa osservare. Aggiorna `docs/character.md` e lo stato in `CLAUDE.md`; l'approvazione visiva spetta all'utente.

## Clip dei pacchetti Human (corpo sullo scheletro `B-…`)

Caso verificato: picconata (`Mining`) e taglio laterale (`TreeChopping02`) a due mani.

1. Scrivi la ricetta in `tools/animations.json`: in `sorgenti` ogni `.glb` con lo zip e il `.fbx` del pacchetto (per le clip a due mani `sinistra_max_m` = distanza dal `Grip` all'inizio della testa dell'attrezzo meno 4,5 cm: piccone v03 0,30, accetta v01 0,105; `tracce_ferme` per le pose ferme), in `cotture` script, valori e uscita (modello: `colpo_piccone`).
2. Cuoci: `Godot --headless --path . --script tools/godot/bake_all.gd -- <nome>`. Rigenera le sorgenti mancanti (`fbx_anim_to_glb.py` + `.import` col retarget `PATH:Armature/Skeleton3D`, 30 fps + import) e lancia lo script della ricetta. Colpi d'attrezzo: `bake_work_clip.gd` cuoce inizio + ciclo + fine; `ciclo_fuso_con` + `fusione` fondono due cicli con gli stessi tempi (picconata 45% a parete: la punta si ferma all'altezza del masso), `rotazione_gradi` gira l'attrezzo nel manico, `velocita_estremi` accelera inizio e fine (2,5 su piccone e accetta). Porta i numeri stampati nel `.tres` del gesto in `data/actions/` (`ActionData`: l'oggetto lo punta con `action`, più oggetti possono condividerlo; dissolvenze diverse dal solito in `fade_in`/`fade_out`) (`impact_time`, `chain_from`, `chain_at`; `target_offset` = punto stampato spostato nel verso del filo di circa il raggio del bersaglio).
3. Pose ferme ("Masked Poses": dita, attrezzo in spalla): ricetta con `bake_pose.gd`. Uno script di cottura nuovo va aggiunto anche in `_script_args` di `bake_all.gd`.
4. Guarda sempre un render all'impatto da più viste (di fronte e dall'alto) **sul bersaglio vero** (`rock.tscn`, `tree_pine*.tscn`), non su un segnaposto: il verso del filo non si deduce dagli assi e il tronco dei pini ha raggio 0,23 m.

## Problemi noti

- **Clip ricotta con un uid nuovo:** gli script di cottura salvano il `.tres` senza uid e Godot ne assegna un altro. Cuoci con `bake_all.gd`, che rimette quello di prima.
- **Sorgente rigenerata non identica:** prima di sostituire un `.glb` approvato ricuoci e confronta la clip con quella in git; la raccolta (`Loot01`) rigenerata differisce di 0,36°, per questo si tengono i `.glb` originali.
- **Mano sul manico, spalla che collassa:** nella picconata il polo del gomito si allineava alla linea spalla–polso; il braccio girava di ~60° in 5 ms. Ispeziona quel fotogramma, sposta il polo basso e laterale, controlla il piano del gomito durante *tutto* il gesto. Aumentare i campioni non corregge una posa singolare.
- **Avambracci dentro il petto:** confronta di lato polsi, gomiti e torace nello spazio del personaggio. Correggi arco e bacino prima dei pesi della mesh. Se anche `Idle` o una clip originale deformano lo stesso punto, allora verifica retarget, rest pose e skin sul corpo isolato.
- **Scatto solo in entrata/uscita:** usa le rotazioni reali di trasporto del profilo; raccorda la mano libera separatamente. Una sfumatura più lunga non sostituisce la posa di partenza corretta.
- **Contatto corretto solo sulla chiave:** misura fra le chiavi; infittisci i campioni solo nella fase veloce se la geometria delle pose è già corretta.
- **Misura della presa falsata (0,36 m sulla mano che porta l'oggetto):** dopo `AnimationTree.advance()` manuale il `global_position` dell'oggetto in mano è ancora quello del fotogramma prima (il `BoneAttachment3D` si aggiorna dopo). Calcola i grip dalla posa dell'osso: `skeleton.global_transform * get_bone_global_pose(RightHand) * item.transform * Grip.position`. Per riprovare il colpo avanza a passi piccoli: un solo `advance(0.8)` non fa partire il `OneShot`.
- **Braccio che attraversa il petto (taglio laterale con l'accetta):** con lo stesso polo del gomito destro specchiato, il gomito sinistro entrava 7 cm nel torace in carica. Per il braccio che incrocia usa un polo basso e **davanti** (`(-0.3, -0.8, -0.5)`), per l'altro basso, fuori e indietro; `tools/godot/bake_axe_chop.gd` fa fallire la cottura se un polo si allinea alla linea spalla–polso (< 25°). Controlla con `check_body_clip.gd`.
- **Piedi che si spostano di ~2,5 cm a fine colpo:** succede solo nella dissolvenza d'uscita verso `Idle` (misura l'appoggio a peso pieno, dopo la dissolvenza d'entrata e prima di quella d'uscita).
- **Clip di "Human Basic Motions" sdraiata o enorme in Godot:** quei .fbx animano l'osso radice `B-root` (−90° e scala ×100) e la rotazione dell'oggetto `Rig`; il retarget le porta sul `Root` del corpo. `tools/blender/fbx_anim_to_glb.py` toglie quelle chiavi; nel `.import` serve `PATH:Rig/Skeleton3D` (non `Armature`) e `animation/fps=25`, altrimenti le tracce restano `Rig/Skeleton3D:B-…` senza retarget.
- **Sinistra sulla testa dell'attrezzo (clip a due mani dei pacchetti):** le clip sono fatte per manici lunghi 1,0–1,3 m con la sinistra fino a 41 cm sopra la destra; i nostri attrezzi sono corti. Passa `sinistra_max_m` a `fbx_anim_to_glb.py`. Non riscalare la clip e non spostare il `Grip`.
- **Accetta che colpisce di piatto nel taglio laterale:** nella presa dei pacchetti il filo guarda verso le dita; per le spazzate gira l'attrezzo attorno al manico in cottura (`bake_work_clip.gd`, sesto argomento: −70 per `TreeChopping02`).
- **Attrezzo che non segue la mano nelle clip dei pacchetti:** va agganciato all'osso `B-handProp.R` (`BodyProfile.hand_bone`), che le clip animano; su `RightHand` con un punto fisso l'attrezzo non scorre nella mano.
- **Render che non finisce / errori a cascata in Godot:** una `preload` in `character_model.gd` puntava a un `.tres` appena cancellato. Dopo aver tolto o rinominato una clip, cerca il nome in `game/`, `data/` e `playground/` prima di lanciare Godot.
- **Corsa o camminata che scivola o sembra rigida:** misura col vero `AnimationTree`: `Godot --headless --path . --script tools/godot/check_locomotion.gd -- <profilo.tres> [velocità]` (piede in appoggio, peso della corsa, rimbalzo, torsione, fotogramma fermo). La corsa deve non scivolare alla velocità del PG (`jog_speed` = `player.speed`), altrimenti il gioco mostra un misto con la camminata: si regola con `stride` (`naturalize_locomotion.py … -- run`) e `PLAYBACK` (`bake_locomotion.gd`). Dopo aver riesportato un `.glb` lancia `--import` prima di `bake_all.gd`, che da solo cuoce la versione vecchia.
- **Fotogramma fermo a ogni giro di una clip in loop:** i `.glb` hanno le chiavi da 1/30 s e l'import ne aggiunge una uguale a 0. `bake_locomotion.gd` la toglie (`_drop_held_frame`); per altre clip in loop fai lo stesso.
- **Posa ferma senza tracce dopo l'import:** nel `.import` delle pose serve `animation/remove_immutable_tracks=false`.
